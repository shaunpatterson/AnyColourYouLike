"""Consistency checks for market_research/. Usage: python3 mr_check.py <dir>"""
import csv
import re
import sys
from pathlib import Path

root = Path(sys.argv[1])
errors = []

DOCS = [
    "README.md",
    "01-freeform-features.md",
    "02-competitors.md",
    "03-feature-matrix.md",
    "04-user-demand.md",
    "05-recommended-features.md",
    "06-second-round.md",
    "07-third-round.md",
]
CANDIDATES = "rank,id,name,groups,demand,distinctiveness,effort,risk,score,source_ids"
POSTS = "id,tags,request,channel,review_id,url,date,signal_type,signal_value"
HEADERS = {
    "sources": "id,title,url,publisher,type,accessed",
    "features": "id,area,feature,freeform_status,tier,since,source_ids",
    "competitors": "product,category,platforms,free_tier,paid_price,licence,source_ids",
    "matrix": "feature_id,product,support,source_ids",
    "demand": "id,theme,request,channel,url,date,signal_type,signal_value,feature_id,shipped",
    "priorities": "feature_id,demand,gap,differentiation,effort,score,tier",
    "candidates": CANDIDATES,
    "demand-2": POSTS,
    "candidates-3": CANDIDATES,
    "demand-3": POSTS,
}
SUPPORT = {"yes", "partial", "no", "paid", "unknown"}
# Tags in demand-2 and demand-3 other than the id of a candidate.
PROBLEMS = {"crash", "lag", "loss", "heat", "export", "pdf-fails", "lost-user", "limit", "lock-in", "price", "shutdown"}
WANTS = {"no-ai", "smudge", "animation", "remote", "mirror", "freeform-import", "switch", "voiceover"}

for doc in DOCS:
    if not (root / doc).is_file():
        errors.append(f"missing file: {doc}")

tables = {}
for name, header in HEADERS.items():
    path = root / "data" / f"{name}.csv"
    tables[name] = []
    if not path.is_file():
        errors.append(f"missing file: data/{name}.csv")
        continue
    with path.open(newline="", encoding="utf-8") as fh:
        reader = csv.DictReader(fh)
        if reader.fieldnames != header.split(","):
            errors.append(f"{name}: header is {reader.fieldnames}")
            continue
        for row in reader:
            if None in row or None in row.values():
                errors.append(f"{name}:{reader.line_num}: wrong column count")
            else:
                tables[name].append(row)
    if not tables[name]:
        errors.append(f"{name}: no rows")


def unique(name, *keys):
    seen = set()
    for row in tables[name]:
        key = tuple(row[k] for k in keys)
        if key in seen or not all(key):
            errors.append(f"{name}: duplicate or empty key {key}")
        seen.add(key)
    return seen


sources = {k[0] for k in unique("sources", "id")}
features = {k[0] for k in unique("features", "id")}
products = {k[0] for k in unique("competitors", "product")}
cells = unique("matrix", "feature_id", "product")
posts = {k[0] for name in ("demand", "demand-2", "demand-3") for k in unique(name, "id")}
if len(posts) != sum(len(tables[name]) for name in ("demand", "demand-2", "demand-3")):
    errors.append("demand: an id is used in more than one round")
unique("priorities", "feature_id")
ideas = {k[0] for name in ("candidates", "candidates-3") for k in unique(name, "id")}
if len(ideas) != len(tables["candidates"]) + len(tables["candidates-3"]):
    errors.append("candidates: an id is used in more than one round")

for row in tables["sources"]:
    if not re.match(r"https?://", row["url"]):
        errors.append(f"sources {row['id']}: bad url")
    if not re.fullmatch(r"\d{4}-\d\d-\d\d", row["accessed"]):
        errors.append(f"sources {row['id']}: bad accessed date")

for name in ("features", "competitors", "matrix", "candidates", "candidates-3"):
    for row in tables[name]:
        ids = row["source_ids"].split()
        label = f"{name} {list(row.values())[:2]}"
        for sid in ids:
            if sid not in sources:
                errors.append(f"{label}: unknown source {sid}")
        if not ids and not (name == "matrix" and row["support"] == "unknown"):
            errors.append(f"{label}: no source")

for row in tables["matrix"]:
    if row["support"] not in SUPPORT:
        errors.append(f"matrix {row['feature_id']}/{row['product']}: support {row['support']!r}")
    if row["feature_id"] not in features:
        errors.append(f"matrix: unknown feature {row['feature_id']}")
    if row["product"] not in products:
        errors.append(f"matrix: unknown product {row['product']}")
for fid in {c[0] for c in cells}:
    for product in {c[1] for c in cells}:
        if (fid, product) not in cells:
            errors.append(f"matrix: missing cell {fid}/{product}")

for row in tables["demand"]:
    if not re.match(r"https?://", row["url"]):
        errors.append(f"demand {row['id']}: bad url")
    if row["feature_id"] not in features:
        errors.append(f"demand {row['id']}: unknown feature {row['feature_id']}")

for row in tables["priorities"]:
    fid = row["feature_id"]
    if fid not in features:
        errors.append(f"priorities: unknown feature {fid}")
    try:
        d, g, x, e = (int(row[k]) for k in ("demand", "gap", "differentiation", "effort"))
        score = float(row["score"])
    except ValueError:
        errors.append(f"priorities {fid}: non-numeric value")
        continue
    if not (all(0 <= v <= 3 for v in (d, g, x)) and 1 <= e <= 5):
        errors.append(f"priorities {fid}: input out of range")
    elif score != round((d + g + x) / e, 2):
        errors.append(f"priorities {fid}: score {score} != {round((d + g + x) / e, 2)}")

for name in ("demand-2", "demand-3"):
    for row in tables[name]:
        if not re.match(r"https?://", row["url"]):
            errors.append(f"{name} {row['id']}: bad url")
        for tag in row["tags"].split() or [""]:
            if tag not in ideas | PROBLEMS | WANTS:
                errors.append(f"{name} {row['id']}: unknown tag {tag!r}")

for name in ("candidates", "candidates-3"):
    ranks = [row["rank"] for row in tables[name]]
    if ranks != [str(n) for n in range(1, len(ranks) + 1)]:
        errors.append(f"{name}: ranks are not 1, 2, 3 and so on")
    for row in tables[name]:
        d, x, e, r = (int(row[k]) for k in ("demand", "distinctiveness", "effort", "risk"))
        if not (0 <= d <= 3 and 0 <= x <= 3 and 1 <= e <= 5 and 1 <= r <= 3):
            errors.append(f"{name} {row['id']}: input out of range")
        elif float(row["score"]) != round((2 * d + x) / (e + r), 2):
            errors.append(f"{name} {row['id']}: score {row['score']} != {round((2 * d + x) / (e + r), 2)}")

for path in sorted(root.glob("*.md")):
    text = path.read_text(encoding="utf-8")
    for sid in set(re.findall(r"\bS\d{3}\b", text)):
        if sid not in sources:
            errors.append(f"{path.name}: unknown citation {sid}")
    for post in set(re.findall(r"\bD\d{3}\b", text)) - posts:
        errors.append(f"{path.name}: unknown post {post}")
    for target in re.findall(r"\]\(([^)\s]+)\)", text):
        if re.match(r"[a-z]+:|#", target):
            continue
        if not (path.parent / target.split("#")[0]).exists():
            errors.append(f"{path.name}: broken link {target}")

print("\n".join(errors))
print(f"{len(errors)} error(s)")
sys.exit(bool(errors))
