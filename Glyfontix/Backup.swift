import Foundation

/// A backup of Glyfontix: one ZIP with the library's font files, tags, hand-set groups, projects, saved sets,
/// pairs, sample texts and the display settings. Restoring only adds: fonts, tags, projects and sets the
/// library lacks are added, saved pairs, sample texts and preferred copies are merged the same way, and any other
/// setting is filled in only where this Mac has none.
enum LibraryBackup {
    static let format = 1
    static let fileExtension = "zip"

    struct Manifest: Codable, Sendable {
        let format: Int
        let app: String
        let created: Date
        let fonts: Int
    }

    enum Failure: LocalizedError {
        case notABackup, newer, unsafe, tool

        var errorDescription: String? {
            switch self {
            case .notABackup: String(localized: "Soubor není záloha Glyfontixu.", comment: "Backup restore error: the chosen file is not a Glyfontix backup")
            case .newer: String(localized: "Záloha pochází z novější verze Glyfontixu. Nejdřív aplikaci aktualizujte.", comment: "Backup restore error: the backup was made by a newer version")
            case .unsafe: String(localized: "Záloha obsahuje nepovolené položky, a proto se nenačetla.", comment: "Backup restore error: the archive holds links or paths it must not")
            case .tool: String(localized: "Archiv se nepodařilo vytvořit nebo rozbalit.", comment: "Backup error: the system archiving tool failed")
            }
        }
    }

    /// Display settings and the user's own content kept in the user defaults. Left out on purpose: whatever
    /// switches on something in macOS (automatic activation, the menu bar icon, notifications, the Dock),
    /// the consent to load from Google, and folders watched on the old Mac.
    static let preferenceKeys = [
        "FamilyLayout", "PreviewText", "PreviewSize", "PreviewLanguage", "LibraryAppearance",
        "ComparisonText", "ComparisonInk", "ComparisonPaper", "ComparisonHeight",
        "PairingRole", "SavedPairs", "PairingSampleHeading", "PairingSampleLead", "PairingSampleBody",
        "PairingSampleCaption", "PairingInk", "PairingPaper", "PairingColumnWidth", "PairingEngine",
        "DiscoverPreviewText", "DiscoverSort", "DiscoverLatinExtended", "DiscoverVariable",
        "SampleGroups", SampleText.overridesKey, "PreferredFontCopies",
        QualityLanguage.key, QualityLanguage.marksKey,
    ]
    /// Collections merged by their own id instead of filled in as a whole.
    static let projectsKey = "ProjectFontFolders"
    static let setsKey = "SmartSets"

    /// The settings to carry, as a property list.
    @MainActor static func preferencesData() -> Data? {
        var values: [String: Any] = [:]
        for key in preferenceKeys + [projectsKey, setsKey] {
            if let value = UserDefaults.standard.object(forKey: key) { values[key] = value }
        }
        return try? PropertyListSerialization.data(fromPropertyList: values, format: .xml, options: 0)
    }

    // MARK: Writing

    /// Writes the backup to `destination`. The font copies are clones on APFS, so staging takes no extra space.
    nonisolated static func write(parts: (fonts: URL, tags: URL, categories: URL), logos: URL, preferences: Data?,
                                  fontCount: Int, to destination: URL) throws -> Manifest {
        let files = FileManager.default
        let work = files.temporaryDirectory.appending(path: "Glyfontix-backup-\(UUID().uuidString)", directoryHint: .isDirectory)
        let staging = work.appending(path: "Glyfontix backup", directoryHint: .isDirectory)
        try files.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: work) }

        if files.fileExists(atPath: parts.fonts.path) { try files.copyItem(at: parts.fonts, to: staging.appending(path: "Fonts")) }
        for (source, name) in [(parts.tags, "tags.json"), (parts.categories, "categories.json")] where files.fileExists(atPath: source.path) {
            try files.copyItem(at: source, to: staging.appending(path: name))
        }
        if files.fileExists(atPath: logos.path) { try files.copyItem(at: logos, to: staging.appending(path: "FoundryLogos")) }
        if let preferences { try preferences.write(to: staging.appending(path: "preferences.plist")) }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        let manifest = Manifest(format: format, app: version, created: .now, fonts: fontCount)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(manifest).write(to: staging.appending(path: "manifest.json"))

        let archive = work.appending(path: "backup.zip")
        try ditto(["-c", "-k", "--keepParent", staging.path, archive.path])
        if files.fileExists(atPath: destination.path) { try files.removeItem(at: destination) }
        try files.moveItem(at: archive, to: destination)
        return manifest
    }

    // MARK: Reading

    /// Unpacks a backup into a new folder and checks it. The archive is untrusted: any link or path outside
    /// the folder rejects it. The caller removes `folder` when done.
    nonisolated static func unpack(_ archive: URL) throws -> (folder: URL, manifest: Manifest) {
        let files = FileManager.default
        let work = files.temporaryDirectory.appending(path: "Glyfontix-restore-\(UUID().uuidString)", directoryHint: .isDirectory)
        try files.createDirectory(at: work, withIntermediateDirectories: true)
        do {
            try ditto(["-x", "-k", archive.path, work.path])
            let root = work.standardizedFileURL.path
            let keys: [URLResourceKey] = [.isSymbolicLinkKey]
            let walker = files.enumerator(at: work, includingPropertiesForKeys: keys)
            while let item = walker?.nextObject() as? URL {
                guard item.standardizedFileURL.path.hasPrefix(root + "/"),
                      (try? item.resourceValues(forKeys: Set(keys)).isSymbolicLink) != true else { throw Failure.unsafe }
            }
            let top = try files.contentsOfDirectory(at: work, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
                .filter { $0.lastPathComponent != "__MACOSX" }
            guard top.count == 1, let folder = top.first,
                  let data = try? Data(contentsOf: folder.appending(path: "manifest.json")) else { throw Failure.notABackup }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            guard let manifest = try? decoder.decode(Manifest.self, from: data) else { throw Failure.notABackup }
            guard manifest.format <= format else { throw Failure.newer }
            return (folder, manifest)
        } catch {
            try? files.removeItem(at: work)
            throw error
        }
    }

    /// Copies the foundry logos the library lacks.
    nonisolated static func mergeLogos(from backup: URL, into folder: URL) {
        let files = FileManager.default
        let source = backup.appending(path: "FoundryLogos", directoryHint: .isDirectory)
        guard let names = try? files.contentsOfDirectory(atPath: source.path), !names.isEmpty else { return }
        try? files.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in names where !name.hasPrefix(".") && !files.fileExists(atPath: folder.appending(path: name).path) {
            try? files.copyItem(at: source.appending(path: name), to: folder.appending(path: name))
        }
    }

    /// Fills in the settings this Mac has none of. Returns how many were set.
    @MainActor static func restorePreferences(from backup: URL) -> Int {
        guard let data = try? Data(contentsOf: backup.appending(path: "preferences.plist")),
              let values = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any] else { return 0 }
        var restored = 0
        if let projects = values[projectsKey] as? Data { restored += ProjectFontFolders.shared.merge(projects) }
        if let sets = values[setsKey] as? Data { restored += SmartSets.shared.merge(sets) }
        for key in preferenceKeys {
            guard let theirs = values[key] else { continue }
            if let ours = UserDefaults.standard.object(forKey: key) {
                guard let (value, added) = merged(key, ours: ours, theirs: theirs) else { continue }
                UserDefaults.standard.set(value, forKey: key)
                restored += added
            } else {
                UserDefaults.standard.set(theirs, forKey: key)
                restored += 1
            }
        }
        return restored
    }

    /// What this Mac has under `key` with the items it lacks added after it, and how many were added. Nil when
    /// nothing is missing, the setting holds no collection, or this Mac's own value cannot be read whole
    /// (writing it back would lose the rest).
    nonisolated static func merged(_ key: String, ours: Any, theirs: Any) -> (value: Any, added: Int)? {
        switch key {
        case "SavedPairs":
            guard let ours = ours as? Data, let theirs = theirs as? Data else { return nil }
            let own = SavedPair.readable(in: ours)
            guard own.complete else { return nil }
            let added = SavedPair.readable(in: theirs).pairs.filter { !own.pairs.contains($0) }
            guard !added.isEmpty, let data = try? JSONEncoder().encode(own.pairs + added) else { return nil }
            return (data, added.count)
        case TestStrings.key:
            func groups(_ value: Any) -> [TestStrings.Group]? {
                (value as? String).flatMap { try? JSONDecoder().decode([TestStrings.Group].self, from: Data($0.utf8)) }
            }
            guard let own = groups(ours), let other = groups(theirs) else { return nil }
            // The built-in groups get a new id on every Mac, so equal content counts as the same group too.
            let added = other.filter { group in !own.contains { $0.id == group.id || ($0.title == group.title && $0.text == group.text) } }
            return added.isEmpty ? nil : (TestStrings.encode(own + added), added.count)
        case SampleText.overridesKey:
            func texts(_ value: Any) -> [String: String]? {
                (value as? String).flatMap { try? JSONDecoder().decode([String: String].self, from: Data($0.utf8)) }
            }
            guard let own = texts(ours), let other = texts(theirs) else { return nil }
            let all = own.merging(other) { mine, _ in mine }
            guard all.count > own.count, let data = try? JSONEncoder().encode(all) else { return nil }
            return (String(decoding: data, as: UTF8.self), all.count - own.count)
        case "PreferredFontCopies":
            guard let own = ours as? [String: String], let other = theirs as? [String: String] else { return nil }
            let all = own.merging(other) { mine, _ in mine }
            return all.count > own.count ? (all, all.count - own.count) : nil
        default:
            return nil
        }
    }

    nonisolated private static func ditto(_ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = arguments
        process.standardError = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        do { try process.run() } catch { throw Failure.tool }
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw Failure.tool }
    }
}
