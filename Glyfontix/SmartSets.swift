import SwiftUI

/// A saved search: where to look and every filter that narrows it. Opening one puts the filters back,
/// so the set always shows what matches now, new fonts included.
struct SmartSet: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var system = false
    var query = ""
    var tag: String?
    /// The one group of sets saved before several could be chosen; read into `categories` by `groups`.
    var category: FontCategory?
    /// Typeface groups, any of which a family may be in. Absent in older sets.
    var categories: Set<FontCategory>?
    var foundry: String?
    var characters = ""
    /// OpenType feature tags separated by spaces; older sets hold a single tag here.
    var feature = ""
    /// Any one of several features will do; absent in older sets, which meant all.
    var featureAny = false
    var featureSample = ""
    var language: String?
    /// Absent in sets saved before the shape filter existed; decoded as nil.
    var shape: ShapeFilter?
    /// Activation states, any of which a library family may be in. Absent in older sets.
    var activation: Set<ActivationFilter>?

    /// Whether the search narrows anything; an empty one would only repeat the source.
    var isEmpty: Bool {
        query.trimmingCharacters(in: .whitespaces).isEmpty && tag == nil && groups.isEmpty && foundry == nil
            && characters.isEmpty && feature.isEmpty && language == nil && (shape?.isEmpty ?? true) && activationStates.isEmpty
    }

    /// Whether it needs the glyph search, whose count is only known after the fonts are read.
    var searchesGlyphs: Bool { !characters.isEmpty || !feature.isEmpty || language != nil }

    /// The chosen activation states; none for the macOS source, where everything is active.
    var activationStates: Set<ActivationFilter> { system ? [] : activation ?? [] }

    /// The chosen groups, from either form a set was saved in.
    var groups: Set<FontCategory> { categories ?? category.map { [$0] } ?? [] }

    /// The same set with its groups in the current form.
    private var normalized: SmartSet {
        var copy = self
        copy.categories = groups.isEmpty ? nil : groups
        copy.category = nil
        copy.activation = activationStates.isEmpty ? nil : activationStates
        let tags = FeatureTags.words(in: feature)
        copy.feature = FeatureTags.join(tags)
        copy.featureAny = featureAny && tags.count > 1
        return copy
    }

    /// Same rules, whatever the name and identity.
    func sameRules(as other: SmartSet) -> Bool {
        var copy = other.normalized
        copy.id = id
        copy.name = name
        return copy == normalized
    }

    /// A first name from the rules, for the user to change.
    @MainActor func suggestedName(languageName: (String) -> String) -> String {
        var parts: [String] = []
        parts += FontCategory.allCases.filter(groups.contains).map(\.title)
        if let foundry { parts.append(FoundryBrowser.title(foundry)) }
        if let tag { parts.append(tag) }
        parts += ActivationFilter.allCases.filter(activationStates.contains).map(\.title)
        if let language { parts.append(languageName(language)) }
        if let shape { parts += shape.activeAxes.map { shape.summary($0, domain: nil) } }
        if !feature.isEmpty { parts.append(FeatureTags.summary(FeatureTags.words(in: feature), any: featureAny)) }
        if !characters.isEmpty { parts.append(characters) }
        let query = query.trimmingCharacters(in: .whitespaces)
        if !query.isEmpty { parts.append("„\(query)“") }
        return parts.isEmpty ? String(localized: "Nová sada", comment: "Default name of a new smart set") : parts.joined(separator: " · ")
    }
}

extension SmartSet {
    /// A field missing from an older set falls back to its default, so sets survive new fields.
    /// A field that is there but unreadable fails the whole set instead: a set that silently lost a filter
    /// would match far more fonts, and its bolt would activate them. The store keeps such sets aside.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        func value<T: Decodable>(_ key: CodingKeys) throws -> T? { try container.decodeIfPresent(T.self, forKey: key) }
        id = try value(.id) ?? UUID()
        name = try container.decode(String.self, forKey: .name)
        system = try value(.system) ?? false
        query = try value(.query) ?? ""
        tag = try value(.tag)
        category = try value(.category)
        categories = try value(.categories)
        foundry = try value(.foundry)
        characters = try value(.characters) ?? ""
        feature = try value(.feature) ?? ""
        featureAny = try value(.featureAny) ?? false
        featureSample = try value(.featureSample) ?? ""
        language = try value(.language)
        shape = try value(.shape)
        activation = try value(.activation)
    }
}

/// The saved sets, kept in the user defaults in the order the user made them.
@MainActor @Observable final class SmartSets {
    static let shared = SmartSets()
    private static let key = "SmartSets"
    private(set) var all: [SmartSet]

    /// Decodes each set on its own, so one unreadable set does not take the others with it.
    private struct Stored: Decodable {
        let set: SmartSet?
        init(from decoder: Decoder) throws { set = try? decoder.singleValueContainer().decode(SmartSet.self) }
    }

    private init() {
        guard let data = UserDefaults.standard.data(forKey: Self.key) else { all = []; return }
        let stored = try? JSONDecoder().decode([Stored].self, from: data)
        all = stored?.compactMap(\.set) ?? []
        // Keep what could not be read, so the next save does not silently overwrite it.
        if stored == nil || stored?.count != all.count {
            UserDefaults.standard.set(data, forKey: Self.key + ".unreadable")
        }
    }

    func add(_ set: SmartSet) { all.append(set); store() }

    func update(_ set: SmartSet) {
        guard let index = all.firstIndex(where: { $0.id == set.id }) else { return }
        all[index] = set
        store()
    }

    /// Adds the sets of a backup whose ids are not here yet. Returns how many.
    func merge(_ data: Data) -> Int {
        guard let stored = try? JSONDecoder().decode([Stored].self, from: data) else { return 0 }
        let known = Set(all.map(\.id))
        let added = stored.compactMap(\.set).filter { !known.contains($0.id) }
        all += added
        if !added.isEmpty { store() }
        return added.count
    }

    func remove(_ id: SmartSet.ID) { all.removeAll { $0.id == id }; store() }

    private func store() {
        guard let data = try? JSONEncoder().encode(all) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}

/// Asks for a set's name, when saving it and when renaming it.
struct SmartSetNameSheet: View {
    let title: String
    let confirm: String
    @State var name: String
    var project = false
    let done: (String?) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(LibraryTheme.heading(size: 17))
            TextField(project ? String(localized: "Název projektu", comment: "Field label for a project folder's name") : String(localized: "Název sady", comment: "Placeholder of the smart set name field"), text: $name)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit(submit)
            Text(project ? String(localized: "Projekt uchovává výběr konkrétních řezů z knihovny.", comment: "Hint in the sheet naming a project folder") : String(localized: "Sada si pamatuje hledání a filtry, ne seznam písem. Nově přidaná písma, která pravidlům vyhoví, se v ní objeví sama.", comment: "Explanation in the smart set name sheet"))
                .font(.system(size: 11.5)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button(String(localized: "Zrušit", comment: "Cancel button")) { done(nil) }
                    .keyboardShortcut(.cancelAction)
                Button(confirm, action: submit)
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 360)
        .onAppear { focused = true }
    }

    private func submit() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        done(trimmed)
    }
}
