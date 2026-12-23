// Checks watched folders end to end: a new file is switched on, an overwritten one takes the old one's place
// and a deleted one is switched off. Uses two versions of a test font built from Andale Mono under a made-up name,
// registered only while the check runs. Run with Tools/run-checks.sh.
import CoreText
import Foundation

@MainActor var failures = 0
@MainActor func check(_ ok: Bool, _ name: String) { print(ok ? "PASS" : "FAIL", name); if !ok { failures += 1 } }

/// Andale Mono renamed (same length, so no table moves) with every glyph given the same advance width.
func testFont(width: UInt16) throws -> Data {
    var data = try Data(contentsOf: URL(fileURLWithPath: "/System/Library/Fonts/Supplemental/Andale Mono.ttf"))
    for encoding in [String.Encoding.utf16BigEndian, .macOSRoman] {
        let old = "Andale".data(using: encoding)!, new = "Zzwtch".data(using: encoding)!
        while let range = data.range(of: old) { data.replaceSubrange(range, with: new) }
    }
    func number(_ at: Int, _ size: Int) -> Int { (0..<size).reduce(0) { $0 << 8 | Int(data[at + $1]) } }
    func table(_ tag: String) -> Int {
        for index in 0..<number(4, 2) where data[(12 + 16 * index)..<(16 + 16 * index)] == Data(tag.utf8) { return number(20 + 16 * index, 4) }
        return 0
    }
    let metrics = table("hmtx")
    for glyph in 0..<number(table("hhea") + 34, 2) {
        data[metrics + 4 * glyph] = UInt8(width >> 8)
        data[metrics + 4 * glyph + 1] = UInt8(width & 0xff)
    }
    return data
}

@MainActor func run() async throws {
    let legacy = try JSONDecoder().decode(WatchedFontFolder.self, from: Data(#"{"id":"11111111-1111-1111-1111-111111111111","url":"file:///tmp/x"}"#.utf8))
    check(!legacy.activates && legacy.keepsVersions, "a folder watched before keeps its behaviour")
    let fresh = WatchedFontFolder(url: URL(fileURLWithPath: "/tmp/x"))
    check(fresh.activates && !fresh.keepsVersions, "a new folder activates and replaces")

    let work = FileManager.default.temporaryDirectory.appending(path: "glyfontix-watched-\(UUID().uuidString)", directoryHint: .isDirectory)
    let folder = work.appending(path: "exports", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appending(path: "Test.ttf")
    let model = LibraryModel(library: FontLibrary(root: work.appending(path: "library", directoryHint: .isDirectory)))
    await model.load()
    defer {
        try? FontActivation.setActive(Array(model.activeLibraryFiles), active: false, scope: .whileRunning)
        UserDefaults.standard.removeObject(forKey: "WatchedFontFolders")
        try? FileManager.default.removeItem(at: work)
    }
    func settle() async {
        try? await Task.sleep(for: .seconds(1))
        while model.scanningFolders { try? await Task.sleep(for: .milliseconds(100)) }
        await model.scanWatchedFolders()
        await model.refreshActivation()
    }
    func entries() -> [LibraryFamily.Entry] { model.families.flatMap(\.entries) }
    func isOn() -> Bool { entries().compactMap(\.file).contains { model.activeFiles.contains(FontActivation.normalized($0)) } }

    try testFont(width: 600).write(to: file)
    model.addWatchedFolder(folder)
    await settle()
    check(entries().count == 1 && isOn(), "a new file is imported and switched on")
    let first = entries().first?.id

    try FontActivation.setActive(entries().compactMap(\.file), active: false)
    try FileManager.default.setAttributes([.modificationDate: Date.now.addingTimeInterval(-60)], ofItemAtPath: file.path)
    await settle()
    check(entries().count == 1 && !isOn(), "a touched file with the same font leaves it switched off")

    try testFont(width: 1800).write(to: file, options: .atomic)
    await settle()
    check(entries().count == 1 && entries().first?.id != first, "an overwritten file takes the place of the old one")
    check(isOn(), "the new version is switched on")

    try FileManager.default.removeItem(at: file)
    await settle()
    check(entries().count == 1 && !isOn(), "a deleted file is switched off and its copy stays")

    guard let id = model.watchedFolders.first?.id else { check(false, "the folder is watched"); return }
    await model.setWatchedFolder(id, activates: false, keepsVersions: true)
    try testFont(width: 600).write(to: file)
    await settle()
    try testFont(width: 900).write(to: file, options: .atomic)
    await settle()
    check(entries().count == 3 && !isOn(), "without the options, versions pile up and nothing is switched on")
    check(model.activationError == nil, "no activation error (\(model.activationError ?? ""))")
}

@main struct WatchedCheck {
    @MainActor static func main() async {
        do { try await run() } catch { check(false, "\(error)") }
        exit(failures == 0 ? 0 : 1)
    }
}
