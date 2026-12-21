import Foundation

// The typography guide: short articles that live as plain Markdown files in Glyfontix/Typography/<language>/.
// Adding or translating one needs no Swift. See docs/TYPOGRAPHY.md for the format.

/// A link at the end of an article: a book, a website.
struct GuideLink: Hashable, Sendable {
    let title: String
    let url: URL
    let note: String
}

enum GuideBlock: Hashable, Sendable {
    case heading(String)
    case paragraph(String)
    case bullets([String])
    case numbered([String])
    case quote(String)
    /// Rows of right and wrong spellings: lines starting with ✓ or ✗, fields separated by |.
    case examples([GuideExample])
    /// A Markdown table: lines starting with |, the first one naming the columns.
    case table(header: [String], rows: [[String]])
    /// A drawn sample: `![Caption|label|label](figure:name)`. The labels are in the article's language.
    case figure(GuideFigure, caption: String, labels: [String])
}

/// The samples the app can draw inside an article. The value is how many labels each one takes.
enum GuideFigure: String, CaseIterable, Sendable {
    case anatomy, kerning, ligature, italic, numerals, dashes, leading, alignment, contrast, strokes, legibility, classes, pairing, margins

    var labelCount: Int {
        switch self {
        case .anatomy, .legibility: 5
        case .italic, .contrast: 3
        case .dashes: 4
        case .classes: 10
        case .kerning, .ligature, .numerals, .leading, .alignment, .strokes, .pairing, .margins: 2
        }
    }

    /// `![Caption|a|b](figure:name)`, or nil when the line is something else.
    static func block(from line: String, problems: inout [String]) -> GuideBlock? {
        guard line.hasPrefix("!["), line.hasSuffix(")"), let split = line.range(of: "](figure:") else { return nil }
        let name = String(line[split.upperBound..<line.index(before: line.endIndex)])
        var parts = line[line.index(line.startIndex, offsetBy: 2)..<split.lowerBound]
            .split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
        let caption = parts.removeFirst()
        guard let figure = GuideFigure(rawValue: name) else { problems.append("Unknown figure \"\(name)\"."); return nil }
        guard !caption.isEmpty, parts.count == figure.labelCount, !parts.contains("") else {
            problems.append("Figure \(name) needs a caption and \(figure.labelCount) labels, separated by |.")
            return nil
        }
        return .figure(figure, caption: caption, labels: parts)
    }
}

/// One row of an example table: spellings to use, spellings to avoid, and why.
struct GuideExample: Hashable, Sendable {
    var good: [String] = []
    var bad: [String] = []
    var note = ""

    /// `✓ Sleva 10 % | ✗ sleva 10% | Značka vyjadřuje počet procent.` Fields that start with neither mark are the note.
    static func parse(_ line: String) -> GuideExample? {
        guard let first = line.first, first == "✓" || first == "✗" else { return nil }
        var row = GuideExample()
        var notes: [String] = []
        for field in line.split(separator: "|", omittingEmptySubsequences: true) {
            let text = field.trimmingCharacters(in: .whitespaces)
            if text.hasPrefix("✓") { row.good.append(text.dropFirst().trimmingCharacters(in: .whitespaces)) }
            else if text.hasPrefix("✗") { row.bad.append(text.dropFirst().trimmingCharacters(in: .whitespaces)) }
            else if !text.isEmpty { notes.append(text) }
        }
        row.note = notes.joined(separator: " ")
        return (row.good.isEmpty && row.bad.isEmpty) ? nil : row
    }
}

struct GuideArticle: Identifiable, Hashable, Sendable {
    /// Shared by the translations of one article.
    let id: String
    /// The folder it was found in: `cs`, `en`…
    let language: String
    let title: String
    let summary: String
    let category: String
    let order: Int
    /// Tied to one language, such as Czech diacritics: shown to people who read that language only.
    let specific: Bool
    let links: [GuideLink]
    let blocks: [GuideBlock]
}

/// What a link inside an article asks the library window to do. Only these, never code.
enum GuideAction: Hashable, Sendable {
    struct Filter: Hashable, Sendable {
        var query = ""
        var characters = ""
        /// OpenType tags separated by spaces.
        var feature = ""
        var featureAny = false
        var featureSample = ""
        var language: String?
        var groups: Set<String> = []
        var macOS = false
    }

    case filter(Filter)
    case workspace(String)
    case preview(String)

    static let workspaces: Set<String> = ["fonts", "foundries", "pairing", "discover"]
    static let groupNames: Set<String> = ["sans", "serif", "slab", "script", "handwritten", "blackletter", "mono", "emoji", "other"]

    /// Reads `glyfontix:filter?feature=tnum&language=cs`, `glyfontix:workspace?name=pairing`, `glyfontix:preview?text=…`.
    /// Anything unknown or malformed is nil.
    static func parse(_ url: URL) -> GuideAction? {
        guard url.scheme == "glyfontix",
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let name = (parts.host ?? parts.path).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] {
            guard let value = item.value, values.updateValue(value, forKey: item.name) == nil else { return nil }
        }
        func tooLong(_ keys: [String], _ limit: Int) -> Bool { keys.contains { (values[$0] ?? "").count > limit } }
        switch name {
        case "filter":
            let allowed: Set<String> = ["query", "characters", "feature", "any", "sample", "language", "group", "source"]
            guard Set(values.keys).isSubset(of: allowed), !tooLong(["query", "characters", "sample"], 200) else { return nil }
            var filter = Filter()
            filter.query = values["query"] ?? ""
            filter.characters = values["characters"] ?? ""
            filter.featureSample = values["sample"] ?? ""
            if let features = values["feature"] {
                let tags = features.split(whereSeparator: { $0 == " " || $0 == "," || $0 == "+" }).map(String.init)
                guard !tags.isEmpty, tags.count <= 8, tags.allSatisfy(isFeatureTag) else { return nil }
                filter.feature = tags.joined(separator: " ")
            }
            switch values["any"] {
            case nil, "0", "false": filter.featureAny = false
            case "1", "true": filter.featureAny = true
            default: return nil
            }
            if let language = values["language"] {
                guard isLanguageID(language) else { return nil }
                filter.language = language
            }
            if let groups = values["group"] {
                let names = Set(groups.split(separator: ",").map(String.init))
                guard !names.isEmpty, names.isSubset(of: groupNames) else { return nil }
                filter.groups = names
            }
            switch values["source"] {
            case nil, "library": filter.macOS = false
            case "macos": filter.macOS = true
            default: return nil
            }
            return .filter(filter)
        case "workspace":
            guard Set(values.keys) == ["name"], let target = values["name"], workspaces.contains(target) else { return nil }
            return .workspace(target)
        case "preview":
            guard Set(values.keys) == ["text"], let text = values["text"], !text.isEmpty, text.count <= 300 else { return nil }
            return .preview(text)
        default:
            return nil
        }
    }

    static func isFeatureTag(_ tag: String) -> Bool {
        tag.utf8.count == 4 && tag.utf8.allSatisfy { ($0 >= 48 && $0 <= 57) || ($0 >= 65 && $0 <= 90) || ($0 >= 97 && $0 <= 122) }
    }

    static func isLanguageID(_ id: String) -> Bool {
        !id.isEmpty && id.count <= 12 && id.allSatisfy { $0.isASCII && ($0.isLetter || $0 == "-") }
    }
}

/// What is wrong with an article file, one sentence each.
struct GuideProblems: Error, Sendable { var list: [String] }

enum GuideParser {
    static let knownKeys: Set<String> = ["id", "title", "summary", "category", "order", "scope", "links"]

    /// Reads one article file. A problem list instead of an article says what to fix.
    static func parse(_ text: String, language: String) -> Result<GuideArticle, GuideProblems> {
        var problems: [String] = []
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        guard lines.first?.trimmingCharacters(in: .whitespaces) == "---",
              let end = lines.dropFirst().firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == "---" }) else {
            return .failure(GuideProblems(list: ["The file must start with a header between two --- lines."]))
        }
        var fields: [String: String] = [:]
        var links: [GuideLink] = []
        var inLinks = false
        for raw in lines[1..<end] {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            if inLinks, line.hasPrefix("-") {
                let cells = line.dropFirst().split(separator: "|", omittingEmptySubsequences: false)
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                if cells.count >= 2, let url = URL(string: cells[1]), url.scheme == "https", url.host != nil, !cells[0].isEmpty {
                    links.append(GuideLink(title: cells[0], url: url, note: cells.count > 2 ? cells[2] : ""))
                } else {
                    problems.append("Link \"\(line)\" must look like: - Title | https://address | optional note")
                }
                continue
            }
            inLinks = false
            guard let colon = line.firstIndex(of: ":") else { problems.append("Header line \"\(line)\" has no colon."); continue }
            let key = String(line[..<colon]).trimmingCharacters(in: .whitespaces)
            let value = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            guard knownKeys.contains(key) else { problems.append("Unknown header field \"\(key)\"."); continue }
            if key == "links" { inLinks = true; continue }
            if fields.updateValue(value, forKey: key) != nil { problems.append("Header field \"\(key)\" appears twice.") }
        }
        let id = fields["id"] ?? ""
        if id.isEmpty || !id.allSatisfy({ $0.isASCII && ($0.isLowercase || $0.isNumber || $0 == "-") }) {
            problems.append("id is required: lowercase letters, digits and hyphens.")
        }
        let title = fields["title"] ?? ""
        if title.isEmpty { problems.append("title is required.") }
        let order = fields["order"].flatMap { Int($0) } ?? 100
        if fields["order"] != nil, Int(fields["order"]!) == nil { problems.append("order must be a whole number.") }
        let scope = fields["scope"] ?? "general"
        if !["general", "language"].contains(scope) { problems.append("scope is general or language.") }

        let body = parseBody(Array(lines[(end + 1)...]), problems: &problems)
        if body.isEmpty { problems.append("The article has no text.") }
        guard problems.isEmpty else { return .failure(GuideProblems(list: problems)) }
        return .success(GuideArticle(id: id, language: language, title: title, summary: fields["summary"] ?? "",
                                     category: fields["category"] ?? "", order: order, specific: scope == "language",
                                     links: links, blocks: body))
    }

    /// Headings (## and ###), paragraphs, - bullets, 1. lists and > quotes. Inline Markdown stays in the text.
    private static func parseBody(_ lines: [String], problems: inout [String]) -> [GuideBlock] {
        var blocks: [GuideBlock] = []
        var paragraph: [String] = []
        var bullets: [String] = []
        var numbers: [String] = []
        var quote: [String] = []
        var examples: [GuideExample] = []
        var table: [[String]] = []
        func flush() {
            if let header = table.first {
                if table.dropFirst().allSatisfy({ $0.count == header.count }), table.count > 1 {
                    blocks.append(.table(header: header, rows: Array(table.dropFirst())))
                } else {
                    problems.append("A table needs a header row and rows with the same number of cells.")
                }
                table = []
            }
            if !examples.isEmpty { blocks.append(.examples(examples)); examples = [] }
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: " "))); paragraph = [] }
            if !bullets.isEmpty { blocks.append(.bullets(bullets)); bullets = [] }
            if !numbers.isEmpty { blocks.append(.numbered(numbers)); numbers = [] }
            if !quote.isEmpty { blocks.append(.quote(quote.joined(separator: " "))); quote = [] }
        }
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { flush(); continue }
            if line.hasPrefix("|") {
                if table.isEmpty { flush() }
                var cells = line.dropFirst().split(separator: "|", omittingEmptySubsequences: false)
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                if line.hasSuffix("|") { cells.removeLast() }
                // The |---|---| line under the header only separates.
                if !cells.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0 == ":" || $0 == "-" } && $0.count >= 3 }) { table.append(cells) }
                continue
            }
            if !table.isEmpty { flush() }
            if line.hasPrefix("![") {
                flush()
                if let figure = GuideFigure.block(from: line, problems: &problems) { blocks.append(figure) }
            } else if line.hasPrefix("#") {
                flush()
                let text = line.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespaces)
                if text.isEmpty { problems.append("An empty heading.") } else { blocks.append(.heading(text)) }
            } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                if bullets.isEmpty { flush() }
                bullets.append(String(line.dropFirst(2)))
            } else if let dot = line.firstIndex(of: "."), dot != line.startIndex, line[..<dot].allSatisfy(\.isNumber),
                      line[line.index(after: dot)...].hasPrefix(" ") {
                if numbers.isEmpty { flush() }
                numbers.append(line[line.index(after: dot)...].trimmingCharacters(in: .whitespaces))
            } else if let row = GuideExample.parse(line) {
                if examples.isEmpty { flush() }
                examples.append(row)
            } else if line.hasPrefix(">") {
                if quote.isEmpty { flush() }
                quote.append(line.dropFirst().trimmingCharacters(in: .whitespaces))
            } else {
                if !bullets.isEmpty || !numbers.isEmpty || !quote.isEmpty || !examples.isEmpty { flush() }
                paragraph.append(line)
            }
        }
        flush()
        return blocks
    }

    /// Binds what must not be split at a line end, by the rules the articles themselves give.
    /// The articles are written with plain spaces; this makes them non-breaking when shown.
    static func typeset(_ text: String, language: String) -> String {
        var rules = [
            // A number stays with its unit, mark or currency: 5 kg, 20 °C, 10 %.
            #"(?<=\d) (?=(?:[%‰€$£]|°[CF]?|(?:Kč|kg|mg|g|t|km/h|km|cm|mm|m²|m³|m|ml|l|h|min|s|pt|px|em|kB|MB|GB)(?![\p{L}\p{N}])))"#,
            // Signs between numbers: 5 × 3, 2 : 3.
            #"(?<=\d) (?=[×=+:] \d)"#, #"(?<=\d[ \x{00A0}][×=+:]) (?=\d)"#,
            #"(?<=[§©]) (?=\S)"#
        ]
        if language == "cs" {
            rules += [
                // One-letter prepositions and conjunctions.
                #"(?<=(?<![\p{L}\p{N}])[ksvzouaiKSVZOUAI]) (?=\S)"#,
                // Groups of thousands: 1 000 000.
                #"(?<=\d) (?=\d{3}(?!\d))"#,
                // Dates and ordinals: 1. 1. 2026, 3. vydání, III. díl.
                #"(?<=(?<![\d.])\d{1,2}\.) (?=[\d\p{Ll}])"#, #"(?<=(?<!\p{L})[IVX]{1,6}\.) (?=\p{Ll})"#,
                // Titles, initials and short abbreviations stay with what follows.
                #"(?<=(?<!\p{L})(?:Ing|Mgr|Bc|MUDr|JUDr|PhDr|RNDr|Dr|doc|prof|č|s|str|tj|tzv|\p{Lu})\.) (?=[\p{Lu}\d])"#,
                // A spaced dash does not start a line.
                #" (?=– )"#
            ]
        }
        return rules.reduce(text) { $0.replacingOccurrences(of: $1, with: "\u{00A0}", options: .regularExpression) }
    }

    /// All words of an article, for search and reading time.
    static func plainText(of blocks: [GuideBlock]) -> String {
        blocks.map { block in
            switch block {
            case .heading(let text), .paragraph(let text), .quote(let text): text
            case .bullets(let items), .numbered(let items): items.joined(separator: " ")
            case .examples(let rows): rows.map { ($0.good + $0.bad + [$0.note]).joined(separator: " ") }.joined(separator: " ")
            case .table(let header, let rows): (header + rows.flatMap { $0 }).joined(separator: " ")
            case .figure(_, let caption, let labels): ([caption] + labels).joined(separator: " ")
            }
        }.joined(separator: " ")
    }

    /// Every address written as a link in the body, for checking.
    static func linkTargets(in blocks: [GuideBlock]) -> [String] {
        var texts: [String] = []
        for block in blocks {
            switch block {
            case .heading(let text), .paragraph(let text), .quote(let text): texts.append(text)
            case .figure(_, let caption, _): texts.append(caption)
            case .bullets(let items), .numbered(let items): texts += items
            case .examples(let rows): texts += rows.map(\.note)
            case .table(let header, let rows): texts += header + rows.flatMap { $0 }
            }
        }
        var targets: [String] = []
        for text in texts {
            var rest = Substring(text)
            while let open = rest.range(of: "](") {
                let after = rest[open.upperBound...]
                guard let close = after.firstIndex(of: ")") else { break }
                targets.append(String(after[..<close]))
                rest = after[after.index(after: close)...]
            }
        }
        return targets
    }
}

enum GuideLibrary {
    /// Reads every `<language>/*.md` below a folder. Files that cannot be used come back as problems.
    static func load(from directory: URL) -> (articles: [GuideArticle], problems: [String]) {
        let manager = FileManager.default
        var articles: [GuideArticle] = []
        var problems: [String] = []
        let languages = (try? manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        for folder in languages.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            guard (try? folder.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { continue }
            let language = folder.lastPathComponent
            let files = (try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) where file.pathExtension == "md" {
                guard let text = try? String(contentsOf: file, encoding: .utf8) else {
                    problems.append("\(language)/\(file.lastPathComponent): cannot be read as UTF-8.")
                    continue
                }
                switch GuideParser.parse(text, language: language) {
                case .success(let article): articles.append(article)
                case .failure(let found): problems += found.list.map { "\(language)/\(file.lastPathComponent): \($0)" }
                }
            }
        }
        return (articles, problems)
    }

    static func articles(_ all: [GuideArticle], in language: String) -> [GuideArticle] {
        all.filter { $0.language == language }.sorted {
            ($0.order, $0.title) < ($1.order, $1.title)
        }
    }
}
