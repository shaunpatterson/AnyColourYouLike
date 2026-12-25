#!/usr/bin/env python3
"""Mutation testing: breaks the code in small ways and lists the breaks that no test notices.

    make mutate FILE="Sources/AnyColourCore/Viewport.swift Sources/AnyColourCore/Table.swift"
    make mutate FILE=Sources/AnyColourCore/Editor.swift SAMPLE=40
    make mutate FILE=Sources/AnyColourCore/Editor.swift TESTS=CoreTests   # Only suites whose names match.
    make mutate FILE=Sources/AnyColourCore/Editor.swift AGAIN=1           # Only the survivors of the last run.

The working tree is only ever read. Everything happens in a copy of the package under .build/mutation, with
its own incremental build, so stopping the script at any moment cannot leave a source file changed.

Building once per mutant would take minutes each. Instead, every mutant of the named files is compiled in at
once, and the environment variable MUTANT picks the one that is switched on:

    a < b           becomes   a <op17> b          where <op17> is "<", or "<=" for mutant 17, or ">=" for 18
    if ready {      becomes   if __flip(19, ready) {
    save()          becomes   if !__mutant(20) { save() }

An operator is replaced by a new one with the same precedence, so the script needs no Swift parser. Mutants
that do not compile are found from the compiler's errors and taken out.

Coverage decides what to run. Each suite runs once with every mutant off, recording the mutants it reaches.
A mutant is then tried only against the suites that reach it, cheapest first, until one fails.

Outcomes: killed (a test failed or crashed), timeout (counted as killed), survived, unreached (survived,
because no test runs that code), invalid (did not compile, not counted).
Results are also written to .build/mutation/results/<file>.json. Exit status is 0 even with survivors: some
mutants do not change behaviour, so a person has to read the list.
"""
import argparse
import bisect
import collections
import concurrent.futures
import dataclasses
import fcntl
import hashlib
import json
import os
import pathlib
import random
import re
import subprocess
import sys
import tempfile
import threading
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
COPY = ROOT / ".build" / "mutation"
SWITCH = "MutationSwitch.swift"

# Compiled into every module that has a mutated file.
SWITCH_SOURCE = """
import Darwin

private let active = getenv("MUTANT").flatMap { Int(String(cString: $0)) } ?? -1

/// One byte for each mutant, in a file so that a crash does not lose it.
nonisolated(unsafe) private let reached: UnsafeMutablePointer<UInt8>? = {
    guard let path = getenv("MUTANT_TRACE") else { return nil }
    let file = open(path, O_RDWR)
    let size = Int(lseek(file, 0, SEEK_END))
    return mmap(nil, size, PROT_READ | PROT_WRITE, MAP_SHARED, file, 0).assumingMemoryBound(to: UInt8.self)
}()

@usableFromInline func __mutant(_ id: Int) -> Bool {
    if let reached { reached[id] = 1 }
    return active == id
}
@usableFromInline func __swap<T>(_ id: Int, _ value: T, _ other: T) -> T { __mutant(id) ? other : value }
@usableFromInline func __flip(_ id: Int, _ value: Bool) -> Bool { __mutant(id) ? !value : value }
@usableFromInline func __min<T: Comparable>(_ id: Int, _ a: T, _ b: T, _ rest: T...) -> T {
    __mutant(id) ? rest.reduce(Swift.max(a, b), Swift.max) : rest.reduce(Swift.min(a, b), Swift.min)
}
@usableFromInline func __max<T: Comparable>(_ id: Int, _ a: T, _ b: T, _ rest: T...) -> T {
    __mutant(id) ? rest.reduce(Swift.min(a, b), Swift.min) : rest.reduce(Swift.max(a, b), Swift.max)
}
extension Sequence where Element: Comparable {
    func __min(_ id: Int) -> Element? { __mutant(id) ? self.max() : self.min() }
    func __max(_ id: Int) -> Element? { __mutant(id) ? self.min() : self.max() }
}
"""

# Operator: precedence group, and what it can turn into.
OPERATORS = {
    "<": ("Comparison", ["<=", ">="]), "<=": ("Comparison", ["<", ">"]),
    ">": ("Comparison", [">=", "<="]), ">=": ("Comparison", [">", "<"]),
    "==": ("Comparison", ["!="]), "!=": ("Comparison", ["=="]),
    "&&": ("LogicalConjunction", ["||"]), "||": ("LogicalDisjunction", ["&&"]),
    "+": ("Addition", ["-"]), "-": ("Addition", ["+"]),
    "*": ("Multiplication", ["/"]), "/": ("Multiplication", ["*"]),
    "+=": ("Assignment", ["-="]), "-=": ("Assignment", ["+="]),
    "*=": ("Assignment", ["/="]), "/=": ("Assignment", ["*="]),
    "..<": ("RangeFormation", ["..< -1 +"]), "...": ("RangeFormation", ["... -1 +"]),
}
KEYWORDS = set(
    """actor associatedtype async borrowing break case catch class consuming continue convenience default defer
    deinit do dynamic else enum extension fallthrough fileprivate final for func get guard if import in indirect
    infix init inout internal is as isolated lazy let mutating nonisolated nonmutating open operator optional
    override package postfix prefix private protocol public repeat required rethrows return sending set some any
    static struct subscript super switch throw throws typealias unowned var weak where while willSet didSet
    #if #else #elseif #endif @unknown""".split())
MODIFIERS = set(
    "public private fileprivate internal package static final override mutating nonisolated class open".split())
TOKEN = re.compile(
    r"""(?P<space>\s+)|(?P<comment>//[^\n]*)|(?P<block>/\*.*?\*/)|(?P<string>\#*")|(?P<number>\d[\w]*(\.\d[\w]*)?)
    |(?P<word>[@\#$]?[A-Za-z_]\w*|`\w+`|\$\d+)|(?P<op>\.\.<|\.\.\.|[-/=+!*%<>&|^~?]+|[.])|(?P<mark>.)""",
    re.X | re.S)
REGEX = re.compile(r"/(?![\s/*])(\\.|[^\\/\n])+/")


@dataclasses.dataclass
class Token:
    kind: str
    text: str
    start: int
    end: int
    first: bool  # On its line.
    parent: int = -1  # The bracket this token is inside.
    match: int = -1  # For a bracket, the other one.


@dataclasses.dataclass
class Site:
    """A place in a file that can go wrong in one or more ways, each with its own mutant number."""

    file: pathlib.Path
    start: int
    end: int
    changes: list  # (kind, before, after)
    render: object  # Called with the ids; returns (before, after), or the replacement text.
    define: object = None  # Called with the ids; returns declarations for the end of the file.
    ids: list = dataclasses.field(default_factory=list)


def end_of_string(text, start):
    """The index after a string literal, stepping over interpolations and the strings inside them."""
    hashes = len(text[start:]) - len(text[start:].lstrip("#"))
    quote = '"""' if text.startswith('"""', start + hashes) else '"'
    escape, close = "\\" + "#" * hashes, quote + "#" * hashes
    i = start + hashes + len(quote)
    while not text.startswith(close, i):
        if text.startswith(escape + "(", i):
            i, depth = i + len(escape) + 1, 1
            while depth:
                if text[i] == '"':
                    i = end_of_string(text, i)
                    continue
                depth += {"(": 1, ")": -1}.get(text[i], 0)
                i += 1
        else:
            i += len(escape) + 1 if text.startswith(escape, i) else 1
    return i + len(close)


def tokenize(text):
    tokens, open_brackets, i, first = [], [], 0, True
    while i < len(text):
        found = TOKEN.match(text, i)
        kind, end = found.lastgroup, found.end()
        if tokens and tokens[-1].text in ("(", "[", "{", ",", "=", ":", "return") and (regex := REGEX.match(text, i)):
            found, kind, end = regex, "regex", regex.end()
        if kind != "regex" and found["number"]:  # Its fraction is a group of its own.
            kind = "number"
            if tokens and tokens[-1].text == ".":  # A field of a tuple, as in pair.0.
                kind = "word"
        if kind == "string":
            end = end_of_string(text, i)
        if kind in ("space", "comment", "block"):
            first = first or "\n" in text[i:end]
            i = end
            continue
        token = Token(kind, text[i:end], i, end, first)
        first = False
        if token.text in (")", "]", "}") and open_brackets:
            token.match = open_brackets.pop()
            tokens[token.match].match = len(tokens)
        token.parent = open_brackets[-1] if open_brackets else -1
        if token.text in ("(", "[", "{"):
            open_brackets.append(len(tokens))
        tokens.append(token)
        i = end
    return tokens


class Source:
    """Finds the mutants of one file by reading its tokens. The compiler rejects what this gets wrong."""

    def __init__(self, path):
        self.path = path
        self.text = (ROOT / path).read_text()
        self.digest = hashlib.sha256(self.text.encode()).hexdigest()
        self.tokens = tokenize(self.text)
        self.line_starts = [0] + [m.end() for m in re.finditer("\n", self.text)]
        self.sites = []

    def line(self, position):
        return bisect.bisect_right(self.line_starts, position)

    def add(self, start, end, changes, render, define=None):
        self.sites.append(Site(self.path, start, end, changes, render, define))

    def spaced(self, i):
        """Whether an operator stands between two operands, going by the space around it."""
        token = self.tokens[i]
        return self.text[token.start - 1].isspace() and self.text[token.end].isspace()

    def starts_statement(self, i):
        token, before = self.tokens[i], self.tokens[i - 1] if i else None
        if token.parent >= 0 and self.tokens[token.parent].text != "{":
            return False
        if before is None or (before.text == "{" and before.match > i):
            return True
        if not token.first or token.kind == "op" and token.text != "!" or token.text in ("{", ":", ")", "]", "}"):
            return False
        return before.kind != "op" and before.text not in (",", "=", "return", "else")

    def statement_end(self, i):
        """The index of the last token of the statement that starts at `i`."""
        last = i
        while True:
            last = max(last, self.tokens[last].match)
            after = last + 1
            if after >= len(self.tokens) or self.tokens[after].text == "}" or self.starts_statement(after):
                return last
            last = after

    def header(self, brace):
        """The tokens before `{`, back to the start of their statement."""
        i = brace
        while i > 0 and not self.starts_statement(i):
            i -= 1
            if self.tokens[i].text in (")", "]", "}"):
                i = self.tokens[i].match
            if self.tokens[i].text in ("else", "catch"):
                break
        return i

    def function(self, brace):
        """The keyword that opens this body and the type it returns, when it is a function or a property."""
        i = self.header(brace)
        while self.tokens[i].text in MODIFIERS or self.tokens[i].text.startswith("@"):
            i += 1
            if self.tokens[i].text == "(":  # As in private(set) or @available(...).
                i = self.tokens[i].match + 1
        keyword = self.tokens[i].text
        words = [t for t in self.tokens[i:brace] if t.parent == self.tokens[brace].parent]
        marker = {"func": "->", "var": ":"}.get(keyword)
        at = next((k for k, t in enumerate(words) if t.text == marker), None)
        if marker is None or at is None:
            return keyword, None
        return keyword, self.text[words[at].end:self.tokens[brace].start].split(" where ")[0].strip()

    def find(self):
        for i, token in enumerate(self.tokens):
            if token.kind == "op":
                self.find_operator(i)
            elif token.kind == "number":
                self.find_number(i)
            elif token.text in ("true", "false"):
                self.swap(token, "false" if token.text == "true" else "true")
            elif token.text in ("min", "max"):
                self.find_extreme(i)
            elif token.text in ("if", "guard", "while", "where"):
                self.find_conditions(i)
            elif token.text == "{":
                self.find_early_return(i)
            if token.kind == "word" and (token.text not in KEYWORDS or token.text == "throw"):
                self.find_statement(i)
        return self.sites

    def swap(self, token, other):
        self.add(token.start, token.end, [("constant", token.text, other)],
                 lambda ids, text=token.text: f"__swap({ids[0]}, {text}, {other})")

    def find_number(self, i):
        token = self.tokens[i]
        plain = token.text.replace("_", "")
        if not re.fullmatch(r"\d+(\.\d+)?", plain):
            return
        if "." in plain:
            self.swap(token, repr(float(plain) * 2 or 1.0))
        else:  # A step of one matters to a count, but not to a distance.
            self.swap(token, str(int(plain) + 1 if int(plain) < 10 else int(plain) * 2))

    def find_extreme(self, i):
        token, before, after = self.tokens[i], self.tokens[i - 1], self.tokens[i + 1]
        if after.text != "(" or before.text == "func":
            return
        other = "max" if token.text == "min" else "min"
        empty = after.match == i + 2
        if before.text == "." and self.tokens[i - 2].text != "Swift" and not empty:
            return
        self.add(token.start, after.end, [("min/max", token.text, other)],
                 lambda ids: f"__{token.text}({ids[0]}" + ("" if empty else ", "))

    def find_operator(self, i):
        token = self.tokens[i]
        if token.text == "!" and self.text[token.start - 1] in " \n([{" and not self.text[token.end].isspace():
            self.add(token.start, token.end, [("negation", "!", "")], lambda ids: "!" + symbol(ids[0]),
                     lambda ids: f"prefix operator !{symbol(ids[0])}\n"
                     f"prefix func !{symbol(ids[0])} (a: Bool) -> Bool {{ __mutant({ids[0]}) ? a : !a }}\n")
            return
        if token.text == "?" and self.spaced(i):
            self.find_ternary(i)
        if token.text not in OPERATORS or self.tokens[i - 1].text == "func":
            return
        if not self.spaced(i) and not token.text.startswith(".."):
            return  # A generic argument, a sign or an optional.
        group, others = OPERATORS[token.text]
        kind = {"Comparison": "comparison", "Addition": "arithmetic", "Multiplication": "arithmetic",
                "Assignment": "arithmetic", "RangeFormation": "range"}.get(group, "logic")
        self.add(token.start, token.end, [(kind, token.text, other) for other in others],
                 lambda ids: symbol(ids[0]), lambda ids: declare(token.text, group, others, ids))

    def find_ternary(self, i):
        start = i
        while start > 0 and not self.starts_statement(start):
            before = self.tokens[start - 1]
            if before.text in ("=", "return", ",", ":", "(", "[", "{", "in", "?", "case") and before.match < start - 1:
                break
            if before.match > start or before.text.startswith("..") or before.text in ("+=", "-=", "??"):
                break
            start = before.match if before.text in (")", "]", "}") else start - 1
        self.negate(start, i - 1)

    def find_conditions(self, i):
        token = self.tokens[i]
        if self.tokens[i - 1].text == "}" and token.text == "while":
            return  # The end of repeat { } while.
        if token.text == "where" and self.tokens[self.header(i)].text != "for":
            return
        start = k = i + 1
        while k < len(self.tokens):
            text = self.tokens[k].text
            if text in ("{", "else", ","):
                self.negate(start, k - 1)
                start = k + 1
                if text != ",":
                    return
            k = max(k, self.tokens[k].match) + 1

    def negate(self, first, last):
        """Reverses a condition, unless one of its own operators already gives such a mutant."""
        parts = self.tokens[first:last + 1]
        if not parts or parts[0].text in ("let", "var", "case", "#available", "#unavailable", "!"):
            return
        depth = parts[0].parent
        if any(t.parent == depth and t.kind == "op" and t.text in OPERATORS for t in parts):
            return
        start, end = parts[0].start, parts[-1].end
        text = self.text[start:end]
        self.add(start, end, [("condition", text, f"!({text})")], lambda ids: (f"__flip({ids[0]}, ", ")"))

    def find_statement(self, i):
        token = self.tokens[i]
        if not self.starts_statement(i) or token.text.startswith(("#", "@", "$")):
            return
        if token.parent < 0:
            return
        keyword, returned = self.function(token.parent)
        if keyword in ("struct", "enum", "class", "actor", "extension", "protocol", "switch") and \
                self.tokens[i - 1].text != ":":
            return
        last = self.statement_end(i)
        parts = self.tokens[i:last + 1]
        assigns = any(t.kind == "op" and t.text.endswith("=") and t.text not in OPERATORS or t.text in ("+=", "-=")
                      for t in parts)
        if keyword == "init" and assigns or last == i:
            return
        only = self.tokens[i - 1].text == "{" and self.tokens[last + 1].text == "}"
        if only and not assigns and (returned not in (None, "Void") or keyword not in (
                "func", "if", "else", "for", "while", "guard", "do", "catch", "defer")):
            return  # The value of a closure, function or property.
        text = self.text[token.start:parts[-1].end]
        self.add(token.start, parts[-1].end, [("statement", text, "nothing")],
                 lambda ids: (f"if !__mutant({ids[0]}) {{ ", " }"))

    def find_early_return(self, i):
        keyword, returned = self.function(i)
        body = self.tokens[i + 1:self.tokens[i].match]
        if keyword not in ("func", "var") or keyword == "var" and returned is None or not body:
            return
        heading = [t.text for t in self.tokens[self.header(i):i] if t.parent == self.tokens[i].parent]
        if body[0].text in ("get", "set", "willSet", "didSet") or "=" in heading:
            return
        values = {None: [""], "Void": [""], "Bool": ["true", "false"], "String": ['""'], "Int": ["0"],
                  "Double": ["0"], "CGFloat": ["0"]}.get(returned)
        if values is None:
            values = ["nil"] if returned.endswith("?") else ["[:]"] if re.match(r"\[[^\[]*: ", returned) else \
                ["[]"] if returned.startswith(("[", "Set<")) else []
        if not values:
            return
        # An added statement stops a lone expression from being the value, so it needs its "return".
        lone = self.statement_end(i + 1) == self.tokens[i].match - 1 and returned not in (None, "Void")
        inner = "return " if lone and not any(t.text == "return" for t in body) else ""
        start = body[0].start
        self.add(start, body[-1].end, [("early return", "the body", f"return {v}".strip()) for v in values],
                 lambda ids: ("".join(f"if __mutant({n}) {{ return {v} }}; " for n, v in zip(ids, values)) + inner, ""))

    def write(self):
        """The file with every remaining mutant in it. Line numbers stay as they were."""
        opens, closes, replaced = collections.defaultdict(list), collections.defaultdict(list), {}
        for site in self.sites:
            text = site.render(site.ids)
            if isinstance(text, tuple):
                opens[site.start].append((-site.end, text[0]))
                closes[site.end].append((-site.start, text[1]))
            else:
                replaced[site.start] = (site.end, text)
        out, last = [], 0
        for position in sorted({*opens, *closes, *replaced}):
            out.append(self.text[last:max(last, position)])
            last = max(last, position)
            out += [text for _, text in sorted(closes[position])]
            out += [text for _, text in sorted(opens[position], key=lambda pair: pair[0])]
            if position in replaced:
                last, text = replaced[position]
                out.append(text)
        out.append(self.text[last:] + "\n")
        out += [site.define(site.ids) for site in self.sites if site.define]
        return "".join(out)


def symbol(number):
    """An operator name made of mathematical signs, different for each mutant."""
    return chr(0x2200 + number // 200) + chr(0x2200 + number % 200)


def declare(operator, group, others, ids):
    name = symbol(ids[0])
    choose = "".join(f"__mutant({n}) ? (a {other} b) : " for n, other in zip(ids, others))
    if group == "Comparison":
        rule = "Equatable" if operator in ("==", "!=") else "Comparable"
        bodies = [f"func {name} <T: {rule}>(a: T, b: T) -> Bool {{ {choose}(a {operator} b) }}"]
        if rule == "Equatable":
            bodies.append(f"func {name} <T>(a: T?, b: _OptionalNilComparisonType) -> Bool {{ "
                          f"__mutant({ids[0]}) ? (a {others[0]} nil) : (a {operator} nil) }}")
    elif group.startswith("Logical"):
        bodies = [f"func {name} (a: Bool, b: @autoclosure () throws -> Bool) rethrows -> Bool {{ "
                  f"__mutant({ids[0]}) ? (try a {others[0]} b()) : (try a {operator} b()) }}"]
    elif group == "RangeFormation":
        result = "Range<Int>" if operator == "..<" else "ClosedRange<Int>"
        bodies = [f"func {name} (a: Int, b: Int) -> {result} {{ a{operator}(__mutant({ids[0]}) ? b - 1 : b) }}"]
    elif group == "Assignment":
        bodies = [f"func {name} (a: inout {t}, b: {t}) {{ if __mutant({ids[0]}) {{ a {others[0]} b }} "
                  f"else {{ a {operator} b }} }}" for t in ("Int", "Double")]
    else:
        bodies = [f"func {name} (a: {t}, b: {t}) -> {t} {{ {choose}(a {operator} b) }}" for t in ("Int", "Double")]
        if operator in "+-":
            bodies.append(f"func {name} (a: Point, b: Point) -> Point {{ {choose}(a {operator} b) }}")
    return f"infix operator {name}: {group}Precedence\n" + "\n".join(bodies) + "\n"


def copy_package():
    """Brings the copy up to date. Unchanged files keep their dates, so the build stays incremental."""
    wanted = {}
    for name in ("Sources", "Tests"):
        for path in (ROOT / name).rglob("*"):
            if path.is_file():
                wanted[path.relative_to(ROOT)] = path.read_bytes()
    # Unused values and unreachable code are what mutants are made of.
    package = (ROOT / "Package.swift").read_text().replace(".treatAllWarnings(as: .error),", "")
    wanted[pathlib.Path("Package.swift")] = package.encode()
    for name in ("Sources", "Tests"):
        for path in (COPY / name).rglob("*"):
            if path.is_file() and path.relative_to(COPY) not in wanted and path.name != SWITCH:
                path.unlink()
    for path, content in wanted.items():
        put(COPY / path, content)


def put(path, content):
    if not path.exists() or path.read_bytes() != content:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)


def build(sources, jobs):
    """Builds with every mutant in, taking out those the compiler refuses."""
    invalid = []
    for attempt in range(40):
        for source in sources:
            put(COPY / source.path, source.write().encode())
        done = subprocess.run(["swift", "build", "--build-tests", "-j", str(jobs)], cwd=COPY, text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if done.returncode == 0:
            return invalid
        # What the parser refuses is told in another form than what the type checker does.
        errors = {found for form in (r"^error: (/\S+?):(\d+):(\d+):? (.*)$", r"^(/\S+?):(\d+):(\d+): error: (.*)$")
                  for found in re.findall(form, done.stdout, re.M)}
        removed = [site for source in sources for site in refused(source, errors, attempt)]
        if not removed:
            told = [line[:300] for line in done.stdout.splitlines() if "error:" in line]
            sys.exit("The package does not build, and no mutant is to blame:\n" + "\n".join(told[:20]))
        invalid += removed
        for source in sources:
            source.sites = [site for site in source.sites if site not in removed]
        print(f"  build {attempt + 1}: took out {len(removed)} places that do not compile", flush=True)
    sys.exit("Too many mutants do not compile.")


def refused(source, errors, attempt):
    removed = []
    for file, line, column, message in errors:
        if not file.endswith(str(source.path)):
            continue
        line, column = int(line), int(column)
        named = [s for s in source.sites if any(symbol(n) in message for n in s.ids) and s.define]
        if line > len(source.line_starts):  # In the declarations at the end.
            named = named or source.sites[-1:]
        near = [s for s in source.sites if source.line(s.start) == line]
        if not named and near and attempt < 4:
            # The compiler points into the changed line. Take out the closest one first.
            changed = source.write().split("\n")[line - 1]
            near = [min(near, key=lambda s: abs(where(changed, s) - column))]
        if not named and not near:
            position = source.line_starts[line - 1]
            around = [s for s in source.sites if s.start <= position < s.end]
            near = [max(around, key=lambda s: s.start)] if around else enclosed(source, position)
        removed += [site for site in named or near if site not in removed]
    return removed


def where(line, site):
    """The column of a site in its changed line, as the compiler counts: in UTF-8 bytes."""
    text = site.render(site.ids)
    at = line.find(text[0] if isinstance(text, tuple) else text)
    return len(line[:max(at, 0)].encode()) + 1


def enclosed(source, position):
    """Everything in the body that ends or stands at `position`."""
    for i, token in enumerate(source.tokens):
        if token.start >= position:
            k = token.match if token.text == "}" else token.parent
            while k >= 0:
                start, end = source.tokens[k].start, source.tokens[source.tokens[k].match].end
                inside = [s for s in source.sites if start <= s.start and s.end <= end]
                statements = [s for s in inside if s.changes[0][0] == "statement"]
                if inside:
                    return statements or inside
                k = source.tokens[k].parent
            break
    return []


class Tests:
    """Runs suites straight from the built bundles, which start in milliseconds; `swift test` needs a second."""

    def __init__(self, jobs, only):
        def output(*command):
            return subprocess.run(command, cwd=COPY, check=True, text=True, stdout=subprocess.PIPE).stdout.strip()

        self.jobs = jobs
        products = pathlib.Path(output("swift", "build", "--show-bin-path"))
        # Each test target has a bundle of its own.
        self.binaries = {b.stem: str(b / "Contents" / "MacOS" / b.stem) for b in products.glob("*.xctest")}
        tools = pathlib.Path(output("xcrun", "--find", "swift")).parent.parent
        self.helper = str(tools / "libexec" / "swift" / "pm" / "swiftpm-testing-helper")
        platform = output("xcrun", "--sdk", "macosx", "--show-sdk-platform-path") + "/Developer"
        self.environment = {
            **os.environ, "DYLD_FRAMEWORK_PATH": f"{platform}/Library/Frameworks",
            "DYLD_LIBRARY_PATH": f"{platform}/usr/lib",
            "CFProcessPath": output(
                "bash", "-c", '. "$0"; echo "$CFProcessPath"', str(ROOT / "scripts" / "identity.sh")),
        }
        self.window = threading.Lock()  # Tests with windows share the screen and the clipboard.
        listed = output("swift", "test", "list", "--skip-build").splitlines()
        # A suite, or a test outside any suite.
        suites = {re.sub(r"/.*", "", line).split("(")[0] for line in listed if "Tests." in line}
        self.suites = sorted(suite for suite in suites if re.search(only, suite))

    def run(self, suites, limit, **variables):
        """Whether they all passed (None: out of time), the seconds taken and the first failure. All of one target."""
        names = "|".join(re.escape(suite) for suite in suites)
        binary = self.binaries[suites[0].split(".")[0]]
        command = [self.helper, "--test-bundle-path", binary, "--testing-library", "swift-testing",
                   "--filter", rf"^({names})(/|\()", binary]
        with tempfile.TemporaryFile("w+", errors="replace") as log:
            started = time.monotonic()
            child = subprocess.Popen(command, cwd=COPY, env={**self.environment, **variables}, stdout=log, stderr=log)
            try:
                status = child.wait(limit)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait()
                return None, limit, "timeout"
            log.seek(0)
            failure = re.search(r"✘ Test (?!run|case)(.*?) recorded an issue", log.read())
            return status == 0, time.monotonic() - started, failure[1] if failure else f"exit status {status}"

    def exclusively(self, suites, limit, **variables):
        if suites[0].startswith("AnyColourAppTests"):
            with self.window:
                return self.run(suites, limit, **variables)
        return self.run(suites, limit, **variables)

    def trace(self, count):
        """For each suite, its cost in seconds and the mutants it reaches."""
        def one(suite):
            with tempfile.NamedTemporaryFile(dir=COPY) as record:
                record.truncate(count + 1)
                passed, seconds, failure = self.exclusively([suite], 300, MUTANT_TRACE=record.name)
                marks = pathlib.Path(record.name).read_bytes()
            if not passed:
                print(f"  left out, because it fails with no mutant on: {suite} ({failure})")
                return suite, seconds, set()
            return suite, seconds, {n for n, mark in enumerate(marks) if mark}

        with concurrent.futures.ThreadPoolExecutor(self.jobs) as pool:
            return list(pool.map(one, self.suites))

    def judge(self, number, traces, budget):
        """The outcome for one mutant, with the test that noticed it."""
        reaching = sorted((seconds, suite) for suite, seconds, marks in traces if number in marks)
        if not reaching:
            return "unreached", "", []
        quick = collections.defaultdict(list)
        for s, n in reaching:
            if s < 0.3 and not n.startswith("AnyColourAppTests"):
                quick[n.split(".")[0]].append((s, n))
        batches = [(sum(s for s, _ in alike), [n for _, n in alike]) for alike in quick.values()] + [
            (s, [n]) for s, n in reaching if (s, n) not in quick[n.split(".")[0]]]
        spent = 0
        for at, (seconds, suites) in enumerate(batches):
            if spent and spent + seconds > budget:
                return "survived", "", [suite for _, names in batches[at:] for suite in names]
            spent += seconds
            limit = 8 + 6 * seconds
            passed, _, failure = self.exclusively(suites, limit, MUTANT=str(number))
            if passed is False and suites[0].startswith("AnyColourAppTests"):  # Windows are less predictable.
                passed, _, failure = self.exclusively(suites, limit, MUTANT=str(number))
            if passed is None:  # A busy Mac is slow too, but not this slow.
                passed, _, failure = self.exclusively(suites, 5 * limit, MUTANT=str(number))
            if passed is None:
                return "timeout", suites[0], []
            if not passed:
                return "killed", failure, []
        return "survived", "", []


def sample(sites, count):
    """An even spread over the kinds of change, the same one every time."""
    chosen = [(site, k) for site in sites for k in range(len(site.changes))]
    if not count or len(chosen) <= count:
        return chosen
    picker = random.Random(1)
    kinds = collections.defaultdict(list)
    for site, k in chosen:
        kinds[site.changes[k][0]].append((site, k))
    for members in kinds.values():
        picker.shuffle(members)
    queue = [members[i] for i in range(len(chosen)) for members in kinds.values() if i < len(members)]
    return sorted(queue[:count], key=lambda pair: pair[0].ids[pair[1]])


def describe(source, site, k):
    kind, before, after = site.changes[k]
    line = source.line(site.start)
    return {"number": site.ids[k], "line": line, "column": site.start - source.line_starts[line - 1] + 1, "kind": kind,
            "change": re.sub(r"\s+", " ", f"{before} → {after or 'nothing'}")}


def noticed_before(source, folder):
    """Mutants that were noticed last time, by place and change, if the file is still the same."""
    try:
        old = json.loads((folder / f"{source.path.stem}.json").read_text())
    except FileNotFoundError:
        return {}
    if old.get("source") != source.digest:
        return {}
    return {(r["line"], r["column"], r["change"]): r for r in old["mutants"] if r["outcome"] in ("killed", "timeout")}


def report(source, results, invalid, folder):
    counts = collections.Counter(r["outcome"] for r in results)
    caught = counts["killed"] + counts["timeout"]
    score = 100 * caught // len(results) if results else 100
    print(f"\n{source.path}: {score}% ({caught} of {len(results)} noticed: {counts['killed']} killed, "
          f"{counts['timeout']} timed out, {counts['survived']} survived, {counts['unreached']} unreached; "
          f"{invalid} did not compile)")
    for r in results:
        if r["outcome"] in ("survived", "unreached"):
            left = f"  [not tried: {', '.join(r['untried'])}]" if r["untried"] else ""
            print(f"  {r['outcome']:9} {source.path.name}:{r['line']}:{r['column']}  {r['kind']}: {r['change']}{left}")
    folder.mkdir(parents=True, exist_ok=True)
    (folder / f"{source.path.stem}.json").write_text(json.dumps(
        {"score": score, "source": source.digest, "mutants": results}, indent=1))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("files", nargs="+", type=pathlib.Path)
    parser.add_argument("--sample", type=int, default=0, help="mutants to run per file (default: all)")
    parser.add_argument("--jobs", type=int, default=4)
    parser.add_argument("--budget", type=float, default=120,
                        help="seconds of tests to spend on one mutant before calling it a survivor")
    parser.add_argument("--tests", default="", help="use only the suites whose names match this")
    parser.add_argument("--again", action="store_true",
                        help="run only the mutants that were not noticed last time, if the file is the same")
    options = parser.parse_args()
    sources = [Source(path.resolve().relative_to(ROOT)) for path in options.files]
    numbers = iter(range(1, 40_000))
    for source in sources:
        for site in source.find():
            site.ids = [next(numbers) for _ in site.changes]

    COPY.mkdir(parents=True, exist_ok=True)
    lock = (COPY / "lock").open("w")
    fcntl.flock(lock, fcntl.LOCK_EX)  # A second run waits: both would write to the one copy.
    started = time.monotonic()
    copy_package()
    modules = {source.path.parts[1] for source in sources}
    for folder in (COPY / "Sources").iterdir():
        if folder.name in modules:
            put(folder / SWITCH, SWITCH_SOURCE.encode())
        else:
            (folder / SWITCH).unlink(missing_ok=True)
    invalid = build(sources, options.jobs)
    print(f"built in {time.monotonic() - started:.0f} s", flush=True)

    started = time.monotonic()
    tests = Tests(options.jobs, options.tests)
    traces = tests.trace(next(numbers))
    print(f"traced {len(traces)} suites in {time.monotonic() - started:.0f} s", flush=True)

    started, total = time.monotonic(), 0
    for source in sources:
        chosen = [describe(source, *pair) for pair in sample(source.sites, options.sample)]
        known = noticed_before(source, COPY / "results") if options.again else {}

        def run(mutant):
            place = (mutant["line"], mutant["column"], mutant["change"])
            if place in known:
                return known[place]
            outcome, by, untried = tests.judge(mutant["number"], traces, options.budget)
            return {**mutant, "outcome": outcome, "by": by, "untried": untried}

        with concurrent.futures.ThreadPoolExecutor(options.jobs) as pool:
            results = list(pool.map(run, chosen))
        total += len(results)
        report(source, results, sum(len(s.ids) for s in invalid if s.file == source.path),
               COPY / "results")
    print(f"\n{total} mutants in {time.monotonic() - started:.0f} s", flush=True)


if __name__ == "__main__":
    main()
