import CoreText
import SwiftUI

/// The two ways to browse families, stored under the same key as the library's so the choice carries over.
private enum DiscoverLayout: String, CaseIterable {
    case rows, cards

    var title: String {
        switch self {
        case .rows: String(localized: "Řádky", comment: "Font library layout: rows")
        case .cards: String(localized: "Karty", comment: "Font library layout: grid of cards")
        }
    }

    var icon: String { self == .rows ? "list.bullet" : "square.grid.2x2" }
}

/// Google Fonts: the catalogue browsed the way the library is: the same header, search and preview text,
/// rows or cards, preview size and filter panel, and each family one click from the library.
/// Nothing is requested from Google until the user turns it on.
struct DiscoverView: View {
    let model: LibraryModel
    @Binding var workspace: Workspace
    @AppStorage(GoogleFontsCatalog.enabledKey) private var enabled = false
    /// Its own text, never the library's: whatever is typed here is sent to Google as a character set.
    @AppStorage("DiscoverPreviewText") private var previewText = ""
    @AppStorage("PreviewSize") private var previewSize = 72.0
    @AppStorage("FamilyLayout") private var layout = DiscoverLayout.rows
    @AppStorage("DiscoverSort") private var sort = GoogleSort.popular
    @AppStorage("DiscoverLatinExtended") private var latinExtendedOnly = true
    @AppStorage("DiscoverVariable") private var variableOnly = false
    @State private var category: GoogleCategory?
    @State private var query = ""
    @State private var showsFilters = false
    @State private var expanded: Set<String> = []
    @State private var selectedFamily: String?
    @State private var headerHeight: CGFloat = 0
    @State private var gridWidth: CGFloat = 0
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let catalog = GoogleFontsCatalog.shared

    private var secondary: Color { LibraryTheme.secondary(scheme) }
    private var ink: Color { LibraryTheme.ink(scheme) }

    /// The stored preview size, kept finite and within the slider's range.
    private var size: Double { previewSize.isFinite ? min(160, max(24, previewSize)) : 72 }
    private var columns: Int { max(1, Int((gridWidth - 48 + 12) / (252 + 12))) }

    private var activeFilters: Int {
        [category != nil, latinExtendedOnly, variableOnly].filter { $0 }.count
    }

    private var shown: [GoogleFamily] {
        let terms = query.searchKey.split(whereSeparator: \.isWhitespace)
        let filtered = catalog.families.filter { family in
            if let category, family.category != category { return false }
            if latinExtendedOnly, !family.hasLatinExtended { return false }
            if variableOnly, !family.isVariable { return false }
            guard !terms.isEmpty else { return true }
            let text = ([family.name] + family.designers).joined(separator: " ").searchKey
            return terms.allSatisfy { text.contains($0) }
        }
        switch sort {
        case .popular: return filtered.sorted { $0.popularity < $1.popularity }
        case .trending: return filtered.sorted { $0.trending < $1.trending }
        case .newest: return filtered.sorted { $0.added != $1.added ? $0.added > $1.added : $0.popularity < $1.popularity }
        case .name: return filtered.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    /// Families already in the library, or active in macOS, by name.
    private var owned: Set<String> {
        Set(model.families.map(\.name)).union(model.systemFamilies.map(\.name))
    }

    /// Where a catalog family stands in macOS: its library copy can be switched, a system font only shown.
    private func activation(of name: String, library: [String: LibraryFamily], system: Set<String>) -> DiscoverCard.Activation {
        if let family = library[name], let state = model.activation(of: family) {
            return .library(state: state, busy: model.activating.contains(name)) { Task { await model.setActive(family, state.turnsOn) } }
        }
        return system.contains(name) ? .system : .absent
    }

    var body: some View {
        // The header floats over the list, so cards scroll underneath its satin glass, as in the library.
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaPadding(.top, headerHeight)
            .overlay(alignment: .top) {
                header.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
            }
            .overlay(alignment: .trailing) {
                if showsFilters, enabled {
                    filterPanel.transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.18), value: showsFilters)
            .foregroundStyle(ink)
            .task(id: enabled) { if enabled { await catalog.load() } }
            .alert(String(localized: "Písmo se nepodařilo přidat", comment: "Alert title when adding a Google Fonts family failed"),
                   isPresented: Binding(get: { catalog.addError != nil }, set: { if !$0 { catalog.clearAddError() } })) {
                Button(String(localized: "OK", comment: "Closes an alert")) { catalog.clearAddError() }
            } message: {
                Text(catalog.addError ?? "")
            }
    }

    // MARK: Header

    private var titleText: some View {
        Text(verbatim: "Google Fonts").font(LibraryTheme.heading(size: 32)).accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var countsText: some View {
        if enabled, !catalog.families.isEmpty {
            Text(Plural.families(shown.count))
                .font(LibraryTheme.heading(size: 22)).foregroundStyle(secondary).monospacedDigit()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            WorkspaceTabs(selection: $workspace)
            HStack(spacing: 16) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 14) { titleText; countsText }
                    VStack(alignment: .leading, spacing: 2) { titleText; countsText }
                }
                Spacer(minLength: 0)
                if enabled { layoutPicker }
            }
            .lineLimit(1)
            if enabled {
                toolbar
                secondaryBar
            }
        }
        .padding(.horizontal, 32)
        .padding(.top, 40)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { FrostedSurface(opacity: 0.38) }
    }

    private var layoutPicker: some View {
        HStack(spacing: 2) {
            ForEach(DiscoverLayout.allCases, id: \.self) { option in
                let selected = layout == option
                Button { layout = option } label: {
                    Image(systemName: option.icon)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(selected ? ink : secondary)
                        .frame(width: 30, height: 26)
                        .background(selected ? ink.opacity(0.10) : .clear, in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(option.title)
                .accessibilityLabel(option.title)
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
                TextField(text: $query) { Text(String(localized: "Hledat rodinu nebo autora", comment: "Placeholder of the search field in Discover")) }
                    .textFieldStyle(.plain)
                    .accessibilityLabel(String(localized: "Hledat rodinu nebo autora", comment: "Placeholder of the search field in Discover"))
                if !query.isEmpty {
                    Button { query = "" } label: { LibraryIcon(name: "x", size: 12).modifier(MinimumTarget()) }
                        .buttonStyle(.plain).accessibilityLabel(String(localized: "Vymazat hledání", comment: "VoiceOver label of the clear search button"))
                }
            }
            .modifier(WorkspaceField())
            .frame(width: 240)

            HStack(spacing: 8) {
                LibraryIcon(name: "type", size: 14).foregroundStyle(secondary)
                TextField(String(localized: "Vlastní text náhledu", comment: "Placeholder and VoiceOver label of the custom preview text field"), text: $previewText)
                    .textFieldStyle(.plain)
                if !previewText.isEmpty {
                    Button { previewText = "" } label: { LibraryIcon(name: "x", size: 12).modifier(MinimumTarget()) }
                        .buttonStyle(.plain).accessibilityLabel(String(localized: "Obnovit výchozí text náhledu", comment: "VoiceOver label of the button that clears the custom preview text"))
                }
            }
            .modifier(WorkspaceField())
            .frame(minWidth: 160)

            Button { showsFilters.toggle() } label: {
                HStack(spacing: 7) {
                    LibraryIcon(name: "list-filter", size: 14)
                    Text(String(localized: "Filtry", comment: "Title of the filters panel and the toolbar button that opens it"))
                    if activeFilters > 0 {
                        Text(verbatim: "\(activeFilters)")
                            .font(.system(size: 10, weight: .bold).monospacedDigit())
                            .foregroundStyle(LibraryTheme.onAccent(scheme))
                            .frame(minWidth: 17, minHeight: 17)
                            .background(LibraryTheme.accent(scheme), in: Circle())
                    }
                }
            }
            .buttonStyle(WorkspaceButtonStyle())

            Button { Task { await catalog.load(force: true) } } label: {
                LibraryIcon(name: "refresh-cw", size: 14).modifier(MinimumTarget())
            }
            .buttonStyle(.plain)
            .foregroundStyle(secondary)
            .disabled(catalog.refreshing)
            .help(catalog.updated.map { String(localized: "Obnovit katalog (naposledy \($0.formatted(.relative(presentation: .named))))", comment: "Tooltip of the button that reloads the Google Fonts catalogue. %@ says when it was last loaded, such as 2 hours ago") }
                  ?? String(localized: "Obnovit katalog", comment: "Tooltip of the button that reloads the Google Fonts catalogue"))
            .accessibilityLabel(String(localized: "Obnovit katalog", comment: "Tooltip of the button that reloads the Google Fonts catalogue"))
        }
    }

    private var secondaryBar: some View {
        HStack(spacing: 10) {
            filterChips
            Spacer(minLength: 8)
            sizeControl
        }
    }

    private var filterChips: some View {
        HStack(spacing: 6) {
            if let category { FilterChip(icon: "shapes", title: category.title) { self.category = nil } }
            if latinExtendedOnly {
                FilterChip(icon: "type", title: String(localized: "Středoevropská latinka", comment: "Active filter chip in Google Fonts: families with the latin-ext subset, which covers Czech and Slovak")) { latinExtendedOnly = false }
            }
            if variableOnly {
                FilterChip(icon: "sliders-horizontal", title: String(localized: "Variabilní", comment: "Active filter chip in Google Fonts: only variable fonts")) { variableOnly = false }
            }
        }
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

    // MARK: Filter panel

    /// The same floating panel the library's filters open in.
    private var filterPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    SectionLabel(String(localized: "Zúžit výběr", comment: "Small uppercase label above the Filters panel title"))
                    Text(String(localized: "Filtry", comment: "Title of the filters panel and the toolbar button that opens it"))
                        .font(LibraryTheme.heading(size: 20)).accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 12)
                Button { showsFilters = false } label: { IconLabel(icon: "x", title: String(localized: "Zavřít", comment: "Button that closes the side panel"), size: 12) }
                    .buttonStyle(WorkspaceButtonStyle(compact: true))
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 16)
            Hairline()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    section(String(localized: "Skupina", comment: "Discover filter menu section: typeface group")) {
                        VStack(spacing: 1) {
                            OptionRow(title: String(localized: "Všechny skupiny", comment: "Discover filter: no typeface group filter"), selected: category == nil) { category = nil }
                            ForEach(GoogleCategory.allCases, id: \.self) { value in
                                OptionRow(title: value.title, selected: category == value) { category = value }
                            }
                        }
                    }
                    section(String(localized: "Pokrytí a stavba", comment: "Google Fonts filter section: language coverage and variable fonts")) {
                        VStack(spacing: 1) {
                            OptionRow(title: String(localized: "Jen se středoevropskou latinkou", comment: "Discover filter: only families with the latin-ext subset, which covers Czech and Slovak"), selected: latinExtendedOnly) { latinExtendedOnly.toggle() }
                            Text(String(localized: "Značka pochází od Googlu. Některým takovým písmům přesto chybějí česká písmena, ukázka je pak vypíše.", comment: "Google Fonts filter: note under the Central European Latin option, whose mark comes from Google"))
                                .font(.system(size: 11)).foregroundStyle(LibraryTheme.secondary(scheme))
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 10).padding(.bottom, 4)
                            OptionRow(title: String(localized: "Jen variabilní písma", comment: "Discover filter: only variable fonts"), selected: variableOnly) { variableOnly.toggle() }
                        }
                    }
                    section(String(localized: "Řazení", comment: "Discover sort menu title")) {
                        VStack(spacing: 1) {
                            ForEach(GoogleSort.allCases) { option in
                                OptionRow(title: option.title, selected: sort == option) { sort = option }
                            }
                        }
                    }
                    Hairline()
                    Button {
                        category = nil; latinExtendedOnly = false; variableOnly = false; sort = .popular
                    } label: { IconLabel(icon: "x", title: String(localized: "Vymazat filtry", comment: "Button that resets all filters"), size: 12) }
                    .buttonStyle(WorkspaceButtonStyle())
                }
                .padding(.horizontal, 22).padding(.vertical, 18)
            }
        }
        .frame(width: LibraryTheme.inspectorWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .background { FrostedSurface(opacity: 0.3) }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(scheme == .dark ? 0.08 : 0.6)).allowsHitTesting(false)
        }
        .shadow(color: .black.opacity(0.12), radius: 24, y: 10)
        .padding(.top, 38)
        .padding([.bottom, .trailing], 12)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title)
            content()
        }
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        if !enabled {
            consent
        } else {
            switch catalog.state {
            case .idle, .loading:
                ProgressView(String(localized: "Načítám katalog Google Fonts…", comment: "Progress while the Google Fonts catalogue loads")).controlSize(.small)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed(let reason):
                VStack(spacing: 12) {
                    LibraryIcon(name: "triangle-alert", size: 22).foregroundStyle(secondary)
                    Text(String(localized: "Katalog se nepodařilo načíst", comment: "Discover: the Google Fonts catalogue could not be loaded")).font(.system(size: 15, weight: .semibold))
                    Text(reason).font(.system(size: 12.5)).foregroundStyle(secondary).multilineTextAlignment(.center).frame(maxWidth: 380)
                    Button(String(localized: "Zkusit znovu", comment: "Button that retries loading")) { Task { await catalog.load(force: true) } }
                        .buttonStyle(WorkspaceButtonStyle())
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .ready:
                list
            }
        }
    }

    @ViewBuilder private var list: some View {
        let families = shown
        if families.isEmpty {
            VStack(spacing: 10) {
                LibraryIcon(name: "search", size: 22).foregroundStyle(secondary)
                Text(String(localized: "Žádná odpovídající písma", comment: "Empty state when no font matches")).font(.system(size: 15, weight: .semibold))
                Text(String(localized: "Upravte hledání nebo vypněte některý z filtrů.", comment: "Hint when no font matches")).font(.system(size: 12.5)).foregroundStyle(secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let owned = owned
            let library = Dictionary(model.families.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
            let system = Set(model.systemFamilies.map(\.name))
            let custom = String(previewText.prefix(300))
            let customLanguage = TextLanguage.detect(custom)
            let grid = layout == .cards
            ScrollView {
                let cards = ForEach(families) { family in
                    let sample = custom.isEmpty ? Self.sample(for: family) : (text: custom, language: customLanguage)
                    DiscoverCard(family: family, text: sample.text, language: sample.language, size: CGFloat(size), grid: grid,
                                 owned: owned.contains(family.name), adding: catalog.adding.contains(family.name),
                                 activation: activation(of: family.name, library: library, system: system),
                                 busy: model.busy,
                                 selected: Binding(get: { selectedFamily == family.name },
                                                   set: { selectedFamily = $0 ? family.name : nil }),
                                 expanded: Binding(get: { expanded.contains(family.name) },
                                                   set: { if $0 { expanded.insert(family.name) } else { expanded.remove(family.name) } })) { activate in
                        Task { await catalog.add(family, to: model, activate: activate) }
                    }
                }
                Group {
                    if grid {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns), spacing: 12) { cards }
                    } else {
                        LazyVStack(spacing: 8) { cards }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { gridWidth = $0 }
        }
    }

    /// The interface language's sample when the family covers it, English otherwise, and the
    /// family's own name for scripts without Latin letters.
    private static func sample(for family: GoogleFamily) -> (text: String, language: String?) {
        guard family.hasLatin else { return (family.name, nil) }
        let own = SampleText.forInterfaceLanguage
        let needsExtended = own.text.unicodeScalars.contains { $0.value > 0xFF }
        if !needsExtended || family.hasLatinExtended { return (own.text, own.language) }
        let english = SampleText.sample(for: "en") ?? own
        return (english.text, english.language)
    }

    private var consent: some View {
        VStack(spacing: 14) {
            LibraryIcon(name: "compass", size: 30).foregroundStyle(LibraryTheme.accent(scheme))
            Text(String(localized: "Objevte písma zdarma z Google Fonts", comment: "Discover consent card title"))
                .font(LibraryTheme.heading(size: 24))
                .multilineTextAlignment(.center)
            Text(String(localized: "Přes 1 900 rodin pod licencemi OFL a Apache, s náhledem ve vašem textu. Přidané písmo se stáhne do knihovny Glyfontixu.", comment: "Discover consent card: what Discover offers"))
                .font(.system(size: 13))
                .multilineTextAlignment(.center)
            Text(String(localized: "Katalog a náhledy se načítají ze serverů Google, které tak uvidí vaši IP adresu. Pro náhled vlastního textu dostane Google jeho znaky, seřazené a bez opakování. Text z knihovny Google Fonts nepoužívá. Vypnout to jde kdykoli v Nastavení.", comment: "Discover consent card: privacy note before anything is requested from Google"))
                .font(.system(size: 12))
                .foregroundStyle(secondary)
                .multilineTextAlignment(.center)
            Button { enabled = true } label: {
                Text(String(localized: "Zapnout Google Fonts", comment: "Discover consent card button: start loading the Google Fonts catalogue"))
            }
            .buttonStyle(WorkspaceButtonStyle(prominent: true))
            .padding(.top, 4)
        }
        .frame(maxWidth: 440)
        .padding(32)
        .background(LibraryTheme.card(scheme), in: RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private enum GoogleDetailSection: String, Identifiable {
    case info, styles
    var id: Self { self }
}

/// One Google Fonts family, laid out like a library card: a preview in its own letters, then the name and
/// the facts. In rows it opens downwards for every style and the details; as a grid card it opens a sheet.
private struct DiscoverCard: View {
    let family: GoogleFamily
    let text: String
    let language: String?
    let size: CGFloat
    let grid: Bool
    let owned: Bool
    let adding: Bool
    let activation: Activation
    let busy: Bool
    @Binding var selected: Bool
    @Binding var expanded: Bool
    let add: (_ activate: Bool) -> Void
    @State private var descriptor: DescriptorBox?
    @State private var failed = false
    @State private var detailSection: GoogleDetailSection?
    @State private var tab = CardTab.styles
    @FocusState private var cardFocused: Bool
    @Namespace private var pullSpace
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct DescriptorBox: @unchecked Sendable { let value: CTFontDescriptor }

    /// The bolt before the name: not here yet (a click adds and activates), a library copy, or a font macOS provides.
    enum Activation {
        case absent
        case library(state: ActivationState, busy: Bool, toggle: () -> Void)
        case system

        var isSystemOnly: Bool {
            if case .system = self { return true }
            return false
        }
    }

    @ViewBuilder private var bolt: some View {
        switch activation {
        case .absent:
            ActivationBolt(kind: .absent, busy: busy || adding) { add(true) }
        case let .library(state, activating, toggle):
            ActivationBolt(kind: .library(state), busy: activating, action: toggle)
        case .system:
            ActivationBolt(kind: .system)
        }
    }

    private var ink: Color { LibraryTheme.ink(scheme) }
    private var secondary: Color { LibraryTheme.secondary(scheme) }
    private var specimenURL: URL? { URL(string: "https://fonts.google.com/specimen/\(family.name.replacingOccurrences(of: " ", with: "+"))") }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            preview
                .contentShape(Rectangle())
                .gesture(cardTap)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text(verbatim: family.name))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityAction { select() }
                .accessibilityAction(named: Text("Zobrazit všechny řezy")) { showDetail(.styles) }
            if grid { gridMetadata } else { metadata }
            if !grid && expanded {
                VStack(alignment: .leading, spacing: 16) {
                    // The same pull right under the row: a long open card closes where it was opened.
                    CardPull(expanded: $expanded, ink: ink, secondary: secondary, space: pullSpace)
                        .frame(maxWidth: .infinity)
                        .padding(.top, -14)
                        .padding(.bottom, -10)
                    CardTabs(selection: $tab, showsStyles: true, showsGlyphs: false, ink: ink, secondary: secondary)
                    if tab == .info {
                        GoogleFamilyFacts(family: family)
                    } else {
                        GoogleFamilyStyleList(family: family, text: text, language: language)
                    }
                    if let specimenURL {
                        Link(destination: specimenURL) { Text(String(localized: "Otevřít na fonts.google.com", comment: "Discover context menu: open the family's page on the Google Fonts website")) }
                            .buttonStyle(WorkspaceButtonStyle(compact: true))
                            .help(String(localized: "Na stránce najdete i text licence.", comment: "Tooltip of the link to a family's page on fonts.google.com"))
                    }
                }
                .padding(.bottom, 8)
                .transition(reduceMotion ? .identity : .opacity.combined(with: .offset(y: -8)))
            }
        }
        .padding(.horizontal, grid ? 16 : 28)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Room on every card, so the previews of a row line up with the library's.
        .padding(.top, 34)
        .padding(.bottom, grid ? 14 : 28)
        // The pull of a roller blind: the card opens downwards by its bottom edge.
        .overlay(alignment: .bottom) {
            if !grid {
                CardPull(expanded: $expanded, ink: ink, secondary: secondary, rail: true, space: pullSpace,
                         expandHelp: String(localized: "Řezy a informace o písmu (mezerník)"))
            }
        }
        .foregroundStyle(ink)
        .background {
            RoundedRectangle(cornerRadius: LibraryTheme.cardRadius)
                .fill(LibraryTheme.card(scheme))
                .gesture(cardTap)
        }
        .overlay {
            if selected || cardFocused {
                RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous)
                    .strokeBorder(LibraryTheme.accent(scheme),
                                  style: StrokeStyle(lineWidth: 2, dash: selected ? [] : [5, 3]))
                    .allowsHitTesting(false)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: LibraryTheme.cardRadius))
        .focusable()
        .focused($cardFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.space, .return]) { _ in
            toggleDetail()
            return .handled
        }
        .onKeyPress(.escape) {
            if !grid && expanded { expanded = false }
            else { selected = false }
            return .handled
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: expanded)
        .sheet(item: $detailSection) { section in
            GoogleFamilyDetail(family: family, text: text, language: language, owned: owned, adding: adding, busy: busy,
                               systemOnly: activation.isSystemOnly,
                               section: section, add: add)
        }
        .contextMenu {
            Button(String(localized: "Detail a řezy…", comment: "Discover context menu: show every style and details of the family")) { showDetail(.styles) }
            Divider()
            if !owned {
                Button(String(localized: "Přidat do knihovny", comment: "Discover: add the Google Fonts family to the library")) { add(false) }
                    .disabled(busy || adding)
                Button(String(localized: "Přidat a aktivovat", comment: "Discover: add the family to the library and activate it in macOS")) { add(true) }
                    .disabled(busy || adding)
                Divider()
            }
            if let specimenURL {
                Link(String(localized: "Otevřít na fonts.google.com", comment: "Discover context menu: open the family's page on the Google Fonts website"), destination: specimenURL)
            }
        }
        .task(id: "\(family.cssFamily)|\(text)") {
            // The preview font is a subset for one text: the old one would show the new text's letters as missing.
            failed = false
            descriptor = nil
            let data = await GooglePreviews.shared.data(for: family, text: text)
            guard !Task.isCancelled else { return }
            guard let data, let value = CTFontManagerCreateFontDescriptorFromData(data as CFData) else {
                failed = true
                return
            }
            descriptor = DescriptorBox(value: value)
        }
    }

    private var cardTap: some Gesture {
        TapGesture(count: 2)
            .exclusively(before: TapGesture())
            .onEnded { value in
                switch value {
                case .first: toggleDetail()
                case .second: select()
                }
            }
    }

    private func select() {
        selected = true
        cardFocused = true
    }

    private func toggleDetail() {
        select()
        if !grid && expanded && tab == .styles {
            expanded = false
        } else {
            showDetail(.styles)
        }
    }

    /// Rows open the card under the row, grid cards a sheet, as the library opens its inspector.
    private func showDetail(_ section: GoogleDetailSection) {
        selected = true
        if grid {
            detailSection = section
        } else {
            tab = section == .info ? .info : .styles
            expanded = true
        }
    }

    @ViewBuilder private var preview: some View {
        let shownSize = grid ? (size * 0.68).rounded() : size
        let height = grid ? (shownSize * 3.1).rounded() : (size * 1.3).rounded()
        if let descriptor {
            let font = GoogleStyleName.previewFont(descriptor.value, style: family.previewStyle, size: shownSize)
            if grid {
                FontParagraph(text: text, font: font, height: height, language: language)
            } else {
                FontLine(text: text, language: language, font: font, height: height)
            }
        } else {
            Text(failed ? String(localized: "Náhled se nepodařilo načíst", comment: "Discover card: the preview font could not be downloaded")
                        : String(localized: "Načítám náhled…", comment: "Discover card: the preview font is downloading"))
                .font(.system(size: 12))
                .foregroundStyle(secondary)
                .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .leading)
        }
    }

    private var stylesText: String {
        family.isVariable ? String(localized: "Variabilní · \(Plural.styles(family.styles.count))", comment: "Discover card: a variable family. %@ is the number of named styles, such as 9 styles")
                          : Plural.styles(family.styles.count)
    }

    private var metadata: some View {
        HStack(spacing: 14) {
            // The bolt's 28 pt target overhangs its 18 pt mark by 5 pt; the mark itself lines up with the card text.
            HStack(spacing: 1) {
                bolt.padding(.leading, -5)
                Text(family.name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                    .contentShape(Rectangle()).gesture(cardTap)
            }
            Button { showDetail(.styles) } label: {
                Text(stylesText).font(.system(size: 11.5)).foregroundStyle(secondary).lineLimit(1)
            }
            .buttonStyle(.plain)
            .help(String(localized: "Zobrazit všechny řezy"))
            if let category = family.category {
                Text(category.title).font(.system(size: 11.5)).foregroundStyle(secondary).lineLimit(1)
                    .contentShape(Rectangle()).gesture(cardTap)
            }
            if !family.designers.isEmpty {
                Text(family.designers.formatted(.list(type: .and)))
                    .font(.system(size: 11.5)).foregroundStyle(secondary).lineLimit(1).truncationMode(.tail)
                    .help(family.designers.formatted(.list(type: .and)))
                    .contentShape(Rectangle()).gesture(cardTap)
            }
            Spacer(minLength: 8)
            status
        }
        .frame(minHeight: 28)
    }

    /// A narrow card: the name, info and add button on one line, the facts under it.
    private var gridMetadata: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 1) {
                bolt.padding(.leading, -5)
                Text(family.name).font(.system(size: 13, weight: .semibold)).lineLimit(1).accessibilityAddTraits(.isHeader)
                    .contentShape(Rectangle()).gesture(cardTap)
                Spacer(minLength: 6)
                status
            }
            .frame(minHeight: 28)
            Text([family.category?.title, stylesText].compactMap { $0 }.joined(separator: " · "))
                .font(.system(size: 11.5)).foregroundStyle(secondary).lineLimit(1)
                .contentShape(Rectangle()).gesture(cardTap)
        }
    }

    @ViewBuilder private var status: some View {
        if owned {
            HStack(spacing: 5) {
                LibraryIcon(name: "check", size: 12)
                Text(String(localized: "V knihovně", comment: "Discover card: the family is already in the library or active in macOS"))
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(secondary)
        } else if adding {
            HStack(spacing: 7) {
                ProgressView().controlSize(.small)
                Text(String(localized: "Stahuji…", comment: "Discover card: the family is downloading into the library")).font(.system(size: 11.5)).foregroundStyle(secondary)
            }
        } else {
            Button { add(false) } label: { IconLabel(icon: "download", title: String(localized: "Přidat", comment: "Discover card button: download the family into the library"), size: 13) }
                .help(String(localized: "Stáhnout do knihovny Glyfontixu", comment: "Tooltip of the Discover add button"))
                .buttonStyle(WorkspaceButtonStyle(compact: true))
                .disabled(busy)
        }
    }
}

/// Everything the catalogue knows about a family, and every style set in its own letters.
private struct GoogleFamilyDetail: View {
    let family: GoogleFamily
    let text: String
    let language: String?
    let owned: Bool
    let adding: Bool
    let busy: Bool
    let systemOnly: Bool
    @State var section: GoogleDetailSection
    let add: (_ activate: Bool) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    private var tab: Binding<CardTab> {
        Binding(get: { section == .styles ? .styles : .info },
                set: { section = $0 == .styles ? .styles : .info })
    }

    private var secondary: Color { LibraryTheme.secondary(scheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(.horizontal, 28).padding(.top, 24).padding(.bottom, 16)
            CardTabs(selection: tab, showsStyles: true, showsGlyphs: false,
                     ink: LibraryTheme.ink(scheme), secondary: secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 28)
                .padding(.bottom, 14)
            Hairline()
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    switch section {
                    case .info:
                        GoogleFamilyFacts(family: family)
                    case .styles:
                        GoogleFamilyStyleList(family: family, text: text, language: language)
                    }
                }
                .padding(28)
            }
            .id(section)
            Hairline()
            footer.padding(.horizontal, 28).padding(.vertical, 14)
        }
        .frame(width: 600, height: 680)
        .foregroundStyle(LibraryTheme.ink(scheme))
        .background(LibraryTheme.card(scheme))
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text(family.name).font(LibraryTheme.heading(size: 26)).accessibilityAddTraits(.isHeader)
                let line = [family.category?.title, family.designers.isEmpty ? nil : family.designers.formatted(.list(type: .and))]
                    .compactMap { $0 }.joined(separator: " · ")
                if !line.isEmpty { Text(line).font(.system(size: 12.5)).foregroundStyle(secondary).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 12)
            Button { dismiss() } label: { LibraryIcon(name: "x", size: 13).modifier(MinimumTarget()) }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel(String(localized: "Zavřít", comment: "VoiceOver label of a close button"))
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if let link = URL(string: "https://fonts.google.com/specimen/\(family.name.replacingOccurrences(of: " ", with: "+"))") {
                Link(destination: link) { Text(String(localized: "Otevřít na fonts.google.com", comment: "Discover context menu: open the family's page on the Google Fonts website")) }
                    .buttonStyle(WorkspaceButtonStyle(compact: true))
                    .help(String(localized: "Na stránce najdete i text licence.", comment: "Tooltip of the link to a family's page on fonts.google.com"))
            }
            Spacer()
            if owned || systemOnly {
                HStack(spacing: 5) {
                    LibraryIcon(name: "check", size: 12)
                    if systemOnly {
                        Text("Aktivní v macOS")
                    } else {
                        Text(String(localized: "V knihovně", comment: "Discover card: the family is already in the library or active in macOS"))
                    }
                }
                .font(.system(size: 12, weight: .medium)).foregroundStyle(secondary)
            } else if adding {
                ProgressView().controlSize(.small)
            } else {
                Button { add(false) } label: { IconLabel(icon: "download", title: String(localized: "Přidat", comment: "Discover card button: download the family into the library"), size: 13) }
                    .buttonStyle(WorkspaceButtonStyle(compact: true)).disabled(busy)
                Button { add(true) } label: { Text(String(localized: "Přidat a aktivovat", comment: "Discover: add the family to the library and activate it in macOS")) }
                    .buttonStyle(WorkspaceButtonStyle(prominent: true)).disabled(busy)
            }
        }
    }
}

/// What the catalogue knows about a family, as facts and variable axes. Shared by the detail sheet and the open card.
private struct GoogleFamilyFacts: View {
    let family: GoogleFamily
    @Environment(\.colorScheme) private var scheme
    private var secondary: Color { LibraryTheme.secondary(scheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            facts
            if !family.axisRanges.isEmpty { axes }
        }
    }

    private func fact(_ title: String, _ value: String) -> some View {
        FontInfoRow(label: title, secondary: secondary) {
            Text(value).font(.system(size: 12.5)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        }
    }

    static func date(_ iso: String) -> String? {
        guard let value = try? Date(iso, strategy: .iso8601.year().month().day().dateSeparator(.dash)) else { return nil }
        return value.formatted(date: .long, time: .omitted)
    }

    static func scriptName(_ subset: String) -> String {
        switch subset {
        case "latin": String(localized: "latinka", comment: "Writing system covered by a Google font: Latin")
        case "latin-ext": String(localized: "latinka rozšířená (střední Evropa)", comment: "Writing system covered by a Google font: extended Latin, which includes Czech, Slovak and Polish letters")
        case "cyrillic", "cyrillic-ext": String(localized: "cyrilice", comment: "Writing system covered by a Google font: Cyrillic")
        case "greek", "greek-ext": String(localized: "řečtina", comment: "Writing system covered by a Google font: Greek")
        case "math": String(localized: "Matematické znaky")
        case "symbols": String(localized: "Symboly")
        case "vietnamese": String(localized: "vietnamština", comment: "Writing system covered by a Google font: Vietnamese")
        default: subset.replacingOccurrences(of: "-", with: " ")
        }
    }

    var facts: some View {
        FontInfoGrid {
            fact(String(localized: "Skupina", comment: "Google Fonts detail: typeface group"), family.category?.title ?? "–")
            fact(String(localized: "Řezy", comment: "Google Fonts detail: number of styles"),
                 family.isVariable ? String(localized: "Variabilní · \(Plural.styles(family.styles.count))", comment: "Discover card: a variable family. %@ is the number of named styles, such as 9 styles") : Plural.styles(family.styles.count))
            let scripts = family.subsets.map(Self.scriptName)
            if !scripts.isEmpty {
                fact(String(localized: "Písma", comment: "Google Fonts detail: writing systems the family covers"), Array(NSOrderedSet(array: scripts)).compactMap { $0 as? String }.joined(separator: ", "))
            }
            if family.size > 0 {
                fact(String(localized: "Velikost", comment: "Google Fonts detail: download size of the whole family"), ByteCountFormatter.string(fromByteCount: Int64(family.size), countStyle: .file))
            }
            if let added = Self.date(family.added) {
                fact(String(localized: "Přidáno", comment: "Google Fonts detail: date the family was added to Google Fonts"), added)
            }
            if let changed = Self.date(family.modified) {
                fact(String(localized: "Změněno", comment: "Google Fonts detail: date the family was last updated"), changed)
            }
        }
    }

    var axes: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(String(localized: "Osy variabilního písma", comment: "Google Fonts detail: heading above the variation axes"))
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 7) {
                ForEach(family.axisRanges, id: \.tag) { axis in
                    GridRow(alignment: .firstTextBaseline) {
                        Text(axis.title).font(.system(size: 12.5))
                        Text(verbatim: axis.tag).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(secondary)
                        Text(verbatim: "\(axis.min.formatted()) – \(axis.max.formatted())").font(.system(size: 12.5)).monospacedDigit()
                    }
                }
            }
        }
    }
}

/// Every style of a family in its own letters.
private struct GoogleFamilyStyleList: View {
    let family: GoogleFamily
    let text: String
    let language: String?
    @Environment(\.colorScheme) private var scheme
    private var secondary: Color { LibraryTheme.secondary(scheme) }

    var body: some View { styles }

    private var styles: some View {
        LazyVStack(alignment: .leading, spacing: 4) {
            ForEach(family.styles, id: \.self) { style in
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        FontStyleLabel(name: GoogleStyleName.title(style), weight: GoogleStyleName.weight(style), secondary: secondary)
                    }
                    GoogleStylePreview(family: family, style: style, text: text, language: language)
                }
                .padding(.vertical, 8)
            }
        }
    }
}

/// One style of a family in its own letters, fetched when the row scrolls into view.
private struct GoogleStylePreview: View {
    let family: GoogleFamily
    let style: String
    let text: String
    let language: String?
    @State private var font: CTFont?
    @State private var failed = false

    var body: some View {
        Group {
            if let font {
                FontParagraph(text: text, font: font, height: 87, language: language, keepsWordsWhole: true, fitsText: true)
            } else {
                Text(failed ? String(localized: "Náhled se nepodařilo načíst", comment: "Discover card: the preview font could not be downloaded")
                            : String(localized: "Načítám náhled…", comment: "Discover card: the preview font is downloading"))
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
            }
        }
        .task(id: "\(family.name)|\(style)|\(text)") {
            failed = false
            font = nil
            let data = await GooglePreviews.shared.data(for: family, text: text, style: style)
            guard !Task.isCancelled else { return }
            guard let data, let descriptor = CTFontManagerCreateFontDescriptorFromData(data as CFData) else {
                failed = true
                return
            }
            font = GoogleStyleName.previewFont(descriptor, style: style, size: 28)
        }
    }
}
