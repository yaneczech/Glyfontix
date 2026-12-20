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

    var body: some View {
        if entry.file != nil {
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
            }
        }
    }
}

struct WatchedFontFolder: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let url: URL

    init(url: URL) {
        id = UUID()
        self.url = url
    }
}
