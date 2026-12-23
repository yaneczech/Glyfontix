import CoreText
import CryptoKit
import AppKit
import Foundation
import Darwin

struct FontFace: Codable, Hashable, Sendable {
    let family: String
    let style: String
    let postScriptName: String
}

enum FontFormat: String, Codable, Sendable {
    case otf, ttf
}

struct FontRecord: Codable, Identifiable, Sendable {
    let id: String
    let originalName: String
    let format: FontFormat
    let faces: [FontFace]
    var sourcePath: String? = nil
    var additionalSources: Set<String>? = nil

    var sources: [String] {
        let other = (additionalSources ?? []).sorted()
        return sourcePath.map { [$0] + other } ?? other
    }

    var storedName: String { "font.\(format.rawValue)" }
}

struct ImportIssue: Sendable {
    let name: String
    let reason: String
}

struct ImportReport: Sendable {
    var imported = 0
    var duplicates = 0
    var issues: [ImportIssue] = []
    var cancelled = false
    /// Library objects this import ended in, new ones and duplicates alike: what "import and activate" switches on.
    var objectIDs: Set<String> = []
}

struct ImportProgress: Sendable {
    let completed: Int
    let total: Int
}

struct LibrarySnapshot: Sendable {
    let records: [FontRecord]
    let unreadableItems: Int
}

actor FontLibrary {
    private enum ImportError: LocalizedError {
        case unsupported, invalidFont, tooLarge

        var errorDescription: String? {
            switch self {
            case .unsupported: String(localized: "Vyberte soubor OTF, TTF nebo složku.", comment: "Import error: the dropped or chosen item is not a font file or folder")
            case .invalidFont: String(localized: "Soubor neobsahuje čitelné písmo OTF nebo TTF.", comment: "Import error: the file has a font extension but no readable font data")
            case .tooLarge: String(localized: "Soubor je větší než 256 MB, a proto se nenačetl.", comment: "Import error: a font file larger than the import limit")
            }
        }
    }

    private let objects: URL
    private let tagFile: URL
    private let categoryFile: URL
    private let watchIndexFile: URL
    private var watchIndex: [UUID: [String: WatchEntry]]?
    private let files = FileManager.default
    private let resourceKeys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .isPackageKey]

    init(root: URL) {
        objects = root.appending(path: "Fonts", directoryHint: .isDirectory)
        tagFile = root.appending(path: "tags.json")
        categoryFile = root.appending(path: "categories.json")
        watchIndexFile = root.appending(path: "watched-index.json")
    }

    /// Typeface groups the user set by hand, by family name. They win over the automatic guess.
    func categoryOverrides() throws -> [String: FontCategory] {
        do {
            return try JSONDecoder().decode([String: FontCategory].self, from: Data(contentsOf: categoryFile))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return [:]
        }
    }

    /// `nil` removes the override, so the family goes back to the automatic group.
    func setCategory(_ category: FontCategory?, for family: String) throws -> [String: FontCategory] {
        var current = try categoryOverrides()
        current[family] = category
        try JSONEncoder().encode(current).write(to: categoryFile, options: .atomic)
        return current
    }

    /// The folder that holds the library's font files.
    nonisolated var location: URL { objects }

    /// Moves library items that can no longer be read to the Trash. Returns how many were moved.
    func trashUnreadable() throws -> Int {
        let directories = try files.contentsOfDirectory(at: objects, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)
        var moved = 0
        for directory in directories {
            let id = directory.lastPathComponent
            guard id.utf8.count == 64, id.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
                  readRecord(at: directory) == nil else { continue }
            try files.trashItem(at: directory, resultingItemURL: nil)
            moved += 1
        }
        return moved
    }

    struct RemovedCopy: Sendable {
        let record: FontRecord
        let trashURL: URL
        let scope: CTFontManagerScope?
        let whileRunning: Bool
    }

    func trashCopy(_ record: FontRecord, deactivating: Bool) throws {
        _ = try trashCopies([record], deactivating: deactivating)
    }

    func trashCopies(_ records: [FontRecord], deactivating: Bool = true) throws -> [RemovedCopy] {
        try FontActivation.serialized {
            let paths = records.map(fileURL(for:))
            for (record, file) in zip(records, paths) {
                let directory = file.deletingLastPathComponent()
                let folder = try directory.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
                let font = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                guard folder.isDirectory == true, folder.isSymbolicLink != true,
                      font.isRegularFile == true, font.isSymbolicLink != true,
                      readRecord(at: directory)?.id == record.id else { throw CocoaError(.fileNoSuchFile) }
            }
            let active = FontActivation.activeFiles()
            let registered = paths.filter { active.contains(FontActivation.normalized($0)) }
            let temporary = Set(FontActivation.whileRunningFiles.map(FontActivation.normalized))
            if !registered.isEmpty && !deactivating {
                throw FontActivation.Failure.coreText(String(localized: "Před přesunem do koše kopii deaktivujte.", comment: "Error when trying to trash a font copy that is still active"))
            }
            var scopes: [URL: CTFontManagerScope] = [:]
            var removed: [RemovedCopy] = []
            try FontActivation.replacing(registered, unregister: { file in
                let scope = try FontActivation.unregisterRecordingScope(file)
                scopes[file] = scope
                return scope
            }, restore: FontActivation.register) {
                do {
                    for (record, file) in zip(records, paths) {
                        var destination: NSURL?
                        try files.trashItem(at: file.deletingLastPathComponent(), resultingItemURL: &destination)
                        guard let destination else { throw CocoaError(.fileWriteUnknown) }
                        removed.append(RemovedCopy(record: record, trashURL: destination as URL,
                                                   scope: scopes[file], whileRunning: temporary.contains(FontActivation.normalized(file))))
                    }
                } catch {
                    var issues: [String] = []
                    for item in removed.reversed() {
                        do { try files.moveItem(at: item.trashURL, to: fileURL(for: item.record).deletingLastPathComponent()) }
                        catch { issues.append(error.localizedDescription) }
                    }
                    if !issues.isEmpty {
                        throw FontActivation.Failure.rollback(deactivation: error.localizedDescription, restoration: issues)
                    }
                    throw error
                }
            }
            FontActivation.markWhileRunning(registered, false)
            return removed
        }
    }

    /// The files stay restored if macOS refuses to register one or more of them.
    func restoreCopies(_ removed: [RemovedCopy]) throws -> [String] {
        try FontActivation.serialized {
            var restored: [RemovedCopy] = []
            do {
                for item in removed {
                    let directory = fileURL(for: item.record).deletingLastPathComponent()
                    try files.moveItem(at: item.trashURL, to: directory)
                    restored.append(item)
                }
            } catch {
                var issues: [String] = []
                for item in restored.reversed() {
                    do { try files.moveItem(at: fileURL(for: item.record).deletingLastPathComponent(), to: item.trashURL) }
                    catch { issues.append(error.localizedDescription) }
                }
                if !issues.isEmpty {
                    throw FontActivation.Failure.rollback(deactivation: error.localizedDescription, restoration: issues)
                }
                throw error
            }
            var issues: [String] = []
            for item in restored {
                guard let scope = item.scope else { continue }
                let setting: ActivationScope = item.whileRunning ? .whileRunning : scope == .persistent ? .persistent : .session
                do { try FontActivation.setActiveLocked([fileURL(for: item.record)], active: true, scope: setting) }
                catch { issues.append("\(item.record.originalName): \(error.localizedDescription)") }
            }
            return issues
        }
    }

    nonisolated func fileURL(for record: FontRecord) -> URL {
        objects.appending(path: record.id, directoryHint: .isDirectory).appending(path: record.storedName)
    }

    func tags() throws -> [String: Set<String>] {
        do {
            return try JSONDecoder().decode([String: Set<String>].self, from: Data(contentsOf: tagFile))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return [:]
        }
    }

    func setTag(_ tag: String, on family: String, assigned: Bool) throws -> [String: Set<String>] {
        var current = try tags()
        if assigned {
            current[family, default: []].insert(tag)
        } else {
            current[family]?.remove(tag)
            if current[family]?.isEmpty == true { current.removeValue(forKey: family) }
        }
        try JSONEncoder().encode(current).write(to: tagFile, options: .atomic)
        return current
    }

    func load() throws -> LibrarySnapshot {
        try files.createDirectory(at: objects, withIntermediateDirectories: true)
        let directories = try files.contentsOfDirectory(at: objects, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)
        var records: [FontRecord] = []
        records.reserveCapacity(directories.count)
        let decoder = JSONDecoder()
        var unreadableItems = 0
        for directory in directories {
            let id = directory.lastPathComponent
            guard id.utf8.count == 64, id.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }) else { continue }
            if let record = readRecord(at: directory, decoder: decoder) {
                records.append(record)
            } else {
                unreadableItems += 1
            }
        }
        return LibrarySnapshot(records: records, unreadableItems: unreadableItems)
    }

    func importItems(_ sources: [URL], progress: @Sendable (ImportProgress) -> Void) throws -> ImportReport {
        try files.createDirectory(at: objects, withIntermediateDirectories: true)
        var report = ImportReport()
        let scoped = sources.filter { $0.startAccessingSecurityScopedResource() }
        defer { scoped.forEach { $0.stopAccessingSecurityScopedResource() } }

        let candidates = discover(in: sources, report: &report)
        progress(ImportProgress(completed: 0, total: candidates.count))
        guard !candidates.isEmpty, !Task.isCancelled else {
            report.cancelled = Task.isCancelled
            return report
        }
        let workspace = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: objects, create: true)
        defer { try? files.removeItem(at: workspace) }
        for (index, candidate) in candidates.enumerated() {
            guard !Task.isCancelled else { break }
            do {
                let stored = try store(candidate, workspace: workspace)
                report.objectIDs.insert(stored.id)
                if stored.new {
                    report.imported += 1
                } else {
                    report.duplicates += 1
                }
            } catch is CancellationError {
                break
            } catch {
                report.issues.append(ImportIssue(name: candidate.lastPathComponent, reason: error.localizedDescription))
            }
            let completed = index + 1
            if completed.isMultiple(of: 10) || completed == candidates.count {
                progress(ImportProgress(completed: completed, total: candidates.count))
            }
        }
        report.cancelled = Task.isCancelled
        return report
    }

    struct WatchResult: Sendable {
        var libraryChanged = false
        var issues: [UUID: [ImportIssue]] = [:]
        /// Files seen as new or changed, with the library items earlier read from the same path.
        var changes: [WatchChange] = []
        /// Library items whose file has left a watched folder.
        var vanished: [UUID: [FontRecord]] = [:]
    }

    struct WatchChange: Sendable {
        let folder: UUID
        let path: String
        let record: FontRecord
        var previous: [FontRecord] = []
    }

    /// Makes the next scan of a folder treat every file in it as new.
    func forgetWatched(_ id: UUID) throws {
        var index = try watchIndex ?? (try? Data(contentsOf: watchIndexFile))
            .map { try JSONDecoder().decode([UUID: [String: WatchEntry]].self, from: $0) } ?? [:]
        index[id] = nil
        try JSONEncoder().encode(index).write(to: watchIndexFile, options: .atomic)
        watchIndex = index
    }

    /// The stored form of a path whose file is gone: aliases like /var resolve only through what still exists.
    private static func normalizedMissing(_ url: URL) -> URL {
        let parent = url.deletingLastPathComponent()
        guard !FileManager.default.fileExists(atPath: url.path), parent.path != url.path else { return FontActivation.normalized(url) }
        return normalizedMissing(parent).appending(path: url.lastPathComponent)
    }

    /// An old version lets go of the path its successor was read from. Returns whether nothing else refers to it.
    func release(_ path: String, from record: FontRecord) throws -> Bool {
        let directory = objects.appending(path: record.id, directoryHint: .isDirectory)
        guard var saved = readRecord(at: directory) else { return false }
        if saved.sources == [path] { return true }
        if saved.sourcePath == path { saved.sourcePath = nil }
        saved.additionalSources?.remove(path)
        try JSONEncoder().encode(saved).write(to: directory.appending(path: "record.json"), options: .atomic)
        return false
    }

    private struct WatchStamp: Codable, Equatable {
        let size: Int
        let modified: Date
        let changed: Date?
    }

    private struct WatchEntry: Codable {
        let stamp: WatchStamp
        let issue: String?
        /// The library object the file was stored as. Missing in indexes written by 0.7.0 and earlier.
        var object: String?
    }

    /// The persisted scan index avoids hashing unchanged files and keeps an intentionally trashed
    /// library copy from being imported again on the very next scan.
    func scanWatchedFolders(_ folders: [WatchedFontFolder], only dirty: Set<UUID>? = nil) throws -> WatchResult {
        try files.createDirectory(at: objects, withIntermediateDirectories: true)
        let previous: [UUID: [String: WatchEntry]]
        if let watchIndex {
            previous = watchIndex
        } else {
            do { previous = try JSONDecoder().decode([UUID: [String: WatchEntry]].self, from: Data(contentsOf: watchIndexFile)) }
            catch let error as CocoaError where error.code == .fileReadNoSuchFile { previous = [:] }
        }
        var result = WatchResult()
        let folderIDs = Set(folders.map(\.id))
        var updated = previous.filter { folderIDs.contains($0.key) }
        let stampKeys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey, .attributeModificationDateKey]
        var workspace: URL?
        var gone: [UUID: Set<String>] = [:]
        var indexChanged = previous.count != updated.count
        defer { if let workspace { try? files.removeItem(at: workspace) } }

        for folder in folders where dirty?.contains(folder.id) ?? true {
            try Task.checkCancellation()
            var report = ImportReport()
            var current = previous[folder.id] ?? [:]
            let root: FileHandle
            do { root = try openWatchedRoot(folder.url) }
            catch {
                result.issues[folder.id] = [ImportIssue(name: folder.url.lastPathComponent, reason: error.localizedDescription)]
                continue
            }
            defer { try? root.close() }
            let urls = discover(in: [folder.url], prefetching: stampKeys, report: &report)
            // Preserve the last successful scan across offline drives and temporarily unreadable paths.
            if report.issues.isEmpty {
                let paths = Set(urls.map(\.path))
                if !Set(current.keys).isSubset(of: paths) {
                    gone[folder.id] = Set(current.keys.filter { !paths.contains($0) }
                        .map { Self.normalizedMissing(URL(fileURLWithPath: $0)).path })
                    current = current.filter { paths.contains($0.key) }
                    indexChanged = true
                }
            }
            for url in urls {
                try Task.checkCancellation()
                let path = url.path
                do {
                    let values = try url.resourceValues(forKeys: stampKeys)
                    guard let size = values.fileSize, let modified = values.contentModificationDate else {
                        throw CocoaError(.fileReadUnknown)
                    }
                    let stamp = WatchStamp(size: size, modified: modified, changed: values.attributeModificationDate)
                    if let seen = current[path], seen.stamp == stamp {
                        if let issue = seen.issue { report.issues.append(ImportIssue(name: url.lastPathComponent, reason: issue)) }
                        continue
                    }
                    if workspace == nil {
                        workspace = try files.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                                  appropriateFor: objects, create: true)
                    }
                    guard let workspace else { throw CocoaError(.fileWriteUnknown) }
                    do {
                        let stored = try store(url, workspace: workspace, watchedRoot: (folder.url, root))
                        result.libraryChanged = result.libraryChanged || stored.changed
                        // Cloud services touch the attributes of a file they sync. The same font is no change,
                        // so one switched off by hand stays off.
                        let same = !stored.new && current[path]?.object == stored.id
                        if !same, let record = readRecord(at: objects.appending(path: stored.id, directoryHint: .isDirectory)) {
                            result.changes.append(WatchChange(folder: folder.id, path: FontActivation.normalized(url).path, record: record))
                        }
                        current[path] = WatchEntry(stamp: stamp, issue: nil, object: stored.id)
                        indexChanged = true
                    } catch ImportError.invalidFont {
                        let issue = ImportError.invalidFont.localizedDescription
                        report.issues.append(ImportIssue(name: url.lastPathComponent, reason: issue))
                        current[path] = WatchEntry(stamp: stamp, issue: issue)
                        indexChanged = true
                    }
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    report.issues.append(ImportIssue(name: url.lastPathComponent, reason: error.localizedDescription))
                }
            }
            updated[folder.id] = current
            if !report.issues.isEmpty { result.issues[folder.id] = report.issues }
        }
        if indexChanged { try JSONEncoder().encode(updated).write(to: watchIndexFile, options: .atomic) }
        watchIndex = updated
        if !result.changes.isEmpty || !gone.isEmpty {
            let records = try load().records
            var bySource: [String: [FontRecord]] = [:]
            for record in records { for path in record.sources { bySource[path, default: []].append(record) } }
            for index in result.changes.indices {
                let change = result.changes[index]
                result.changes[index].previous = (bySource[change.path] ?? []).filter { $0.id != change.record.id }
            }
            for (folder, paths) in gone {
                result.vanished[folder] = paths.flatMap { bySource[$0] ?? [] }
                    .filter { record in !record.sources.contains { files.fileExists(atPath: $0) } }
            }
        }
        return result
    }

    private func discover(in sources: [URL], prefetching extraKeys: Set<URLResourceKey> = [],
                          report: inout ImportReport) -> [URL] {
        let enumerationKeys = Array(resourceKeys.union(extraKeys))
        var candidates: [URL] = []
        var visited = Set<URL>()
        for source in sources where !Task.isCancelled {
            let url = source.standardizedFileURL
            do {
                let values = try url.resourceValues(forKeys: resourceKeys)
                if values.isDirectory == true, values.isPackage != true, values.isSymbolicLink != true {
                    var directoryIssues: [ImportIssue] = []
                    let children = files.enumerator(at: url, includingPropertiesForKeys: enumerationKeys, options: [.skipsHiddenFiles, .skipsPackageDescendants]) { path, error in
                        directoryIssues.append(ImportIssue(name: path.lastPathComponent, reason: error.localizedDescription))
                        return true
                    }
                    while !Task.isCancelled, let child = children?.nextObject() as? URL {
                        guard FontFormat(rawValue: child.pathExtension.lowercased()) != nil else { continue }
                        do {
                            let properties = try child.resourceValues(forKeys: resourceKeys)
                            if properties.isRegularFile == true, properties.isSymbolicLink != true, visited.insert(child.standardizedFileURL).inserted {
                                candidates.append(child)
                            }
                        } catch {
                            directoryIssues.append(ImportIssue(name: child.lastPathComponent, reason: error.localizedDescription))
                        }
                    }
                    report.issues.append(contentsOf: directoryIssues)
                } else if values.isRegularFile == true, values.isSymbolicLink != true,
                          FontFormat(rawValue: url.pathExtension.lowercased()) != nil {
                    if visited.insert(url).inserted { candidates.append(url) }
                } else {
                    throw ImportError.unsupported
                }
            } catch {
                report.issues.append(ImportIssue(name: url.lastPathComponent, reason: error.localizedDescription))
            }
        }
        return candidates
    }

    private func physicalComponents(_ url: URL) -> [String] {
        var components = Array(url.standardizedFileURL.pathComponents.dropFirst())
        // These macOS aliases have fixed physical locations.
        if let first = components.first, ["tmp", "var", "etc"].contains(first) {
            components.insert("private", at: 0)
        }
        return components
    }

    private func openWatchedRoot(_ url: URL) throws -> FileHandle {
        let components = physicalComponents(url)
        let fd = open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard fd >= 0 else { throw POSIXError(.EIO) }
        let systemRoot = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        return try openRelative(components, under: systemRoot, directory: true)
    }

    private func openRelative(_ components: [String], under root: FileHandle, directory: Bool) throws -> FileHandle {
        var current = root
        for (index, name) in components.enumerated() {
            guard !name.isEmpty, name != ".", name != "..", !name.contains("/") else { throw ImportError.unsupported }
            let requiresDirectory = directory || index < components.count - 1
            let flags = O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK | (requiresDirectory ? O_DIRECTORY : 0)
            let fd = openat(current.fileDescriptor, name, flags)
            guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            current = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        }
        return current
    }

    private func copyFont(_ source: URL, to destination: URL, watchedRoot: (URL, FileHandle)?) throws {
        let input: FileHandle
        if let (url, root) = watchedRoot {
            let prefix = physicalComponents(url)
            let path = physicalComponents(source)
            guard path.starts(with: prefix), path.count > prefix.count else { throw ImportError.unsupported }
            input = try openRelative(Array(path.dropFirst(prefix.count)), under: root, directory: false)
        } else {
            let fd = open(source.path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK)
            guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            input = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        }
        defer { try? input.close() }
        var info = stat()
        guard fstat(input.fileDescriptor, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { throw ImportError.unsupported }
        let limit = 256 * 1024 * 1024
        guard info.st_size <= limit else { throw ImportError.tooLarge }
        guard files.createFile(atPath: destination.path, contents: nil) else { throw CocoaError(.fileWriteUnknown) }
        let output = try FileHandle(forWritingTo: destination)
        defer { try? output.close() }
        var remaining = limit
        while let chunk = try input.read(upToCount: min(256 * 1024, remaining + 1)), !chunk.isEmpty {
            try Task.checkCancellation()
            guard chunk.count <= remaining else { throw ImportError.tooLarge }
            try output.write(contentsOf: chunk)
            remaining -= chunk.count
        }
        try output.close()
    }

    private func store(_ source: URL, workspace: URL, watchedRoot: (URL, FileHandle)? = nil) throws -> (id: String, new: Bool, changed: Bool) {
        guard let format = FontFormat(rawValue: source.pathExtension.lowercased()) else { throw ImportError.unsupported }
        let staging = workspace.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try files.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: staging) }

        let font = staging.appending(path: "font.\(format.rawValue)")
        try copyFont(source, to: font, watchedRoot: watchedRoot)
        let id = try fingerprint(of: font)
        let destination = objects.appending(path: id, directoryHint: .isDirectory)
        let sourcePath = FontActivation.normalized(source).path
        if var saved = readRecord(at: destination) {
            guard !saved.sources.contains(sourcePath), !sourcePath.hasPrefix(FontActivation.normalized(objects).path + "/") else {
                return (id, false, false)
            }
            saved.additionalSources = (saved.additionalSources ?? []).union([sourcePath])
            try JSONEncoder().encode(saved).write(to: destination.appending(path: "record.json"), options: .atomic)
            return (id, false, true)
        }

        let (faces, descriptor) = try fontFaces(at: font, format: format)
        let record = FontRecord(id: id, originalName: source.lastPathComponent, format: format, faces: faces, sourcePath: sourcePath)
        let encoder = JSONEncoder()
        let sourceFont = CTFontCreateWithFontDescriptor(descriptor, 24, nil)
        if let url = CTFontCopyAttribute(sourceFont, kCTFontURLAttribute) as? URL,
           FontActivation.normalized(url) == FontActivation.normalized(font),
           let data = try? encoder.encode(FontCoverage(font: sourceFont)) {
            try? data.write(to: staging.appending(path: "coverage-v1.json"), options: .atomic)
        }
        try encoder.encode(record).write(to: staging.appending(path: "record.json"), options: .atomic)
        try Task.checkCancellation()
        do {
            try files.moveItem(at: staging, to: destination)
        } catch {
            if readRecord(at: destination) != nil { return (id, false, false) }
            throw error
        }
        return (id, true, true)
    }

    private func readRecord(at directory: URL, decoder: JSONDecoder = JSONDecoder()) -> FontRecord? {
        guard let data = try? Data(contentsOf: directory.appending(path: "record.json")),
              let record = try? decoder.decode(FontRecord.self, from: data),
              record.id == directory.lastPathComponent, !record.faces.isEmpty,
              files.isReadableFile(atPath: directory.appending(path: record.storedName).path) else { return nil }
        return record
    }

    private func fingerprint(of url: URL) throws -> String {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        var hash = SHA256()
        while let chunk = try file.read(upToCount: 256 * 1024), !chunk.isEmpty {
            try Task.checkCancellation()
            hash.update(data: chunk)
        }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private func fontFaces(at url: URL, format: FontFormat) throws -> ([FontFace], CTFontDescriptor) {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let header = try file.read(upToCount: 4)
        let trueTypeHeaders = [Data([0, 1, 0, 0]), Data("true".utf8)]
        guard header == Data("OTTO".utf8) || trueTypeHeaders.contains(header ?? Data()),
              format == .otf || header != Data("OTTO".utf8),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor] else {
            throw ImportError.invalidFont
        }
        var seen = Set<FontFace>()
        let faces = descriptors.compactMap { descriptor -> (FontFace, CTFontDescriptor)? in
            guard let family = CTFontDescriptorCopyAttribute(descriptor, kCTFontFamilyNameAttribute) as? String,
                  let style = CTFontDescriptorCopyAttribute(descriptor, kCTFontStyleNameAttribute) as? String,
                  let name = CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String else { return nil }
            let face = FontFace(family: family, style: style, postScriptName: name)
            return seen.insert(face).inserted ? (face, descriptor) : nil
        }
        guard let descriptor = faces.first?.1 else { throw ImportError.invalidFont }
        return (faces.map(\.0), descriptor)
    }
}

/// Session-scoped activation of library files in macOS, so other apps (Illustrator, InDesign…) can use them.
/// Registrations last until logout. A file whose PostScript name is already served by another file is refused,
/// because Core Text would accept it but keep drawing the other version.
enum FontActivation {
    private static let batchLock = NSLock()

    enum Failure: LocalizedError {
        case conflict(String)
        case duplicateRequest(String)
        case coreText(String)
        case rollback(deactivation: String, restoration: [String])

        var errorDescription: String? {
            switch self {
            case .duplicateRequest(let name):
                String(localized: "Výběr obsahuje více kopií řezu \(name). Vyberte, kterou kopii chcete aktivovat.", comment: "Activation error when a selection holds several copies of one style. %@ is the PostScript name")
            case .conflict(let name): String(localized: "Řez \(name) je už aktivní z jiného souboru. Nejprve ho deaktivujte tam, odkud pochází.", comment: "Activation error. %@ is the PostScript name of a font style already active from another file")
            case .coreText(let message): message
            case .rollback(let deactivation, let restoration):
                String(localized: "Deaktivace se nezdařila a nepodařilo se obnovit všechna písma.", comment: "Error when macOS rejects restoring fonts after a batch deactivation fails")
                    + "\n" + deactivation + "\n" + restoration.joined(separator: "\n")
            }
        }
    }

    static func normalized(_ url: URL) -> URL { url.standardizedFileURL.resolvingSymlinksInPath() }

    static func activeFiles() -> Set<URL> {
        // Library files live in the app's own folder, so any of them visible to macOS was registered by Glyfontix.
        Set((CTFontManagerCopyAvailableFontURLs() as? [URL] ?? []).map(normalized))
    }

    /// Runs a change to Core Text registrations and the while-running list, one at a time across threads:
    /// batches run detached, while font requests from other apps and quitting come on the main thread.
    static func serialized<T>(_ body: () throws -> T) rethrows -> T {
        batchLock.lock()
        defer { batchLock.unlock() }
        return try body()
    }

    static func setActive(_ files: [URL], active: Bool, scope: ActivationScope = .current) throws {
        // Different projects can contain the same font. Finish one batch before taking the next snapshot.
        try serialized { try setActiveLocked(files, active: active, scope: scope) }
    }

    fileprivate static func setActiveLocked(_ files: [URL], active: Bool, scope: ActivationScope) throws {
        let current = activeFiles()
        if active {
            let pending = files.filter { !current.contains(normalized($0)) }
            let available = Set(CTFontManagerCopyAvailablePostScriptNames() as? [String] ?? [])
            var requested: [String: URL] = [:]
            for file in pending {
                let descriptors = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor] ?? []
                for name in descriptors.compactMap({ CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String }) {
                    let path = normalized(file)
                    if let other = requested.updateValue(path, forKey: name), other != path { throw Failure.duplicateRequest(name) }
                    guard available.contains(name) else { continue }
                    let existing = CTFontCopyAttribute(CTFontCreateWithName(name as CFString, 12, nil), kCTFontURLAttribute) as? URL
                    if existing.map(normalized) != normalized(file) { throw Failure.conflict(name) }
                }
            }
            // All or nothing: if one file fails, the ones registered before it are released again,
            // so a family is never left half on after an error.
            var registered: [URL] = []
            do {
                for file in pending {
                    try register(file, scope: scope.coreText)
                    registered.append(file)
                }
            } catch {
                for file in registered { try? unregister(file) }
                throw error
            }
            markWhileRunning(registered, scope == .whileRunning)
        } else {
            var remaining = current
            let released = files.filter { remaining.remove(normalized($0)) != nil }
            try deactivate(released, unregister: unregisterRecordingScope, restore: register)
            markWhileRunning(released, false)
        }
    }

    /// Replaces active library copies of this file's faces. Restore all prior scopes on failure.
    static func replaceCopies(with file: URL, managedConflicts: [URL], scope: ActivationScope = .current) throws {
        try serialized {
            let active = activeFiles()
            let target = normalized(file)
            let conflicts = Set(managedConflicts.map(normalized)).intersection(active).subtracting([target])
            try replacing(conflicts.sorted { $0.path < $1.path }, unregister: unregisterRecordingScope, restore: register) {
                try setActiveLocked([file], active: true, scope: scope)
            }
            markWhileRunning(Array(conflicts), false)
        }
    }

    static func replacing(_ files: [URL], unregister: (URL) throws -> CTFontManagerScope,
                          restore: (URL, CTFontManagerScope) throws -> Void, activate: () throws -> Void) throws {
        var removed: [(file: URL, scope: CTFontManagerScope)] = []
        do {
            for file in files { removed.append((file, try unregister(file))) }
            try activate()
        } catch {
            var failures: [String] = []
            for item in removed.reversed() {
                do { try restore(item.file, item.scope) }
                catch { failures.append(error.localizedDescription) }
            }
            if !failures.isEmpty { throw Failure.rollback(deactivation: error.localizedDescription, restoration: failures) }
            throw error
        }
    }

    /// Only successful removals need restoring. The actual registration scope can differ for each font.
    static func deactivate(_ files: [URL], unregister: (URL) throws -> CTFontManagerScope,
                           restore: (URL, CTFontManagerScope) throws -> Void) throws {
        try replacing(files, unregister: unregister, restore: restore) {}
    }

    /// Files registered with the "while Glyfontix runs" scope. Quitting releases exactly these,
    /// whatever the scope setting says by then.
    static let whileRunningKey = "WhileRunningFiles"

    static var whileRunningFiles: [URL] {
        (UserDefaults.standard.stringArray(forKey: whileRunningKey) ?? []).map { URL(fileURLWithPath: $0) }
    }

    /// Call inside `serialized`: it reads, changes and writes the stored list.
    static func markWhileRunning(_ files: [URL], _ on: Bool) {
        guard !files.isEmpty else { return }
        let defaults = UserDefaults.standard
        var paths = Set(defaults.stringArray(forKey: whileRunningKey) ?? [])
        let changed = Set(files.map { normalized($0).path })
        if on { paths.formUnion(changed) } else { paths.subtract(changed) }
        defaults.set(paths.sorted(), forKey: whileRunningKey)
    }

    static func register(_ file: URL, scope: CTFontManagerScope) throws {
        var error: Unmanaged<CFError>?
        guard CTFontManagerRegisterFontsForURL(file as CFURL, scope, &error) else { throw failure(error) }
    }

    /// A file is only released in the scope it was registered in, which may be an earlier setting's: try both.
    static func unregister(_ file: URL) throws {
        _ = try unregisterRecordingScope(file)
    }

    fileprivate static func unregisterRecordingScope(_ file: URL) throws -> CTFontManagerScope {
        var error: Unmanaged<CFError>?
        if CTFontManagerUnregisterFontsForURL(file as CFURL, .session, &error) { return .session }
        error?.release()
        error = nil
        guard CTFontManagerUnregisterFontsForURL(file as CFURL, .persistent, &error) else { throw failure(error) }
        return .persistent
    }

    private static func failure(_ error: Unmanaged<CFError>?) -> Failure {
        let message = error.map { CFErrorCopyDescription($0.takeRetainedValue()) as String } ?? String(localized: "Core Text změnu odmítl.", comment: "Activation error when macOS gives no reason. Core Text is the macOS font system; keep the name")
        return Failure.coreText(message)
    }
}

/// Whether a library family is active in macOS: all of its files, some of them, or none.
enum ActivationState: Equatable, Sendable {
    case off
    case partial(active: Int, total: Int)
    case on

    /// What a click does: anything short of fully on switches the whole family on.
    var turnsOn: Bool { self != .on }
}

/// The activation filter: which library families to show by how much of them is on in macOS.
/// Several can be chosen; any of them will do.
enum ActivationFilter: String, Codable, CaseIterable, Hashable, Sendable {
    case on, partial, off

    init(_ state: ActivationState?) {
        switch state {
        case .on: self = .on
        case .partial: self = .partial
        case .off, nil: self = .off
        }
    }

    var title: String {
        switch self {
        case .on: String(localized: "Aktivní", comment: "Activation filter option: families fully active in macOS")
        case .partial: String(localized: "Částečně aktivní", comment: "Activation filter option: families with only some styles active in macOS")
        case .off: String(localized: "Neaktivní", comment: "Activation filter option: families not active in macOS")
        }
    }
}

/// One style of a library family in macOS. `sharedFile` counts the family's other styles in the same file,
/// which switch together with it.
struct StyleActivationState: Equatable, Sendable {
    var isOn: Bool
    var sharedFile: Int
    var busy: Bool
}

/// How long a font activated in Glyfontix stays active.
enum ActivationScope: String, CaseIterable, Identifiable, Sendable {
    /// Until Glyfontix quits: registered for the session and released on quit.
    case whileRunning
    /// Until the user logs out or restarts.
    case session
    /// Across restarts, until deactivated.
    case persistent

    var id: String { rawValue }
    static let storageKey = "ActivationScope"

    static var current: ActivationScope {
        UserDefaults.standard.string(forKey: storageKey).flatMap(ActivationScope.init) ?? .session
    }

    var coreText: CTFontManagerScope { self == .persistent ? .persistent : .session }

    /// Tooltip of an inactive family's bolt: what a click does, for how long.
    var activateHelp: String {
        switch self {
        case .whileRunning: String(localized: "Aktivovat pro ostatní aplikace, dokud běží Glyfontix.", comment: "Tooltip of the activation bolt when off, with the while-running scope")
        case .session: String(localized: "Aktivovat pro ostatní aplikace do odhlášení nebo restartu.", comment: "Tooltip of the activation bolt when off, with the session scope")
        case .persistent: String(localized: "Aktivovat pro ostatní aplikace trvale, i po restartu.", comment: "Tooltip of the activation bolt when off, with the persistent scope")
        }
    }

    var title: String {
        switch self {
        case .whileRunning: String(localized: "Dokud běží Glyfontix", comment: "Activation scope option: fonts are deactivated when the app quits")
        case .session: String(localized: "Do odhlášení nebo restartu", comment: "Activation scope option: fonts stay active until logout or restart")
        case .persistent: String(localized: "Trvale", comment: "Activation scope option: fonts stay active across restarts until deactivated")
        }
    }
}

/// Answers other apps' requests for fonts they cannot find: when the PostScript or family name is in the
/// library, the files are activated for the scope chosen in Settings and handed back. Works while Glyfontix runs, for apps that
/// ask Core Text (sandboxed apps do not). The API is deprecated since macOS 11 but still served; it is looked up
/// at run time so the build stays free of deprecation warnings.
@MainActor
enum FontAutoActivation {
    struct Event: Identifiable {
        let id = UUID()
        let font: String
        let app: String?
        let date: Date
        let newlyActivated: Bool
    }

    /// Library files by PostScript name and by family name, kept current by the model.
    private static var byName: [String: URL] = [:]
    private static var byFamily: [String: [URL]] = [:]
    private static var source: CFRunLoopSource?
    /// Called on the main thread after a request was answered with library fonts.
    static var answered: ([Event]) -> Void = { _ in }

    static var isRunning: Bool { source != nil }

    static func update(_ families: [LibraryFamily]) {
        var names: [String: URL] = [:]
        var ambiguous: Set<String> = []
        var groups: [String: [LibraryFamily.Entry]] = [:]
        for family in families {
            for entry in family.entries {
                guard let file = entry.file else { continue }
                let name = entry.face.postScriptName
                if let other = names.updateValue(file, forKey: name), other != file { ambiguous.insert(name) }
                groups[family.name, default: []].append(entry)
            }
        }
        let ambiguousFiles = Set(groups.values.flatMap { entries in
            entries.filter { ambiguous.contains($0.face.postScriptName) }.compactMap(\.file)
        })
        byName = names.filter { !ambiguousFiles.contains($0.value) }
        byFamily = groups.mapValues { entries in
            Array(Set(entries.compactMap(\.file)).subtracting(ambiguousFiles))
        }
    }

    private typealias Callback = @convention(block) (CFDictionary, pid_t) -> Unmanaged<CFArray>
    private typealias Create = @convention(c) (CFIndex, Callback) -> Unmanaged<CFRunLoopSource>?

    static func setEnabled(_ enabled: Bool) {
        if !enabled {
            if let source { CFRunLoopSourceInvalidate(source) }
            source = nil
            return
        }
        guard source == nil,
              let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CTFontManagerCreateFontRequestRunLoopSource") else { return }
        let create = unsafeBitCast(symbol, to: Create.self)
        let callback: Callback = { request, pid in
            // Core Text calls on the run loop the source was added to: the main one.
            let files = MainActor.assumeIsolated { answer(request as NSDictionary, pid: pid) }
            return Unmanaged.passRetained(files as CFArray)
        }
        guard let created = create(0, callback)?.takeRetainedValue() else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), created, .commonModes)
        source = created
    }

    private static func answer(_ request: NSDictionary, pid: pid_t) -> [URL] {
        var wanted: [(String, [URL])] = []
        if let name = request[kCTFontNameAttribute as String] as? String, let file = byName[name] { wanted.append((name, [file])) }
        if let family = request[kCTFontFamilyNameAttribute as String] as? String, let files = byFamily[family] { wanted.append((family, files)) }
        guard !wanted.isEmpty else { return [] }
        var answered: [URL] = []
        var events: [Event] = []
        let app = NSRunningApplication(processIdentifier: pid)?.localizedName
        // A batch switching fonts on or off may be running detached: wait for it, then look at what is active.
        FontActivation.serialized {
            var active = FontActivation.activeFiles()
            for (name, files) in wanted {
                var any = false
                var newlyActivated = false
                for file in files {
                    let path = FontActivation.normalized(file)
                    if !active.contains(path) {
                        // Same lifetime as a font switched on by hand, so quitting releases it under the "while running" scope.
                        let scope = ActivationScope.current
                        guard (try? FontActivation.register(file, scope: scope.coreText)) != nil else { continue }
                        FontActivation.markWhileRunning([file], scope == .whileRunning)
                        active.insert(path)
                        newlyActivated = true
                    }
                    answered.append(file)
                    any = true
                }
                if any { events.append(Event(font: name, app: app, date: .now, newlyActivated: newlyActivated)) }
            }
        }
        if !events.isEmpty { self.answered(events) }
        return Array(Set(answered))
    }
}

// MARK: Backup

/// What a restore added to the library, and what it left alone.
struct BackupMergeReport: Sendable {
    var fontsAdded = 0
    var fontsPresent = 0
    var fontsRejected = 0
    var tagsAdded = 0
}

extension FontLibrary {
    /// The library's own files, for a backup: the font folders, the tags and the hand-set groups.
    nonisolated var backupParts: (fonts: URL, tags: URL, categories: URL) { (objects, tagFile, categoryFile) }

    /// Adds what a backup holds and the library lacks. Nothing here is replaced or removed.
    /// The backup is untrusted: each item must be a readable font whose name is the fingerprint of its file.
    func merge(backup: URL) throws -> BackupMergeReport {
        var report = BackupMergeReport()
        try files.createDirectory(at: objects, withIntermediateDirectories: true)
        let source = backup.appending(path: "Fonts", directoryHint: .isDirectory)
        let directories = (try? files.contentsOfDirectory(at: source, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)) ?? []
        let decoder = JSONDecoder()
        for directory in directories {
            try Task.checkCancellation()
            let id = directory.lastPathComponent
            guard id.utf8.count == 64, id.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }) else { continue }
            let destination = objects.appending(path: id, directoryHint: .isDirectory)
            if readRecord(at: destination) != nil { report.fontsPresent += 1; continue }
            guard let record = readRecord(at: directory, decoder: decoder),
                  record.storedName == URL(fileURLWithPath: record.storedName).lastPathComponent,
                  let fingerprint = try? fingerprint(of: directory.appending(path: record.storedName)), fingerprint == id else {
                report.fontsRejected += 1
                continue
            }
            let staging = objects.appending(path: ".restore-\(UUID().uuidString)", directoryHint: .isDirectory)
            defer { try? files.removeItem(at: staging) }
            do {
                try files.copyItem(at: directory, to: staging)
                if files.fileExists(atPath: destination.path) { try files.removeItem(at: destination) }
                try files.moveItem(at: staging, to: destination)
                report.fontsAdded += 1
            } catch {
                report.fontsRejected += 1
            }
        }

        if let data = try? Data(contentsOf: backup.appending(path: "tags.json")),
           let theirs = try? decoder.decode([String: Set<String>].self, from: data) {
            var current = try tags()
            for (family, tags) in theirs {
                let before = current[family, default: []].count
                current[family, default: []].formUnion(tags)
                report.tagsAdded += current[family, default: []].count - before
            }
            try JSONEncoder().encode(current).write(to: tagFile, options: .atomic)
        }
        if let data = try? Data(contentsOf: backup.appending(path: "categories.json")),
           let theirs = try? decoder.decode([String: FontCategory].self, from: data) {
            var current = try categoryOverrides()
            for (family, category) in theirs where current[family] == nil { current[family] = category }
            try JSONEncoder().encode(current).write(to: categoryFile, options: .atomic)
        }
        return report
    }
}
