// Checks that projects hold both library styles and fonts active in macOS. Run with Tools/run-checks.sh.
import Foundation

@MainActor var failures = 0
@MainActor func check(_ ok: Bool, _ name: String) { print(ok ? "PASS" : "FAIL", name); if !ok { failures += 1 } }

@MainActor func run() async {
    let work = FileManager.default.temporaryDirectory.appending(path: "glyfontix-projects-\(UUID().uuidString)", directoryHint: .isDirectory)
    defer { try? FileManager.default.removeItem(at: work) }
    let model = LibraryModel(library: FontLibrary(root: work))
    await model.load()
    await model.refreshSystem()
    guard let family = model.systemFamilies.first, let entry = family.entries.first else { check(false, "macOS has fonts"); return }
    check(model.projectEntryID(entry.id) == entry.id, "a macOS font keeps its id in a project")
    check(model.projectEntryID("system|Nothing|/nowhere") == nil, "an unknown id is refused")
    let project = ProjectFontFolder(name: "P", entries: [entry.id])
    check(model.projectFamilies(project).flatMap(\.entries).map(\.id) == [entry.id], "a project lists its macOS font")
    check(model.activation(of: model.projectFamilies(project), exact: true) == nil, "a project of macOS fonts has nothing to switch")
}

@main struct ProjectsCheck {
    @MainActor static func main() async { await run(); exit(failures == 0 ? 0 : 1) }
}
