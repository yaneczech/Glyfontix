import Foundation

/// Which library files are on, prepared for drawing: every file is a number, so the state of a family or of a whole
/// set is counted without building sets of URLs. Built with the library off the main thread and updated only when
/// the active files or the preferred copies change.
struct ActivationIndex: Sendable {
    /// The number of a file, by the URL its entries carry.
    private var numbers: [URL: Int] = [:]
    /// The same number by the path macOS reports.
    private var numbersByPath: [URL: Int] = [:]
    private var copies: [String] = []
    private var filesByFamily: [String: [Int]] = [:]
    private var active: [Bool] = []
    /// A copy set aside by the choice of another copy of the same style.
    private var excluded: [Bool] = []
    private var states: [String: ActivationState] = [:]

    init() {}

    init(_ families: [LibraryFamily], paths: [URL: URL]) {
        for family in families {
            var files: [Int] = []
            for file in family.entries.compactMap(\.file) {
                let number: Int
                if let known = numbers[file] {
                    number = known
                } else {
                    let path = paths[file] ?? FontActivation.normalized(file)
                    number = numbersByPath[path] ?? copies.count
                    if number == copies.count { copies.append(Self.copy(of: file)) }
                    numbers[file] = number
                    numbersByPath[path] = number
                }
                if !files.contains(number) { files.append(number) }
            }
            filesByFamily[family.name] = files
        }
        active = Array(repeating: false, count: copies.count)
        excluded = active
        count()
    }

    /// The record a library file belongs to: the name of its folder.
    static func copy(of file: URL) -> String { file.deletingLastPathComponent().lastPathComponent }

    mutating func update(active files: Set<URL>, excludedCopies: Set<String>) {
        active = Array(repeating: false, count: copies.count)
        // The library is usually the larger side; macOS lists a thousand files or so.
        for path in files { if let number = numbersByPath[path] { active[number] = true } }
        excluded = excludedCopies.isEmpty ? Array(repeating: false, count: copies.count) : copies.map(excludedCopies.contains)
        count()
    }

    private mutating func count() {
        states = filesByFamily.compactMapValues { state(of: $0, exact: false) }
    }

    /// The state of a whole family; nil when it has no library files.
    func state(of family: String) -> ActivationState? { states[family] }

    /// Several whole families together; a file they share counts once.
    func state(of families: [LibraryFamily]) -> ActivationState? {
        var seen = Array(repeating: false, count: copies.count)
        var files: [Int] = []
        for family in families {
            for number in filesByFamily[family.name] ?? [] where !seen[number] { seen[number] = true; files.append(number) }
        }
        return state(of: files, exact: false)
    }

    /// Only the given styles, set-aside copies included, as a project keeps them.
    func state(ofExactly families: [LibraryFamily]) -> ActivationState? {
        var files: Set<Int> = []
        for family in families {
            for entry in family.entries { if let file = entry.file, let number = numbers[file] { files.insert(number) } }
        }
        return state(of: files, exact: true)
    }

    /// A set-aside copy counts only while it is still on, so it can always be switched off.
    private func state(of files: some Sequence<Int>, exact: Bool) -> ActivationState? {
        var on = 0, total = 0
        for number in files where exact || active[number] || !excluded[number] {
            total += 1
            if active[number] { on += 1 }
        }
        guard total > 0 else { return nil }
        return on == 0 ? .off : on == total ? .on : .partial(active: on, total: total)
    }
}

/// The styles a glyph search found. Compared by the search they came from, not letter by letter.
struct GlyphMatches: Hashable, Sendable {
    let ids: Set<String>
    private let search = UUID()

    init(_ ids: Set<String>) { self.ids = ids }

    static func == (a: Self, b: Self) -> Bool { a.search == b.search }
    func hash(into hasher: inout Hasher) { hasher.combine(search) }
}

/// Results of filters already asked for. The list, its counts and the sidebar ask for the same ones many times while
/// drawing; each is worked out once and thrown away when anything it was made from changes.
struct FamilyResults {
    struct Query: Hashable {
        var terms: [String] = []
        var tag: String?
        var categories: Set<FontCategory> = []
        var foundry: String?
        var glyphs: GlyphMatches?
        var shape: ShapeFilter?
        var activation: Set<ActivationFilter> = []
        var system = false
        var project: Set<String>?
    }

    /// Typing a name makes a new query with every letter, so only this many are kept.
    static let limit = 64
    private var revision = -1
    private var kept: [Query: [LibraryFamily]] = [:]

    mutating func value(_ query: Query, revision: Int) -> [LibraryFamily]? {
        if revision != self.revision { kept.removeAll(keepingCapacity: true); self.revision = revision }
        return kept[query]
    }

    mutating func keep(_ families: [LibraryFamily], for query: Query) {
        if kept.count >= Self.limit { kept.removeAll(keepingCapacity: true) }
        kept[query] = families
    }

    mutating func clear() { kept.removeAll() }
}
