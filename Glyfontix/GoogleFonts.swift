import CoreText
import CryptoKit
import Foundation

/// Google's own grouping of its families. Display has no counterpart in `FontCategory`:
/// the classifier sorts those families once they are in the library.
enum GoogleCategory: String, CaseIterable, Sendable {
    case sans, serif, display, handwriting, mono

    init?(catalog: String) {
        switch catalog {
        case "Sans Serif": self = .sans
        case "Serif": self = .serif
        case "Display": self = .display
        case "Handwriting": self = .handwriting
        case "Monospace": self = .mono
        default: return nil
        }
    }

    var title: String {
        switch self {
        case .sans: FontCategory.sans.title
        case .serif: FontCategory.serif.title
        case .display: String(localized: "Dekorativní", comment: "Google Fonts group: display typefaces for headlines and posters")
        case .handwriting: FontCategory.handwritten.title
        case .mono: FontCategory.mono.title
        }
    }
}

enum GoogleSort: String, CaseIterable, Identifiable {
    case popular, trending, newest, name
    var id: String { rawValue }

    var title: String {
        switch self {
        case .popular: String(localized: "Nejoblíbenější", comment: "Discover sort order: most used Google Fonts families first")
        case .trending: String(localized: "Na vzestupu", comment: "Discover sort order: families whose use grows fastest first")
        case .newest: String(localized: "Nejnovější", comment: "Discover sort order: families added to Google Fonts most recently first")
        case .name: String(localized: "Podle názvu", comment: "Discover sort order: alphabetical")
        }
    }
}

/// One family of the Google Fonts catalogue.
struct GoogleFamily: Identifiable, Hashable, Sendable {
    let name: String
    let category: GoogleCategory?
    let subsets: [String]
    /// "400", "400i", "700"…, lightest first, upright before italic.
    let styles: [String]
    let axes: [String]
    let designers: [String]
    /// yyyy-MM-dd, which sorts as text.
    let added: String
    /// Ranks: 1 is the most used and the fastest growing family.
    let popularity: Int
    let trending: Int

    var id: String { name }
    var isVariable: Bool { !axes.isEmpty }
    /// latin-ext covers Central European languages, Czech and Slovak included.
    var hasLatinExtended: Bool { subsets.contains("latin-ext") }
    var hasLatin: Bool { subsets.contains("latin") }

    /// The style the preview is set in: Regular if there is one.
    var previewStyle: String {
        styles.contains("400") ? "400" : styles.first { !$0.hasSuffix("i") } ?? styles.first ?? "400"
    }

    /// The family as the CSS API names it, with the preview style.
    var cssFamily: String {
        let style = previewStyle
        guard style != "400" else { return name }
        let italic = style.hasSuffix("i")
        let weight = italic ? String(style.dropLast()) : style
        return italic ? "\(name):ital,wght@1,\(weight)" : "\(name):wght@\(weight)"
    }
}

/// Requests to Google's servers. Nothing in here runs until the user turns Discover on.
enum GoogleFontsNetwork {
    static let catalogURL = URL(string: "https://fonts.google.com/metadata/fonts")!

    /// The largest answer Glyfontix reads: a font family file is a few megabytes, the catalogue about as much.
    static let maxBytes = 64 * 1024 * 1024

    /// Only Google's own hosts, over HTTPS, and exactly: `evilgstatic.com` is not a subdomain of `gstatic.com`.
    static func isTrusted(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host()?.lowercased() else { return false }
        return host == "fonts.google.com" || host == "fonts.googleapis.com" || host == "gstatic.com" || host.hasSuffix(".gstatic.com")
    }

    /// A redirect may only lead to another trusted address, so a server cannot send the app somewhere else.
    private final class RedirectGuard: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(request.url.map(GoogleFontsNetwork.isTrusted) == true ? request : nil)
        }
    }

    static let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        // Glyfontix keeps its own copies; the system cache would only hold them twice.
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 30
        configuration.httpMaximumConnectionsPerHost = 6
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        return URLSession(configuration: configuration, delegate: RedirectGuard(), delegateQueue: nil)
    }()

    /// The CSS API answers this old agent with plain TrueType, which Core Text reads as it is.
    static let truetypeAgent = "Mozilla/4.0"

    enum Failure: LocalizedError {
        case status(Int), unreadable, tooLarge

        var errorDescription: String? {
            switch self {
            case .status(let code): String(localized: "Server Google Fonts odpověděl chybou \(code).", comment: "Error when Google Fonts answers with an HTTP error. %lld is the HTTP status code")
            case .unreadable: String(localized: "Odpověď Google Fonts se nepodařilo přečíst.", comment: "Error when a Google Fonts answer is not in the expected format")
            case .tooLarge: String(localized: "Odpověď Google Fonts je neobvykle velká, a proto se nestáhla.", comment: "Error when a Google Fonts answer exceeds the size limit")
            }
        }
    }

    static func get(_ url: URL, agent: String? = nil) async throws -> Data {
        guard isTrusted(url) else { throw Failure.unreadable }
        var request = URLRequest(url: url)
        if let agent { request.setValue(agent, forHTTPHeaderField: "User-Agent") }
        let (bytes, response) = try await session.bytes(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) { throw Failure.status(http.statusCode) }
        if response.expectedContentLength > Int64(maxBytes) { throw Failure.tooLarge }
        // Read on, but stop at the limit instead of trusting the announced length.
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
            if data.count > maxBytes { throw Failure.tooLarge }
        }
        return data
    }

    /// fonts.google.com prefixes its JSON with a guard line; the object starts at the first brace.
    static func json(_ data: Data) -> Data {
        guard let start = data.firstIndex(of: UInt8(ascii: "{")) else { return data }
        return data[start...]
    }

    /// Percent-encodes everything but letters and digits, so "+" and "&" in a preview text survive.
    static func encode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? value
    }
}

/// The catalogue, kept in Application Support and refreshed once a day, so Discover works offline.
@MainActor @Observable final class GoogleFontsCatalog {
    static let shared = GoogleFontsCatalog()
    static let enabledKey = "GoogleFontsEnabled"

    enum State: Equatable { case idle, loading, ready, failed(String) }

    private(set) var families: [GoogleFamily] = []
    private(set) var state = State.idle
    private(set) var refreshing = false
    private(set) var updated: Date?
    /// Families being downloaded into the library.
    private(set) var adding: Set<String> = []
    private(set) var addError: String?

    nonisolated static var folder: URL {
        URL.applicationSupportDirectory.appending(path: "Glyfontix/GoogleFonts", directoryHint: .isDirectory)
    }

    nonisolated private static var catalogFile: URL { folder.appending(path: "catalog.json") }

    func load(force: Bool = false) async {
        guard !refreshing else { return }
        if families.isEmpty, let cached = await Self.readCache() {
            families = cached.families
            updated = cached.date
            state = .ready
        }
        let stale = updated.map { Date().timeIntervalSince($0) > 86_400 } ?? true
        guard force || stale else { return }
        refreshing = true
        defer { refreshing = false }
        if families.isEmpty { state = .loading }
        do {
            let data = try await GoogleFontsNetwork.get(GoogleFontsNetwork.catalogURL)
            let parsed = try await Task.detached(priority: .userInitiated) { try Self.parse(data) }.value
            families = parsed
            updated = .now
            state = .ready
            Task.detached(priority: .utility) {
                try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
                try? data.write(to: Self.catalogFile, options: .atomic)
            }
        } catch {
            // An older copy stays in use; only an empty catalogue reports the failure.
            if families.isEmpty { state = .failed(error.localizedDescription) }
        }
    }

    nonisolated private static func readCache() async -> (families: [GoogleFamily], date: Date)? {
        await Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: catalogFile), let families = try? parse(data), !families.isEmpty else { return nil }
            let date = (try? catalogFile.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return (families, date)
        }.value
    }

    private struct Catalog: Decodable {
        let familyMetadataList: [Entry]

        struct Entry: Decodable {
            let family: String
            let category: String?
            let subsets: [String]?
            let fonts: [String: Ignored]?
            let axes: [Axis]?
            let designers: [String]?
            let dateAdded: String?
            let popularity: Int?
            let trending: Int?
        }

        struct Axis: Decodable { let tag: String }
        struct Ignored: Decodable { init(from decoder: Decoder) throws {} }
    }

    nonisolated static func parse(_ data: Data) throws -> [GoogleFamily] {
        let catalog = try JSONDecoder().decode(Catalog.self, from: GoogleFontsNetwork.json(data))
        return catalog.familyMetadataList.map { entry in
            let styles = (entry.fonts.map { Array($0.keys) } ?? []).sorted { a, b in
                let (wa, wb) = (Int(a.filter(\.isNumber)) ?? 400, Int(b.filter(\.isNumber)) ?? 400)
                return wa != wb ? wa < wb : !a.hasSuffix("i") && b.hasSuffix("i")
            }
            return GoogleFamily(name: entry.family, category: entry.category.flatMap(GoogleCategory.init(catalog:)),
                                subsets: (entry.subsets ?? []).filter { $0 != "menu" }, styles: styles,
                                axes: (entry.axes ?? []).map(\.tag), designers: entry.designers ?? [],
                                added: entry.dateAdded ?? "", popularity: entry.popularity ?? .max, trending: entry.trending ?? .max)
        }
    }

    // MARK: Adding to the library

    /// Downloads the family's files, as the download button on fonts.google.com offers them, and imports them.
    func add(_ family: GoogleFamily, to model: LibraryModel, activate: Bool) async {
        guard !adding.contains(family.name) else { return }
        adding.insert(family.name)
        addError = nil
        defer { adding.remove(family.name) }
        do {
            let folder = try await Task.detached(priority: .userInitiated) { try await Self.download(family.name) }.value
            defer { try? FileManager.default.removeItem(at: folder) }
            await model.importDownloaded([folder], activate: activate)
        } catch {
            addError = String(localized: "Písmo \(family.name) se nepodařilo stáhnout: \(error.localizedDescription)", comment: "Error after adding a Google Fonts family failed. The first %@ is the family, the second the reason")
        }
    }

    func clearAddError() { addError = nil }

    private struct Manifest: Decodable {
        let manifest: Files
        struct Files: Decodable { let fileRefs: [Reference] }
        struct Reference: Decodable { let filename: String; let url: URL }
    }

    /// Fetches the font files into a new temporary folder and returns it.
    nonisolated private static func download(_ name: String) async throws -> URL {
        guard let list = URL(string: "https://fonts.google.com/download/list?family=\(GoogleFontsNetwork.encode(name))") else {
            throw GoogleFontsNetwork.Failure.unreadable
        }
        let data = try await GoogleFontsNetwork.get(list)
        let manifest = try JSONDecoder().decode(Manifest.self, from: GoogleFontsNetwork.json(data))
        let fonts = manifest.manifest.fileRefs.filter { ["ttf", "otf"].contains(($0.filename as NSString).pathExtension.lowercased()) }
        // Variable families also ship static instances; the variable file alone covers them.
        let variable = fonts.filter { !$0.filename.hasPrefix("static/") }
        let chosen = variable.isEmpty ? fonts : variable
        guard !chosen.isEmpty else { throw GoogleFontsNetwork.Failure.unreadable }

        let folder = FileManager.default.temporaryDirectory.appending(path: "Glyfontix-GoogleFonts/\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            try await withThrowingTaskGroup(of: Void.self) { group in
                for file in chosen where GoogleFontsNetwork.isTrusted(file.url) {
                    // Only the file's own name, never a path the answer chose.
                    let name = (file.filename as NSString).lastPathComponent
                    guard !name.isEmpty, !name.hasPrefix(".") else { continue }
                    group.addTask {
                        let bytes = try await GoogleFontsNetwork.get(file.url)
                        try bytes.write(to: folder.appending(path: name, directoryHint: .notDirectory))
                    }
                }
                try await group.waitForAll()
            }
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
        return folder
    }
}

/// Preview fonts: subsets of one style holding only the characters of the preview text,
/// a few kilobytes each, kept in Caches so a family is fetched once per text.
actor GooglePreviews {
    static let shared = GooglePreviews()
    private var memory: [String: Data] = [:]
    private var running: [String: Task<Data?, Never>] = [:]

    private static var folder: URL {
        URL.cachesDirectory.appending(path: "Glyfontix/GooglePreviews", directoryHint: .isDirectory)
    }

    func data(for family: GoogleFamily, text: String) async -> Data? {
        // Sorted, so Google gets the set of characters and not their order: never the text itself.
        let characters = String(Set(text.filter { !$0.isWhitespace }).sorted().prefix(200))
        guard !characters.isEmpty else { return nil }
        let digest = SHA256.hash(data: Data("\(family.cssFamily)|\(characters)".utf8))
        let key = digest.map { String(format: "%02x", $0) }.joined()
        if let data = memory[key] { return data }
        if let task = running[key] { return await task.value }
        let file = Self.folder.appending(path: "\(key).ttf")
        let task = Task<Data?, Never> {
            if let data = try? Data(contentsOf: file) { return data }
            guard let css = URL(string: "https://fonts.googleapis.com/css2?family=\(GoogleFontsNetwork.encode(family.cssFamily))&text=\(GoogleFontsNetwork.encode(characters))"),
                  let sheet = try? await GoogleFontsNetwork.get(css, agent: GoogleFontsNetwork.truetypeAgent),
                  let source = Self.fontURL(in: String(decoding: sheet, as: UTF8.self)),
                  let data = try? await GoogleFontsNetwork.get(source),
                  CTFontManagerCreateFontDescriptorFromData(data as CFData) != nil else { return nil }
            try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
            return data
        }
        running[key] = task
        let data = await task.value
        running[key] = nil
        if let data { memory[key] = data }
        if memory.count > 400 { memory.removeAll(keepingCapacity: true) }
        return data
    }

    private static func fontURL(in css: String) -> URL? {
        guard let start = css.range(of: "url(")?.upperBound, let end = css[start...].firstIndex(of: ")") else { return nil }
        let url = URL(string: String(css[start..<end]).trimmingCharacters(in: CharacterSet(charactersIn: "'\"")))
        return url.flatMap { GoogleFontsNetwork.isTrusted($0) ? $0 : nil }
    }

    /// Removes every preview font from the disk.
    static func clear() {
        try? FileManager.default.removeItem(at: folder)
    }
}
