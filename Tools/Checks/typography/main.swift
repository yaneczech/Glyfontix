// Checks the typography articles in Glyfontix/Resources/Typography and the action links inside them.
// Run with Tools/run-checks.sh. Contributors: this is what to run after adding an article.
import Foundation

var failures = 0
@MainActor func check(_ ok: Bool, _ name: String) { if !ok { print("FAIL", name); failures += 1 } }

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Glyfontix/Resources/Typography")
let loaded = GuideLibrary.load(from: root)
for problem in loaded.problems { check(false, problem) }
check(!loaded.articles.isEmpty, "articles are found in \(root.path)")
print("\(loaded.articles.count) articles in \(Set(loaded.articles.map(\.language)).sorted().joined(separator: ", "))")

for article in loaded.articles {
    let name = "\(article.language)/\(article.id)"
    for target in GuideParser.linkTargets(in: article.blocks) {
        guard let url = URL(string: target) else { check(false, "\(name): bad address \(target)"); continue }
        if url.scheme == "glyfontix" { check(GuideAction.parse(url) != nil, "\(name): unknown or malformed action \(target)") }
        else { check(url.scheme == "https", "\(name): only https links are allowed: \(target)") }
    }
    check(article.summary.count <= 140, "\(name): summary is too long")
    check(!article.category.isEmpty, "\(name): category is required")
    check(article.blocks.count >= 2, "\(name): too short to be an article")
}
// One house style for every article, so they read as one book.
let categories = ["cs": ["Terminologie", "Principy sazby", "Praktické tipy", "Čeština", "Číst dál"],
                  "en": ["Terminology", "Principles", "Practical tips", "English", "Further reading"]]
for article in loaded.articles {
    let name = "\(article.language)/\(article.id)"
    if let known = categories[article.language] { check(known.contains(article.category), "\(name): unknown category \(article.category)") }
    check(article.summary.hasSuffix(".") || article.summary.hasSuffix("?"), "\(name): the summary is a sentence")
    // Wrong spellings are shown on purpose in examples and struck text; everything else is set properly.
    var prose: [String] = [article.title, article.summary]
    for block in article.blocks {
        switch block {
        case .heading(let text): prose.append(text); check(!text.hasSuffix("."), "\(name): a heading takes no full stop: \(text)")
        case .paragraph(let text), .quote(let text): prose.append(text)
        case .bullets(let items), .numbered(let items): prose += items
        case .figure(_, let caption, _): prose.append(caption); check(!caption.hasSuffix("."), "\(name): a caption takes no full stop: \(caption)")
        case .examples, .table: break
        }
    }
    for text in prose {
        let clean = text.replacingOccurrences(of: #"~~[^~]*~~|`[^`]*`|\]\([^)]*\)|"quotes""#, with: "", options: .regularExpression)
        check(!clean.contains("\""), "\(name): straight quotes in: \(text)")
        check(!clean.contains("..."), "\(name): three dots instead of … in: \(text)")
        check(!clean.contains(" - "), "\(name): a hyphen used as a dash in: \(text)")
    }
    let words = GuideParser.plainText(of: article.blocks).split(separator: " ").count
    check(words < 120 || article.blocks.contains { if case .heading = $0 { true } else { false } }, "\(name): a long article needs a heading")
}
// Translations show the same samples.
for article in loaded.articles where article.language != "en" && !article.specific {
    func figures(_ a: GuideArticle) -> [GuideFigure] { a.blocks.compactMap { if case .figure(let f, _, _) = $0 { f } else { nil } } }
    if let other = loaded.articles.first(where: { $0.language == "en" && $0.id == article.id }) {
        check(figures(article) == figures(other), "\(article.id): \(article.language) and en show different figures")
    }
}
// Same id in the same language twice.
var seen = Set<String>()
for article in loaded.articles { check(seen.insert(article.language + "/" + article.id).inserted, "duplicate id \(article.language)/\(article.id)") }
// Every language-neutral article should exist in English, the fallback.
let english = Set(loaded.articles.filter { $0.language == "en" }.map(\.id))
for article in loaded.articles where !article.specific { check(english.contains(article.id), "\(article.language)/\(article.id) has no English version") }

// Parser and action rules.
func action(_ text: String) -> GuideAction? { URL(string: text).flatMap(GuideAction.parse) }
check(action("glyfontix:filter?feature=tnum") != nil, "feature filter")
check(action("glyfontix:filter?feature=tnum+onum&any=1") != nil, "two features")
check(action("glyfontix:filter?feature=toolong") == nil, "feature tag has four letters")
check(action("glyfontix:filter?group=nope") == nil, "unknown group")
check(action("glyfontix:filter?language=ces") != nil, "language")
check(action("glyfontix:filter?bogus=1") == nil, "unknown parameter")
check(action("glyfontix:workspace?name=pairing") != nil, "workspace")
check(action("glyfontix:workspace?name=settings") == nil, "unknown workspace")
check(action("glyfontix:delete?all=1") == nil, "unknown action")
check(action("https://example.com") == nil, "web address is not an action")
check(action("glyfontix:filter?feature=tnum&feature=liga") == nil, "repeated parameter")

if case .failure = GuideParser.parse("no header", language: "en") {} else { check(false, "missing header is refused") }
let sample = "---\nid: a\ntitle: T\nlinks:\n- X | https://example.com | note\n---\nHello"
if case .success(let article) = GuideParser.parse(sample, language: "en") {
    check(article.links.count == 1 && article.blocks.count == 1, "small article parses")
} else { check(false, "small article parses") }
if case .success = GuideParser.parse("---\nid: A B\ntitle: T\n---\nHello", language: "en") { check(false, "bad id is refused") }
if case .success = GuideParser.parse("---\nid: a\ntitle: T\nlinks:\n- X | http://example.com\n---\nHello", language: "en") { check(false, "http link is refused") }

if case .success(let article) = GuideParser.parse("---\nid: a\ntitle: T\n---\n| A | B |\n| --- | --- |\n| - | x |\nAfter", language: "en") {
    check(article.blocks == [.table(header: ["A", "B"], rows: [["-", "x"]]), .paragraph("After")], "a table parses")
} else { check(false, "a table parses") }
if case .success = GuideParser.parse("---\nid: a\ntitle: T\n---\n| A | B |\n| only |", language: "en") { check(false, "a ragged table is refused") }
check(GuideParser.typeset("a v Praze – s ním, k, ano", language: "cs") == "a\u{00A0}v\u{00A0}Praze\u{00A0}– s\u{00A0}ním, k, ano", "Czech prepositions are bound")
check(GuideParser.typeset("a cat", language: "en") == "a cat", "other languages keep their one-letter words")
// The rules the articles state, shown the way they ask.
for (language, plain) in [("cs", "5 kg"), ("cs", "20 °C"), ("cs", "10 %"), ("cs", "500 Kč"), ("cs", "1 000 000"), ("cs", "1. 1. 2026"),
                          ("cs", "3. vydání"), ("cs", "III. díl"), ("cs", "Ing. Novák"), ("cs", "J. Novák"), ("cs", "5 × 3"), ("cs", "§ 5"), ("en", "5 kg")] {
    check(GuideParser.typeset(plain, language: language) == plain.replacingOccurrences(of: " ", with: "\u{00A0}"), "\(plain) stays together")
}
for plain in ["5 lidí", "rok 2026. Potom", "text mimo"] {
    check(GuideParser.typeset(plain, language: "cs") == plain, "\(plain) may break")
}

// What a reader sees.
let sets = [
    GuideArticle(id: "a", language: "cs", title: "A", summary: "", category: "c", order: 1, specific: false, links: [], blocks: []),
    GuideArticle(id: "a", language: "en", title: "A", summary: "", category: "c", order: 1, specific: false, links: [], blocks: []),
    GuideArticle(id: "b", language: "cs", title: "B", summary: "", category: "c", order: 2, specific: true, links: [], blocks: [])
]
check(GuideLibrary.articles(sets.reversed(), in: "cs").map(\.id) == ["a", "b"], "Czech selection shows Czech articles in order")
check(GuideLibrary.articles(sets, in: "en").map(\.language) == ["en"], "English selection shows only English articles")
check(GuideLibrary.articles(sets, in: "de").isEmpty, "Missing language does not mix in other articles")

if failures == 0 { print("PASS typography") } else { print("\(failures) failures"); exit(1) }
