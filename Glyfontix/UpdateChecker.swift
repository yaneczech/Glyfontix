import AppKit
import Foundation

/// Compares release versions such as `0.2.0`, `v1.0` or `0.3.0-beta.1`.
enum ReleaseVersion {
    /// True when `candidate` is a later version than `installed`. A pre-release ranks below its release.
    static func isNewer(_ candidate: String, than installed: String) -> Bool {
        guard let new = parse(candidate), let old = parse(installed) else { return false }
        for index in 0..<max(new.numbers.count, old.numbers.count) {
            let a = index < new.numbers.count ? new.numbers[index] : 0
            let b = index < old.numbers.count ? old.numbers[index] : 0
            if a != b { return a > b }
        }
        switch (new.pre, old.pre) {
        case (nil, nil): return false
        case (nil, _): return true
        case (_, nil): return false
        case let (a?, b?):
            for (x, y) in zip(a, b) {
                let order = compare(x, y)
                if order != 0 { return order > 0 }
            }
            return a.count > b.count
        }
    }

    private static func parse(_ text: String) -> (numbers: [Int], pre: [String]?)? {
        var text = text.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("v") || text.hasPrefix("V") { text.removeFirst() }
        if let plus = text.firstIndex(of: "+") { text = String(text[..<plus]) }
        let parts = text.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        guard let core = parts.first, !core.isEmpty else { return nil }
        var numbers: [Int] = []
        for piece in core.split(separator: ".", omittingEmptySubsequences: false) {
            guard let number = Int(piece), number >= 0 else { return nil }
            numbers.append(number)
        }
        let pre = parts.count > 1 ? parts[1].split(separator: ".").map(String.init) : nil
        return (numbers, pre)
    }

    /// Pre-release identifiers: numbers compare as numbers and rank below words.
    private static func compare(_ a: String, _ b: String) -> Int {
        switch (Int(a), Int(b)) {
        case let (x?, y?): return x == y ? 0 : (x < y ? -1 : 1)
        case (_?, nil): return -1
        case (nil, _?): return 1
        default: return a == b ? 0 : (a < b ? -1 : 1)
        }
    }
}

/// The latest published release of Glyfontix, as GitHub reports it.
struct PublishedRelease: Equatable, Sendable {
    let version: String
    let notes: String
    let page: URL

    static let repository = URL(string: "https://github.com/yaneczech/Glyfontix")!
    static let releasesPage = repository.appending(path: "releases")
    static let endpoint = URL(string: "https://api.github.com/repos/yaneczech/Glyfontix/releases/latest")!

    /// Only this project's own pages may be opened from an answer, whatever the answer says.
    static func isTrustedPage(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && url.host()?.lowercased() == "github.com"
            && url.path.lowercased().hasPrefix("/yaneczech/glyfontix/")
    }

    static func decode(_ data: Data) -> PublishedRelease? {
        struct Payload: Decodable { let tag_name: String; let body: String?; let html_url: String?; let draft: Bool?; let prerelease: Bool? }
        guard let payload = try? JSONDecoder().decode(Payload.self, from: data),
              payload.draft != true, payload.prerelease != true, !payload.tag_name.isEmpty else { return nil }
        let page = payload.html_url.flatMap(URL.init(string:)).flatMap { isTrustedPage($0) ? $0 : nil } ?? releasesPage
        var version = payload.tag_name
        if version.hasPrefix("v") || version.hasPrefix("V") { version.removeFirst() }
        return PublishedRelease(version: version, notes: payload.body ?? "", page: page)
    }
}

/// Asks GitHub whether a newer release exists. Nothing is downloaded or installed: the user opens the release page.
/// Nothing runs until the user asks, or turns the automatic check on in Settings → About.
@MainActor @Observable
final class UpdateChecker {
    enum State: Equatable {
        case idle, checking, upToDate
        case available(PublishedRelease)
        case failed(String)
    }

    static let shared = UpdateChecker()
    static let automaticKey = "ChecksForUpdates"
    private static let lastCheckKey = "LastUpdateCheck"
    private static let notifiedKey = "NotifiedUpdateVersion"
    private static let maxBytes = 1024 * 1024

    private(set) var state = State.idle

    static var installedVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    /// Only api.github.com over HTTPS, and a redirect may not leave it.
    private final class RedirectGuard: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            let trusted = request.url?.scheme == "https" && request.url?.host() == "api.github.com"
            completionHandler(trusted ? request : nil)
        }
    }

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        return URLSession(configuration: configuration, delegate: RedirectGuard(), delegateQueue: nil)
    }()

    /// Checks once a day at most, and only if the user turned that on. Tells of a new version once.
    func checkAutomatically() async {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: Self.automaticKey) else { return }
        if let last = defaults.object(forKey: Self.lastCheckKey) as? Date, Date.now.timeIntervalSince(last) < 24 * 3600 { return }
        await check()
        guard case .available(let release) = state, defaults.string(forKey: Self.notifiedKey) != release.version else { return }
        defaults.set(release.version, forKey: Self.notifiedKey)
        present(release)
    }

    /// The command in the application menu: checks, then answers in a dialog.
    func checkAndAnswer() async {
        await check()
        switch state {
        case .available(let release):
            present(release)
        case .upToDate:
            let alert = NSAlert()
            alert.messageText = String(localized: "Máte nejnovější verzi", comment: "Update check result title: the installed version is the latest")
            alert.informativeText = String(localized: "Glyfontix \(Self.installedVersion) je aktuální.", comment: "Update check result: %@ is the installed version")
            alert.runModal()
        case .failed(let message):
            let alert = NSAlert()
            alert.messageText = String(localized: "Aktualizace se nepodařilo zkontrolovat", comment: "Update check error title")
            alert.informativeText = message
            alert.runModal()
        case .idle, .checking:
            break
        }
    }

    func check() async {
        guard state != .checking else { return }
        state = .checking
        do {
            var request = URLRequest(url: PublishedRelease.endpoint)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.setValue("Glyfontix", forHTTPHeaderField: "User-Agent")
            let (bytes, response) = try await Self.session.bytes(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw Failure.status(http.statusCode)
            }
            var data = Data()
            for try await byte in bytes {
                data.append(byte)
                if data.count > Self.maxBytes { throw Failure.unreadable }
            }
            guard let release = PublishedRelease.decode(data) else { throw Failure.unreadable }
            // Only an answer counts as a check: a failed one (offline at launch) is tried again next time.
            UserDefaults.standard.set(Date.now, forKey: Self.lastCheckKey)
            state = ReleaseVersion.isNewer(release.version, than: Self.installedVersion) ? .available(release) : .upToDate
        } catch is CancellationError {
            state = .idle
        } catch let error as URLError where error.code == .cancelled {
            // The window that started the check was closed: nothing to report.
            state = .idle
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    private func present(_ release: PublishedRelease) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Je dostupná verze \(release.version)", comment: "Update available title. %@ is the new version")
        let notes = release.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let head = String(localized: "Máte verzi \(Self.installedVersion).", comment: "Update available text: %@ is the installed version")
        alert.informativeText = notes.isEmpty ? head : head + "\n\n" + String(notes.prefix(600))
        alert.addButton(withTitle: String(localized: "Otevřít stránku vydání", comment: "Update available button: opens the release page on GitHub"))
        alert.addButton(withTitle: String(localized: "Později", comment: "Update available button: dismiss"))
        if alert.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(release.page) }
    }

    enum Failure: LocalizedError {
        case status(Int), unreadable

        var errorDescription: String? {
            switch self {
            case .status(let code): String(localized: "GitHub odpověděl chybou \(code).", comment: "Update check error: %lld is the HTTP status code")
            case .unreadable: String(localized: "Odpověď GitHubu se nepodařilo přečíst.", comment: "Update check error: the answer is not in the expected format")
            }
        }
    }
}
