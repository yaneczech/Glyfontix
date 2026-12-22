import CoreServices
import SwiftUI

struct ProjectFontFolder: Codable, Identifiable {
    var id = UUID()
    var name: String
    var entries: Set<String>
}

@MainActor @Observable final class ProjectFontFolders {
    static let shared = ProjectFontFolders()
    private static let key = "ProjectFontFolders"
    private(set) var all: [ProjectFontFolder]

    private init() {
        let defaults = UserDefaults.standard
        guard let data = defaults.data(forKey: Self.key) else { all = []; return }
        if let decoded = try? JSONDecoder().decode([ProjectFontFolder].self, from: data) {
            all = decoded
        } else {
            defaults.set(data, forKey: Self.key + ".unreadable")
            all = []
        }
    }

    func save(_ folder: ProjectFontFolder) {
        if let index = all.firstIndex(where: { $0.id == folder.id }) {
            all[index] = folder
        } else {
            all.append(folder)
        }
        store()
    }

    func add(_ entries: Set<String>, to id: UUID) {
        guard var folder = all.first(where: { $0.id == id }) else { return }
        folder.entries.formUnion(entries)
        save(folder)
    }

    func remove(_ entries: Set<String>, from id: UUID) {
        guard var folder = all.first(where: { $0.id == id }) else { return }
        folder.entries.subtract(entries)
        save(folder)
    }

    /// Adds the projects of a backup whose ids are not here yet. Returns how many.
    func merge(_ data: Data) -> Int {
        guard let theirs = try? JSONDecoder().decode([ProjectFontFolder].self, from: data) else { return 0 }
        let known = Set(all.map(\.id))
        let added = theirs.filter { !known.contains($0.id) }
        all += added
        if !added.isEmpty { store() }
        return added.count
    }

    /// A new version of a font file takes the place of the old one in every project that held it.
    func replace(object old: String, with new: String) {
        var changed = false
        for index in all.indices {
            let entries = Set(all[index].entries.map { $0.hasPrefix(old + "|") ? new + $0.dropFirst(old.count) : $0 })
            if entries != all[index].entries { all[index].entries = entries; changed = true }
        }
        if changed { store() }
    }

    func delete(_ id: UUID) {
        all.removeAll { $0.id == id }
        store()
    }

    private func store() {
        guard let data = try? JSONEncoder().encode(all) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}

struct ProjectFontMenu: View {
    let folders: [ProjectFontFolder]
    let entry: LibraryFamily.Entry
    let currentFolder: UUID?
    let add: (UUID) -> Void
    let save: () -> Void
    let remove: () -> Void
    /// Set when the open project holds more styles of this family than the shown one.
    var removeFamily: (() -> Void)? = nil

    var body: some View {
        if entry.file != nil || entry.systemSource != nil {
            if !folders.isEmpty {
                Menu(String(localized: "Přidat do projektu", comment: "Card menu: submenu adding the style to a project folder")) {
                    ForEach(folders) { folder in
                        Button(folder.name) { add(folder.id) }
                    }
                }
            }
            Button(String(localized: "Uložit výběr jako projekt…", comment: "Menu item saving the selected styles as a new project folder"), action: save)
            if currentFolder != nil {
                Button(String(localized: "Odebrat z projektu", comment: "Card menu: removes the style from the open project folder"), action: remove)
                if let removeFamily {
                    Button(String(localized: "Odebrat celou rodinu z projektu", comment: "Card menu: removes every style of the family from the open project folder"), action: removeFamily)
                }
            }
        }
    }
}

struct WatchedFontFolder: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let url: URL
    /// New and overwritten fonts are switched on, deleted ones off.
    var activates: Bool
    /// An overwritten file is kept in the library next to its new version instead of replacing it.
    var keepsVersions: Bool

    init(url: URL, activates: Bool = true) {
        id = UUID()
        self.url = url
        self.activates = activates
        keepsVersions = false
    }

    /// Folders watched before these options existed stay as they were: nothing switched on, nothing replaced.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        url = try values.decode(URL.self, forKey: .url)
        activates = try values.decodeIfPresent(Bool.self, forKey: .activates) ?? false
        keepsVersions = try values.decodeIfPresent(Bool.self, forKey: .keepsVersions) ?? true
    }
}

/// One macOS event stream for all the watched trees. The callback only reports affected IDs.
final class FontFolderEvents {
    private final class Handler: Sendable {
        let roots: [(id: UUID, path: String)]
        let changed: @Sendable (Set<UUID>, Bool) -> Void

        init(_ folders: [WatchedFontFolder], changed: @escaping @Sendable (Set<UUID>, Bool) -> Void) {
            roots = folders.map { ($0.id, Self.eventPath(for: $0.url)) }
            self.changed = changed
        }

        private static func eventPath(for url: URL) -> String {
            // FSEvents emits physical paths (e.g. /private/tmp for the /tmp alias).
            if let resolved = realpath(url.path, nil) {
                defer { free(resolved) }
                return String(cString: resolved)
            }
            let parent = url.deletingLastPathComponent()
            guard parent.path != url.path, !parent.path.isEmpty else { return url.path }
            return URL(fileURLWithPath: eventPath(for: parent), isDirectory: true).appending(path: url.lastPathComponent).path
        }
    }

    private let stream: FSEventStreamRef

    init?(_ folders: [WatchedFontFolder], changed: @escaping @Sendable (Set<UUID>, Bool) -> Void) {
        guard !folders.isEmpty else { return nil }
        let handler = Handler(folders, changed: changed)
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(handler).toOpaque(),
                                           retain: { info in
                                               guard let info else { return nil }
                                               return UnsafeRawPointer(Unmanaged<Handler>.fromOpaque(info).retain().toOpaque())
                                           },
                                           release: { info in
                                               if let info { Unmanaged<Handler>.fromOpaque(info).release() }
                                           }, copyDescription: nil)
        let options = FSEventStreamCreateFlags(kFSEventStreamCreateFlagUseCFTypes |
                                               kFSEventStreamCreateFlagWatchRoot |
                                               kFSEventStreamCreateFlagFileEvents)
        let paths = handler.roots.map(\.path)
        guard let stream = FSEventStreamCreate(nil, { _, info, count, eventPaths, flags, _ in
            guard let info else { return }
            let handler = Unmanaged<Handler>.fromOpaque(info).takeUnretainedValue()
            let paths = unsafeBitCast(eventPaths, to: NSArray.self) as? [String] ?? []
            var affected: Set<UUID> = []
            var restart = false
            let requiresReconciliation = FSEventStreamEventFlags(kFSEventStreamEventFlagUserDropped |
                                                                 kFSEventStreamEventFlagKernelDropped |
                                                                 kFSEventStreamEventFlagEventIdsWrapped)
            for index in 0..<min(paths.count, count) {
                let event = flags[index]
                if event & requiresReconciliation != 0 {
                    affected.formUnion(handler.roots.map(\.id))
                    continue
                }
                restart = restart || event & FSEventStreamEventFlags(kFSEventStreamEventFlagRootChanged) != 0
                let path = paths[index]
                if event & FSEventStreamEventFlags(kFSEventStreamEventFlagItemIsFile) != 0,
                   FontFormat(rawValue: URL(fileURLWithPath: path).pathExtension.lowercased()) == nil { continue }
                for (id, root) in handler.roots {
                    if path == root || path.hasPrefix(root + "/") || root.hasPrefix(path == "/" ? "/" : path + "/") {
                        affected.insert(id)
                    }
                }
            }
            if !affected.isEmpty || restart { handler.changed(affected, restart) }
        }, &context, paths as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.6, options) else { return nil }
        FSEventStreamSetDispatchQueue(stream, DispatchQueue(label: "org.glyfontix.watched-folders", qos: .utility))
        guard FSEventStreamStart(stream) else {
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            return nil
        }
        self.stream = stream
    }

    deinit {
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
    }
}

/// The cross in the corner of a card of the open project. Red only under the pointer: nothing is deleted.
struct ProjectRemoveButton: View {
    let family: String
    let ink: Color
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            LibraryIcon(name: "x", size: 13)
                .foregroundStyle(hovered ? Color.red : ink)
                .modifier(MinimumTarget())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(String(localized: "Odebrat z projektu", comment: "Card menu: removes the style from the open project folder"))
        .accessibilityLabel(String(localized: "Odebrat rodinu \(family) z projektu", comment: "VoiceOver label of the cross on a project's card. %@ is the font family"))
    }
}
