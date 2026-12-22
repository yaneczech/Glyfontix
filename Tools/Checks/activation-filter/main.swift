// Checks the activation filter: smart set storage and rules, and filtering a real (temporary) library.
// Uses the font file in GLYFONTIX_TEST_FONT (a font that is not installed in macOS), else the first system font in
// /System/Library/Fonts/Supplemental. A system font is already active, so the activation part is then skipped.
// Run with Tools/run-checks.sh.
import Foundation

@MainActor var failures = 0
@MainActor func check(_ ok: Bool, _ name: String) { print(ok ? "PASS" : "FAIL", name); if !ok { failures += 1 } }

@MainActor func run() async {
    let old = try? JSONDecoder().decode(SmartSet.self, from: Data(#"{"name":"Old","query":"gar"}"#.utf8))
    check(old?.activation == nil && old?.isEmpty == false, "an older set decodes without activation")
    var a = SmartSet(name: "A"); a.activation = [.on]
    var b = SmartSet(name: "B"); b.activation = [.on]
    check(a.sameRules(as: b) && !a.isEmpty, "a set with activation keeps its rules")
    var empty = SmartSet(name: "C"); empty.activation = []
    check(empty.sameRules(as: SmartSet(name: "D")) && empty.isEmpty, "empty activation equals none")
    var system = SmartSet(name: "S", system: true); system.activation = [.off]
    check(system.activationStates.isEmpty, "the macOS source ignores activation")
    check((try? JSONDecoder().decode(SmartSet.self, from: JSONEncoder().encode(a)))?.activation == [.on], "activation round-trips")

    let supplemental = URL(fileURLWithPath: "/System/Library/Fonts/Supplemental")
    let chosen = ProcessInfo.processInfo.environment["GLYFONTIX_TEST_FONT"].map { URL(fileURLWithPath: $0) }
    guard let font = chosen ?? (try? FileManager.default.contentsOfDirectory(at: supplemental, includingPropertiesForKeys: nil))?
        .filter({ $0.pathExtension == "ttf" }).sorted(by: { $0.lastPathComponent < $1.lastPathComponent }).first else {
        print("SKIP library checks: no TrueType font in Supplemental"); return
    }
    let work = FileManager.default.temporaryDirectory.appending(path: "glyfontix-check-\(UUID().uuidString)", directoryHint: .isDirectory)
    let incoming = work.appending(path: "incoming", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: incoming, withIntermediateDirectories: true)
    try? FileManager.default.copyItem(at: font, to: incoming.appending(path: font.lastPathComponent))
    let model = LibraryModel(library: FontLibrary(root: work.appending(path: "library", directoryHint: .isDirectory)))
    await model.load()
    await model.importDownloaded([incoming], activate: false)
    guard let family = model.families.first else { check(false, "the library holds the imported family"); return }
    let files = Set(family.entries.compactMap(\.file))
    func names(_ states: Set<ActivationFilter>) -> [String] { model.families(matching: "", tag: nil, activation: states).map(\.name) }

    check(names([.off]).contains(family.name) && !names([.on]).contains(family.name), "an inactive family is under Inactive only")
    // A set's bolt switches what the set holds, so the activation filter must count here too.
    var inactive = SmartSet(name: "Inactive"); inactive.activation = [.off]
    var active = SmartSet(name: "Active"); active.activation = [.on]
    check(model.families(of: inactive)?.map(\.name) == names([.off]), "a set of inactive fonts holds the inactive families")
    check(model.families(of: active)?.isEmpty == true, "a set of active fonts leaves out an inactive family")
    check(names([]).count == model.families.count && names([.on, .partial, .off]).count == model.families.count, "no states or all states show everything")
    do {
        try FontActivation.setActive(Array(files), active: true, scope: .whileRunning)
        await model.refreshActivation()
        check(names([.on]).contains(family.name) && !names([.off]).contains(family.name), "an active family is under Active")
        check(names([.on, .off]).contains(family.name), "several states: any one will do")
        check(model.families(matching: "", tag: nil, activation: [.off], system: true).count == model.systemFamilies.count, "the macOS source is not filtered")
    } catch {
        // macOS already serves a system font under this name; activation checks need a font that is not installed.
        if case FontActivation.Failure.conflict = error { print("SKIP activation checks: the test font is already active in macOS") }
        else { check(false, "activating the test family: \(error)") }
    }
    try? FontActivation.setActive(Array(files), active: false, scope: .whileRunning)
    await model.refreshActivation()
    check(names([.off]).contains(family.name), "the test family is inactive again")
    try? FileManager.default.removeItem(at: work)
}

@main struct ActivationFilterCheck {
    @MainActor static func main() async { await run(); exit(failures == 0 ? 0 : 1) }
}
