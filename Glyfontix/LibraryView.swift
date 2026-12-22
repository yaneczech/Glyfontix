import CoreText
import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    private struct SearchRequest: Equatable {
        let name: String
        let tag: String?
        let glyphs: GlyphQuery?
        let revision: Int
        let system: Bool
    }

    private struct SpecimenSelection {
        let family: LibraryFamily
        let entryID: String
        let axes: AxisValues
    }

    private enum Panel {
        case filters, tags(String), issues([ImportIssue]), palette, axes(UUID), family(String)

        var familyName: String? {
            if case .family(let name) = self { return name }
            return nil
        }

        var title: String {
            switch self {
            case .filters: String(localized: "Filtry", comment: "Title of the filters panel and the toolbar button that opens it")
            case .tags(let name), .family(let name): name
            case .issues: String(localized: "Potíže při importu", comment: "Title of the panel listing files that could not be imported")
            case .palette: String(localized: "Paleta a kontrast", comment: "Button opening ink/paper colour and contrast settings")
            case .axes: String(localized: "Osy písma", comment: "Panel title: variable-font axes")
            }
        }

        var kicker: String {
            switch self {
            case .filters: String(localized: "Zúžit výběr", comment: "Small uppercase label above the Filters panel title")
            case .tags: String(localized: "Tagy", comment: "Small uppercase label: tags")
            case .issues: String(localized: "Import", comment: "Small uppercase label above the import problems panel title")
            case .palette, .axes: String(localized: "Porovnání", comment: "Title of the comparison shelf where pinned font styles are shown side by side")
            case .family: String(localized: "Detail rodiny", comment: "Heading above the family name in the grid inspector")
            }
        }
    }

    private enum FamilyLayout: String, CaseIterable {
        case rows, cards

        var title: String {
            switch self {
            case .rows: String(localized: "Řádky", comment: "Font library layout: rows")
            case .cards: String(localized: "Karty", comment: "Font library layout: grid of cards")
            }
        }

        var icon: String { self == .rows ? "list.bullet" : "square.grid.2x2" }
    }

    let model: LibraryModel
    @Environment(\.colorScheme) private var colorScheme
    @State private var targeted = false
    @State private var showsSystem = false
    @State private var panel: Panel?
    @State private var specimen: SpecimenSelection?
    @State private var selectedFaces: [String: String] = [:]
    /// Cards whose preview differs from `allNegative`: N flips single cards, the header switch sets every card.
    @State private var negativeFamilies: Set<String> = []
    @State private var allNegative = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expandedFamilies: Set<String> = []
    @AppStorage("FamilyLayout") private var familyLayout = FamilyLayout.rows
    @State private var familyGridWidth: CGFloat = 0
    /// The width of the list and the family detail together.
    @State private var workspaceWidth: CGFloat = 0
    @State private var familyInspectorTab = CardTab.styles
    @State private var typeSettings: [String: TypeSettings] = [:]
    @State private var headerHeight: CGFloat = 150
    @State private var nameQuery = ""
    @State private var characterQuery = ""
    /// OpenType feature tags separated by spaces.
    @State private var featureTag = ""
    /// One of the features is enough, instead of all.
    @State private var featureAny = false
    @State private var featureSample = ""
    @State private var language: LatinLanguage?
    @State private var tag: String?
    /// Chosen typeface groups; a family in any of them shows. Empty shows every group.
    @State private var categories: Set<FontCategory> = []
    /// The group a Shift-click range starts from: the last one clicked without Shift.
    @State private var categoryAnchor: FontCategory?
    /// Foundry filter; "" stands for families that name none.
    @State private var foundry: String?
    @State private var advancedResult: (request: SearchRequest, ids: Set<String>)?
    /// The smart set last opened; its row stays marked while the filters are changed, so they can be saved back.
    @State private var smartSet: SmartSet.ID?
    /// The filters a typography article set, while they are unchanged; the banner above the list belongs to them.
    @State private var guideRules: SmartSet?
    @State private var guideTitle = ""
    @State private var naming: SetNaming?
    private let sets = SmartSets.shared
    private let projects = ProjectFontFolders.shared
    @State private var projectID: UUID?
    @State private var projectNaming: ProjectFontFolder?

    private var activeProject: ProjectFontFolder? {
        projects.all.first { $0.id == projectID }
    }

    private enum SetNaming: Identifiable {
        case new(SmartSet), rename(SmartSet)
        var id: UUID { switch self { case .new(let set), .rename(let set): set.id } }
    }
    @AppStorage("PreviewText") private var previewText = ""
    @AppStorage("PreviewSize") private var previewSize = 72.0
    /// Language the preview text is set in; empty means detected from the text.
    @AppStorage("PreviewLanguage") private var previewLanguage = ""
    @AppStorage(TestStrings.key) private var sampleGroups = ""
    @AppStorage(SampleText.overridesKey) private var languageSamples = ""
    @AppStorage("SettingsTab") private var settingsTab = SettingsView.Tab.general
    @Environment(\.openSettings) private var openSettings
    @AppStorage("ComparisonText") private var comparisonText = ""
    @AppStorage("ComparisonInk") private var comparisonInk = ""
    @AppStorage("ComparisonPaper") private var comparisonPaper = ""
    @AppStorage("ComparisonHeight") private var comparisonHeight = 280.0
    @State private var resizeStart: Double?
    @State private var resizeCursor = false
    @State private var mainHeight: CGFloat = 700
    /// Selected cards, by family name. One is the anchor for arrow keys and shift-click ranges.
    @State private var selection: Set<String> = []
    @State private var selectionAnchor: String?
    @State private var board = ComparisonBoard()
    private struct RemovalRequest: Identifiable {
        let id = UUID()
        let records: [FontRecord]
    }
    @State private var pendingRemoval: RemovalRequest?
    @State private var lastRemoval: LibraryModel.RemovedFonts?
    @State private var restoredFonts = false
    @State private var showsShapeControls = false
    @State private var removalError: String?
    @State private var showsComparison = false
    @State private var workspace = Workspace.fonts
    /// The family whose look-alikes the list shows, closest first; nil for the normal list.
    @State private var similarTo: String?
    @State private var shape = ShapeFilter()
    /// Library families by how much of them is on in macOS; empty shows all.
    @State private var activationFilter: Set<ActivationFilter> = []
    /// The starting font of Pairing Studio, kept between launches ("" for none).
    @AppStorage("PairingAnchor") private var pairingAnchorName = ""
    private var pairingAnchor: Binding<String?> {
        Binding(get: { pairingAnchorName.isEmpty ? nil : pairingAnchorName }, set: { pairingAnchorName = $0 ?? "" })
    }
    @Environment(\.openWindow) private var openWindow
    @FocusState private var listFocused: Bool
    /// The focus ring shows only once the keyboard moves through the cards; a click selects without it.
    @State private var keyboardDriven = false
    /// The card the open detail moved to on the first click of a double click, which must not close it again.
    @State private var panelFollowedClick: String?
    @FocusState private var searchFocused: Bool
    /// Where a ⇧↑ / ⇧↓ run began; a plain move or click starts afresh.
    @State private var extendOrigin: String?

    /// Changes whenever the source of the list does; a project draws from both.
    private var listRevision: Int {
        if showsSystem { return model.systemRevision }
        if activeProject != nil { return model.libraryRevision &+ model.systemRevision }
        return model.libraryRevision
    }

    /// What a glyph search looks through: the source on show, plus a project's macOS fonts.
    private func searchEntries(_ current: SearchRequest) -> [FontSearchEntry] {
        var families: [LibraryFamily] = model.families(matching: current.name, tag: current.tag, system: current.system)
        if let project = activeProject { families += model.projectFamilies(project) }
        var seen: Set<String> = []
        var entries: [FontSearchEntry] = []
        for family in families {
            for entry in family.entries where seen.insert(entry.id).inserted { entries.append(entry.searchEntry) }
        }
        return entries
    }

    private var request: SearchRequest {
        SearchRequest(name: nameQuery, tag: showsSystem ? nil : tag,
                      glyphs: GlyphQuery(characters: characterQuery, feature: featureTag, anyFeature: featureAny, sample: featureSample, language: language),
                      revision: listRevision, system: showsSystem)
    }

    /// The search on show, as a smart set would keep it.
    private var currentRules: SmartSet {
        SmartSet(name: "", system: showsSystem, query: nameQuery, tag: showsSystem ? nil : tag, categories: categories.isEmpty ? nil : categories, foundry: openFoundry,
                 characters: characterQuery, feature: featureTag, featureAny: featureAny, featureSample: featureSample, language: language?.id,
                 shape: shape.isEmpty ? nil : shape, activation: showsSystem || activationFilter.isEmpty ? nil : activationFilter)
    }

    private var activeSet: SmartSet? { smartSet.flatMap { id in sets.all.first { $0.id == id } } }

    /// The opened set, while the filters still match it.
    private var shownSet: SmartSet? { activeSet.flatMap { $0.sameRules(as: currentRules) ? $0 : nil } }

    private func open(_ set: SmartSet) {
        projectID = nil
        specimen = nil
        if set.system != showsSystem { selection = []; selectionAnchor = nil }
        showsSystem = set.system
        nameQuery = set.query
        tag = set.tag
        categories = set.groups
        categoryAnchor = nil
        foundry = set.foundry
        workspace = set.foundry == nil ? .fonts : .foundries
        characterQuery = set.characters
        featureTag = set.feature
        featureAny = set.featureAny
        featureSample = set.featureSample
        language = set.language.flatMap { id in model.languages.first { $0.id == id } }
        shape = set.shape ?? ShapeFilter()
        activationFilter = set.activationStates
        panel = nil
        smartSet = set.id
    }

    /// Carries out a link from a typography article. The library shows what the article talks about.
    private func applyGuide(_ action: GuideAction, article: String) {
        switch action {
        case .workspace(let name):
            workspace = ["foundries": .foundries, "pairing": .pairing, "discover": .discover][name] ?? .fonts
        case .preview(let text):
            workspace = .fonts
            previewText = text
        case .filter(let filter):
            var rules = SmartSet(name: "")
            rules.system = filter.macOS
            rules.query = filter.query
            rules.categories = filter.groups.isEmpty ? nil : Set(filter.groups.compactMap(FontCategory.init(rawValue:)))
            rules.characters = filter.characters
            rules.feature = filter.feature
            rules.featureAny = filter.featureAny
            rules.featureSample = filter.featureSample
            rules.language = filter.language
            open(rules)
            workspace = .fonts
            guideTitle = article
            // What `open` left on screen is what the banner is compared with.
            DispatchQueue.main.async { guideRules = rules }
        }
    }

    /// Families a set matches now, when that is known without reading the fonts.
    private func count(of set: SmartSet) -> Int? {
        guard !set.searchesGlyphs else { return nil }
        if set.system && model.systemRevision == 0 { return nil }
        return model.families(matching: set.query, tag: set.system ? nil : set.tag, categories: set.groups, foundry: set.foundry,
                              shape: set.shape, activation: set.activationStates, system: set.system).count
    }

    private var filtersOpen: Bool { if case .filters = panel { true } else { false } }

    private struct ShapeNeed: Equatable { let active: Bool; let revision: Int }

    private var activeFilters: Int {
        [language != nil, !characterQuery.isEmpty, !featureTag.isEmpty, !showsSystem && !activationFilter.isEmpty].filter { $0 }.count + shape.activeAxes.count
    }

    /// The stored preview size, kept finite and within the slider's range.
    private var size: Double { previewSize.isFinite ? min(160, max(24, previewSize)) : 72 }

    private var currentFamilies: [LibraryFamily] {
        if let project = activeProject { return model.projectFamilies(project) }
        return showsSystem ? model.systemFamilies : model.families
    }
    private func projectFontMenu(_ entry: LibraryFamily.Entry, family: LibraryFamily, in families: [LibraryFamily]) -> ProjectFontMenu {
        let ids = projectSelection(in: families, including: entry)
        return ProjectFontMenu(folders: projects.all, entry: entry, currentFolder: projectID,
                               add: { projects.add(projectIDs(ids), to: $0) },
                               save: { projectNaming = ProjectFontFolder(name: "", entries: projectIDs(ids)) },
                               remove: { if let projectID { projects.remove(ids, from: projectID) } },
                               removeFamily: family.entries.count > 1 ? removalFromProject(family) : nil)
    }

    /// One card or row of the library. A function of its own keeps each expression small enough to type-check.
    private func familyCard(_ family: LibraryFamily, in families: [LibraryFamily], sample: String, sampleLanguage: String?,
                            feature: String?, featureText: String, featureLanguage: String?, proxy: ScrollViewProxy) -> some View {
        let key = selectionKey(for: family.name)
        return LibraryFamilyRow(family: family, text: sample, language: sampleLanguage,
                         feature: feature, featureText: featureText,
                         featureLanguage: featureLanguage,
                         tags: cardTags(family),
                         selectedID: faceSelection(for: family),
                         negative: negativeBinding(key),
                         active: cardActivation(family),
                         activating: model.activating.contains(family.name),
                         setActive: { value in setCardActive(family, value) },
                         showTags: { panel = .tags(family.name) },
                         category: model.category(of: family.name),
                         categorySetByHand: model.isCategorySetByHand(family.name),
                         categoryLearnedFrom: model.learnedFrom[family.name],
                         setCategory: { value in Task { await model.setCategory(value, for: family.name) } },
                         size: size,
                         selected: selection.contains(family.name) || panel?.familyName == family.name,
                         keyboardFocused: listFocused && keyboardDriven && selectionAnchor == family.name,
                         compare: { compare([family]) },
                         findSimilar: { findSimilar(family.name) },
                         activateShown: activationOfShown(family),
                         projectMenu: { projectFontMenu($0, family: family, in: families) },
                         removeFromLibrary: model.busy ? nil : { entry in requestRemoval([entry]) },
                         removeSelection: removalOfSelection(family, in: families),
                         removeFromProject: removalFromProject(family),
                         openSpecimen: { openSpecimen(for: family) },
                         dragItem: { dragPayload(for: family, in: families) },
                         dragTitle: { dragTitle(for: family) },
                         select: { click(family, in: families) },
                         toggleInspector: inspectorToggle(family),
                         inspectorOpen: panel?.familyName == family.name,
                         revealTop: { withAnimation(.easeOut(duration: 0.18)) { proxy.scrollTo(family.name, anchor: .top) } },
                         expanded: expandedBinding(key),
                         settings: typeSettingsBinding(for: key))
            .id(family.name)
    }

    private func cardTags(_ family: LibraryFamily) -> Set<String> {
        showsSystem ? [] : model.tagsByFamily[family.name, default: []]
    }

    private func negativeBinding(_ key: String) -> Binding<Bool> {
        Binding(get: { allNegative != negativeFamilies.contains(key) },
                set: { if $0 != allNegative { negativeFamilies.insert(key) } else { negativeFamilies.remove(key) } })
    }

    private func expandedBinding(_ key: String) -> Binding<Bool> {
        Binding(get: { expandedFamilies.contains(key) },
                set: { if $0 { expandedFamilies.insert(key) } else { expandedFamilies.remove(key) } })
    }

    private func inspectorToggle(_ family: LibraryFamily) -> (() -> Void)? {
        familyLayout == .cards ? { toggleFamilyInspector(family.name) } : nil
    }

    private func cardActivation(_ family: LibraryFamily) -> ActivationState? {
        if showsSystem { return nil }
        return activeProject == nil ? model.activation(of: family) : model.activation(of: [family], exact: true)
    }

    private func setCardActive(_ family: LibraryFamily, _ value: Bool) {
        Task {
            if projectID == nil { await model.setActive(family, value) }
            else { await model.setActive(styles: family.entries, value) }
        }
    }

    private func activationOfShown(_ family: LibraryFamily) -> (() -> Void)? {
        guard !showsSystem, model.showsPart(of: family) else { return nil }
        return { Task { await model.setActive(styles: family.entries, true) } }
    }

    private func removalOfSelection(_ family: LibraryFamily, in families: [LibraryFamily]) -> (() -> Void)? {
        guard !showsSystem, !model.busy, selection.contains(family.name), selection.count > 1 else { return nil }
        return { requestRemoval(families.filter { selection.contains($0.name) }.compactMap { currentEntry(of: $0) }) }
    }

    /// The cross on a card of the open project; nil anywhere else.
    private func removalFromProject(_ family: LibraryFamily) -> (() -> Void)? {
        guard let projectID else { return nil }
        let ids = Set(family.entries.map(\.id))
        return { projects.remove(ids, from: projectID) }
    }

    private var gridColumnCount: Int { Self.columns(in: familyGridWidth) }

    private static func columns(in width: CGFloat) -> Int { max(1, Int((width - 48 + 12) / (252 + 12))) }

    /// The family detail takes a third of the workspace, or half once the workspace alone holds four columns
    /// of cards, so the detail has room for its type and the grid keeps at least two columns.
    private var familyPanelWidth: CGFloat {
        let share: CGFloat = Self.columns(in: workspaceWidth) >= 4 ? 1 / 2 : 1 / 3
        return max(LibraryTheme.inspectorWidth, (workspaceWidth * share).rounded())
    }
    private var ink: Color { LibraryTheme.ink(colorScheme) }
    private var secondary: Color { LibraryTheme.secondary(colorScheme) }
    private var accent: Color { LibraryTheme.accent(colorScheme) }

    @Binding var showsTour: Bool
    var didFinishTour: () -> Void
    @State private var tourStep = TourStep.sources

    private func finishTour() {
        showsTour = false
        didFinishTour()
    }

    private func moveTour(_ offset: Int) {
        let steps = TourStep.allCases
        let next = tourStep.rawValue + offset
        guard steps.indices.contains(next) else { finishTour(); return }
        if tourStep == .filters, case .filters? = panel { panel = nil }
        workspace = .fonts
        withAnimation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.12)) { tourStep = steps[next] }
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Hairline(vertical: true)
            main
        }
        .focusedSceneValue(\.libraryCommands, LibraryCommands(
            workspace: $workspace,
            previewSize: $previewSize,
            negative: allNegative,
            comparison: $showsComparison,
            toggleNegative: {
                withAnimation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.2)) {
                    allNegative.toggle()
                    negativeFamilies.removeAll()
                }
            },
            find: {
                workspace = .fonts
                // The field exists once the fonts workspace is on screen.
                DispatchQueue.main.async { searchFocused = true }
            }))
        .foregroundStyle(ink)
        .tint(accent)
        .environment(\.styleActivation, StyleActivation(
            state: { model.styleActivation(of: $0) },
            set: { entry, active in Task { await model.setActive(styles: [entry], active) } },
            only: { entry in Task { await model.activateOnly(entry) } },
            remove: { entry in requestRemoval([entry]) }))
        .overlay(alignment: .trailing) {
            if let panel, panel.familyName == nil {
                inspector(panel)
                    .tourTarget(.filterPanel, active: showsTour && tourStep == .filters)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.18), value: panel != nil)
        .overlay { if targeted && !model.busy { dropTarget } }
        .overlayPreferenceValue(TourAnchors.self) { anchors in
            if showsTour {
                LibraryTourOverlay(step: tourStep, anchors: anchors, previous: { moveTour(-1) },
                                   next: { moveTour(1) }, finish: finishTour)
            }
        }
        .onChange(of: showsTour) { _, visible in
            if visible {
                tourStep = .sources
                workspace = .fonts
                panel = nil
            }
        }
        .ignoresSafeArea(edges: .top)
        .onDrop(of: [.fileURL], isTargeted: $targeted, perform: model.receiveDrop)
        .onExitCommand {
            if showsTour { finishTour() }
            else if panel != nil { panel = nil }
            else if specimen != nil { specimen = nil }
            else { selection = []; selectionAnchor = nil }
        }
        .task { await model.load() }
        .task(id: showsSystem) { if showsSystem { await model.refreshSystem() } }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshActivation()
            if showsSystem { Task { await model.refreshSystem() } }
        }
        .onReceive(DistributedNotificationCenter.default().publisher(for: Notification.Name(kCTFontManagerRegisteredFontsChangedNotification as String))) { _ in
            model.refreshActivation()
            if showsSystem { Task { await model.refreshSystem() } }
        }
        .task(id: request) {
            let current = request
            guard let query = current.glyphs, !query.isEmpty else { return }
            do { try await Task.sleep(for: .milliseconds(130)) }
            catch { return }
            let entries: [FontSearchEntry] = searchEntries(current)
            let ids = await model.fontSearch.matches(query, in: entries)
            if !Task.isCancelled { advancedResult = (current, ids) }
        }
        // Any other way of choosing what to list leaves the look-alikes.
        .onChange(of: showsSystem) { similarTo = nil }
        .onChange(of: familyLayout) { if panel?.familyName != nil { panel = nil } }
        .onChange(of: request.revision) {
            if let name = panel?.familyName, !currentFamilies.contains(where: { $0.name == name }) { panel = nil }
        }
        .onChange(of: tag) { similarTo = nil }
        .onChange(of: smartSet) { similarTo = nil }
        .onChange(of: categories) { similarTo = nil }
        .onChange(of: foundry) { similarTo = nil }
        .onChange(of: nameQuery) { if !nameQuery.isEmpty { similarTo = nil } }
        // The axes panel belongs to one comparison card: it closes when that card is removed.
        .onChange(of: board.candidates.map(\.id)) {
            if case .axes(let id) = panel, !board.candidates.contains(where: { $0.id == id }) { panel = nil }
        }
        .task(id: similarTo) { if similarTo != nil { await model.preparePairing() } }
        // The shape filter reads the pairing profiles: measured once the filters open or a set uses them.
        .task(id: ShapeNeed(active: (filtersOpen && showsShapeControls) || !shape.isEmpty, revision: model.libraryRevision &+ model.systemRevision)) {
            if (filtersOpen && showsShapeControls) || !shape.isEmpty { await model.preparePairing() }
        }
        .onChange(of: model.tags) { _, available in
            if let tag, !available.contains(tag) { self.tag = nil }
        }
        .alert(String(localized: "Změnu tagů nelze uložit", comment: "Alert title when saving tags fails"), isPresented: Binding(
            get: { model.tagError != nil },
            set: { if !$0 { model.tagError = nil } }
        )) {
            Button(String(localized: "OK", comment: "Button that dismisses an alert"), role: .cancel) { model.tagError = nil }
        } message: { Text(model.tagError ?? "") }
        .alert(String(localized: "Písmo nelze aktivovat", comment: "Alert title when activating a font in macOS fails"), isPresented: Binding(
            get: { model.activationError != nil },
            set: { if !$0 { model.activationError = nil } }
        )) {
            Button(String(localized: "Zobrazit duplicity a konflikty", comment: "Button opening the sheet of styles with several copies")) {
                model.activationError = nil
                openWindow(id: "conflicts")
            }
            Button(String(localized: "OK", comment: "Button that dismisses an alert"), role: .cancel) { model.activationError = nil }
        } message: { Text(model.activationError ?? "") }
        .sheet(item: $pendingRemoval) { request in
            removalConfirmation(request.records)
        }
        .alert(String(localized: "Změnu v knihovně nelze dokončit"), isPresented: Binding(
            get: { removalError != nil }, set: { if !$0 { removalError = nil } }
        )) {
            Button(String(localized: "OK", comment: "Button that dismisses an alert"), role: .cancel) { removalError = nil }
        } message: { Text(removalError ?? "") }
        .sheet(item: $projectNaming) { folder in
            let existing = projects.all.contains { $0.id == folder.id }
            SmartSetNameSheet(title: existing ? String(localized: "Přejmenovat projekt", comment: "Title of the sheet renaming a project folder") : String(localized: "Uložit výběr jako projekt", comment: "Title of the sheet saving a selection of styles as a project folder"),
                              confirm: String(localized: "Uložit", comment: "Confirm button that saves a new smart set"),
                              name: folder.name, project: true) { name in
                if let name {
                    var updated = folder
                    updated.name = name
                    projects.save(updated)
                    if !existing { openProject(updated) }
                }
                projectNaming = nil
            }
        }
        .sheet(item: $naming) { naming in
            switch naming {
            case .new(let set):
                SmartSetNameSheet(title: String(localized: "Uložit jako chytrou sadu", comment: "Title of the sheet that names a new smart set"),
                                  confirm: String(localized: "Uložit", comment: "Confirm button that saves a new smart set"), name: set.name) { name in
                    if let name { var set = set; set.name = name; sets.add(set); smartSet = set.id }
                    self.naming = nil
                }
            case .rename(let set):
                SmartSetNameSheet(title: String(localized: "Přejmenovat sadu", comment: "Title of the sheet that renames a smart set"),
                                  confirm: String(localized: "Přejmenovat", comment: "Confirm button that renames a smart set"), name: set.name) { name in
                    if let name { var set = set; set.name = name; sets.update(set) }
                    self.naming = nil
                }
            }
        }
    }

    // MARK: Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                // The symbol sits below the window buttons, with a clear gap between them.
                GlyfontixLogo(height: 20)
                // Wordmark and descriptor on one baseline, like the page title and its counts.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) { wordmark; descriptor }
                    VStack(alignment: .leading, spacing: 3) { wordmark; descriptor }
                }
            }
            .accessibilityElement(children: .combine)
            // Clear of the window buttons, which end about 22 pt down.
            .padding(.top, 38)
            .padding(.horizontal, 6)
            .padding(.bottom, 20)

            VStack(spacing: 0) {
                SourceBlock(icon: "library", title: String(localized: "Knihovna", comment: "Source in the sidebar and page title: the Glyfontix font library"), count: model.families.count,
                            fill: !showsSystem ? LibraryTheme.sun : LibraryTheme.card(colorScheme).opacity(0.6),
                            selected: !showsSystem && projectID == nil) { select(system: false, tag: nil) }
                SourceBlock(icon: "monitor", title: String(localized: "Aktivní v macOS", comment: "Source in the sidebar and page title: fonts currently active in macOS"), count: model.systemRevision > 0 ? model.systemFamilies.count : nil,
                            fill: showsSystem ? LibraryTheme.sun : LibraryTheme.card(colorScheme).opacity(0.6),
                            selected: showsSystem) { select(system: true, tag: nil) }
            }
            .clipShape(RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous))
            .tourTarget(.sources, active: showsTour)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    categoryList
                    projectList
                    smartSetList
                    if !model.tags.isEmpty {
                        SectionLabel(String(localized: "Tagy", comment: "Small uppercase label: tags")).padding(.horizontal, 6).padding(.top, 26).padding(.bottom, 10)
                        FlowLayout(spacing: 6) {
                            ForEach(model.tags, id: \.self) { value in
                                TagPill(title: value, selected: !showsSystem && tag == value) {
                                    select(system: false, tag: tag == value && !showsSystem ? nil : value)
                                }
        .modifier(DropTarget(shape: Capsule()) { assignTag(value, $0) })
                                .contextMenu {
                                    let project = model.families(matching: "", tag: value)
                                    if let state = model.activation(of: project) { projectMenu(project, state, key: "tag:\(value)") }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 14)
            }
            .scrollIndicators(.never)
            // Full sidebar width, so a selected group can run out to the window edge.
            .padding(.horizontal, -14)

            Spacer(minLength: 16)

            Button(action: model.chooseFiles) {
                Text(String(localized: "Přidat písma", comment: "Main sidebar button that imports fonts"))
            }
            .buttonStyle(PillActionButtonStyle(icon: "plus"))
            .tourTarget(.importFonts, active: showsTour)
            .disabled(model.busy)
            .help(String(localized: "Přidat soubory OTF, TTF nebo složky (⌘O)", comment: "Tooltip of the Add fonts button"))
            Text(String(localized: "Nebo přetáhněte soubory do okna.", comment: "Hint under the Add fonts button"))
                .font(.system(size: 10.5)).foregroundStyle(secondary)
                .frame(maxWidth: .infinity).padding(.top, 8)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 16)
        .frame(width: LibraryTheme.sidebarWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .background { FrostedSurface(opacity: 0.62, behindWindow: true, tint: LibraryTheme.alabaster(colorScheme)) }
    }

    /// Typeface groups of the current source, with counts. Groups with no family are left out.
    @ViewBuilder private var categoryList: some View {
        let counts = Dictionary(grouping: currentFamilies.compactMap { model.category(of: $0.name) }, by: { $0 }).mapValues(\.count)
        if !counts.isEmpty {
            SectionLabel(String(localized: "Skupiny", comment: "Small uppercase sidebar label above the typeface groups (sans, serif, script…)"))
                .padding(.horizontal, 6).padding(.top, 26).padding(.bottom, 6)
            VStack(spacing: 1) {
                ForEach(FontCategory.allCases, id: \.self) { value in
                    if let count = counts[value] {
                        CategoryRow(title: value.title, count: count, selected: categories.contains(value)) {
                            chooseCategory(value, shown: FontCategory.allCases.filter { counts[$0] != nil })
                            panel = nil
                            // Inside an opened foundry the group narrows the folder; elsewhere it shows the fonts.
                            if !(workspace == .foundries && foundry != nil) { workspace = .fonts }
                        }
                        .help(String(localized: "⌘-klik přidá nebo odebere skupinu, Shift-klik vybere úsek skupin.", comment: "Tooltip of a typeface group in the sidebar: how to choose several groups"))
                        .modifier(DropTarget(shape: RoundedRectangle(cornerRadius: 9, style: .continuous)) { assignCategory(value, $0) })
                    }
                }
            }
        }
    }

    /// The library families a smart set holds now, as a project to switch on at once. Sets of fonts active
    /// in macOS have nothing to switch, and sets searching glyphs are only known after the fonts are read.
    private func projectFamilies(of set: SmartSet) -> [LibraryFamily]? {
        guard !set.system, !set.searchesGlyphs else { return nil }
        return model.families(matching: set.query, tag: set.tag, categories: set.groups, foundry: set.foundry, shape: set.shape)
    }

    /// Like a family's bolt: anything not fully on is switched on, a fully active project off.
    private func switchProject(_ families: [LibraryFamily], _ state: ActivationState, key: String, exact: Bool = false) {
        Task { await model.setActive(families, state != .on, project: key, exact: exact) }
    }

    @ViewBuilder private func projectMenu(_ families: [LibraryFamily], _ state: ActivationState, key: String, exact: Bool = false) -> some View {
        if state != .on {
            Button(String(localized: "Aktivovat všechna písma (\(families.count))", comment: "Context menu of a smart set or tag: activate all its families. Number of families")) {
                Task { await model.setActive(families, true, project: key, exact: exact) }
            }
        }
        if state != .off {
            Button(String(localized: "Deaktivovat všechna písma", comment: "Context menu of a smart set or tag: deactivate all its families")) {
                Task { await model.setActive(families, false, project: key, exact: exact) }
            }
        }
        Divider()
    }

    /// A click shows the one group (or none, when it was the only one shown); ⌘ adds or removes the group,
    /// Shift chooses every group from the last one clicked to this one, in the order the sidebar lists them.
    private func chooseCategory(_ value: FontCategory, shown: [FontCategory]) {
        let flags = NSEvent.modifierFlags
        if flags.contains(.shift), let anchor = categoryAnchor,
           let from = shown.firstIndex(of: anchor), let to = shown.firstIndex(of: value) {
            categories = Set(shown[min(from, to) ... max(from, to)])
        } else if flags.contains(.command) {
            if categories.remove(value) == nil { categories.insert(value) }
            categoryAnchor = value
        } else {
            categories = categories == [value] ? [] : [value]
            categoryAnchor = value
        }
    }

    private func openProject(_ project: ProjectFontFolder) {
        select(system: false, tag: nil)
        workspace = .fonts
        projectID = project.id
        selection = []
        selectionAnchor = nil
        nameQuery = ""
        characterQuery = ""
        featureTag = ""
        featureSample = ""
        featureAny = false
        language = nil
        categories = []
        categoryAnchor = nil
        foundry = nil
        shape = ShapeFilter()
        similarTo = nil
    }

    private func restrict(_ families: [LibraryFamily], to project: ProjectFontFolder) -> [LibraryFamily] {
        families.compactMap { family in
            let entries = family.entries.filter { project.entries.contains($0.id) }
            return entries.isEmpty ? nil : LibraryFamily(name: family.name, entries: entries)
        }
    }

    private func projectSelection(in families: [LibraryFamily], including entry: LibraryFamily.Entry? = nil) -> Set<String> {
        let names = entry.map { selection.contains($0.face.family) ? selection : [$0.face.family] } ?? selection
        var entries = Set(families.filter { names.contains($0.name) }.compactMap { family -> String? in
            let chosen = entry?.face.family == family.name ? entry : currentEntry(of: family)
            guard let chosen else { return nil }
            return chosen.id
        })
        if let entry { entries.insert(entry.id) }
        return entries
    }

    private func projectIDs(_ ids: some Sequence<String>) -> Set<String> {
        Set(ids.compactMap(model.projectEntryID))
    }

    private var projectList: some View {
        let picked = selection.isEmpty ? [] : projectIDs(projectSelection(in: filteredFamilies ?? []))
        return VStack(spacing: 1) {
            HStack {
                SectionLabel(String(localized: "Projekty", comment: "Sidebar section with the user's project folders (saved selections of styles for a job)"))
                Spacer()
                Menu {
                    Button(String(localized: "Nový projekt…", comment: "Menu item creating an empty project folder")) {
                        projectNaming = ProjectFontFolder(name: "", entries: [])
                    }
                    Button(String(localized: "Uložit výběr jako projekt…", comment: "Menu item saving the selected styles as a new project folder")) {
                        projectNaming = ProjectFontFolder(name: "", entries: picked)
                    }
                    .disabled(picked.isEmpty)
                    Button(String(localized: "Uložit řezy z Porovnání…", comment: "Menu item saving the styles on the comparison shelf as a project folder")) {
                        projectNaming = ProjectFontFolder(name: "", entries: projectIDs(board.candidates.map(\.entry.id)))
                    }
                    .disabled(board.candidates.isEmpty)
                } label: {
                    Image(systemName: "plus").font(.system(size: 12, weight: .semibold))
                }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .accessibilityLabel(String(localized: "Přidat projekt", comment: "VoiceOver label of the button adding a project folder"))
            }
            .padding(.horizontal, 6).padding(.vertical, 3)
            .contentShape(Rectangle())
            // Styles dropped on the heading start a new project, so the first one needs no menu.
            .modifier(DropTarget(shape: RoundedRectangle(cornerRadius: 9, style: .continuous)) { items in
                let ids = projectIDs(items.flatMap(\.entryIDs))
                guard !ids.isEmpty else { return false }
                projectNaming = ProjectFontFolder(name: "", entries: ids)
                return true
            })
            .padding(.bottom, 3)
            if projects.all.isEmpty {
                Text(String(localized: "Přetáhněte sem karty písem a založte projekt.", comment: "Sidebar hint when there is no project yet: dropping font cards on the Projects heading starts one"))
                    .font(.system(size: 11.5)).foregroundStyle(secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 6)
            }
            ForEach(projects.all) { project in
                projectFolderRow(project)
            }
        }
        .padding(.top, 26)
    }

    private func projectFolderRow(_ project: ProjectFontFolder) -> some View {
        let families = model.projectFamilies(project)
        let state = model.activation(of: families, exact: true)
        let key = "project:\(project.id)"
        return CategoryRow(title: project.name, count: project.entries.count, selected: projectID == project.id, leadingInset: 22, countedStyles: true) {
            openProject(project)
        }
        .overlay(alignment: .leading) {
            if let state {
                ActivationBolt(kind: .library(state), busy: model.activatingProjects.contains(key), project: true) {
                    switchProject(families, state, key: key, exact: true)
                }
                .padding(.leading, 1)
            } else {
                Image(systemName: "folder").font(.system(size: 11)).foregroundStyle(.secondary)
                    .padding(.leading, 5).allowsHitTesting(false)
            }
        }
        .modifier(DropTarget(shape: RoundedRectangle(cornerRadius: 9, style: .continuous)) { items in
            let ids = projectIDs(items.flatMap(\.entryIDs))
            guard !ids.isEmpty else { return false }
            projects.add(ids, to: project.id)
            return true
        })
        .contextMenu {
            if let state { projectMenu(families, state, key: key, exact: true) }
            Button(String(localized: "Přejmenovat projekt…", comment: "Context menu item renaming a project folder")) { projectNaming = project }
            let missing = project.entries.subtracting(families.flatMap { $0.entries.map(\.id) })
            if !missing.isEmpty {
                Button(String(localized: "Odebrat nedostupné řezy", comment: "Context menu item removing styles no longer in the library from a project folder")) { projects.remove(missing, from: project.id) }
            }
            Button(String(localized: "Smazat projekt", comment: "Context menu item deleting a project folder"), role: .destructive) {
                guard Confirm.destructive(String(localized: "Smazat projekt \(project.name)?", comment: "Confirmation title before deleting a project folder. %@ is its name"),
                                          message: String(localized: "Smaže se uložený výběr. Písma zůstanou v knihovně.", comment: "Confirmation message before deleting a project folder: fonts stay in the library"),
                                          action: String(localized: "Smazat", comment: "Confirms deleting a smart set")) else { return }
                if projectID == project.id { select(system: false, tag: nil) }
                projects.delete(project.id)
            }
        }
    }

    /// Saved searches. Each opens with its filters, so it always shows what matches now.
    @ViewBuilder private var smartSetList: some View {
        if !sets.all.isEmpty || !currentFamilies.isEmpty {
            SectionLabel(String(localized: "Chytré sady", comment: "Small uppercase sidebar label above the saved searches (smart sets)"))
                .padding(.horizontal, 6).padding(.top, 26).padding(.bottom, 6)
            if sets.all.isEmpty {
                Text(String(localized: "Hledání nebo filtr uložíte tlačítkem Uložit jako sadu.", comment: "Sidebar hint when there is no smart set yet"))
                    .font(.system(size: 11.5)).foregroundStyle(secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 10)
            }
            VStack(spacing: 1) {
                ForEach(sets.all) { set in
                    let project = projectFamilies(of: set)
                    let state = project.flatMap { model.activation(of: $0) }
                    CategoryRow(title: set.name, count: count(of: set), selected: smartSet == set.id, leadingInset: state == nil ? 0 : 22) { open(set) }
                        .overlay(alignment: .leading) {
                            if let project, let state {
                                ActivationBolt(kind: .library(state), busy: model.activatingProjects.contains("set:\(set.id)"),
                                               project: true) { switchProject(project, state, key: "set:\(set.id)") }
                                    .padding(.leading, 1)
                            }
                        }
                        .help(set.system ? String(localized: "Hledá mezi písmy aktivními v macOS", comment: "Tooltip of a smart set that searches fonts active in macOS")
                                         : String(localized: "Hledá v knihovně", comment: "Tooltip of a smart set that searches the library"))
                        .contextMenu {
                            if let project, let state { projectMenu(project, state, key: "set:\(set.id)") }
                            Button(String(localized: "Přejmenovat…", comment: "Context menu: rename a smart set")) { naming = .rename(set) }
                            Button(String(localized: "Smazat sadu", comment: "Context menu: delete a smart set"), role: .destructive) {
                                guard Confirm.destructive(String(localized: "Smazat sadu \(set.name)?", comment: "Confirmation title before deleting a smart set. %@ is its name"),
                                                          message: String(localized: "Písma v knihovně zůstanou, smaže se jen uložené hledání.", comment: "Confirmation message before deleting a smart set"),
                                                          action: String(localized: "Smazat", comment: "Confirms deleting a smart set")) else { return }
                                if smartSet == set.id { smartSet = nil }
                                sets.remove(set.id)
                            }
                        }
                }
            }
        }
    }

    private var wordmark: some View {
        Text(verbatim: "Glyfontix").font(LibraryTheme.heading(size: 24)).fixedSize()
    }

    private var descriptor: some View {
        Text(verbatim: "Font manager") // The same in every language, like the app name beside it.
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(secondary)
            .fixedSize()
    }

    private func select(system: Bool, tag: String?) {
        projectID = nil
        specimen = nil
        if system != showsSystem { selection = []; selectionAnchor = nil; categories = []; categoryAnchor = nil; foundry = nil }
        smartSet = nil
        showsSystem = system
        self.tag = tag
        panel = nil
        if workspace != .foundries { workspace = .fonts }
    }

    // MARK: Main column

    /// Follows the comparison card by identity, so removing or reordering cards never writes into another one.
    private func axisValues(of id: UUID) -> Binding<AxisValues> {
        Binding(
            get: { board.candidates.first { $0.id == id }?.axes ?? [:] },
            set: { value in
                guard let index = board.candidates.firstIndex(where: { $0.id == id }) else { return }
                board.candidates[index].axes = value
            })
    }

    private var main: some View {
        Group {
            if workspace == .typography {
                TypographyWorkspace(workspace: $workspace) { action, article in applyGuide(action, article: article) }
            } else if workspace == .discover {
                DiscoverView(model: model, workspace: $workspace)
            } else if workspace == .pairing {
                PairingStudio(model: model, workspace: $workspace, anchor: pairingAnchor) { entries in
                    for entry in entries where !board.candidates.contains(where: { $0.entry.id == entry.id && $0.axes.isEmpty }) { board.add(entry) }
                    showsComparison = true
                }
            } else if workspace == .foundries && foundry == nil {
                FoundryBrowser(folders: foundryFolders, familyCount: currentFamilies.count,
                               entry: { name in currentFamilies.first { $0.name == name }?.entries.first },
                               workspace: $workspace) { foundry = $0; selection = []; selectionAnchor = nil }
            } else {
                // The header floats over the list, so cards scroll underneath its satin glass.
                HStack(spacing: 0) {
                    content
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .safeAreaPadding(.top, headerHeight)
                    if let panel, panel.familyName != nil {
                        inspector(panel)
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { workspaceWidth = $0 }
                .overlay(alignment: .top) {
                    header.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                }
            }
        }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: workspace) { _, now in
                if now == .foundries { projectID = nil }
                similarTo = nil
                specimen = nil
                if panel?.familyName != nil { panel = nil }
                // The pairing starts from the selected card, if there is one.
                if now == .pairing, let first = currentFamilies.first(where: { selection.contains($0.name) }) { pairingAnchorName = first.name }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    if showsComparison { comparisonShelf.transition(.move(edge: .bottom).combined(with: .opacity)) }
                    statusBar
                        .task(id: model.report.map { "\($0.imported)-\($0.duplicates)" }) { await dismissCleanReport() }
                }
                .animation(.easeOut(duration: 0.2), value: showsComparison)
            }
            .background(LibraryTheme.surface(colorScheme))
            // The whole column, shelf included: measuring above the shelf would shrink its own limit as it grows.
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { mainHeight = $0 }
    }

    private func languageName(_ code: String) -> String {
        Locale.current.localizedString(forIdentifier: code)?.localizedCapitalized ?? code
    }

    /// Foundries of the current source, largest first; families naming none come last.
    private var foundryFolders: [FoundryFolder] {
        Dictionary(grouping: currentFamilies.map(\.name), by: { model.foundries[$0] ?? "" })
            .map { FoundryFolder(name: $0.key, families: $0.value) }
            .sorted { a, b in
                if a.name.isEmpty != b.name.isEmpty { return b.name.isEmpty }
                return a.families.count != b.families.count ? a.families.count > b.families.count
                    : a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
    }

    private var openFoundry: String? { workspace == .foundries ? foundry : nil }

    private var title: String {
        similarTo == nil ? sourceTitle : String(localized: "Podobná písma", comment: "Page title of the list of families that look like a chosen one")
    }

    /// What the list shows apart from look-alikes, and where their breadcrumb leads back to.
    private var sourceTitle: String {
        if let project = activeProject { return project.name }
        if let openFoundry { return FoundryBrowser.title(openFoundry) }
        if let shownSet { return shownSet.name }
        if showsSystem { return String(localized: "Aktivní v macOS", comment: "Source in the sidebar and page title: fonts currently active in macOS") }
        return tag ?? String(localized: "Knihovna", comment: "Source in the sidebar and page title: the Glyfontix font library")
    }

    private var subtitle: String? {
        if let similarTo {
            return model.similarFamilies(to: similarTo, system: showsSystem).map { Plural.families($0.count) }
        }
        let total = openFoundry.map { foundry in currentFamilies.filter { (model.foundries[$0.name] ?? "") == foundry }.count } ?? currentFamilies.count
        // With any filter on, how many families got through, so a slider's effect shows while it moves.
        if narrowed, let shown = filteredFamilies?.count {
            return total == 1 ? String(localized: "\(shown) z 1 rodiny", comment: "Page header: families shown out of the only one in the source")
                              : String(localized: "\(shown) z \(total) rodin", comment: "Page header: families that pass the filters out of all in the source. First %lld is shown, second the total")
        }
        if let project = activeProject {
            let present = currentFamilies.reduce(0) { $0 + $1.entries.count }
            let missing = project.entries.count - present
            return missing == 0 ? Plural.styles(present) : String(localized: "\(present) dostupných · \(missing) chybí", comment: "Tooltip of a project folder: styles still in the library and styles missing")
        }
        if openFoundry != nil { return Plural.families(total) }
        if showsSystem {
            return model.systemFontCount > 0 ? "\(Plural.families(model.systemFamilies.count)) · \(Plural.styles(model.systemFontCount))" : nil
        }
        return model.fileCount > 0 ? "\(Plural.families(model.families.count)) · \(Plural.files(model.fileCount))" : nil
    }

    /// Whether a search, tag, group or filter narrows the source.
    private var narrowed: Bool {
        !nameQuery.trimmingCharacters(in: .whitespaces).isEmpty || !categories.isEmpty || (!showsSystem && tag != nil) || activeFilters > 0
    }

    /// The families the list shows; nil while the glyph search runs or a filter value is invalid.
    private var filteredFamilies: [LibraryFamily]? {
        let current = request
        guard let glyphs = current.glyphs else { return nil }
        if !glyphs.isEmpty, advancedResult?.request != current { return nil }
        let matched = glyphs.isEmpty ? nil : advancedResult?.ids
        func matches(system: Bool) -> [LibraryFamily] {
            model.families(matching: current.name, tag: current.tag, categories: categories, foundry: workspace == .foundries ? foundry : nil,
                           glyphMatches: matched, shape: shape, activation: activationFilter, system: system)
        }
        guard let project = activeProject else { return matches(system: current.system) }
        let entries = (restrict(matches(system: false), to: project) + restrict(matches(system: true), to: project)).flatMap(\.entries)
        return Dictionary(grouping: entries, by: \.face.family).map { LibraryFamily(name: $0.key, entries: $0.value) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private var titleText: some View {
        Text(title).font(LibraryTheme.heading(size: 32)).lineLimit(1).fixedSize().accessibilityAddTraits(.isHeader)
    }

    private var countsText: some View {
        Text(subtitle ?? " ")
            .font(LibraryTheme.heading(size: 22))
            .foregroundStyle(secondary)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            WorkspaceTabs(selection: $workspace)
            if let similarTo {
                SimilarBreadcrumbs(source: sourceTitle, family: similarTo) { self.similarTo = nil }
                    .padding(.bottom, -8)
            } else if let openFoundry {
                FoundryBreadcrumbs(foundry: openFoundry) { foundry = nil }
                    .padding(.bottom, -8)
            } else if let guideRules, guideRules.sameRules(as: currentRules) {
                GuideBanner(title: guideTitle) {
                    open(SmartSet(name: ""))
                    self.guideRules = nil
                }
                .padding(.bottom, -8)
            }
            // Title and counts share one baseline, the counts a step smaller and quieter.
            // In a narrow window the counts drop to a second line instead of being cut.
            HStack(spacing: 16) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        titleText
                        countsText
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        titleText
                        countsText
                    }
                }
                Spacer(minLength: 0)
                familyLayoutPicker.tourTarget(.layout, active: showsTour)
            }
            if !currentFamilies.isEmpty || showsTour {
                toolbar
                secondaryBar
            } else if !board.candidates.isEmpty {
                // An empty source still lets you reopen styles pinned from the other one.
                HStack { Spacer(); compareToggle }
            }
            if !showsSystem && model.unreadableItems > 0 {
                HStack(spacing: 7) {
                    LibraryIcon(name: "triangle-alert", size: 13).foregroundStyle(accent)
                    Text(String(localized: "Nedostupné soubory v knihovně: \(model.unreadableItems)", comment: "Warning in the header. %lld is the number of damaged library items"))
                }.font(.system(size: 11.5))
            }
        }
        .padding(.horizontal, 32)
        .padding(.top, 40)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Satin glass: cards scrolling underneath show through softly blurred.
        .background { FrostedSurface(opacity: 0.38) }
    }

    private var familyLayoutPicker: some View {
        HStack(spacing: 2) {
            ForEach(FamilyLayout.allCases, id: \.self) { layout in
                let selected = familyLayout == layout
                Button { familyLayout = layout } label: {
                    Image(systemName: layout.icon)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(selected ? ink : secondary)
                        .frame(width: 30, height: 26)
                        .background(selected ? ink.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(layout.title)
                .accessibilityLabel(layout.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(ink.opacity(0.045), in: RoundedRectangle(cornerRadius: 8))
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Zobrazení rodin", comment: "Accessibility label of the library layout switcher"))
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                LibraryIcon(name: "search", size: 14).foregroundStyle(secondary)
                TextField(String(localized: "Hledat rodinu nebo řez", comment: "Placeholder and VoiceOver label of the main search field"), text: $nameQuery)
                    .focused($searchFocused)
                    .accessibilityLabel(String(localized: "Hledat rodinu nebo řez", comment: "Placeholder and VoiceOver label of the main search field"))
                if !nameQuery.isEmpty {
                    Button { nameQuery = "" } label: { LibraryIcon(name: "x", size: 12).modifier(MinimumTarget()) }
                        .buttonStyle(.plain).accessibilityLabel(String(localized: "Vymazat hledání", comment: "VoiceOver label of the clear search button"))
                }
            }
            .modifier(WorkspaceField())
            .frame(width: 240)
            .tourTarget(.search, active: showsTour)

            HStack(spacing: 8) {
                previewSamplesMenu
                TextField(String(localized: "Vlastní text náhledu", comment: "Placeholder and VoiceOver label of the custom preview text field"), text: $previewText)
                    .accessibilityLabel(String(localized: "Vlastní text náhledu", comment: "Placeholder and VoiceOver label of the custom preview text field"))
                if !previewText.isEmpty {
                    Button { previewText = "" } label: { LibraryIcon(name: "x", size: 12).modifier(MinimumTarget()) }
                        .buttonStyle(.plain).accessibilityLabel(String(localized: "Obnovit výchozí text náhledu", comment: "VoiceOver label of the button that clears the custom preview text"))
                }
                languageMenu
            }
            .modifier(WorkspaceField())
            .frame(minWidth: 160)
            .tourTarget(.preview, active: showsTour)

            Button { panel = .filters } label: {
                HStack(spacing: 7) {
                    LibraryIcon(name: "list-filter", size: 14)
                    Text(String(localized: "Filtry", comment: "Title of the filters panel and the toolbar button that opens it"))
                    if activeFilters > 0 {
                        Text(verbatim: "\(activeFilters)")
                            .font(.system(size: 10, weight: .bold).monospacedDigit())
                            .foregroundStyle(LibraryTheme.onAccent(colorScheme))
                            .frame(minWidth: 17, minHeight: 17)
                            .background(accent, in: Circle())
                    }
                }
            }
            .buttonStyle(WorkspaceButtonStyle())
            .help(String(localized: "Jazyk, znaky a funkce OpenType", comment: "Tooltip of the Filters button"))
            .tourTarget(.filters, active: showsTour)
        }
    }

    /// Samples by purpose: the user's own, pangrams (their macOS languages first, the rest one level down),
    /// then proof strings for spacing, kerning, figures and case. It stays short however many languages are added.
    private var previewSamplesMenu: some View {
        _ = languageSamples // the pangram submenus follow edits in Settings
        let groups = TestStrings.decode(sampleGroups).filter { !$0.strings.isEmpty }
        let preferred = SampleShelf.preferredLanguages
        let others = SampleText.languages.filter { !preferred.contains($0) }
        return Menu {
            Section {
                Menu(String(localized: "Pangramy", comment: "Samples menu: sentences using every letter of a language")) {
                    ForEach(preferred, id: \.self) { code in pangramMenu(code) }
                    if !others.isEmpty {
                        Divider()
                        Menu(String(localized: "Další jazyky", comment: "Samples menu: pangrams in languages the user does not use in macOS")) {
                            ForEach(others, id: \.self) { code in pangramMenu(code) }
                        }
                    }
                }
                ForEach(groups) { group in
                    Menu(group.title.isEmpty ? String(localized: "Bez názvu", comment: "A sample group whose name is empty") : group.title) {
                        // Proof strings are mostly not text in a language: the language is detected, or left automatic.
                        ForEach(group.strings, id: \.self) { sampleButton($0, language: TextLanguage.detect($0) ?? "") }
                    }
                }
            }
            Divider()
            Button(String(localized: "Upravit ukázky…", comment: "Samples menu item that opens Settings, where sample sentences are added and hidden")) {
                settingsTab = .samples
                openSettings()
            }
        } label: {
            Text("Ukázky", comment: "Menu for choosing a sample sentence for the font preview")
                .font(.system(size: 11, weight: .semibold))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.visible)
        .fixedSize()
    }

    private func pangramMenu(_ code: String) -> some View {
        Menu(languageName(code)) {
            ForEach(SampleText.previewChoices(for: code), id: \.text) { sampleButton($0.text, language: $0.language) }
        }
    }

    private func sampleButton(_ text: String, language: String) -> some View {
        Button {
            previewText = text
            previewLanguage = language
        } label: {
            if previewText == text { Label(text, systemImage: "checkmark") } else { Text(verbatim: text) }
        }
    }

    /// The language the preview is typeset in. Picking one also fills in its sample sentence
    /// unless the field holds the user's own text.
    private var languageMenu: some View {
        Menu {
            Button {
                previewLanguage = ""
            } label: {
                if previewLanguage.isEmpty {
                    Label(String(localized: "Rozpoznat automaticky", comment: "Typesetting language menu: detect the language from the text"), systemImage: "checkmark")
                } else {
                    Text(String(localized: "Rozpoznat automaticky", comment: "Typesetting language menu: detect the language from the text"))
                }
            }
            Divider()
            ForEach(SampleText.languages, id: \.self) { code in
                Button {
                    previewLanguage = code
                    if previewText.isEmpty || SampleText.isBuiltInPreview(previewText),
                       let sample = SampleText.sample(for: code) {
                        previewText = sample.text
                    }
                } label: {
                    if previewLanguage == code { Label(languageName(code), systemImage: "checkmark") } else { Text(languageName(code)) }
                }
            }
        } label: {
            Text(previewLanguage.isEmpty ? String(localized: "Auto", comment: "Short label of the typesetting language menu when the language is detected automatically") : previewLanguage.uppercased())
                .font(.system(size: 11, weight: .semibold))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.visible)
        .fixedSize()
        .help(String(localized: "Jazyk sazby: určuje lokalizované tvary písma a směr textu", comment: "Tooltip of the typesetting language menu in the preview text field"))
        .accessibilityLabel(String(localized: "Jazyk sazby", comment: "VoiceOver label of the typesetting language menu"))
    }

    /// Second header row: active filters on the left, preview size and comparison on the right.
    private var secondaryBar: some View {
        HStack(spacing: 10) {
            filterChips
            smartSetButtons
            Spacer(minLength: 8)
            sizeControl
            negativeToggle
            compareToggle
        }
    }

    /// Save the search on show as a set, or save changed filters back to the set they came from.
    @ViewBuilder private var smartSetButtons: some View {
        let rules = currentRules
        if !rules.isEmpty && shownSet == nil {
            if let activeSet {
                Button { var changed = rules; changed.id = activeSet.id; changed.name = activeSet.name; sets.update(changed) } label: {
                    IconLabel(icon: "bookmark", title: String(localized: "Uložit do „\(activeSet.name)“", comment: "Header button: save changed filters back to the smart set. %@ is its name"), size: 12)
                }
                .buttonStyle(WorkspaceButtonStyle(compact: true))
                .help(String(localized: "Přepíše pravidla sady současným hledáním a filtry", comment: "Tooltip of the button that saves filters back to a smart set"))
            }
            Button {
                var set = rules
                set.name = rules.suggestedName { id in model.languages.first { $0.id == id }?.displayName ?? id }
                naming = .new(set)
            } label: {
                IconLabel(icon: "bookmark", title: String(localized: "Uložit jako sadu", comment: "Header button: save the current search and filters as a smart set"), size: 12)
            }
            .buttonStyle(WorkspaceButtonStyle(compact: true))
            .help(String(localized: "Uloží hledání a filtry jako chytrou sadu v postranním panelu", comment: "Tooltip of the save as smart set button"))
        }
    }

    /// One switch for every card: light type on dark is a way of looking at the whole list, not at one card.
    private var negativeToggle: some View {
        Button {
            withAnimation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.2)) {
                allNegative.toggle()
                negativeFamilies.removeAll()
            }
        } label: {
            // The half-filled disc turns over by 180° to show which side is now the ink.
            LibraryIcon(name: "contrast", size: 15)
                .rotationEffect(.degrees(allNegative ? 180 : 0))
                .modifier(MinimumTarget())
        }
        .buttonStyle(.plain)
        .help(allNegative ? String(localized: "Náhledy tmavým textem na světlém podkladu (jednu kartu přepne N)", comment: "Tooltip of the header negative switch while cards are negative. N toggles the selected card")
                          : String(localized: "Náhledy světlým textem na tmavém podkladu (jednu kartu přepne N)", comment: "Tooltip of the header negative switch. N toggles the selected card"))
        .accessibilityLabel(String(localized: "Negativ", comment: "Preview mode toggle: light text on dark background"))
        .accessibilityAddTraits(allNegative ? .isSelected : [])
    }

    private var sizeControl: some View {
        HStack(spacing: 6) {
            Button { previewSize = max(24, size - 8) } label: {
                Text(verbatim: "A").font(.system(size: 10, weight: .semibold)).modifier(MinimumTarget())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Zmenšit náhled", comment: "Button and shortcut that makes the preview text smaller"))
            RoundSlider(value: $previewSize, range: 24...160)
                .frame(width: 132)
                .accessibilityLabel(String(localized: "Velikost náhledu", comment: "VoiceOver label of the preview size slider"))
                .accessibilityValue(Text(verbatim: "\(Int(size)) pt"))
            Button { previewSize = min(160, size + 8) } label: {
                Text(verbatim: "A").font(.system(size: 15, weight: .semibold)).modifier(MinimumTarget())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Zvětšit náhled", comment: "Button and shortcut that makes the preview text larger"))
            SizeField(value: $previewSize, range: 24...160)
        }
        .help(String(localized: "Velikost náhledu (⌘− / ⌘+)", comment: "Tooltip of the preview size control"))
    }

    private var compareToggle: some View {
        Button { showsComparison.toggle() } label: {
            HStack(spacing: 7) {
                LibraryIcon(name: "columns-2", size: 14)
                Text(String(localized: "Porovnání", comment: "Title of the comparison shelf where pinned font styles are shown side by side"))
                // The room for the count is always there, so the controls beside it do not shift.
                Text(verbatim: "\(board.candidates.count)").font(.system(size: 11).monospacedDigit()).foregroundStyle(secondary)
                    .opacity(board.candidates.isEmpty ? 0 : 1).accessibilityHidden(board.candidates.isEmpty)
            }
        }
        .buttonStyle(WorkspaceButtonStyle(compact: true))
        .tourTarget(.compare, active: showsTour)
        .modifier(DropTarget(shape: Capsule()) { addToComparison($0, before: nil) })
        .accessibilityAddTraits(showsComparison ? .isSelected : [])
        .help(String(localized: "Zobrazit porovnání. Karty sem můžete přetáhnout.", comment: "Tooltip of the comparison button in the header"))
    }

    private var filterChips: some View {
        HStack(spacing: 6) {
            ForEach(FontCategory.allCases.filter(categories.contains), id: \.self) { value in
                FilterChip(icon: "shapes", title: value.title) { categories.remove(value) }
            }
            if !showsSystem, let tag {
                FilterChip(icon: "tag", title: tag) { self.tag = nil }
            }
            if !showsSystem {
                ForEach(ActivationFilter.allCases.filter(activationFilter.contains), id: \.self) { state in
                    FilterChip(icon: "zap", title: state.title) { activationFilter.remove(state) }
                }
            }
            if let language {
                FilterChip(icon: "type", title: language.displayName) { self.language = nil }
            }
            if !characterQuery.isEmpty {
                FilterChip(icon: "search", title: String(localized: "Znaky: \(characterQuery)", comment: "Active filter chip. %@ is the characters being searched for")) { characterQuery = "" }
            }
            ForEach(shape.activeAxes) { axis in
                FilterChip(icon: "sliders-horizontal", title: shape.summary(axis, domain: model.shapeDomains(system: showsSystem)?[axis])) { shape[axis] = nil }
            }
            if !featureTag.isEmpty {
                FilterChip(icon: "list-filter", title: String(localized: "OpenType: \(FeatureTags.summary(FeatureTags.words(in: featureTag), any: featureAny))", comment: "Active filter chip. %@ is one or more OpenType feature tags, joined by + (all) or / (any)")) {
                    featureTag = ""; featureSample = ""; featureAny = false
                }
            }
        }
    }

    @ViewBuilder private var content: some View {
        if let specimen {
            FamilySpecimen(family: specimen.family, selectedID: specimen.entryID, axes: specimen.axes,
                           text: previewText.isEmpty ? SampleText.forInterfaceLanguage.text : String(previewText.prefix(300)),
                           onBack: { self.specimen = nil }, onPin: { entry, axes in
                               if !board.candidates.contains(where: { $0.entry.id == entry.id && $0.axes == axes }) {
                                   board.add(entry, axes: axes)
                               }
                               showsComparison = true
                           })
                .id(specimen.entryID)
        } else if showsSystem && model.systemRevision == 0 {
            ProgressView(String(localized: "Načítám aktivní písma…", comment: "Progress while reading fonts active in macOS")).controlSize(.small)
        } else if showsSystem && model.systemFamilies.isEmpty {
            notice(String(localized: "Žádná dostupná písma", comment: "Empty state when macOS reports no fonts"), icon: "type")
        } else if !showsSystem, let message = model.libraryError {
            notice(String(localized: "Knihovnu nelze otevřít", comment: "Error state when the library folder cannot be read"), subtitle: message, icon: "triangle-alert")
        } else if activeProject != nil && currentFamilies.isEmpty {
            notice(String(localized: "V projektu nejsou dostupné řezy", comment: "Empty state of a project folder with no styles in the library"),
                   subtitle: String(localized: "Přetáhněte řezy z knihovny na název projektu v postranním panelu.", comment: "Hint in an empty project folder"), icon: "folder")
        } else if currentFamilies.isEmpty {
            if model.busy && !model.importing {
                ProgressView(String(localized: "Načítám knihovnu…", comment: "Progress while the library loads")).controlSize(.small)
            } else {
                VStack(spacing: 18) {
                    notice(String(localized: "Přidejte písma", comment: "Empty library title"), subtitle: String(localized: "Přetáhněte sem soubory OTF, TTF nebo celé složky z Finderu.", comment: "Empty library hint"), icon: "upload")
                    Button(String(localized: "Vybrat soubory nebo složky", comment: "Button in the empty library that opens the import dialog"), action: model.chooseFiles)
                        .buttonStyle(PillActionButtonStyle(icon: "plus"))
                        .frame(width: 300)
                        .disabled(model.busy)
                }
            }
        } else {
            results
        }
    }

    @ViewBuilder private var results: some View {
        let current = request
        if let similarTo {
            if let found = model.similarFamilies(to: similarTo, system: showsSystem) {
                let byName = Dictionary(currentFamilies.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
                // The chosen family leads, so its look-alikes read against it.
                let families = ([similarTo] + found.map(\.name)).compactMap { byName[$0] }
                familyList(families, current: current)
            } else {
                ProgressView(String(localized: "Měřím tvary písem…", comment: "Progress while families are measured to find look-alikes")).controlSize(.small)
            }
        } else if current.glyphs == nil {
            notice(String(localized: "Zkontrolujte filtr", comment: "Shown when a filter value is invalid"), subtitle: String(localized: "Zadejte platný kód Unicode (např. U+20AC) nebo čtyřznakový kód funkce OpenType.", comment: "Explanation of a valid filter value"), icon: "triangle-alert")
        } else if current.glyphs?.isEmpty == false, advancedResult?.request != current {
            ProgressView(String(localized: "Vyhledávám mezi řezy…", comment: "Progress while checking fonts against the filters")).controlSize(.small)
        } else {
            let families = filteredFamilies ?? []
            if families.isEmpty && !shape.isEmpty && model.shapeDomains(system: showsSystem) == nil {
                ProgressView(String(localized: "Měřím tvary písem…", comment: "Progress while families are measured to find look-alikes")).controlSize(.small)
            } else if families.isEmpty {
                notice(String(localized: "Žádná odpovídající písma", comment: "Empty state when no font matches"), subtitle: String(localized: "Upravte hledání nebo vypněte některý z filtrů.", comment: "Hint when no font matches"), icon: "search")
            } else {
                familyList(families, current: current)
            }
        }
    }

    private func familyList(_ families: [LibraryFamily], current: SearchRequest) -> some View {
        let sample = String(previewText.prefix(300))
        // Detected once per change of the text, not per card; a language picked by hand wins.
        let sampleLanguage = previewLanguage.isEmpty ? TextLanguage.detect(sample) : previewLanguage
        let featureText = current.glyphs?.sample ?? ""
        let featureLanguage = TextLanguage.detect(featureText)
        return ScrollViewReader { proxy in
            ScrollView {
                let cards = ForEach(families) { family in
                    familyCard(family, in: families, sample: sample, sampleLanguage: sampleLanguage,
                               feature: current.glyphs?.feature, featureText: featureText, featureLanguage: featureLanguage, proxy: proxy)
                        .id(family.name)
                }
                Group {
                    if familyLayout == .cards {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: gridColumnCount), spacing: 12) {
                            cards
                        }
                    } else {
                        LazyVStack(spacing: 8) { cards }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { familyGridWidth = $0 }
            .task(id: panel?.familyName) {
                guard let name = panel?.familyName, families.contains(where: { $0.name == name }) else { return }
                // Reflow the grid at the new column count before locating the card in the scroll view.
                await Task.yield()
                guard !Task.isCancelled else { return }
                proxy.scrollTo(name, anchor: .center)
            }
            .onChange(of: gridColumnCount) {
                if let name = panel?.familyName { proxy.scrollTo(name, anchor: .center) }
            }
            // Keyboard: ↑ ↓ move between cards, ← → change the style, N negative, P compare, Esc clears.
            // Keyboard: ⇧↑ ⇧↓ extend the selection, ⌘A selects every card shown.
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .onCommand(#selector(NSText.selectAll(_:))) {
                selection = Set(families.map(\.name))
                if selectionAnchor == nil { selectionAnchor = families.first?.name }
            }
            // A new list of look-alikes starts at its top, with the chosen family.
            .id(similarTo ?? "")
            .onKeyPress(keys: [.upArrow]) { press in moveSelection(by: familyLayout == .cards ? -gridColumnCount : -1, extend: press.modifiers.contains(.shift), in: families, proxy: proxy) }
            .onKeyPress(keys: [.downArrow]) { press in moveSelection(by: familyLayout == .cards ? gridColumnCount : 1, extend: press.modifiers.contains(.shift), in: families, proxy: proxy) }
            .onKeyPress(keys: [.leftArrow, .rightArrow]) { press in
                let step = press.key == .leftArrow ? -1 : 1
                return familyLayout == .cards
                    ? moveSelection(by: step, extend: press.modifiers.contains(.shift), in: families, proxy: proxy)
                    : changeStyle(by: step, in: families)
            }
            .onKeyPress(.return) {
                guard let family = families.first(where: { $0.name == selectionAnchor }) else { return .ignored }
                openSpecimen(for: family)
                return .handled
            }
            .onKeyPress(.space) {
                if familyLayout == .cards {
                    guard let name = selectionAnchor, families.contains(where: { $0.name == name }) else { return .ignored }
                    toggleFamilyInspector(name)
                    return .handled
                }
                // Space opens or closes every selected family's styles, like Quick Look.
                let keys = families.filter { selection.contains($0.name) }.map { selectionKey(for: $0.name) }
                guard !keys.isEmpty else { return .ignored }
                let open = keys.contains { !expandedFamilies.contains($0) }
                for key in keys { if open { expandedFamilies.insert(key) } else { expandedFamilies.remove(key) } }
                return .handled
            }
            .onKeyPress(characters: CharacterSet(charactersIn: "nNpPsS")) { press in
                let chosen = families.filter { selection.contains($0.name) }
                guard !chosen.isEmpty else { return .ignored }
                if press.characters.lowercased() == "s" {
                    findSimilar(chosen.first { $0.name == selectionAnchor }?.name ?? chosen[0].name)
                } else if press.characters.lowercased() == "n" {
                    let keys = chosen.map { selectionKey(for: $0.name) }
                    let turnOn = keys.contains { allNegative == negativeFamilies.contains($0) }
                    withAnimation(.easeOut(duration: 0.2)) {
                        for key in keys { if turnOn != allNegative { negativeFamilies.insert(key) } else { negativeFamilies.remove(key) } }
                    }
                } else {
                    compare(chosen)
                }
                return .handled
            }
        }
    }

    private func selectionKey(for name: String) -> String { "\(showsSystem)|\(name)" }

    private func faceSelection(for family: LibraryFamily) -> Binding<String> {
        let key = selectionKey(for: family.name)
        return Binding(get: { currentEntry(of: family)?.id ?? "" }, set: { selectedFaces[key] = $0 })
    }

    private func typeSettingsBinding(for key: String) -> Binding<TypeSettings> {
        Binding(get: { typeSettings[key] ?? TypeSettings() }, set: { typeSettings[key] = $0.isDefault ? nil : $0 })
    }

    private func toggleFamilyInspector(_ name: String) {
        if panel?.familyName == name {
            panel = nil
        } else {
            panel = .family(name)
            familyInspectorTab = .styles
        }
    }

    /// Lists the families that look most like this one; the search box is cleared, since it would hide them.
    private func findSimilar(_ name: String) {
        nameQuery = ""
        similarTo = name
        selection = [name]
        selectionAnchor = name
        listFocused = true
    }

    private func currentEntry(of family: LibraryFamily) -> LibraryFamily.Entry? {
        let id = selectedFaces[selectionKey(for: family.name)]
        return family.entries.first { $0.id == id } ?? family.entries.first
    }

    private func requestRemoval(_ entries: [LibraryFamily.Entry]) {
        guard !model.busy else { return }
        var seen = Set<String>()
        let records = entries.compactMap(model.managedRecord(for:)).filter { seen.insert($0.id).inserted }
        if !records.isEmpty { pendingRemoval = RemovalRequest(records: records) }
    }

    private func removalConfirmation(_ records: [FontRecord]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Odebrat z knihovny?").font(LibraryTheme.heading(size: 19))
            Text(String(localized: "Počet spravovaných souborů: \(records.count). Aktivní kopie se deaktivují a soubory se přesunou do koše. Původní soubory zůstanou na místě."))
                .foregroundStyle(.secondary)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(records) { record in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(record.originalName).fontWeight(.semibold)
                            ForEach(record.faces, id: \.self) { face in
                                Text("\(face.family) · \(face.style)").foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: min(250, CGFloat(records.reduce(0) { $0 + 34 + $1.faces.count * 18 })))
            HStack {
                Spacer()
                Button(String(localized: "Zrušit", comment: "Cancel button of a confirmation")) { pendingRemoval = nil }
                    .keyboardShortcut(.cancelAction)
                Button(String(localized: "Odebrat z knihovny", comment: "Menu action to deactivate and trash the managed font file"), role: .destructive) {
                    pendingRemoval = nil
                    Task { await removeManagedFonts(records) }
                }
            }
        }
        .padding(22)
        .frame(width: 465)
    }

    private func removeManagedFonts(_ records: [FontRecord]) async {
        do {
            let removed = try await model.trashCopies(records)
            let ids = Set(records.map(\.id))
            board.candidates.removeAll { item in
                item.entry.file.map { ids.contains($0.deletingLastPathComponent().lastPathComponent) } ?? false
            }
            lastRemoval = removed
            restoredFonts = false
        } catch { removalError = error.localizedDescription }
    }

    private func undoRemoval(_ removal: LibraryModel.RemovedFonts) async {
        do {
            let issues = try await model.restoreCopies(removal)
            lastRemoval = nil
            restoredFonts = true
            if !issues.isEmpty { removalError = issues.joined(separator: "\n") }
        } catch { removalError = error.localizedDescription }
    }

    private func openSpecimen(for family: LibraryFamily) {
        guard let entry = currentEntry(of: family) else { return }
        if panel?.familyName != nil { panel = nil }
        let wholeFamily = currentFamilies.first { $0.name == family.name } ?? family
        specimen = SpecimenSelection(family: wholeFamily, entryID: entry.id,
                                     axes: typeSettings[selectionKey(for: family.name)]?.axes ?? [:])
        panel = nil
    }

    // MARK: Selection

    /// Click selects one card, ⌘-click adds or removes one, ⇧-click selects a range from the anchor.
    private func click(_ family: LibraryFamily, in families: [LibraryFamily]) {
        let flags = NSEvent.modifierFlags
        extendOrigin = nil
        // A double click opens or closes the card: the blind of a row, the detail column of a grid card.
        // The first click of it has already selected the card; reading the count keeps single clicks instant.
        if NSApp.currentEvent?.clickCount == 2, flags.isDisjoint(with: [.command, .shift]) {
            if familyLayout == .cards {
                if panelFollowedClick != family.name { toggleFamilyInspector(family.name) }
                panelFollowedClick = nil
            } else {
                let key = selectionKey(for: family.name)
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
                    if expandedFamilies.contains(key) { expandedFamilies.remove(key) } else { expandedFamilies.insert(key) }
                }
            }
            return
        }
        if flags.contains(.command) {
            if selection.contains(family.name) { selection.remove(family.name) } else { selection.insert(family.name) }
            selectionAnchor = family.name
        } else if flags.contains(.shift), let anchor = selectionAnchor,
                  let from = families.firstIndex(where: { $0.name == anchor }),
                  let to = families.firstIndex(where: { $0.name == family.name }) {
            selection = Set(families[min(from, to)...max(from, to)].map(\.name))
        } else {
            selection = [family.name]
            selectionAnchor = family.name
            // An open family detail follows the clicked card, so one card is marked, not two.
            if panel?.familyName != nil, panel?.familyName != family.name {
                panel = .family(family.name)
                panelFollowedClick = family.name
            } else {
                panelFollowedClick = nil
            }
        }
        keyboardDriven = false
        listFocused = true
    }

    private func moveSelection(by offset: Int, extend: Bool = false, in families: [LibraryFamily], proxy: ScrollViewProxy) -> KeyPress.Result {
        guard !families.isEmpty else { return .ignored }
        let current = selectionAnchor.flatMap { anchor in families.firstIndex { $0.name == anchor } }
        let next = current.map { min(families.count - 1, max(0, $0 + offset)) } ?? 0
        let name = families[next].name
        if extend, let current {
            // Like a Finder list: the run from where the shift-selection started to the new card.
            let origin = extendOrigin.flatMap { origin in families.firstIndex { $0.name == origin } } ?? current
            if extendOrigin == nil { extendOrigin = families[origin].name }
            selection = Set(families[min(origin, next)...max(origin, next)].map(\.name))
        } else {
            extendOrigin = nil
            selection = [name]
        }
        selectionAnchor = name
        keyboardDriven = true
        if !extend, panel?.familyName != nil, panel?.familyName != name { panel = .family(name) }
        withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(name) }
        return .handled
    }

    private func changeStyle(by offset: Int, in families: [LibraryFamily]) -> KeyPress.Result {
        guard let anchor = selectionAnchor, let family = families.first(where: { $0.name == anchor }),
              family.entries.count > 1, let entry = currentEntry(of: family),
              let index = family.entries.firstIndex(where: { $0.id == entry.id }) else { return .ignored }
        let next = (index + offset + family.entries.count) % family.entries.count
        selectedFaces[selectionKey(for: family.name)] = family.entries[next].id
        return .handled
    }

    // MARK: Drag and drop

    /// Dragging a selected card carries the whole selection; any other card goes alone.
    private func dragPayload(for family: LibraryFamily, in families: [LibraryFamily]) -> ComparisonDrag {
        let entry = currentEntry(of: family)?.id ?? ""
        let axes = typeSettings[selectionKey(for: family.name)]?.axes ?? [:]
        guard selection.contains(family.name), selection.count > 1 else { return ComparisonDrag(entryID: entry, axes: axes) }
        let others = families.filter { selection.contains($0.name) && $0.name != family.name }
        let entries = others.compactMap { currentEntry(of: $0) }
        let settings = entries.reduce(into: [String: AxisValues]()) { result, item in
            result[item.id] = typeSettings[selectionKey(for: item.face.family)]?.axes
        }
        return ComparisonDrag(entryID: entry, axes: axes, others: entries.map(\.id), otherAxes: settings)
    }

    private func dragTitle(for family: LibraryFamily) -> String {
        let count = selection.contains(family.name) ? max(1, selection.count) : 1
        return count > 1 ? "\(family.name)  +\(count - 1)" : family.name
    }

    private func droppedFamilies(_ items: [ComparisonDrag], libraryOnly: Bool) -> [String] {
        var names: [String] = []
        for id in items.flatMap(\.entryIDs) {
            guard let found = model.lookup(entryID: id), !libraryOnly || found.entry.file != nil,
                  !names.contains(found.family.name) else { continue }
            names.append(found.family.name)
        }
        return names
    }

    /// Tags exist only for library families; active macOS fonts are skipped.
    private func assignTag(_ tag: String, _ items: [ComparisonDrag]) -> Bool {
        let names = droppedFamilies(items, libraryOnly: true)
        guard !names.isEmpty else { return false }
        Task { for name in names { _ = await model.setTag(tag, on: name, assigned: true) } }
        return true
    }

    private func assignCategory(_ category: FontCategory, _ items: [ComparisonDrag]) -> Bool {
        let names = droppedFamilies(items, libraryOnly: false)
        guard !names.isEmpty else { return false }
        Task { for name in names { await model.setCategory(category, for: name) } }
        return true
    }

    // MARK: Comparison

    private var comparisonPalette: SpecimenPalette {
        SpecimenPalette.preview(ink: comparisonInk, paper: comparisonPaper, dark: colorScheme == .dark)
    }

    /// The shelf keeps at least 180 pt and leaves room for the header and a card above it.
    private var comparisonLimits: ClosedRange<Double> { 180...max(180, Double(mainHeight) - 300) }

    private var comparisonShelf: some View {
        let limits = comparisonLimits
        let height = min(limits.upperBound, max(limits.lowerBound, comparisonHeight))
        return ComparisonShelf(board: $board, text: $comparisonText, palette: comparisonPalette, height: height,
                               onClose: { showsComparison = false },
                               showPalette: { panel = .palette },
                               showAxes: { panel = .axes($0) },
                               receive: addToComparison)
            .overlay(alignment: .top) {
                // Drag the top edge to resize; the grabber shows where.
                ZStack {
                    Color.clear
                    Capsule().fill(ink.opacity(0.28)).frame(width: 36, height: 4)
                }
                .frame(height: 18)
                .contentShape(Rectangle())
                .offset(y: -7)
                .onHover { inside in
                    // Push and pop in pairs, or the cursor sticks after a drag.
                    if inside, !resizeCursor { NSCursor.resizeUpDown.push(); resizeCursor = true }
                    if !inside, resizeCursor, resizeStart == nil { NSCursor.pop(); resizeCursor = false }
                }
                .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { value in
                        let start = resizeStart ?? height
                        resizeStart = start
                        comparisonHeight = min(limits.upperBound, max(limits.lowerBound, start - value.translation.height))
                    }
                    .onEnded { _ in
                        resizeStart = nil
                        if resizeCursor { NSCursor.pop(); resizeCursor = false }
                    })
                .onDisappear { if resizeCursor { NSCursor.pop(); resizeCursor = false } }
                .onTapGesture(count: 2) { comparisonHeight = 280 }
                .help(String(localized: "Tažením změníte výšku porovnání, dvojklikem ji vrátíte", comment: "Tooltip of the resize handle at the top edge of the comparison shelf"))
                .accessibilityElement()
                .accessibilityLabel(String(localized: "Výška porovnání", comment: "VoiceOver label of the comparison shelf resize handle"))
                .accessibilityValue(Text(verbatim: "\(Int(height)) pt"))
                .accessibilityAdjustableAction { direction in
                    let step = direction == .increment ? 40.0 : -40.0
                    comparisonHeight = min(limits.upperBound, max(limits.lowerBound, height + step))
                }
            }
    }

    private func compare(_ families: [LibraryFamily]) {
        for family in families {
            let axes = typeSettings[selectionKey(for: family.name)]?.axes ?? [:]
            guard let entry = currentEntry(of: family), !board.candidates.contains(where: { $0.entry.id == entry.id && $0.axes == axes }) else { continue }
            board.add(entry, axes: axes)
        }
        showsComparison = true
    }

    /// Cards from the list are added; cards already on the shelf are moved.
    private func addToComparison(_ items: [ComparisonDrag], before target: UUID?) -> Bool {
        var changed = false
        for item in items {
            if let id = item.candidateID {
                if board.move(id, onto: target) { changed = true }
                continue
            }
            for entryID in item.entryIDs {
                guard let found = model.lookup(entryID: entryID) else { continue }
                let axes = entryID == item.entryID ? item.axes : item.otherAxes?[entryID] ?? [:]
                // As with the compare button and P, a style already on the shelf with the same axes is not added
                // twice; dropped on a card, it moves there instead.
                if let existing = board.candidates.first(where: { $0.entry.id == entryID && $0.axes == axes }) {
                    if let target, existing.id != target { board.move(existing.id, onto: target) }
                } else {
                    board.add(found.entry, axes: axes, before: target)
                }
                changed = true
            }
        }
        if changed { showsComparison = true }
        return changed
    }

    private func notice(_ title: String, subtitle: String? = nil, icon: String) -> some View {
        VStack(spacing: 10) {
            LibraryIcon(name: icon, size: 28).foregroundStyle(secondary)
            Text(title).font(LibraryTheme.heading(size: 20))
            if let subtitle { Text(subtitle).font(.callout).foregroundStyle(secondary).frame(maxWidth: 380) }
        }.multilineTextAlignment(.center).padding(24)
    }

    private var dropTarget: some View {
        ZStack {
            FrostedSurface(opacity: 0.55)
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(accent, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                .padding(16)
            VStack(spacing: 12) {
                LibraryIcon(name: "upload", size: 28).foregroundStyle(accent)
                Text(String(localized: "Pustit do knihovny", comment: "Large label while files are dragged over the window")).font(LibraryTheme.heading(size: 24))
                Text(String(localized: "Soubory OTF, TTF nebo složky", comment: "Hint while files are dragged over the window")).font(.callout).foregroundStyle(secondary)
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: Inspector

    /// The family detail is a column of the layout, flat beside the list; the filter panel floats over the window.
    @ViewBuilder private func inspector(_ panel: Panel) -> some View {
        if panel.familyName != nil {
            inspectorBody(panel)
                .frame(width: familyPanelWidth)
                .frame(maxHeight: .infinity, alignment: .top)
                .foregroundStyle(ink)
                .padding(.top, headerHeight)
                .overlay(alignment: .leading) { Hairline(vertical: true).padding(.top, headerHeight) }
        } else {
            inspectorBody(panel)
                .frame(width: LibraryTheme.inspectorWidth)
                .frame(maxHeight: .infinity, alignment: .top)
                .foregroundStyle(ink)
                .background { FrostedSurface(opacity: 0.3) }
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(.white.opacity(colorScheme == .dark ? 0.08 : 0.6)).allowsHitTesting(false)
                }
                .shadow(color: .black.opacity(0.12), radius: 24, y: 10)
                .padding(.top, 38)
                .padding([.bottom, .trailing], 12)
        }
    }

    private func inspectorBody(_ panel: Panel) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    SectionLabel(panel.kicker)
                    Text(panel.title).font(LibraryTheme.heading(size: 20)).lineLimit(2).accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 12)
                Button { self.panel = nil } label: { IconLabel(icon: "x", title: String(localized: "Zavřít", comment: "Button that closes the side panel"), size: 12) }
                    .buttonStyle(WorkspaceButtonStyle(compact: true))
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 22)
            .padding(.top, 22)
            .padding(.bottom, 16)
            Hairline()
            if let name = panel.familyName {
                familyInspector(name)
                    .padding(.horizontal, 22)
                    .padding(.top, 16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .id(name)
            } else {
                ScrollView {
                    panelContent(panel)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 18)
                }
            }
        }
    }

    @ViewBuilder private func familyInspector(_ name: String) -> some View {
        let filtered = similarTo == nil ? filteredFamilies?.first(where: { $0.name == name }) : nil
        if let family = filtered ?? currentFamilies.first(where: { $0.name == name }), let entry = currentEntry(of: family) {
            let sample = String(previewText.prefix(300))
            FamilyCardDetails(family: family, entry: entry, text: sample,
                              language: previewLanguage.isEmpty ? TextLanguage.detect(sample) : previewLanguage,
                              color: LibraryTheme.inkColor(colorScheme), size: max(24, min(44, (size * 0.6).rounded())),
                              secondaryOpacity: LibraryTheme.secondaryOpacity(colorScheme), inInspector: true,
                              selectedID: faceSelection(for: family), tab: $familyInspectorTab,
                              settings: typeSettingsBinding(for: selectionKey(for: name)))
        }
    }

    private func panelContent(_ panel: Panel) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            switch panel {
            case .filters:
                LibraryFilters(languages: model.languages, characters: $characterQuery, language: $language,
                               feature: $featureTag, featureAny: $featureAny, context: $featureSample, shape: $shape,
                               activation: $activationFilter, showsActivation: !showsSystem,
                               shapeDomains: (showsShapeControls || !shape.isEmpty) ? model.shapeDomains(system: showsSystem) : nil,
                               showsShapeControls: $showsShapeControls)
            case .tags(let name):
                FamilyTags(name: name, model: model)
            case .palette:
                SpecimenPaletteEditor(ink: $comparisonInk, paper: $comparisonPaper)
            case .axes(let id):
                if let candidate = board.candidates.first(where: { $0.id == id }) {
                    SpecimenFaceView(entry: candidate.entry) { source in
                        AxisControls(axes: source.axes, values: axisValues(of: id))
                    }
                }
            case .issues(let issues):
                ForEach(issues.indices, id: \.self) { index in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(issues[index].name).font(.system(size: 12.5, weight: .semibold))
                        Text(issues[index].reason).font(.system(size: 12)).foregroundStyle(secondary)
                    }
                    Hairline()
                }
            case .family:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Status bar

    /// A clean import result needs no action, so it leaves by itself. One with problems, a stopped one,
    /// and anything read aloud by VoiceOver stay until closed.
    private func dismissCleanReport() async {
        guard let report = model.report, report.issues.isEmpty, !report.cancelled,
              !NSWorkspace.shared.isVoiceOverEnabled else { return }
        do { try await Task.sleep(for: .seconds(6)) } catch { return }
        model.clearReport()
    }

    @ViewBuilder private var statusBar: some View {
        if model.importing {
            footer {
                if let progress = model.progress, progress.total > 0 {
                    ProgressView(value: Double(progress.completed), total: Double(progress.total))
                        .accessibilityLabel(String(localized: "Průběh importu", comment: "VoiceOver label of the import progress bar")).frame(width: 120)
                    Text(String(localized: "Zkontrolováno \(progress.completed) z \(progress.total)", comment: "Import progress. First %lld is files done, second the total")).monospacedDigit()
                } else {
                    ProgressView().controlSize(.small)
                    Text(String(localized: "Hledám soubory písem…", comment: "Import progress before the number of files is known"))
                }
                Spacer()
                Button(action: model.cancelImport) { IconLabel(icon: "x", title: String(localized: "Zastavit", comment: "Button that cancels the running import"), size: 12) }
                    .buttonStyle(WorkspaceButtonStyle())
            }
        } else if let removal = lastRemoval {
            footer {
                Text(String(localized: "Přesunuto do koše: \(removal.files.count)"))
                Spacer()
                Button(String(localized: "Zpět")) { Task { await undoRemoval(removal) } }
                    .buttonStyle(WorkspaceButtonStyle(compact: true)).disabled(model.busy)
                Button { lastRemoval = nil } label: { LibraryIcon(name: "x", size: 12) }
                    .accessibilityLabel(String(localized: "Zavřít výsledek", comment: "VoiceOver label of the button that hides the import result"))
                    .buttonStyle(WorkspaceButtonStyle(compact: true))
            }
        } else if restoredFonts {
            footer {
                Text("Písma obnovena do knihovny")
                Spacer()
                Button { restoredFonts = false } label: { LibraryIcon(name: "x", size: 12) }
                    .accessibilityLabel(String(localized: "Zavřít výsledek", comment: "VoiceOver label of the button that hides the import result"))
                    .buttonStyle(WorkspaceButtonStyle(compact: true))
            }
        } else if let report = model.report {
            footer {
                LibraryIcon(name: report.issues.isEmpty ? "check" : "triangle-alert", size: 13)
                    // The footer is always Carbon, so its icons use the footer's own light colours.
                    .foregroundStyle(report.issues.isEmpty ? LibraryTheme.linen : LibraryTheme.sun)
                Text(report.cancelled ? String(localized: "Import zastaven. Přidáno: \(report.imported)", comment: "Import result after cancelling. %lld is the number of files added") : String(localized: "Přidáno: \(report.imported) · Duplicity: \(report.duplicates)", comment: "Import result. First %lld files added, second duplicates skipped")).monospacedDigit()
                Spacer()
                if !report.issues.isEmpty {
                    Button { panel = .issues(report.issues) } label: {
                        IconLabel(icon: "triangle-alert", title: String(localized: "Potíže: \(report.issues.count)", comment: "Button opening the list of import problems. %lld is their number"), size: 12)
                    }.buttonStyle(WorkspaceButtonStyle())
                }
                Button(action: model.clearReport) { LibraryIcon(name: "x", size: 12) }
                    .accessibilityLabel(String(localized: "Zavřít výsledek", comment: "VoiceOver label of the button that hides the import result")).buttonStyle(WorkspaceButtonStyle(compact: true))
            }
        }
    }

    private func footer<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 10, content: content)
            .font(.system(size: 12))
            .foregroundStyle(LibraryTheme.linen)
            .tint(LibraryTheme.sun)
            .environment(\.colorScheme, .dark)
            .padding(.leading, 20)
            .padding(.trailing, 6)
            .padding(.vertical, 6)
            .background(LibraryTheme.carbon, in: Capsule())
            .padding(.horizontal, 24)
            .padding(.bottom, 14)
    }
}

/// Flat colour band for a library source, one compact row: icon, uppercase label, count.
private struct SourceBlock: View {
    let icon: String
    let title: String
    let count: Int?
    let fill: Color
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                // The source keeps its own icon; selection shows as the filled pill, not by colour alone (WCAG 1.4.1).
                LibraryIcon(name: icon, size: 14)
                    .frame(width: 16)
                // Carbon at 80 % keeps 6 : 1 on Tuscan Sun.
                SectionLabel(title, color: selected ? LibraryTheme.carbon.opacity(0.8) : nil)
                    .lineLimit(1)
                Spacer(minLength: 6)
                Group {
                    if let count { Text(count, format: .number) } else { Text(verbatim: "–") }
                }
                .font(LibraryTheme.heading(size: 17).monospacedDigit())
            }
            .foregroundStyle(selected ? LibraryTheme.carbon : Color.primary)
            // Tuscan Sun is a light fill in both modes, so its contents always use light-mode ink.
            .environment(\.colorScheme, selected ? .light : scheme)
            .padding(.horizontal, 14)
            .frame(height: 44)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill)
            .overlay { Color.primary.opacity(hovering && !selected ? 0.04 : 0) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(count.map { Plural.families($0) } ?? "")
        .accessibilityLabel(Text(verbatim: count.map { "\(title), \(Plural.families($0))" } ?? title))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Tracks an internal drag and places the badge beside the pointer in window coordinates.
struct FamilyDragSurface: NSViewRepresentable {
    let item: () -> ComparisonDrag
    let title: () -> String
    let select: () -> Void

    func makeNSView(context: Context) -> Surface { Surface() }

    func updateNSView(_ view: Surface, context: Context) {
        view.item = item
        view.title = title
        view.select = select
    }

    final class Surface: NSView {
        /// The badge lives in a small borderless child window that ignores the mouse. Adding it as a subview of the
        /// window's content view is not supported when that view belongs to a hosting controller.
        private final class BadgeWindow: NSPanel {
            init(image: NSImage) {
                super.init(contentRect: NSRect(origin: .zero, size: image.size), styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
                isOpaque = false
                backgroundColor = .clear
                hasShadow = false
                ignoresMouseEvents = true
                isReleasedWhenClosed = false
                contentView = NSImageView(image: image)
            }
            override var canBecomeKey: Bool { false }
            override var canBecomeMain: Bool { false }
        }

        var item: (() -> ComparisonDrag)?
        var title: (() -> String)?
        var select: (() -> Void)?
        private var start: NSPoint?
        private var payload: ComparisonDrag?
        private var badge: BadgeWindow?
        private var targets: [FamilyDropSurface.Target] = []
        private weak var target: FamilyDropSurface.Target?
        private var escapeMonitor: Any?

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        /// Right click and Control click belong to the card's context menu underneath.
        override func hitTest(_ point: NSPoint) -> NSView? {
            if let event = NSApp.currentEvent,
               event.type == .rightMouseDown || (event.type == .leftMouseDown && event.modifierFlags.contains(.control)) { return nil }
            return super.hitTest(point)
        }

        override func mouseDown(with event: NSEvent) { start = event.locationInWindow }

        override func mouseDragged(with event: NSEvent) {
            let point = event.locationInWindow
            guard let start, let root = window?.contentView else { return }
            if payload == nil {
                guard hypot(point.x - start.x, point.y - start.y) >= 4,
                      let item = item?(), let title = title?() else { return }
                payload = item
                let badge = BadgeWindow(image: Self.badge(title))
                self.badge = badge
                window?.addChildWindow(badge, ordered: .above)
                targets = FamilyDropSurface.Target.all(in: root)
                escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                    guard event.keyCode == 53, self?.payload != nil else { return event }
                    self?.finish()
                    return nil
                }
            }
            if let badge, let window {
                let cursor = window.convertPoint(toScreen: point)
                badge.setFrameOrigin(NSPoint(x: cursor.x + 10, y: cursor.y - badge.frame.height / 2))
            }
            updateTarget(at: point)
        }

        override func mouseUp(with event: NSEvent) {
            guard start != nil else { return }
            if let payload {
                updateTarget(at: event.locationInWindow)
                let destination = target
                finish()
                _ = destination?.receive?([payload])
            } else {
                finish()
                select?()
            }
        }

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            if newWindow == nil { finish() }
            super.viewWillMove(toWindow: newWindow)
        }

        private func updateTarget(at point: NSPoint) {
            let next = targets.filter { $0.contains(point, in: window) }.min { $0.area < $1.area }
            guard next !== target else { return }
            target?.highlight?(false)
            target = next
            next?.highlight?(true)
        }

        private func finish() {
            if let escapeMonitor { NSEvent.removeMonitor(escapeMonitor) }
            escapeMonitor = nil
            target?.highlight?(false)
            target = nil
            targets = []
            if let badge {
                badge.parent?.removeChildWindow(badge)
                badge.orderOut(nil)
            }
            badge = nil
            payload = nil
            start = nil
        }

        private static func badge(_ title: String) -> NSImage {
            let style = NSMutableParagraphStyle()
            style.lineBreakMode = .byTruncatingTail
            let label = NSAttributedString(string: title, attributes: [
                .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                .foregroundColor: NSColor(LibraryTheme.linen),
                .paragraphStyle: style
            ])
            let size = NSSize(width: min(250, ceil(label.size().width) + 24), height: 28)
            return NSImage(size: size, flipped: false) { rect in
                NSColor(LibraryTheme.carbon).setFill()
                NSBezierPath(roundedRect: rect, xRadius: 14, yRadius: 14).fill()
                let lineHeight = ceil(label.size().height)
                label.draw(with: NSRect(x: 12, y: (size.height - lineHeight) / 2, width: size.width - 24, height: lineHeight),
                           options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
                return true
            }
        }
    }
}

private struct DropTarget<S: InsettableShape>: ViewModifier {
    let shape: S
    let action: ([ComparisonDrag]) -> Bool
    @State private var targeted = false
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .overlay {
                if targeted { shape.strokeBorder(LibraryTheme.accent(scheme), lineWidth: 2).allowsHitTesting(false) }
            }
            .scaleEffect(targeted ? 1.04 : 1)
            .animation(.easeOut(duration: 0.12), value: targeted)
            .onComparisonDrop(isTargeted: $targeted, receive: action)
    }
}

/// A drop of colour pulled out of the window's left edge. Like two metaballs, the ball is joined to the edge
/// by a neck that thins as it stretches, until it snaps: the ball floats free and the stub sinks back into the edge.
/// `progress` 0…0.7 pulls the ball out (with a little overshoot), 0.7…1 snaps the neck and retracts the stub.
private struct EdgeDrop: Shape {
    var progress: Double
    var radius: CGFloat = 4.5
    /// Where the ball's centre rests, measured from the edge.
    var reach: CGFloat = 12

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    private static let snap = 0.7

    /// Ease out with an overshoot, so the ball springs a touch past its resting place.
    private static func backOut(_ x: CGFloat) -> CGFloat {
        let c1: CGFloat = 1.70158, c3 = c1 + 1
        return 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
    }

    func path(in rect: CGRect) -> Path {
        let r = radius
        let mid = rect.midY
        let pull = CGFloat(min(1, max(0, progress) / Self.snap))
        let cx = rect.minX - r + Self.backOut(pull) * (reach + r)
        guard progress > 0 else { return Path() }
        var path = Path()
        let foot = r * 1.3 * min(1, pull * 1.6)
        if progress <= Self.snap {
            // Still attached: edge → waist → ball, mirrored below. The waist narrows as the ball travels.
            let angle = CGFloat.pi * 0.66
            let top = CGPoint(x: cx + r * cos(angle), y: mid - r * sin(angle))
            let bottom = CGPoint(x: top.x, y: mid + r * sin(angle))
            let gap = max(0, top.x - rect.minX)
            let waistX = rect.minX + gap * 0.5
            let waist = max(0.5, foot * 0.75 * (1 - pull * pull))
            let tangent = CGPoint(x: sin(angle), y: cos(angle))
            let k = gap * 0.3
            path.move(to: CGPoint(x: rect.minX, y: mid - foot))
            path.addCurve(to: CGPoint(x: waistX, y: mid - waist),
                          control1: CGPoint(x: rect.minX + gap * 0.2, y: mid - foot),
                          control2: CGPoint(x: waistX - gap * 0.2, y: mid - waist))
            path.addCurve(to: top,
                          control1: CGPoint(x: waistX + gap * 0.2, y: mid - waist),
                          control2: CGPoint(x: top.x - tangent.x * k, y: top.y - tangent.y * k))
            path.addArc(center: CGPoint(x: cx, y: mid), radius: r, startAngle: .radians(-Double(angle)), endAngle: .radians(Double(angle)), clockwise: false)
            path.addCurve(to: CGPoint(x: waistX, y: mid + waist),
                          control1: CGPoint(x: bottom.x - tangent.x * k, y: bottom.y + tangent.y * k),
                          control2: CGPoint(x: waistX + gap * 0.2, y: mid + waist))
            path.addCurve(to: CGPoint(x: rect.minX, y: mid + foot),
                          control1: CGPoint(x: waistX - gap * 0.2, y: mid + waist),
                          control2: CGPoint(x: rect.minX + gap * 0.2, y: mid + foot))
            path.closeSubpath()
        } else {
            // Snapped: a free ball, and a stub that sinks back into the edge.
            let sink = CGFloat((progress - Self.snap) / (1 - Self.snap))
            path.addEllipse(in: CGRect(x: cx - r, y: mid - r, width: r * 2, height: r * 2))
            let width = r * 0.8 * (1 - sink)
            let height = foot * 0.8 * (1 - sink)
            if width > 0.2 {
                path.addEllipse(in: CGRect(x: rect.minX - width, y: mid - height, width: width * 2, height: height * 2))
            }
        }
        // Nothing shows beyond the window edge.
        return path.intersection(Path(rect))
    }
}

/// The selection mark of a group row: on appearing it pulls out of the edge and snaps free; when another
/// group is chosen it fades and shrinks away where it floats.
private struct SelectionDrop: View {
    let color: Color
    @State private var progress = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        EdgeDrop(progress: progress)
            .fill(color)
            .frame(width: 22)
            .onAppear {
                if reduceMotion { progress = 1 } else { withAnimation(.linear(duration: 0.55)) { progress = 1 } }
            }
    }
}

/// A typeface group in the sidebar: name on the left, number of families on the right.
private struct CategoryRow: View {
    let title: String
    let count: Int?
    let selected: Bool
    var secondary = false
    /// Room before the title for a control laid over the row, such as a smart set's bolt.
    var leadingInset: CGFloat = 0
    var countedStyles = false
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if leadingInset > 0 { Color.clear.frame(width: leadingInset - 8, height: 1) }
                Text(title).font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .lineLimit(1).truncationMode(.tail)
                    .foregroundStyle(secondary && !selected ? LibraryTheme.secondary(scheme) : LibraryTheme.ink(scheme))
                Spacer(minLength: 6)
                if let count {
                Text(count, format: .number)
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundStyle(selected ? LibraryTheme.ink(scheme) : LibraryTheme.secondary(scheme))
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(alignment: .leading) {
                // The fill runs out to the window edge, where a coral drop springs out to mark the group.
                // The drop's shape also marks the selection without relying on colour (WCAG 1.4.1).
                ZStack(alignment: .leading) {
                    UnevenRoundedRectangle(bottomTrailingRadius: 9, topTrailingRadius: 9, style: .continuous)
                        .fill(selected ? LibraryTheme.card(scheme) : hovering ? LibraryTheme.card(scheme).opacity(0.5) : .clear)
                    // The deep coral in light mode: Coral Glow is only 2.5 : 1 on the row (WCAG 1.4.11 needs 3 : 1).
                    if selected {
                        SelectionDrop(color: LibraryTheme.accent(scheme))
                            // Leaving, the free ball shrinks into its own centre and fades.
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.2, anchor: UnitPoint(x: 12.0 / 22, y: 0.5))))
                    }
                }
                .padding(.leading, -14)
            }
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.18), value: selected)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(Text(verbatim: count.map { "\(title), \(countedStyles ? Plural.styles($0) : Plural.families($0))" } ?? title))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct TagPill: View {
    let title: String
    let selected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .lineLimit(1)
                .padding(.horizontal, 11)
                .frame(height: 26)
                .foregroundStyle(selected ? LibraryTheme.onAccent(scheme) : LibraryTheme.ink(scheme))
                .background(selected ? LibraryTheme.accent(scheme) : .clear, in: Capsule())
                .overlay { Capsule().strokeBorder(selected ? .clear : LibraryTheme.control(scheme)) }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct FilterChip: View {
    let icon: String
    let title: String
    let remove: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 6) {
            LibraryIcon(name: icon, size: 11)
            Text(title).lineLimit(1)
            Button(action: remove) { LibraryIcon(name: "x", size: 10).modifier(MinimumTarget()) }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Odebrat filtr \(title)", comment: "VoiceOver label of the x on a filter chip. %@ is the filter"))
        }
        .font(.system(size: 11.5, weight: .medium))
        .padding(.horizontal, 11)
        .frame(height: 26)
        .overlay { Capsule().strokeBorder(LibraryTheme.control(scheme)) }
    }
}

/// The preview size slider, in the look every slider shares. VoiceOver and the keyboard get a system slider underneath.
struct RoundSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    private let knob = SliderLook.knob
    @State private var dragging = false

    var body: some View {
        GeometryReader { proxy in
            let usable = max(1, proxy.size.width - knob)
            let clamped = value.isFinite ? min(range.upperBound, max(range.lowerBound, value)) : range.lowerBound
            let x = CGFloat((clamped - range.lowerBound) / (range.upperBound - range.lowerBound)) * usable
            ZStack(alignment: .leading) {
                SliderLook.Track().padding(.horizontal, knob / 2)
                SliderLook.Fill(width: x).offset(x: knob / 2)
                SliderLook.Knob(dragging: dragging).offset(x: x)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    dragging = true
                    let fraction = min(1, max(0, (drag.location.x - knob / 2) / usable))
                    value = (range.lowerBound + Double(fraction) * (range.upperBound - range.lowerBound)).rounded()
                }
                .onEnded { _ in dragging = false })
        }
        .frame(height: 22)
        .accessibilityRepresentation { Slider(value: $value, in: range, step: 1) }
    }
}

/// The preview size as an editable number: type a value and press Return, or use ↑ ↓ to step by one point.
struct SizeField: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    @State private var text = ""
    @FocusState private var focused: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        TextField(text: $text) { Text(verbatim: "") }
            .textFieldStyle(.plain)
            .font(.system(size: 12).monospacedDigit())
            .multilineTextAlignment(.trailing)
            .frame(width: 30)
            .padding(.horizontal, 5)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(focused ? LibraryTheme.accent(scheme) : LibraryTheme.rule(scheme), lineWidth: 1))
            .focused($focused)
            .onAppear { text = Self.format(value) }
            .onChange(of: value) { if !focused { text = Self.format(value) } }
            .onChange(of: focused) { if !focused { commit() } }
            .onSubmit { commit() }
            .onKeyPress(.upArrow) { step(1) }
            .onKeyPress(.downArrow) { step(-1) }
            .accessibilityLabel(String(localized: "Velikost náhledu v bodech", comment: "VoiceOver label of the editable preview size field"))
    }

    private func step(_ delta: Double) -> KeyPress.Result {
        value = min(range.upperBound, max(range.lowerBound, (Double(text) ?? value) + delta))
        text = Self.format(value)
        return .handled
    }

    private func commit() {
        let typed = Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
        if let typed, typed.isFinite { value = min(range.upperBound, max(range.lowerBound, typed.rounded())) }
        text = Self.format(value)
    }

    private static func format(_ value: Double) -> String { value.isFinite ? String(Int(value.rounded())) : "72" }
}

/// What the main window offers its menus: the menu bar finds it through the focused scene.
struct LibraryCommands {
    var workspace: Binding<Workspace>
    var previewSize: Binding<Double>
    var negative: Bool
    var comparison: Binding<Bool>
    var toggleNegative: () -> Void
    var find: () -> Void
}

struct LibraryCommandsKey: FocusedValueKey { typealias Value = LibraryCommands }

extension FocusedValues {
    var libraryCommands: LibraryCommands? {
        get { self[LibraryCommandsKey.self] }
        set { self[LibraryCommandsKey.self] = newValue }
    }
}
