// Checks what 0.7 prepares in advance against the plain way of working it out: the activation of families and sets,
// kept filter results, the choice of pairing suggestions and the clean-up of the preview cache.
// Run with Tools/run-checks.sh.
import CoreGraphics
import Foundation

@MainActor var failures = 0
@MainActor func check(_ ok: Bool, _ name: String) { print(ok ? "PASS" : "FAIL", name); if !ok { failures += 1 } }

/// The state as it was counted before the index: with sets of URLs, from the definition.
func plainState(_ families: [LibraryFamily], active: Set<URL>, excluded: Set<String>, exact: Bool) -> ActivationState? {
    let files = Set(families.flatMap(\.entries).compactMap(\.file)).filter {
        exact || active.contains($0) || !excluded.contains($0.deletingLastPathComponent().lastPathComponent)
    }
    guard !files.isEmpty else { return nil }
    let on = files.intersection(active).count
    return on == 0 ? .off : on == files.count ? .on : .partial(active: on, total: files.count)
}

@MainActor func activation() {
    var random = SystemRandomNumberGenerator()
    var wrong = 0, seen: Set<ActivationFilter> = []
    for _ in 0..<60 {
        // Files may hold several styles, also of two families, as variable fonts do.
        let files = (0..<40).map { URL(fileURLWithPath: "/library/objects/copy\($0)/font.ttf") }
        let families = (0..<12).map { family in
            LibraryFamily(name: "F\(family)", entries: (0..<Int.random(in: 1...6, using: &random)).map { style in
                let file = files.randomElement(using: &random)!
                let face = FontFace(family: "F\(family)", style: "S\(style)", postScriptName: "F\(family)-\(style)")
                return LibraryFamily.Entry(record: FontRecord(id: file.deletingLastPathComponent().lastPathComponent, originalName: "font.ttf", format: .ttf, faces: [face]),
                                           face: face, file: file)
            })
        }
        let share = [0, 0.1, 0.5, 1].randomElement(using: &random)!
        let active = Set(files.filter { _ in Double.random(in: 0..<1, using: &random) < share })
        let excluded = Set((0..<40).filter { _ in Int.random(in: 0..<4, using: &random) == 0 }.map { "copy\($0)" })
        var index = ActivationIndex(families, paths: Dictionary(uniqueKeysWithValues: files.map { ($0, $0) }))
        index.update(active: active.union([URL(fileURLWithPath: "/System/Library/Fonts/Other.ttf")]), excludedCopies: excluded)
        for family in families {
            let state = index.state(of: family.name)
            if state != nil { seen.insert(ActivationFilter(state)) }
            if state != plainState([family], active: active, excluded: excluded, exact: false) { wrong += 1 }
            let part = LibraryFamily(name: family.name, entries: Array(family.entries.prefix(2)))
            if index.state(ofExactly: [part]) != plainState([part], active: active, excluded: excluded, exact: true) { wrong += 1 }
        }
        let some = Array(families.shuffled().prefix(5))
        if index.state(of: some) != plainState(some, active: active, excluded: excluded, exact: false) { wrong += 1 }
        if index.state(ofExactly: some) != plainState(some, active: active, excluded: excluded, exact: true) { wrong += 1 }
    }
    check(wrong == 0, "the index agrees with sets of URLs on families, sets and projects")
    check(seen.count == 3, "the random libraries covered on, partial and off")
    check(ActivationIndex().state(of: "Missing") == nil, "a family without library files has no state")
}

@MainActor func results() {
    var kept = FamilyResults()
    var query = FamilyResults.Query(); query.tag = "a"
    let family = LibraryFamily(name: "One", entries: [])
    check(kept.value(query, revision: 1) == nil, "nothing is kept at first")
    kept.keep([family], for: query)
    check(kept.value(query, revision: 1)?.count == 1, "the same question gets the kept result")
    var other = query; other.system = true
    check(kept.value(other, revision: 1) == nil, "another source is another question")
    check(kept.value(query, revision: 2) == nil, "a change of the data throws the result away")
    let first = GlyphMatches(["x"])
    check(first == first && first != GlyphMatches(["x"]), "glyph results are told apart by their search")
}

@MainActor func pairs() async {
    func profile(_ name: String, _ category: FontCategory, _ step: Int) -> PairProfile {
        PairProfile(family: name, category: category, measurements: nil, xHeight: 0.45 + Double(step % 13) / 100, capHeight: 0.7,
                    width: 0.85 + Double(step % 17) / 50, darkness: 0.25 + Double(step % 7) / 100, faces: [FaceMetrics(id: "r", weight: 400, width: 5, italic: false)], vendor: nil, designer: nil,
                    stem: PairProfile.superfamily(of: name), coverage: CharacterSet(charactersIn: "abc"), outline: nil)
    }
    let anchor = profile("Anchor", .serif, 3)
    // Twenty designs of five cuts each, so the limit of two per design has work to do.
    let profiles = (0..<100).map { profile("\(["Alba", "Bora", "Cedr", "Dona", "Erato", "Fauna", "Gala", "Hron", "Iris", "Java", "Kolo", "Luna", "Mora", "Nova", "Opal", "Pavo", "Quil", "Rosa", "Sova", "Tisa"][$0 / 5]) \(["Text", "Display", "Condensed", "Wide", "Micro"][$0 % 5])", .sans, $0) }
    let all = PairingEngine().suggestions(for: anchor, role: .text, among: profiles, sample: "abc", limit: .max)
    let some = PairingEngine().suggestions(for: anchor, role: .text, among: profiles, sample: "abc", limit: 7)
    let stems = Dictionary(grouping: all, by: { PairProfile.superfamily(of: $0.text) ?? $0.text }).mapValues(\.count)
    check(!all.isEmpty && stems.values.allSatisfy { $0 <= 2 }, "at most two cuts of one design (\(all.count) suggestions)")
    check(some.count == 7 && some.map(\.id) == all.prefix(7).map(\.id), "stopping at the limit keeps the best ones in order")
    let stopped = Task { () -> Int in
        withUnsafeCurrentTask { $0?.cancel() }
        return PairingEngine().suggestions(for: anchor, role: .text, among: profiles, sample: "abc").count
    }
    check(await stopped.value == 0, "a cancelled search stops")
}

@MainActor func previews() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "glyfontix-previews-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    for number in 0..<10 {
        let file = folder.appending(path: "\(number).ttf")
        try Data(count: 1000).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: Double(number) * 1000)], ofItemAtPath: file.path)
    }
    func names() throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() }
    GooglePreviews.trim(folder, to: 10_000)
    check(try names().count == 10, "a folder within the limit is left alone")
    GooglePreviews.trim(folder, to: 5_000)
    check(try names() == ["6.ttf", "7.ttf", "8.ttf", "9.ttf"], "over the limit the longest unused previews go first")
}

@main struct LargeLibraryCheck {
    @MainActor static func main() async throws {
        activation(); results(); await pairs(); try previews()
        exit(failures == 0 ? 0 : 1)
    }
}
