import CoreText
import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    struct SearchRequest: Equatable {
        let name: String
        let tag: String?
        let glyphs: GlyphQuery?
        let revision: Int
        let system: Bool
    }

    struct SpecimenSelection {
        let family: LibraryFamily
        let entryID: String
        let axes: AxisValues
    }

    enum Panel {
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

    enum FamilyLayout: String, CaseIterable {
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
    @Environment(\.colorScheme) var colorScheme
    @State var targeted = false
    @State var showsSystem = false
    @State var panel: Panel?
    @State var specimen: SpecimenSelection?
    @State var selectedFaces: [String: String] = [:]
    /// Cards whose preview differs from `allNegative`: N flips single cards, the header switch sets every card.
    @State var negativeFamilies: Set<String> = []
    @State var allNegative = false
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State var expandedFamilies: Set<String> = []
    @AppStorage("FamilyLayout") var familyLayout = FamilyLayout.rows
    @State var familyGridWidth: CGFloat = 0
    /// The width of the list and the family detail together.
    @State var workspaceWidth: CGFloat = 0
    @State var familyInspectorTab = CardTab.styles
    @State var typeSettings: [String: TypeSettings] = [:]
    @State var headerHeight: CGFloat = 150
    @State var nameQuery = ""
    @State var characterQuery = ""
    /// OpenType feature tags separated by spaces.
    @State var featureTag = ""
    /// One of the features is enough, instead of all.
    @State var featureAny = false
    @State var featureSample = ""
    @State var language: LatinLanguage?
    @State var tag: String?
    /// Chosen typeface groups; a family in any of them shows. Empty shows every group.
    @State var categories: Set<FontCategory> = []
    /// The group a Shift-click range starts from: the last one clicked without Shift.
    @State var categoryAnchor: FontCategory?
    /// Foundry filter; "" stands for families that name none.
    @State var foundry: String?
    @State var advancedResult: (request: SearchRequest, ids: GlyphMatches)?
    /// The smart set last opened; its row stays marked while the filters are changed, so they can be saved back.
    @State var smartSet: SmartSet.ID?
    /// The filters a typography article set, while they are unchanged; the banner above the list belongs to them.
    @State var guideRules: SmartSet?
    @State var guideTitle = ""
    @State var naming: SetNaming?
    let sets = SmartSets.shared
    let projects = ProjectFontFolders.shared
    @State var projectID: UUID?
    @State var projectNaming: ProjectFontFolder?

    var activeProject: ProjectFontFolder? {
        projects.all.first { $0.id == projectID }
    }

    enum SetNaming: Identifiable {
        case new(SmartSet), rename(SmartSet)
        var id: UUID { switch self { case .new(let set), .rename(let set): set.id } }
    }
    @AppStorage("PreviewText") var previewText = ""
    @AppStorage("PreviewSize") var previewSize = 72.0
    /// Language the preview text is set in; empty means detected from the text.
    @AppStorage("PreviewLanguage") var previewLanguage = ""
    @AppStorage(TestStrings.key) var sampleGroups = ""
    @AppStorage(SampleText.overridesKey) var languageSamples = ""
    @AppStorage("SettingsTab") var settingsTab = SettingsView.Tab.general
    @Environment(\.openSettings) var openSettings
    @AppStorage("ComparisonText") var comparisonText = ""
    @AppStorage("ComparisonInk") var comparisonInk = ""
    @AppStorage("ComparisonPaper") var comparisonPaper = ""
    @AppStorage("ComparisonHeight") var comparisonHeight = 280.0
    @State var resizeStart: Double?
    @State var resizeCursor = false
    @State var mainHeight: CGFloat = 700
    /// Selected cards, by family name. One is the anchor for arrow keys and shift-click ranges.
    @State var selection: Set<String> = []
    @State var selectionAnchor: String?
    @State var board = ComparisonBoard()
    struct RemovalRequest: Identifiable {
        let id = UUID()
        let records: [FontRecord]
    }
    @State var pendingRemoval: RemovalRequest?
    @State var lastRemoval: LibraryModel.RemovedFonts?
    @State var restoredFonts = false
    @State var showsShapeControls = false
    @State var removalError: String?
    @State var showsComparison = false
    @State var workspace = Workspace.fonts
    /// The family whose look-alikes the list shows, closest first; nil for the normal list.
    @State var similarTo: String?
    @State var shape = ShapeFilter()
    /// Library families by how much of them is on in macOS; empty shows all.
    @State var activationFilter: Set<ActivationFilter> = []
    /// The starting font of Pairing Studio, kept between launches ("" for none).
    @AppStorage("PairingAnchor") var pairingAnchorName = ""
    var pairingAnchor: Binding<String?> {
        Binding(get: { pairingAnchorName.isEmpty ? nil : pairingAnchorName }, set: { pairingAnchorName = $0 ?? "" })
    }
    @Environment(\.openWindow) var openWindow
    @FocusState var listFocused: Bool
    /// The focus ring shows only once the keyboard moves through the cards; a click selects without it.
    @State var keyboardDriven = false
    /// The card the open detail moved to on the first click of a double click, which must not close it again.
    @State var panelFollowedClick: String?
    @FocusState var searchFocused: Bool
    /// Where a ⇧↑ / ⇧↓ run began; a plain move or click starts afresh.
    @State var extendOrigin: String?

    /// Changes whenever the source of the list does; a project draws from both.
    var listRevision: Int {
        if showsSystem { return model.systemRevision }
        if activeProject != nil { return model.libraryRevision &+ model.systemRevision }
        return model.libraryRevision
    }

    /// What a glyph search looks through: the source on show, plus a project's macOS fonts.
    func searchEntries(_ current: SearchRequest) -> [FontSearchEntry] {
        var families: [LibraryFamily] = model.families(matching: current.name, tag: current.tag, system: current.system)
        if let project = activeProject { families += model.projectFamilies(project) }
        var seen: Set<String> = []
        var entries: [FontSearchEntry] = []
        for family in families {
            for entry in family.entries where seen.insert(entry.id).inserted { entries.append(entry.searchEntry) }
        }
        return entries
    }

    var request: SearchRequest {
        SearchRequest(name: nameQuery, tag: showsSystem ? nil : tag,
                      glyphs: GlyphQuery(characters: characterQuery, feature: featureTag, anyFeature: featureAny, sample: featureSample, language: language),
                      revision: listRevision, system: showsSystem)
    }

    /// The search on show, as a smart set would keep it.
    var currentRules: SmartSet {
        SmartSet(name: "", system: showsSystem, query: nameQuery, tag: showsSystem ? nil : tag, categories: categories.isEmpty ? nil : categories, foundry: openFoundry,
                 characters: characterQuery, feature: featureTag, featureAny: featureAny, featureSample: featureSample, language: language?.id,
                 shape: shape.isEmpty ? nil : shape, activation: showsSystem || activationFilter.isEmpty ? nil : activationFilter)
    }

    var activeSet: SmartSet? { smartSet.flatMap { id in sets.all.first { $0.id == id } } }

    /// The opened set, while the filters still match it.
    var shownSet: SmartSet? { activeSet.flatMap { $0.sameRules(as: currentRules) ? $0 : nil } }

    func open(_ set: SmartSet) {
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
    func applyGuide(_ action: GuideAction, article: String) {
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

    var filtersOpen: Bool { if case .filters = panel { true } else { false } }

    struct ShapeNeed: Equatable { let active: Bool; let revision: Int }

    var activeFilters: Int {
        [language != nil, !characterQuery.isEmpty, !featureTag.isEmpty, !showsSystem && !activationFilter.isEmpty].filter { $0 }.count + shape.activeAxes.count
    }

    /// The stored preview size, kept finite and within the slider's range.
    var size: Double { previewSize.isFinite ? min(160, max(24, previewSize)) : 72 }

    var currentFamilies: [LibraryFamily] {
        if let project = activeProject { return model.projectFamilies(project) }
        return showsSystem ? model.systemFamilies : model.families
    }
    func projectFontMenu(_ entry: LibraryFamily.Entry, family: LibraryFamily, in families: [LibraryFamily]) -> ProjectFontMenu {
        let ids = projectSelection(in: families, including: entry)
        return ProjectFontMenu(folders: projects.all, entry: entry, currentFolder: projectID,
                               add: { projects.add(projectIDs(ids), to: $0) },
                               save: { projectNaming = ProjectFontFolder(name: "", entries: projectIDs(ids)) },
                               remove: { if let projectID { projects.remove(ids, from: projectID) } },
                               removeFamily: family.entries.count > 1 ? removalFromProject(family) : nil)
    }

    var gridColumnCount: Int { Self.columns(in: familyGridWidth) }

    static func columns(in width: CGFloat) -> Int { max(1, Int((width - 48 + 12) / (252 + 12))) }

    /// The family detail takes a third of the workspace, or half once the workspace alone holds four columns
    /// of cards, so the detail has room for its type and the grid keeps at least two columns.
    var familyPanelWidth: CGFloat {
        let share: CGFloat = Self.columns(in: workspaceWidth) >= 4 ? 1 / 2 : 1 / 3
        return max(LibraryTheme.inspectorWidth, (workspaceWidth * share).rounded())
    }
    var ink: Color { LibraryTheme.ink(colorScheme) }
    var secondary: Color { LibraryTheme.secondary(colorScheme) }
    var accent: Color { LibraryTheme.accent(colorScheme) }

    @Binding var showsTour: Bool
    var didFinishTour: () -> Void
    @State var tourStep = TourStep.sources

    func finishTour() {
        showsTour = false
        didFinishTour()
    }

    func moveTour(_ offset: Int) {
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
            model.fontsChanged(system: showsSystem)
        }
        .onReceive(DistributedNotificationCenter.default().publisher(for: Notification.Name(kCTFontManagerRegisteredFontsChangedNotification as String))) { _ in
            model.fontsChanged(system: showsSystem)
        }
        .task(id: request) {
            let current = request
            guard let query = current.glyphs, !query.isEmpty else { return }
            do { try await Task.sleep(for: .milliseconds(130)) }
            catch { return }
            let entries: [FontSearchEntry] = searchEntries(current)
            let ids = await model.fontSearch.matches(query, in: entries)
            if !Task.isCancelled { advancedResult = (current, GlyphMatches(ids)) }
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

    // MARK: Main column

    /// Follows the comparison card by identity, so removing or reordering cards never writes into another one.
    func axisValues(of id: UUID) -> Binding<AxisValues> {
        Binding(
            get: { board.candidates.first { $0.id == id }?.axes ?? [:] },
            set: { value in
                guard let index = board.candidates.firstIndex(where: { $0.id == id }) else { return }
                board.candidates[index].axes = value
            })
    }

    var main: some View {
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

    func languageName(_ code: String) -> String {
        Locale.current.localizedString(forIdentifier: code)?.localizedCapitalized ?? code
    }

    /// Foundries of the current source, largest first; families naming none come last.
    var foundryFolders: [FoundryFolder] {
        Dictionary(grouping: currentFamilies.map(\.name), by: { model.foundries[$0] ?? "" })
            .map { FoundryFolder(name: $0.key, families: $0.value) }
            .sorted { a, b in
                if a.name.isEmpty != b.name.isEmpty { return b.name.isEmpty }
                return a.families.count != b.families.count ? a.families.count > b.families.count
                    : a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
    }

    var openFoundry: String? { workspace == .foundries ? foundry : nil }

    var title: String {
        similarTo == nil ? sourceTitle : String(localized: "Podobná písma", comment: "Page title of the list of families that look like a chosen one")
    }

    /// What the list shows apart from look-alikes, and where their breadcrumb leads back to.
    var sourceTitle: String {
        if let project = activeProject { return project.name }
        if let openFoundry { return FoundryBrowser.title(openFoundry) }
        if let shownSet { return shownSet.name }
        if showsSystem { return String(localized: "Aktivní v macOS", comment: "Source in the sidebar and page title: fonts currently active in macOS") }
        return tag ?? String(localized: "Knihovna", comment: "Source in the sidebar and page title: the Glyfontix font library")
    }

    var subtitle: String? {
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
    var narrowed: Bool {
        !nameQuery.trimmingCharacters(in: .whitespaces).isEmpty || !categories.isEmpty || (!showsSystem && tag != nil) || activeFilters > 0
    }

    /// The families the list shows; nil while the glyph search runs or a filter value is invalid.
    var filteredFamilies: [LibraryFamily]? {
        let current = request
        guard let glyphs = current.glyphs else { return nil }
        if !glyphs.isEmpty, advancedResult?.request != current { return nil }
        let matched = glyphs.isEmpty ? nil : advancedResult?.ids
        let foundry = openFoundry
        if let project = activeProject {
            return model.families(in: project, matching: current.name, tag: current.tag, categories: categories, foundry: foundry,
                                  glyphMatches: matched, shape: shape, activation: activationFilter)
        }
        return model.families(matching: current.name, tag: current.tag, categories: categories, foundry: foundry,
                              glyphMatches: matched, shape: shape, activation: activationFilter, system: current.system)
    }

    func selectionKey(for name: String) -> String { "\(showsSystem)|\(name)" }

    func faceSelection(for family: LibraryFamily) -> Binding<String> {
        let key = selectionKey(for: family.name)
        return Binding(get: { currentEntry(of: family)?.id ?? "" }, set: { selectedFaces[key] = $0 })
    }

    func typeSettingsBinding(for key: String) -> Binding<TypeSettings> {
        Binding(get: { typeSettings[key] ?? TypeSettings() }, set: { typeSettings[key] = $0.isDefault ? nil : $0 })
    }

    func toggleFamilyInspector(_ name: String) {
        if panel?.familyName == name {
            panel = nil
        } else {
            panel = .family(name)
            familyInspectorTab = .styles
        }
    }

    /// Lists the families that look most like this one; the search box is cleared, since it would hide them.
    func findSimilar(_ name: String) {
        nameQuery = ""
        similarTo = name
        selection = [name]
        selectionAnchor = name
        listFocused = true
    }

    func currentEntry(of family: LibraryFamily) -> LibraryFamily.Entry? {
        let id = selectedFaces[selectionKey(for: family.name)]
        return family.entries.first { $0.id == id } ?? family.entries.first
    }

    func requestRemoval(_ entries: [LibraryFamily.Entry]) {
        guard !model.busy else { return }
        var seen = Set<String>()
        let records = entries.compactMap(model.managedRecord(for:)).filter { seen.insert($0.id).inserted }
        if !records.isEmpty { pendingRemoval = RemovalRequest(records: records) }
    }

    func removalConfirmation(_ records: [FontRecord]) -> some View {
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
                                Text(verbatim: "\(face.family) · \(face.style)").foregroundStyle(.secondary)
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

    func removeManagedFonts(_ records: [FontRecord]) async {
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

    func undoRemoval(_ removal: LibraryModel.RemovedFonts) async {
        do {
            let issues = try await model.restoreCopies(removal)
            lastRemoval = nil
            restoredFonts = true
            if !issues.isEmpty { removalError = issues.joined(separator: "\n") }
        } catch { removalError = error.localizedDescription }
    }

    func openSpecimen(for family: LibraryFamily) {
        guard let entry = currentEntry(of: family) else { return }
        if panel?.familyName != nil { panel = nil }
        let wholeFamily = currentFamilies.first { $0.name == family.name } ?? family
        specimen = SpecimenSelection(family: wholeFamily, entryID: entry.id,
                                     axes: typeSettings[selectionKey(for: family.name)]?.axes ?? [:])
        panel = nil
    }

    // MARK: Drag and drop

    /// Dragging a selected card carries the whole selection; any other card goes alone.
    func dragPayload(for family: LibraryFamily, in families: [LibraryFamily]) -> ComparisonDrag {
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

    func dragTitle(for family: LibraryFamily) -> String {
        let count = selection.contains(family.name) ? max(1, selection.count) : 1
        return count > 1 ? "\(family.name)  +\(count - 1)" : family.name
    }

    func droppedFamilies(_ items: [ComparisonDrag], libraryOnly: Bool) -> [String] {
        var names: [String] = []
        for id in items.flatMap(\.entryIDs) {
            guard let found = model.lookup(entryID: id), !libraryOnly || found.entry.file != nil,
                  !names.contains(found.family.name) else { continue }
            names.append(found.family.name)
        }
        return names
    }

    /// Tags exist only for library families; active macOS fonts are skipped.
    func assignTag(_ tag: String, _ items: [ComparisonDrag]) -> Bool {
        let names = droppedFamilies(items, libraryOnly: true)
        guard !names.isEmpty else { return false }
        Task { for name in names { _ = await model.setTag(tag, on: name, assigned: true) } }
        return true
    }

    func assignCategory(_ category: FontCategory, _ items: [ComparisonDrag]) -> Bool {
        let names = droppedFamilies(items, libraryOnly: false)
        guard !names.isEmpty else { return false }
        Task { for name in names { await model.setCategory(category, for: name) } }
        return true
    }

    // MARK: Comparison

    var comparisonPalette: SpecimenPalette {
        SpecimenPalette.preview(ink: comparisonInk, paper: comparisonPaper, dark: colorScheme == .dark)
    }

    /// The shelf keeps at least 180 pt and leaves room for the header and a card above it.
    var comparisonLimits: ClosedRange<Double> { 180...max(180, Double(mainHeight) - 300) }

    var comparisonShelf: some View {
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

    func compare(_ families: [LibraryFamily]) {
        for family in families {
            let axes = typeSettings[selectionKey(for: family.name)]?.axes ?? [:]
            guard let entry = currentEntry(of: family), !board.candidates.contains(where: { $0.entry.id == entry.id && $0.axes == axes }) else { continue }
            board.add(entry, axes: axes)
        }
        showsComparison = true
    }

    /// Cards from the list are added; cards already on the shelf are moved.
    func addToComparison(_ items: [ComparisonDrag], before target: UUID?) -> Bool {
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

    func notice(_ title: String, subtitle: String? = nil, icon: String) -> some View {
        VStack(spacing: 10) {
            LibraryIcon(name: icon, size: 28).foregroundStyle(secondary)
            Text(title).font(LibraryTheme.heading(size: 20))
            if let subtitle { Text(subtitle).font(.callout).foregroundStyle(secondary).frame(maxWidth: 380) }
        }.multilineTextAlignment(.center).padding(24)
    }

    var dropTarget: some View {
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
    @ViewBuilder func inspector(_ panel: Panel) -> some View {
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

    func inspectorBody(_ panel: Panel) -> some View {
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

    @ViewBuilder func familyInspector(_ name: String) -> some View {
        let filtered = similarTo == nil ? filteredFamilies?.first(where: { $0.name == name }) : nil
        if let family = filtered ?? currentFamilies.first(where: { $0.name == name }), let entry = currentEntry(of: family) {
            let sample = String(previewText.prefix(300))
            FamilyCardDetails(family: family, entry: entry, text: sample,
                              language: previewLanguage.isEmpty ? TextLanguage.detect(sample) : previewLanguage,
                              color: LibraryTheme.inkColor(colorScheme), size: max(24, min(44, (size * 0.6).rounded())),
                              secondaryOpacity: LibraryTheme.secondaryOpacity(colorScheme), category: model.category(of: name), inInspector: true,
                              selectedID: faceSelection(for: family), tab: $familyInspectorTab,
                              settings: typeSettingsBinding(for: selectionKey(for: name)))
        }
    }

    func panelContent(_ panel: Panel) -> some View {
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
    func dismissCleanReport() async {
        guard let report = model.report, report.issues.isEmpty, !report.cancelled,
              !NSWorkspace.shared.isVoiceOverEnabled else { return }
        do { try await Task.sleep(for: .seconds(6)) } catch { return }
        model.clearReport()
    }

    @ViewBuilder var statusBar: some View {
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

    func footer<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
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
