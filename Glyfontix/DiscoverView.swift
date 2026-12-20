import CoreText
import SwiftUI

/// Discover: the Google Fonts catalogue as cards like the library's, each family one click from the library.
/// Nothing is requested from Google until the user turns it on.
struct DiscoverView: View {
    let model: LibraryModel
    @Binding var workspace: Workspace
    @AppStorage(GoogleFontsCatalog.enabledKey) private var enabled = false
    /// Its own text, never the library's: whatever is typed here is sent to Google as a character set.
    @AppStorage("DiscoverPreviewText") private var previewText = ""
    @AppStorage("PreviewSize") private var previewSize = 72.0
    @AppStorage("DiscoverSort") private var sort = GoogleSort.popular
    @AppStorage("DiscoverLatinExtended") private var latinExtendedOnly = true
    @AppStorage("DiscoverVariable") private var variableOnly = false
    @State private var category: GoogleCategory?
    @State private var query = ""
    @Environment(\.colorScheme) private var scheme
    private let catalog = GoogleFontsCatalog.shared

    private var secondary: Color { LibraryTheme.secondary(scheme) }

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
        VStack(alignment: .leading, spacing: 0) {
            header
            Hairline()
            content
        }
        .task(id: enabled) { if enabled { await catalog.load() } }
        .alert(String(localized: "Písmo se nepodařilo přidat", comment: "Alert title when adding a Google Fonts family failed"),
               isPresented: Binding(get: { catalog.addError != nil }, set: { if !$0 { catalog.clearAddError() } })) {
            Button(String(localized: "OK", comment: "Closes an alert")) { catalog.clearAddError() }
        } message: {
            Text(catalog.addError ?? "")
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            WorkspaceTabs(selection: $workspace)
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text(String(localized: "Objevit", comment: "Discover workspace page title")).font(LibraryTheme.heading(size: 32)).accessibilityAddTraits(.isHeader)
                if enabled, !catalog.families.isEmpty {
                    Text(verbatim: "\(Plural.families(shown.count)) · Google Fonts")
                        .font(LibraryTheme.heading(size: 22)).foregroundStyle(secondary).monospacedDigit()
                }
            }
            .lineLimit(1)
            if enabled { toolbar }
        }
        .padding(.horizontal, 32)
        .padding(.top, 40)
        .padding(.bottom, 16)
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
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

            Menu {
                Picker(String(localized: "Skupina", comment: "Discover filter menu section: typeface group"), selection: $category) {
                    Text(String(localized: "Všechny skupiny", comment: "Discover filter: no typeface group filter")).tag(GoogleCategory?.none)
                    ForEach(GoogleCategory.allCases, id: \.self) { Text($0.title).tag(GoogleCategory?.some($0)) }
                }
                .pickerStyle(.inline)
                Divider()
                Toggle(String(localized: "Jen se středoevropskou latinkou", comment: "Discover filter: only families with the latin-ext subset, which covers Czech and Slovak"), isOn: $latinExtendedOnly)
                Toggle(String(localized: "Jen variabilní písma", comment: "Discover filter: only variable fonts"), isOn: $variableOnly)
            } label: {
                HStack(spacing: 7) {
                    LibraryIcon(name: "list-filter", size: 14)
                    Text(category?.title ?? String(localized: "Filtry", comment: "Title of the filters panel and the toolbar button that opens it"))
                }
            }
            .menuStyle(.button)
            .buttonStyle(WorkspaceButtonStyle())
            .fixedSize()

            Menu {
                Picker(String(localized: "Řazení", comment: "Discover sort menu title"), selection: $sort) {
                    ForEach(GoogleSort.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.inline)
            } label: {
                Text(sort.title)
            }
            .menuStyle(.button)
            .buttonStyle(WorkspaceButtonStyle())
            .fixedSize()
            .help(String(localized: "Řazení", comment: "Discover sort menu title"))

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
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(families) { family in
                        let sample = custom.isEmpty ? Self.sample(for: family) : (text: custom, language: customLanguage)
                        DiscoverCard(family: family, text: sample.text, language: sample.language, size: CGFloat(previewSize),
                                     owned: owned.contains(family.name), adding: catalog.adding.contains(family.name),
                                     activation: activation(of: family.name, library: library, system: system),
                                     busy: model.busy) { activate in
                            Task { await catalog.add(family, to: model, activate: activate) }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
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
            Text(String(localized: "Objevte svobodná písma z Google Fonts", comment: "Discover consent card title"))
                .font(LibraryTheme.heading(size: 24))
                .multilineTextAlignment(.center)
            Text(String(localized: "Přes 1 900 rodin pod licencemi OFL a Apache, s náhledem ve vašem textu. Přidané písmo se stáhne do knihovny Glyfontixu.", comment: "Discover consent card: what Discover offers"))
                .font(.system(size: 13))
                .multilineTextAlignment(.center)
            Text(String(localized: "Katalog a náhledy se načítají ze serverů Google, které tak uvidí vaši IP adresu. Pro náhled vlastního textu dostane Google jeho znaky, seřazené a bez opakování. Text z knihovny Objevit nepoužívá. Vypnout to jde kdykoli v Nastavení.", comment: "Discover consent card: privacy note before anything is requested from Google"))
                .font(.system(size: 12))
                .foregroundStyle(secondary)
                .multilineTextAlignment(.center)
            Button { enabled = true } label: {
                Text(String(localized: "Zapnout Objevit", comment: "Discover consent card button: start loading the Google Fonts catalogue"))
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

/// One Google Fonts family: a preview in its own letters, then name, styles, group, designers and the add buttons.
private struct DiscoverCard: View {
    let family: GoogleFamily
    let text: String
    let language: String?
    let size: CGFloat
    let owned: Bool
    let adding: Bool
    let activation: Activation
    let busy: Bool
    let add: (_ activate: Bool) -> Void
    @State private var descriptor: DescriptorBox?
    @State private var failed = false
    @Environment(\.colorScheme) private var scheme

    private struct DescriptorBox: @unchecked Sendable { let value: CTFontDescriptor }

    /// The bolt before the name: not here yet (a click adds and activates), a library copy, or a font macOS provides.
    enum Activation {
        case absent
        case library(state: ActivationState, busy: Bool, toggle: () -> Void)
        case system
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

    var body: some View {
        let secondary = LibraryTheme.secondary(scheme)
        VStack(alignment: .leading, spacing: 18) {
            preview(secondary)
            metadata(secondary)
        }
        .padding(.horizontal, 28)
        .padding(.top, 26)
        .padding(.bottom, 14)
        .foregroundStyle(LibraryTheme.ink(scheme))
        .background(LibraryTheme.card(scheme), in: RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous))
        .contextMenu {
            if !owned {
                Button(String(localized: "Přidat do knihovny", comment: "Discover: add the Google Fonts family to the library")) { add(false) }
                    .disabled(busy || adding)
                Button(String(localized: "Přidat a aktivovat", comment: "Discover: add the family to the library and activate it in macOS")) { add(true) }
                    .disabled(busy || adding)
                Divider()
            }
            if let link = URL(string: "https://fonts.google.com/specimen/\(family.name.replacingOccurrences(of: " ", with: "+"))") {
                Link(String(localized: "Otevřít na fonts.google.com", comment: "Discover context menu: open the family's page on the Google Fonts website"), destination: link)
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

    @ViewBuilder private func preview(_ secondary: Color) -> some View {
        let height = (size * 1.3).rounded()
        if let descriptor {
            FontLine(text: text, language: language, font: CTFontCreateWithFontDescriptor(descriptor.value, size, nil), height: height)
        } else {
            Text(failed ? String(localized: "Náhled se nepodařilo načíst", comment: "Discover card: the preview font could not be downloaded")
                        : String(localized: "Načítám náhled…", comment: "Discover card: the preview font is downloading"))
                .font(.system(size: 12))
                .foregroundStyle(secondary)
                .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .leading)
        }
    }

    private func metadata(_ secondary: Color) -> some View {
        HStack(spacing: 14) {
            // The bolt's 28 pt target overhangs its 18 pt mark by 5 pt; the mark itself lines up with the card text.
            HStack(spacing: 1) {
                bolt.padding(.leading, -5)
                Text(family.name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(family.isVariable ? String(localized: "Variabilní · \(Plural.styles(family.styles.count))", comment: "Discover card: a variable family. %@ is the number of named styles, such as 9 styles")
                                   : Plural.styles(family.styles.count))
                .font(.system(size: 11.5)).foregroundStyle(secondary).lineLimit(1)
                .help(family.isVariable ? String(localized: "Osy: \(family.axes.joined(separator: ", "))", comment: "Tooltip listing the variation axes of a variable font, such as wght, wdth") : "")
            if let category = family.category {
                Text(category.title).font(.system(size: 11.5)).foregroundStyle(secondary).lineLimit(1)
            }
            if !family.designers.isEmpty {
                Text(family.designers.formatted(.list(type: .and)))
                    .font(.system(size: 11.5)).foregroundStyle(secondary).lineLimit(1).truncationMode(.tail)
                    .help(family.designers.formatted(.list(type: .and)))
            }
            Spacer(minLength: 8)
            status(secondary)
        }
        .frame(minHeight: 28)
    }

    @ViewBuilder private func status(_ secondary: Color) -> some View {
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
