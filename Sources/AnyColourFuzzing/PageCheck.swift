import CryptoKit
import Foundation

/// Reads an exported web page as strictly as XML is read, as browsers forgive almost anything.
final class PageCheck: NSObject, XMLParserDelegate {
    private static let elements: Set<String> = [
        "html", "head", "meta", "link", "title", "style", "body", "header", "h1", "h2", "div", "p", "main", "dialog",
        "script", "button", "select", "option", "optgroup", "svg", "defs", "filter", "feDropShadow", "g", "path",
        "rect", "circle", "polyline", "text", "tspan", "a", "clipPath", "pattern", "image",
        "use",
    ]
    /// Attributes that are numbers and the letters of a path.
    private static let measures: Set<String> = [
        "x", "y", "width", "height", "d", "points", "cx", "cy", "r", "rx", "transform", "viewBox", "stroke-width",
        "patternTransform", "font-size", "opacity",
    ]
    private static let forbidden: Set<String> = ["src", "srcset", "style", "action", "data"]
    /// What people wrote, which is only read out or shown.
    private static let words: Set<String> = ["aria-label", "data-name", "data-type"]
    /// Whoever leaves the page does so by choice; nothing else in it may lead anywhere.
    private static let schemes: Set<String> = ["http", "https", "mailto"]

    /// What the page calls itself, in its heading.
    private(set) var heading = ""
    /// Which sounds and videos it plays, and which it holds.
    private(set) var played: Set<String> = []
    private(set) var held: Set<String> = []
    private var ids: Set<String> = []
    private var open: [String] = []
    private var flaw: String?

    @discardableResult
    static func check(_ data: Data) throws -> PageCheck {
        let reader = PageCheck()
        try isXML(xml(data), "the web page", tellingOf: reader)
        if let found = reader.flaw { throw Broken(found) }
        try require(reader.played == reader.held, "the page plays \(reader.played) and holds \(reader.held)")
        return reader
    }

    static func isXML(_ data: Data, _ name: String) throws { try isXML(data, name, tellingOf: nil) }

    private static func isXML(_ data: Data, _ name: String, tellingOf reader: PageCheck?) throws {
        let parser = XMLParser(data: data)
        parser.delegate = reader
        let isWhole = parser.parse()
        let reason = parser.parserError.map(String.init(describing:)) ?? ""
        try require(isWhole, "\(name) is not XML, line \(parser.lineNumber): \(reason)")
    }

    /// The page with what HTML writes shorter written out, and without its script, once that is known to be the one
    /// the page allows. The drawing, which can be very long, is left as it is.
    private static func xml(_ page: Data) throws -> Data {
        guard let start = page.range(of: Data("<main ".utf8)), let end = page.range(of: Data("</main>".utf8)),
            start.lowerBound < end.lowerBound, let top = String(data: page[..<start.lowerBound], encoding: .utf8),
            let foot = String(data: page[end.lowerBound...], encoding: .utf8)
        else { throw Broken("the web page has no drawing in it") }
        let drawing = page[start.lowerBound..<end.lowerBound]
        let doctype = "<!DOCTYPE html>\n"
        try require(top.hasPrefix(doctype), "the web page does not say what it is")
        let parts = foot.components(separatedBy: "<script>")
        // Any elsewhere is found among the elements.
        guard parts.count == 2, let last = parts[1].range(of: "</script>") else {
            throw Broken("the web page has \(parts.count - 1) scripts of its own")
        }
        let hash = Data(SHA256.hash(data: Data(parts[1][..<last.lowerBound].utf8))).base64EncodedString()
        let policy = "content=\"default-src 'none'; script-src 'sha256-\(hash)'; "
        try require(top.contains(policy), "the page does not allow its own script, or allows more")
        let head = top.dropFirst(doctype.count).replacing(/<(meta|link) ([^<>]*)>/) {
            "<\($0.output.1) \($0.output.2)/>"
        }
        let rest = parts[0].replacing(" download>", with: " download=\"\">") + "<script></script>"
        return Data(shown(head).utf8) + drawing + Data(shown(rest).utf8) + Data(parts[1][last.upperBound...].utf8)
    }

    private static func shown(_ part: some StringProtocol) -> String {
        String(part).replacing(" hidden>", with: " hidden=\"\">").replacing("&minus;", with: "−")
    }

    func parser(
        _: XMLParser, didStartElement name: String, namespaceURI _: String?, qualifiedName _: String?,
        attributes: [String: String]
    ) {
        open.append(name)
        if !Self.elements.contains(name) { note("the web page has a <\(name)> in it") }
        for (key, value) in attributes { look(at: key, value, of: name) }
        if name == "script", let id = attributes["id"] {
            held.insert(id)
            if attributes["type"] != "text/plain" { note("the web page has another script") }
        }
        if let clip = attributes["data-clip"] { played.insert("media\(clip)") }
    }

    func parser(_: XMLParser, didEndElement _: String, namespaceURI _: String?, qualifiedName _: String?) {
        open.removeLast()
    }

    func parser(_: XMLParser, foundCharacters text: String) { if open.last == "h1" { heading += text } }

    private func look(at key: String, _ value: String, of name: String) {
        let isNamedTwice = key == "id" && !ids.insert(value).inserted
        if isNamedTwice { note("two things are called “\(value)”") }
        if key == "href", !Self.mayLead(to: value, from: name) { note("a <\(name)> leads to “\(value.prefix(80))”") }
        if Self.forbidden.contains(key) || key.hasPrefix("on") { note("a <\(name)> has a “\(key)”") }
        let mayBeWords = value.utf8.contains(UInt8(ascii: "n"))
        if mayBeWords, Self.measures.contains(key), value.contains("nan") || value.contains("inf") {
            note("the “\(key)” of a <\(name)> is no number: “\(value.prefix(80))”")
        }
        // Asked first as it is quick, and a page can have hundreds of thousands of these.
        guard value.utf8.contains(UInt8(ascii: "(")), value.contains("url(") else { return }
        // Words between quotes are the name of a font.
        let asks = value.replacing(/'[^']*'/, with: "").replacing("url(#", with: "").contains("url(")
        if asks, !Self.words.contains(key) { note("the “\(key)” of a <\(name)> asks for something from elsewhere") }
    }

    private static func mayLead(to address: String, from name: String) -> Bool {
        switch name {
        case "a": schemes.contains(address.prefix { $0 != ":" }.lowercased())
        case "image": address.hasPrefix("data:image/")
        case "use": address.hasPrefix("#picture")
        case "link": address == "data:,"
        default: false
        }
    }

    private func note(_ words: String) { flaw = flaw ?? words }
}
