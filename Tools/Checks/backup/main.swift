// Checks the backup: a library written to a ZIP is restored into an empty one, restoring twice adds nothing,
// and an archive with a link, a tampered font or no manifest is rejected.
import CoreText
import Foundation

var failures = 0
@MainActor func check(_ ok: Bool, _ name: String) { print(ok ? "PASS" : "FAIL", name); if !ok { failures += 1 } }

@MainActor func run() async throws {
    let files = FileManager.default
    let work = files.temporaryDirectory.appending(path: "backup-check-\(UUID().uuidString)", directoryHint: .isDirectory)
    try files.createDirectory(at: work, withIntermediateDirectories: true)
    defer { try? files.removeItem(at: work) }

    // A library with one font, a tag and a hand-set group.
    let fontSource = work.appending(path: "Source", directoryHint: .isDirectory)
    try files.createDirectory(at: fontSource, withIntermediateDirectories: true)
    let candidates = ["/System/Library/Fonts/Supplemental/Courier New.ttf", "/System/Library/Fonts/Supplemental/Arial.ttf",
                      "/System/Library/Fonts/Supplemental/Georgia.ttf"]
    guard let original = candidates.first(where: { files.fileExists(atPath: $0) }) else { print("SKIP no system font"); return }
    try files.copyItem(atPath: original, toPath: fontSource.appending(path: "Test.ttf").path)
    let rootA = work.appending(path: "A", directoryHint: .isDirectory)
    let libraryA = FontLibrary(root: rootA)
    let imported = try await libraryA.importItems([fontSource.appending(path: "Test.ttf")]) { _ in }
    check(imported.imported == 1, "the source library imported one font")
    let family = try await libraryA.load().records.first?.faces.first?.family ?? "Test"
    _ = try await libraryA.setTag("neutral", on: family, assigned: true)
    _ = try await libraryA.setCategory(.serif, for: family)

    // Export and restore into an empty library.
    let archive = work.appending(path: "backup.zip")
    let manifest = try LibraryBackup.write(parts: libraryA.backupParts, logos: work.appending(path: "NoLogos"), preferences: nil, fontCount: 1, to: archive)
    check(manifest.format == LibraryBackup.format && files.fileExists(atPath: archive.path), "the backup is written")

    let rootB = work.appending(path: "B", directoryHint: .isDirectory)
    let libraryB = FontLibrary(root: rootB)
    let (folder, read) = try LibraryBackup.unpack(archive)
    check(read.fonts == 1, "the manifest is read back")
    let first = try await libraryB.merge(backup: folder)
    check(first.fontsAdded == 1 && first.fontsRejected == 0, "the font is restored")
    check(try await libraryB.load().records.count == 1, "the restored library lists the font")
    check(try await libraryB.tags()[family] == ["neutral"], "the tag is restored")
    check(try await libraryB.categoryOverrides()[family] == .serif, "the hand-set group is restored")
    let second = try await libraryB.merge(backup: folder)
    check(second.fontsAdded == 0 && second.fontsPresent == 1, "restoring twice adds nothing")
    try? files.removeItem(at: folder.deletingLastPathComponent())

    // A tampered font does not pass: its name is the fingerprint of its content.
    let (bad, _) = try LibraryBackup.unpack(archive)
    let badFonts = bad.appending(path: "Fonts")
    let item = try files.contentsOfDirectory(at: badFonts, includingPropertiesForKeys: nil)[0]
    let ttf = try files.contentsOfDirectory(at: item, includingPropertiesForKeys: nil).first { $0.pathExtension == "ttf" }!
    var bytes = try Data(contentsOf: ttf)
    bytes.append(0)
    try bytes.write(to: ttf)
    let rootC = work.appending(path: "C", directoryHint: .isDirectory)
    let rejected = try await FontLibrary(root: rootC).merge(backup: bad)
    check(rejected.fontsAdded == 0 && rejected.fontsRejected == 1, "a tampered font is rejected")
    try? files.removeItem(at: bad.deletingLastPathComponent())

    // A link inside the archive, and a ZIP that is no backup.
    let trick = work.appending(path: "trick/Glyfontix backup", directoryHint: .isDirectory)
    try files.createDirectory(at: trick, withIntermediateDirectories: true)
    try files.createSymbolicLink(at: trick.appending(path: "Fonts"), withDestinationURL: URL(fileURLWithPath: "/etc"))
    let linked = work.appending(path: "linked.zip")
    let ditto = Process()
    ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
    ditto.arguments = ["-c", "-k", "--keepParent", trick.path, linked.path]
    try ditto.run(); ditto.waitUntilExit()
    var linkRejected = false
    do { _ = try LibraryBackup.unpack(linked) } catch LibraryBackup.Failure.unsafe { linkRejected = true } catch {}
    check(linkRejected, "an archive with a link is rejected")

    let empty = work.appending(path: "empty/Something", directoryHint: .isDirectory)
    try files.createDirectory(at: empty, withIntermediateDirectories: true)
    let plain = work.appending(path: "plain.zip")
    let again = Process()
    again.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
    again.arguments = ["-c", "-k", "--keepParent", empty.path, plain.path]
    try again.run(); again.waitUntilExit()
    var notBackup = false
    do { _ = try LibraryBackup.unpack(plain) } catch LibraryBackup.Failure.notABackup { notBackup = true } catch {}
    check(notBackup, "a ZIP without a manifest is not a backup")

    // Collections in the settings are merged, not skipped because this Mac already has some.
    let encoder = JSONEncoder()
    let mine = SavedPair(heading: "A", text: "B"), other = SavedPair(heading: "C", text: "D")
    let pairs = LibraryBackup.merged("SavedPairs", ours: try encoder.encode([mine]), theirs: try encoder.encode([mine, other]))
    check(pairs?.added == 1 && (pairs?.value as? Data).map { SavedPair.readable(in: $0).pairs } == [mine, other], "missing pairs are added after the own ones")
    check(LibraryBackup.merged("SavedPairs", ours: try encoder.encode([mine]), theirs: try encoder.encode([mine])) == nil, "pairs already here add nothing")
    check(LibraryBackup.merged("SavedPairs", ours: Data("broken".utf8), theirs: try encoder.encode([mine])) == nil, "unreadable own pairs are left alone")

    let own = TestStrings.Group(title: "Own", text: "mine"), shared = TestStrings.Group(title: "Built-in", text: "same")
    let sameElsewhere = TestStrings.Group(title: "Built-in", text: "same"), theirsOnly = TestStrings.Group(title: "Work", text: "theirs")
    let groups = LibraryBackup.merged(TestStrings.key, ours: TestStrings.encode([shared, own]), theirs: TestStrings.encode([sameElsewhere, theirsOnly]))
    check(groups?.added == 1 && (groups?.value as? String).map { TestStrings.decode($0).map(\.title) } == ["Built-in", "Own", "Work"], "missing sample groups are added, equal ones are not doubled")

    let texts = LibraryBackup.merged(SampleText.overridesKey, ours: #"{"cs":"mine"}"#, theirs: #"{"cs":"theirs","de":"neu"}"#)
    let read2 = (texts?.value as? String).flatMap { try? JSONDecoder().decode([String: String].self, from: Data($0.utf8)) }
    check(texts?.added == 1 && read2 == ["cs": "mine", "de": "neu"], "own language samples win, missing ones are added")
    let copies = LibraryBackup.merged("PreferredFontCopies", ours: ["X": "1"], theirs: ["X": "2", "Y": "3"])
    check(copies?.added == 1 && copies?.value as? [String: String] == ["X": "1", "Y": "3"], "own preferred copies win, missing ones are added")
    check(LibraryBackup.merged("PreviewSize", ours: 72, theirs: 48) == nil, "an existing plain setting is kept")
}

do { try await run() } catch { print("FAIL threw", error); failures += 1 }
exit(failures == 0 ? 0 : 1)
