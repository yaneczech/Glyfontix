import CoreText
import SwiftUI

struct LibraryFilters: View {
    let languages: [LatinLanguage]
    @Binding var characters: String
    @Binding var language: LatinLanguage?
    @Binding var feature: String
    @Binding var featureAny: Bool
    @Binding var context: String
    @Binding var shape: ShapeFilter
    @Binding var activation: Set<ActivationFilter>
    /// Off for the macOS source, where every font is active.
    var showsActivation = true
    let shapeDomains: [ShapeFilter.Axis: ClosedRange<Double>]?
    @Binding var showsShapeControls: Bool
    @State private var languageSearch = ""
    @State private var showsLanguages = false
    /// The tag being typed, before it joins the chosen ones.
    @State private var featureDraft = ""
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            if showsActivation {
                section(String(localized: "Aktivace", comment: "Filter section title: filter library families by whether they are active in macOS"),
                        hint: String(localized: "Rodiny z knihovny podle toho, kolik z nich je zapnuto v macOS. Lze zvolit víc stavů.", comment: "Hint under the Activation filter")) {
                    VStack(spacing: 1) {
                        ForEach(ActivationFilter.allCases, id: \.self) { state in
                            OptionRow(title: state.title, selected: activation.contains(state), checkbox: true) {
                                if activation.contains(state) { activation.remove(state) } else { activation.insert(state) }
                            }
                        }
                    }
                }
            }
            section(String(localized: "Jazyk", comment: "Filter section title: filter fonts by language coverage"), hint: String(localized: "Řezy, které pokrývají pravopis zvoleného jazyka.", comment: "Hint under the Language filter")) {
                Button { showsLanguages.toggle() } label: {
                    HStack {
                        Text(language?.displayName ?? String(localized: "Všechny jazyky", comment: "Language filter option meaning no language restriction")).lineLimit(1)
                        Spacer()
                        LibraryIcon(name: "chevron-down", size: 12).rotationEffect(.degrees(showsLanguages ? 180 : 0))
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(WorkspaceButtonStyle())
                if showsLanguages { languagePicker }
            }
            section(String(localized: "Znaky", comment: "Filter section title: filter fonts by specific characters"), hint: String(localized: "Mezerou oddělené znaky nebo kódy Unicode.", comment: "Hint under the Characters filter")) {
                TextField(String(localized: "ď ť ů € nebo U+20AC", comment: "Placeholder of the Characters filter field: example characters or a Unicode code point. Replace the letters with characters typical for your language"), text: $characters)
                    .accessibilityLabel(String(localized: "Hledat podle znaků", comment: "VoiceOver label of the Characters filter field"))
                    .modifier(WorkspaceField())
            }
            section(String(localized: "Funkce OpenType", comment: "Filter section title: filter by OpenType layout feature (ligatures, stylistic sets…)")) {
                OpenTypeFeaturePicker(feature: $feature, featureAny: $featureAny, draft: $featureDraft)
                if !FeatureTags.parse(feature).isEmpty {
                    Hairline().padding(.vertical, 3)
                    Text("Ověření na textu", comment: "Heading for the optional OpenType test string")
                        .font(.system(size: 12, weight: .semibold))
                    TextField(String(localized: "Text k ověření, například ffi", comment: "Placeholder: text used to check whether the feature changes the glyphs. Keep ffi or use a typical ligature of your language"), text: $context)
                        .accessibilityLabel(String(localized: "Text pro ověření alternativy OpenType", comment: "VoiceOver label of the OpenType check text field"))
                        .modifier(WorkspaceField())
                }
            }
            section(String(localized: "Tvar", comment: "Filter section title: filter fonts by measured letter shape"), hint: String(localized: "Měří se běžný řez každé rodiny. Rozsah posuvníků odpovídá písmům v aktuálním zdroji.", comment: "Hint under the Shape filter")) {
                if showsShapeControls || !shape.isEmpty {
                    ShapeFilterSection(shape: $shape, domains: shapeDomains)
                } else {
                    Button(String(localized: "Zobrazit filtry tvaru")) { showsShapeControls = true }
                        .buttonStyle(WorkspaceButtonStyle())
                }
            }
            Hairline()
            Button {
                language = nil
                characters = ""
                feature = ""
                featureAny = false
                featureDraft = ""
                context = ""
                shape = ShapeFilter()
                activation = []
            } label: { IconLabel(icon: "x", title: String(localized: "Vymazat filtry", comment: "Button that resets all filters"), size: 12) }
            .buttonStyle(WorkspaceButtonStyle())
        }
    }

    private func section<Content: View>(_ title: String, hint: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title)
            content()
            if let hint { Text(hint).font(.system(size: 11)).foregroundStyle(LibraryTheme.secondary(scheme)) }
        }
    }

    private var languagePicker: some View {
        let term = languageSearch.searchKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let options = languages.filter {
            term.isEmpty || [$0.displayName, $0.name, $0.autonym ?? "", $0.id].contains { $0.searchKey.contains(term) }
        }
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                LibraryIcon(name: "search", size: 13).foregroundStyle(LibraryTheme.secondary(scheme))
                TextField(String(localized: "Hledat jazyk", comment: "Placeholder of the search field inside the language list"), text: $languageSearch)
                    .accessibilityLabel(String(localized: "Hledat jazyk používající latinku", comment: "VoiceOver label of the language search field"))
            }.modifier(WorkspaceField())
            OptionRow(title: String(localized: "Všechny jazyky", comment: "Language filter option meaning no language restriction"), selected: language == nil) { language = nil; showsLanguages = false; languageSearch = "" }
            if options.isEmpty {
                Text(String(localized: "Jazyk není v katalogu.", comment: "Shown when the language search finds nothing")).font(.system(size: 11)).foregroundStyle(LibraryTheme.secondary(scheme))
            } else {
                ScrollView {
                    LazyVStack(spacing: 1) {
                        ForEach(options) { candidate in
                            OptionRow(title: candidate.displayName, detail: candidate.id, selected: language == candidate) {
                                language = candidate
                                showsLanguages = false
                                languageSearch = ""
                            }
                        }
                    }
                }.frame(height: 200)
            }
        }
    }
}

struct OptionRow: View {
    let title: String
    var detail: String? = nil
    let selected: Bool
    /// For rows where several can be on at once: an empty box says so before anything is chosen.
    var checkbox = false
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if checkbox {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(selected ? LibraryTheme.accent(scheme) : .clear)
                        .strokeBorder(selected ? LibraryTheme.accent(scheme) : LibraryTheme.control(scheme), lineWidth: 1.5)
                        .overlay { if selected { LibraryIcon(name: "check", size: 10).foregroundStyle(LibraryTheme.card(scheme)) } }
                        .frame(width: 15, height: 15)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).lineLimit(1).font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                    if let detail {
                        Text(detail).font(.system(size: 11)).foregroundStyle(LibraryTheme.secondary(scheme)).lineLimit(1)
                    }
                }
                Spacer()
                if selected, !checkbox { LibraryIcon(name: "check", size: 13).foregroundStyle(LibraryTheme.accent(scheme)) }
            }.frame(maxWidth: .infinity, minHeight: 24, alignment: .leading).padding(.vertical, 3)
        }
        .buttonStyle(WorkspaceButtonStyle(compact: true))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// One family as a card: the specimen leads across the full width, a quiet metadata bar sits beneath it.
struct LibraryFamilyRow: View {
    let family: LibraryFamily
    let text: String
    var language: String? = nil
    let feature: String?
    let featureText: String
    var featureLanguage: String? = nil
    let tags: Set<String>
    @Binding var selectedID: String
    @Binding var negative: Bool
    let active: ActivationState?
    let activating: Bool
    let setActive: (Bool) -> Void
    let showTags: () -> Void
    var category: FontCategory? = nil
    var categorySetByHand = false
    var categoryLearnedFrom: String? = nil
    var setCategory: (FontCategory?) -> Void = { _ in }
    var size: CGFloat = 72
    var selected = false
    var keyboardFocused = false
    var compare: () -> Void = {}
    var findSimilar: () -> Void = {}
    /// Set when filters show only some styles of the family: switches on just those, as an explicit choice.
    var activateShown: (() -> Void)? = nil
    var projectMenu: ((LibraryFamily.Entry) -> ProjectFontMenu)? = nil
    var removeFromLibrary: ((LibraryFamily.Entry) -> Void)? = nil
    var removeSelection: (() -> Void)? = nil
    /// Set while a project is open: takes this card out of it. The font stays in the library.
    var removeFromProject: (() -> Void)? = nil
    let openSpecimen: () -> Void
    let dragItem: () -> ComparisonDrag
    let dragTitle: () -> String
    let select: () -> Void
    var toggleInspector: (() -> Void)? = nil
    var inspectorOpen = false
    /// Opens the Check tab in the inspector of the grid.
    var openCheck: () -> Void = {}
    /// Scrolls the card's top back into view, after it closed from far below.
    var revealTop: () -> Void = {}
    @Binding var expanded: Bool
    @Binding var settings: TypeSettings
    @AppStorage(QualityLanguage.marksKey) private var showsQuality = false
    @State private var showsTypography = false
    @State private var tab = CardTab.styles
    /// One shape travels between the closed card's rail and the open card's pill under the row.
    @Namespace private var pullSpace
    /// The axes of the shown style; empty for a static font.
    @State private var axes: [FontAxis] = []
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var paper: Color { negative ? LibraryTheme.ink(scheme) : LibraryTheme.card(scheme) }
    private var inkColor: NSColor { negative ? NSColor(LibraryTheme.card(scheme)) : LibraryTheme.inkColor(scheme) }
    private var ink: Color { Color(inkColor) }
    /// Secondary text on the card. A negative card swaps ink and paper, so the window's opacity no longer fits:
    /// 0.75 keeps at least 5 : 1 on both negative papers (WCAG 1.4.3).
    private var secondaryOpacity: Double { negative ? 0.75 : LibraryTheme.secondaryOpacity(scheme) }
    private var isGridCard: Bool { toggleInspector != nil }

    var body: some View {
        if let entry = family.entries.first(where: { $0.id == selectedID }) ?? family.entries.first {
            VStack(alignment: .leading, spacing: 18) {
                FontPreview(entry: entry, text: text, language: language, feature: feature, featureText: featureText,
                            featureLanguage: featureLanguage, color: inkColor, size: isGridCard ? (size * 0.68).rounded() : size,
                            settings: settings, wraps: isGridCard)
                    .overlay { FamilyDragSurface(item: dragItem, title: dragTitle, select: select) }
                Group {
                    if let toggleInspector {
                        gridMetadata(entry, toggleInspector: toggleInspector)
                    } else {
                        metadata(entry)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture(perform: select)
                // Cards of one grid row are equally tall, with their names on one line at the bottom.
                .frame(maxHeight: isGridCard ? .infinity : nil, alignment: .bottom)
                if !isGridCard && expanded {
                    VStack(alignment: .leading, spacing: 16) {
                        // The same pull right under the row: a long open card closes where it was opened.
                        CardPull(expanded: $expanded, ink: ink, secondary: ink.opacity(secondaryOpacity), space: pullSpace)
                            .frame(maxWidth: .infinity)
                            .padding(.top, -14)
                            .padding(.bottom, -10)
                        FamilyCardDetails(family: family, entry: entry, text: text, language: language, color: inkColor,
                                          size: max(24, (size * 0.6).rounded()), secondaryOpacity: secondaryOpacity,
                                          axes: axes, category: category, selectedID: $selectedID, tab: $tab, settings: $settings)
                    }
                    .padding(.bottom, 8)
                    // The blind unrolls: the content settles down from the row while the card's edge moves down.
                    .transition(reduceMotion ? .identity : .opacity.combined(with: .offset(y: -8)))
                }
            }
            .padding(.horizontal, isGridCard ? 16 : 28)
            .frame(maxWidth: .infinity, maxHeight: isGridCard ? .infinity : nil, alignment: .topLeading)
            // Room below the tag, on every card so the previews in a row line up.
            .padding(.top, 34)
            // A variable font says so on a tag hanging from the top edge; the tag opens its axis tester.
            .overlay(alignment: .topTrailing) {
                if !axes.isEmpty {
                    VariableMark(axes: axes, ink: ink) {
                        if isGridCard { showsTypography = true }
                        else { tab = .axes; expanded = true }
                    }
                        .padding(.trailing, 30)
                }
            }
            // In a project the card can be taken out right where it is seen.
            .overlay(alignment: .topLeading) {
                if let removeFromProject {
                    ProjectRemoveButton(family: family.name, ink: ink.opacity(secondaryOpacity), action: removeFromProject)
                        .padding(.leading, isGridCard ? 6 : 14)
                        .padding(.top, 4)
                }
            }
            // Room for the rail (16 pt) and 12 pt of air between it and the row above.
            .padding(.bottom, isGridCard ? 14 : 28)
            .task(id: entry.id) {
                let item = entry.searchEntry
                let result = await Task.detached(priority: .utility) { SpecimenFont(entry: item)?.axes ?? [] }.value
                guard !Task.isCancelled else { return }
                axes = result
            }
            // The pull of a roller blind: the card opens downwards by its bottom edge.
            .overlay(alignment: .bottom) {
                if !isGridCard {
                    CardPull(expanded: $expanded, ink: ink, secondary: ink.opacity(secondaryOpacity), afterClose: revealTop, rail: true, space: pullSpace)
                }
            }
            .foregroundStyle(ink)
            .background(paper, in: RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous))
            .contentShape(Rectangle())
            .contextMenu { cardMenu(entry) }
            .overlay {
                if selected || keyboardFocused {
                    // One accent ring in the app's colour: solid for a selected card, dashed for the keyboard's place alone.
                    RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous)
                        .strokeBorder(LibraryTheme.accent(scheme),
                                      style: StrokeStyle(lineWidth: 2, dash: selected ? [] : [5, 3]))
                        .allowsHitTesting(false)
                }
            }
            .accessibilityAddTraits(selected ? .isSelected : [])
            .environment(\.colorScheme, negative ? (scheme == .dark ? .light : .dark) : scheme)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: negative)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: expanded)
        }
    }

    /// The typeface group, as a quiet menu: the guess is automatic, a wrong one is fixed in two clicks.
    @ViewBuilder private func categoryMenu(_ secondary: Color) -> some View {
        if let category {
            Menu {
                ForEach(FontCategory.allCases, id: \.self) { value in
                    Button { setCategory(value) } label: {
                        if value == category { Label(value.title, systemImage: "checkmark") } else { Text(value.title) }
                    }
                }
                if categorySetByHand {
                    Divider()
                    Button(String(localized: "Zařadit automaticky", comment: "Menu item that drops the hand-set typeface group and uses the automatic one")) { setCategory(nil) }
                }
            } label: {
                Text(category.title).font(.system(size: 11.5))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.visible)
            .fixedSize()
            .tint(secondary)
            .foregroundStyle(secondary)
            .help(categorySetByHand
                  ? String(localized: "Skupina nastavená ručně", comment: "Tooltip of the typeface group menu when the user set the group")
                  : categoryLearnedFrom.map { String(localized: "Skupina převzatá z vaší opravy písma \($0). Kliknutím ji změníte.", comment: "Tooltip of the typeface group menu when the group was learned from the user's correction of a related family. %@ is that family") }
                  ?? String(localized: "Skupina určená automaticky podle tvaru písma. Kliknutím ji opravíte.", comment: "Tooltip of the typeface group menu when the group was guessed"))
            .accessibilityLabel(String(localized: "Skupina: \(category.title)", comment: "VoiceOver label of the typeface group menu. %@ is the group, such as Serif"))
        }
    }

    private func activationBolt(_ state: ActivationState) -> some View {
        ActivationBolt(kind: .library(state), busy: activating) { setActive(state.turnsOn) }
    }

    /// The full row while it fits; in a narrow window a compact one, so nothing wraps letter by letter.
    private func metadata(_ entry: LibraryFamily.Entry) -> some View {
        ViewThatFits(in: .horizontal) {
            metadataRow(entry, compact: false)
            metadataRow(entry, compact: true)
        }
        .contextMenu { cardMenu(entry) }
    }

    /// One menu for every part of the card, preview included.
    @ViewBuilder private func cardMenu(_ entry: LibraryFamily.Entry) -> some View {
        projectMenu?(entry)
        Button(String(localized: "Přidat řez do porovnání (P)", comment: "Tooltip of the compare button on a font card. P is its keyboard shortcut"), action: compare)
        Button(String(localized: "Najít podobná písma (S)", comment: "Tooltip of the button on a font card that lists families looking like it. S is its keyboard shortcut"), action: findSimilar)
        if entry.systemSource == nil {
            Button(String(localized: "Tagy", comment: "Button on a font card that opens tag editing"), action: showTags)
        }
        activateShownItem
        if entry.file != nil, let removeFromLibrary {
            Divider()
            Button(String(localized: "Odebrat z knihovny", comment: "Menu action to deactivate and trash the managed font file"), role: .destructive) {
                removeFromLibrary(entry)
            }
            if let removeSelection {
                Button(String(localized: "Odebrat výběr z knihovny"), role: .destructive, action: removeSelection)
            }
        }
    }

    @ViewBuilder private var activateShownItem: some View {
        if let activateShown {
            Divider()
            Button(String(localized: "Aktivovat zobrazené řezy (\(family.entries.count))", comment: "Card menu item: switch on only the styles the filters show. The number counts them"), action: activateShown)
        }
    }

    private func metadataRow(_ entry: LibraryFamily.Entry, compact: Bool) -> some View {
        let secondary = ink.opacity(secondaryOpacity)
        return HStack(spacing: compact ? 8 : 14) {
            familyName(entry).layoutPriority(1)
            styleMenu(entry, compact: compact, secondary: secondary)
            categoryMenu(secondary)
            if compact {
                // Source and tags give way in a narrow card; the inspector and the tag panel still show them.
            } else if entry.systemSource == nil, !tags.isEmpty {
                // Where an active font comes from is in its Info tab; tags stay, they are the user's own words.
                Text(tags.sorted().joined(separator: " · "))
                    .font(.system(size: 11.5)).foregroundStyle(secondary).lineLimit(1)
                    .layoutPriority(-1)
            }
            Spacer(minLength: 8)
            // Where an active font comes from: last to read, first to give way. The full path is in Info and the tooltip.
            if !compact, let system = entry.systemSource {
                Text(system.origin)
                    .font(.system(size: 11.5)).foregroundStyle(secondary).lineLimit(1).truncationMode(.tail)
                    .frame(maxWidth: 170, alignment: .trailing)
                    .layoutPriority(-1)
                    .padding(.trailing, 6)
                    .help(system.file?.path ?? String(localized: "macOS cestu k souboru neposkytl.", comment: "Tooltip when macOS does not tell where an active font file is"))
            }
            typographyButton(entry)
            Button(action: compare) { LibraryIcon(name: "columns-2", size: 13).frame(width: 18, height: 18) }
                .buttonStyle(WorkspaceButtonStyle(compact: true))
                .help(String(localized: "Přidat řez do porovnání (P)", comment: "Tooltip of the compare button on a font card. P is its keyboard shortcut"))
                .accessibilityLabel(String(localized: "Porovnat \(family.name) \(entry.face.style)", comment: "VoiceOver label of the compare button. First %@ is the family, second the style"))
            Button(action: findSimilar) { LibraryIcon(name: "scan-search", size: 14).frame(width: 18, height: 18) }
                .buttonStyle(WorkspaceButtonStyle(compact: true))
                .help(String(localized: "Najít podobná písma (S)", comment: "Tooltip of the button on a font card that lists families looking like it. S is its keyboard shortcut"))
                .accessibilityLabel(String(localized: "Najít písma podobná \(family.name)", comment: "VoiceOver label of the find similar button. %@ is the font family name"))
            if entry.systemSource == nil {
                Button(action: showTags) { LibraryIcon(name: "tag", size: 13).frame(width: 18, height: 18) }
                    .buttonStyle(WorkspaceButtonStyle(compact: true))
                    .help(String(localized: "Tagy", comment: "Button on a font card that opens tag editing"))
                    .accessibilityLabel(String(localized: "Tagy rodiny \(family.name)", comment: "VoiceOver label of the Tags button. %@ is the font family name"))
            }
        }
        .frame(minHeight: 30)
        .padding(.top, 12)
        .overlay(alignment: .top) { Rectangle().fill(ink.opacity(0.12)).frame(height: 1) }
    }

    private func familyName(_ entry: LibraryFamily.Entry) -> some View {
        // The bolt's 28 pt target overhangs its 18 pt mark by 5 pt.
        HStack(spacing: 1) {
            if let active { activationBolt(active).padding(.leading, -5) }
            Button(action: openSpecimen) {
                Text(family.name)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
            }
            .buttonStyle(.plain)
            .help(String(localized: "Otevřít vzorník rodiny", comment: "Tooltip: the family name opens its full type specimen"))
            .accessibilityHint(String(localized: "Otevřít vzorník rodiny", comment: "Tooltip: the family name opens its full type specimen"))
            if showsQuality {
                QualityMark(entry: entry, category: category, ink: inkColor, secondaryOpacity: secondaryOpacity) {
                    if isGridCard { openCheck() } else { tab = .check; expanded = true }
                }
                .padding(.leading, 2)
            }
        }
    }

    @ViewBuilder private func styleMenu(_ entry: LibraryFamily.Entry, compact: Bool, secondary: Color) -> some View {
        if family.entries.count > 1 {
            // A quiet menu, not a filled pill: the row reads as text with a few controls, not as a toolbar.
            Menu {
                ForEach(family.entries) { option in
                    Button { selectedID = option.id } label: {
                        if option.id == selectedID { Label(option.face.style, systemImage: "checkmark") } else { Text(option.face.style) }
                    }
                }
            } label: {
                // The count sits in the menu that lists the styles: it promises exactly what the click opens.
                (Text(verbatim: entry.face.style) + Text(verbatim: " · \(Plural.styles(family.entries.count))").foregroundStyle(secondary))
                    .font(.system(size: 12))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.visible)
            .tint(ink)
            .foregroundStyle(ink)
            .frame(maxWidth: compact ? 130 : 220, alignment: .leading)
            .fixedSize(horizontal: !compact, vertical: true)
            .accessibilityLabel(String(localized: "Řez", comment: "Accessibility label of the style picker on a font card (style = Regular, Bold…)"))
            .help(String(localized: "Vybrat řez (\(family.entries.count))", comment: "Tooltip of the style picker. %lld is the number of styles in the family"))
        } else {
            // One style: the same text without the arrow, so the counts line up when scanning the list.
            (Text(verbatim: entry.face.style) + Text(verbatim: " · \(Plural.styles(1))").foregroundStyle(secondary))
                .font(.system(size: 12)).foregroundStyle(ink).lineLimit(1).fixedSize(horizontal: !compact, vertical: true)
        }
    }

    private func typographyButton(_ entry: LibraryFamily.Entry) -> some View {
        Button { showsTypography.toggle() } label: {
            Text(verbatim: "Aa").font(.system(size: 13, weight: .semibold)).frame(minWidth: 18, minHeight: 18)
                .overlay(alignment: .topTrailing) {
                    // A dot shows that this card is set differently from the default.
                    if !settings.isDefault { Circle().fill(LibraryTheme.accent(scheme)).frame(width: 6, height: 6).offset(x: 5, y: -2) }
                }
        }
        .buttonStyle(WorkspaceButtonStyle(compact: true))
        .popover(isPresented: $showsTypography, arrowEdge: .bottom) {
            TypographyPanel(entry: entry, settings: $settings)
        }
        .help(String(localized: "Sazba náhledu: zarovnání, velikost písmen, funkce OpenType a osy", comment: "Tooltip of the Aa button on a font card"))
        .accessibilityLabel(String(localized: "Sazba náhledu", comment: "VoiceOver label of the Aa button on a font card"))
    }

    private func gridMetadata(_ entry: LibraryFamily.Entry, toggleInspector: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                familyName(entry).layoutPriority(1)
                Spacer(minLength: 0)
                typographyButton(entry)
            }
            HStack(spacing: 4) {
                styleMenu(entry, compact: true, secondary: ink.opacity(secondaryOpacity))
                Spacer(minLength: 0)
                Button(action: toggleInspector) {
                    HStack(spacing: 4) {
                        Text("Detail", comment: "Button that opens a font family's detail in the grid inspector")
                        Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).accessibilityHidden(true)
                    }
                    .fixedSize()
                }
                .buttonStyle(WorkspaceButtonStyle(compact: true))
                .accessibilityLabel(String(localized: "Detail rodiny \(family.name)", comment: "VoiceOver label of the grid card's detail button. %@ is the font family"))
                .accessibilityAddTraits(inspectorOpen ? .isSelected : [])
            }
        }
        .padding(.top, 8)
        .overlay(alignment: .top) { Rectangle().fill(ink.opacity(0.12)).frame(height: 1) }
        .contextMenu { cardMenu(entry) }
    }

}

/// The pull of a roller blind on a card's bottom edge: click it, or drag it down, to open the card on its styles,
/// glyphs and info. While the card is open the same pull also sits right under the row, where the eye still is,
/// so a long card closes without scrolling to its end. The arrow says which way the card will move.
struct CardPull: View {
    @Binding var expanded: Bool
    let ink: Color
    let secondary: Color
    /// Runs after the pull at the bottom of an open card closed it, to bring the card back into view.
    var afterClose: () -> Void = {}
    /// The bottom rail of the blind: the full width of the card's bottom edge, not a pill in the middle.
    var rail = false
    /// Shared with the card's other pull, so the shape can move between them.
    var space: Namespace.ID? = nil
    var expandHelp: String? = nil
    @State private var hovering = false
    @State private var drag: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let lit = hovering || drag != 0
        // On hover the arrow leans the way the card will go; while dragged it follows the pointer a little.
        // Downwards only 1 pt (2 pt when dragged), so it never crowds the card's bottom rule.
        let lean: CGFloat = reduceMotion ? 0 : (drag != 0 ? max(-5, min(2, drag / 3)) : (hovering ? (expanded ? -2 : 1) : 0))
        Button { toggle(to: !expanded) } label: {
            // Stronger than the row's grey so it reads as a control; coral only under the pointer, because
            // coral marks what is current (the selected card, the open tab) and 300 coral arrows would blunt it.
            LibraryIcon(name: "chevron-down", size: 14)
                .rotationEffect(.degrees(expanded ? 180 : 0))
                .foregroundStyle(lit ? LibraryTheme.accent(scheme) : ink.opacity(0.78))
                // The closed card's rail holds the travelling shape; on opening it lifts off and becomes the pill.
                .modifier(PullShape(rail: rail, lit: lit, lean: lean, ink: ink, space: reduceMotion ? nil : space,
                                    carries: rail ? !expanded : true))
        }
        .buttonStyle(.plain)
        .highPriorityGesture(DragGesture(minimumDistance: 6)
            .onChanged { value in
                // Only a mostly vertical drag pulls the blind; a sideways one is left alone.
                if abs(value.translation.height) > abs(value.translation.width) { drag = value.translation.height }
            }
            .onEnded { value in
                if abs(value.translation.height) > abs(value.translation.width) {
                    if value.translation.height > 12 { toggle(to: true) } else if value.translation.height < -12 { toggle(to: false) }
                }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { drag = 0 }
            })
        .onHover { inside in
            guard inside != hovering else { return }
            hovering = inside
            if inside { NSCursor.pointingHand.push() } else { NSCursor.pop() }
        }
        // A pull that disappears under the pointer must not leave its cursor behind.
        .onDisappear { if hovering { NSCursor.pop(); hovering = false } }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: hovering)
        .help(expanded ? String(localized: "Sbalit kartu (mezerník)", comment: "Tooltip of the button that collapses a font card's styles, glyphs and info")
                       : (expandHelp ?? String(localized: "Řezy, glyfy a informace o písmu (mezerník)", comment: "Tooltip of the button that expands a font card")))
        .accessibilityLabel(expanded ? String(localized: "Sbalit kartu", comment: "VoiceOver label of the handle that closes a font card")
                                     : String(localized: "Rozbalit kartu", comment: "VoiceOver label of the handle that opens a font card"))
    }

    private func toggle(to open: Bool) {
        guard open != expanded else { return }
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) { expanded = open }
        if !open { afterClose() }
    }
}

/// The two shapes of the pull. In the middle of an open card, a quiet pill around the caret; on the card's
/// bottom edge, a rail across the whole width that follows the card's lower corners, like the bar of a blind.
/// Both stay quiet until the pointer is over them, as there is one on every card.
private struct PullShape: ViewModifier {
    let rail: Bool
    let lit: Bool
    let lean: CGFloat
    let ink: Color
    var space: Namespace.ID?
    /// Whether this pull holds the shape that travels between the two.
    var carries = false

    func body(content: Content) -> some View {
        if rail {
            content
                .offset(y: lean)
                .frame(maxWidth: .infinity)
                .frame(height: 16)
                .background { fill(UnevenRoundedRectangle(bottomLeadingRadius: LibraryTheme.cardRadius,
                                                          bottomTrailingRadius: LibraryTheme.cardRadius, style: .continuous),
                                   opacity: lit ? 1 : 0.6) }
                .contentShape(Rectangle())
        } else {
            content
                .frame(width: 40, height: 18)
                .background { fill(Capsule(), opacity: lit ? 1 : 0.7) }
                .offset(y: lean)
                .frame(width: 96, height: 22)
                .contentShape(Rectangle())
        }
    }

    /// The pull takes the palette's sage (alabaster), one step darker than the card: on light paper a
    /// quiet band that belongs with the linen background; on dark paper the same step up from the card.
    /// Yellow stays for activation and coral for what is current.
    private var tone: Color {
        let brightness = NSColor(ink).usingColorSpace(.sRGB)?.brightnessComponent ?? 1
        return brightness < 0.5 ? LibraryTheme.alabaster(.light) : ink.opacity(0.06)
    }

    /// The travelling shape keeps its identity in the shared namespace; the rail that stays behind on an
    /// open card gets a fresh one, which fades in as the shape leaves.
    @ViewBuilder private func fill(_ shape: some Shape, opacity: Double) -> some View {
        if carries, let space {
            shape.fill(tone.opacity(opacity)).matchedGeometryEffect(id: "pull", in: space)
        } else {
            shape.fill(tone.opacity(opacity))
        }
    }
}

/// "variable" on a small tag that hangs from the card's top edge. OpenType Font Variations has no standard mark;
/// the word is the one type designers use in any language. It opens the axis tester.
private struct VariableMark: View {
    let axes: [FontAxis]
    let ink: Color
    let open: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: open) {
            Text(verbatim: "variable")
                .font(.system(size: 10.5, weight: .semibold)).tracking(0.3)
                .foregroundStyle(ink.opacity(hovering ? 0.95 : 0.7))
                .padding(.horizontal, 9).frame(height: 21)
                // Flat at the top, where it meets the card's edge; rounded at the bottom, like a tag hanging from it.
                .background(ink.opacity(hovering ? 0.2 : 0.11), in: UnevenRoundedRectangle(bottomLeadingRadius: 7, bottomTrailingRadius: 7, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(String(localized: "Variabilní písmo, osy: \(axes.map(\.tag).joined(separator: ", ")). Kliknutím otevřete tester os.", comment: "Tooltip of the variable mark on a card. %@ lists the axis tags, such as wght, wdth"))
        .accessibilityLabel(String(localized: "Variabilní písmo", comment: "VoiceOver label of the variable mark on a font card"))
        .accessibilityHint(String(localized: "Otevře tester os", comment: "VoiceOver hint of the variable mark: opens the axis tester"))
    }
}

/// The Axes tab: a slider for every axis, two to a row. They set the card's own preview above, so the type
/// changes where it is largest; the Aa menu shares the same values.
struct AxisTester: View {
    let axes: [FontAxis]
    @Binding var values: AxisValues

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 32), GridItem(.flexible(), spacing: 32)], alignment: .leading, spacing: 16) {
                ForEach(axes) { axis in
                    AxisSlider(title: axis.name.isEmpty ? axis.tag : axis.name, suffix: axis.tag, limits: axis.range,
                               value: Binding(get: { axis.clamped(values[axis.id] ?? axis.initial) },
                                              set: { values[axis.id] = axis.clamped($0) }))
                }
            }
            HStack {
                Text(String(localized: "Posuvníky mění náhled nahoře.", comment: "Hint in the axis tester: the sliders change the card's preview above"))
                    .font(.callout).foregroundStyle(.secondary)
                Spacer()
                if !values.isEmpty {
                    Button(String(localized: "Obnovit hodnoty řezu", comment: "Button resetting variable axes to the style defaults")) { values = [:] }
                        .buttonStyle(WorkspaceButtonStyle(compact: true))
                }
            }
        }
    }
}

struct FamilyTags: View {
    let name: String
    let model: LibraryModel
    @State private var newTag = ""
    @State private var saving = false

    var body: some View {
        let assigned = model.tagsByFamily[name, default: []]
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(String(localized: "Nový tag", comment: "Section title in the tag panel for creating a tag"))
                HStack(spacing: 6) {
                    TextField(String(localized: "Například Titulky", comment: "Placeholder: example name of a new tag (e.g. Headlines)"), text: $newTag)
                        .accessibilityLabel(String(localized: "Název nového tagu", comment: "VoiceOver label of the new tag field"))
                        .modifier(WorkspaceField())
                        .onSubmit { update(tag: newTag, assigned: true) }
                    Button { update(tag: newTag, assigned: true) } label: { IconLabel(icon: "plus", title: String(localized: "Přidat", comment: "Button that creates the typed tag"), size: 12) }
                        .buttonStyle(WorkspaceButtonStyle(prominent: true))
                        .disabled(saving || newTag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            if !model.tags.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(String(localized: "Všechny tagy", comment: "Section title listing every tag in the library"))
                    VStack(spacing: 1) {
                        ForEach(model.tags, id: \.self) { tag in
                            OptionRow(title: tag, selected: assigned.contains(tag)) { update(tag: tag, assigned: !assigned.contains(tag)) }
                                .disabled(saving)
                        }
                    }
                }
            }
        }
    }

    private func update(tag: String, assigned: Bool) {
        guard !saving else { return }
        saving = true
        Task {
            if await model.setTag(tag, on: name, assigned: assigned), tag == newTag { newTag = "" }
            saving = false
        }
    }
}

/// How a card's preview is set: chosen in its Aa menu, shared by the card and its expanded styles.
struct TypeSettings: Equatable {
    enum Alignment: CaseIterable { case leading, center, trailing }
    enum LetterCase: CaseIterable { case asTyped, upper, lower, smallCaps }

    var alignment = Alignment.leading
    var letterCase = LetterCase.asTyped
    /// Features switched away from their default, by OpenType tag.
    var features: [String: Bool] = [:]
    var axes: AxisValues = [:]

    var isDefault: Bool { self == TypeSettings() }

    /// Features that are on unless switched off; every other discretionary feature starts off.
    static let onByDefault: Set<String> = ["liga", "calt", "clig"]

    func isOn(_ tag: String) -> Bool { features[tag] ?? Self.onByDefault.contains(tag) }

    func transform(_ text: String, language: String?) -> String {
        let locale = Locale(identifier: language ?? Locale.current.identifier)
        return switch letterCase {
        case .upper: text.uppercased(with: locale)
        case .lower: text.lowercased(with: locale)
        case .asTyped, .smallCaps: text
        }
    }

    /// The font with the chosen features and axis values; the size is kept.
    func apply(to font: CTFont) -> CTFont {
        var settings = features.map { tag, on in
            [kCTFontOpenTypeFeatureTag as String: tag, kCTFontOpenTypeFeatureValue as String: on ? 1 : 0] as [String: Any]
        }
        if letterCase == .smallCaps {
            settings.append([kCTFontOpenTypeFeatureTag as String: "smcp", kCTFontOpenTypeFeatureValue as String: 1])
        }
        var attributes: [String: Any] = [:]
        if !settings.isEmpty { attributes[kCTFontFeatureSettingsAttribute as String] = settings }
        if !axes.isEmpty {
            attributes[kCTFontVariationAttribute as String] = Dictionary(uniqueKeysWithValues: axes.map { (NSNumber(value: $0.key), NSNumber(value: $0.value)) })
        }
        guard !attributes.isEmpty else { return font }
        return CTFontCreateCopyWithAttributes(font, 0, nil, CTFontDescriptorCreateWithAttributes(attributes as CFDictionary))
    }

    /// OpenType features a reader would switch on or off by hand. Shaping features (ccmp, locl, kern, mark…) are left out.
    static func isDiscretionary(_ tag: String) -> Bool {
        let fixed: Set<String> = ["liga", "dlig", "calt", "clig", "hlig", "salt", "swsh", "cswh", "smcp", "c2sc", "pcap", "c2pc",
                                  "unic", "titl", "case", "onum", "lnum", "pnum", "tnum", "frac", "afrc", "zero", "sups",
                                  "subs", "sinf", "ordn", "hist", "ornm", "nalt"]
        if fixed.contains(tag) { return true }
        return (tag.hasPrefix("ss") || tag.hasPrefix("cv")) && Int(tag.dropFirst(2)) != nil
    }

    static func title(of tag: String) -> String {
        if tag.hasPrefix("ss"), let number = Int(tag.dropFirst(2)) {
            return String(localized: "Stylistická sada \(number)", comment: "OpenType feature ssXX. %lld is the set number")
        }
        if tag.hasPrefix("cv"), let number = Int(tag.dropFirst(2)) {
            return String(localized: "Varianta znaku \(number)", comment: "OpenType feature cvXX (character variant). %lld is its number")
        }
        return switch tag {
        case "liga": String(localized: "Standardní ligatury", comment: "OpenType feature liga")
        case "dlig": String(localized: "Volitelné ligatury", comment: "OpenType feature dlig")
        case "hlig": String(localized: "Historické ligatury", comment: "OpenType feature hlig")
        case "calt": String(localized: "Kontextové alternativy", comment: "OpenType feature calt")
        case "clig": String(localized: "Kontextové ligatury", comment: "OpenType feature clig")
        case "salt": String(localized: "Stylistické alternativy", comment: "OpenType feature salt")
        case "swsh", "cswh": String(localized: "Ozdobné tvary", comment: "OpenType feature swsh (swashes)")
        case "smcp": String(localized: "Kapitálky", comment: "OpenType feature smcp (small capitals)")
        case "c2sc": String(localized: "Verzálky na kapitálky", comment: "OpenType feature c2sc")
        case "pcap", "c2pc": String(localized: "Drobné kapitálky", comment: "OpenType feature pcap (petite capitals)")
        case "unic": String(localized: "Unicase", comment: "OpenType feature unic; keep the term")
        case "titl": String(localized: "Titulkové tvary", comment: "OpenType feature titl")
        case "case": String(localized: "Tvary pro verzálky", comment: "OpenType feature case (case-sensitive forms)")
        case "onum": String(localized: "Minuskové číslice", comment: "OpenType feature onum (old-style figures)")
        case "lnum": String(localized: "Verzálkové číslice", comment: "OpenType feature lnum (lining figures)")
        case "pnum": String(localized: "Proporcionální číslice", comment: "OpenType feature pnum")
        case "tnum": String(localized: "Tabulkové číslice", comment: "OpenType feature tnum")
        case "frac", "afrc": String(localized: "Zlomky", comment: "OpenType feature frac")
        case "zero": String(localized: "Přeškrtnutá nula", comment: "OpenType feature zero (slashed zero)")
        case "sups": String(localized: "Horní index", comment: "OpenType feature sups")
        case "subs", "sinf": String(localized: "Dolní index", comment: "OpenType feature subs")
        case "ordn": String(localized: "Řadové znaky", comment: "OpenType feature ordn (ordinals)")
        case "hist": String(localized: "Historické tvary", comment: "OpenType feature hist")
        case "ornm": String(localized: "Ornamenty", comment: "OpenType feature ornm")
        case "nalt": String(localized: "Alternativní zápis", comment: "OpenType feature nalt (alternate annotation forms)")
        case "kern": String(localized: "Vyrovnání párů (kerning)", comment: "OpenType feature kern")
        case "mark", "mkmk": String(localized: "Umístění diakritiky", comment: "OpenType features mark and mkmk: positioning of accents")
        case "cpsp": String(localized: "Prostrkání verzálek", comment: "OpenType feature cpsp (capital spacing)")
        case "locl": String(localized: "Místní tvary", comment: "OpenType feature locl (localized forms)")
        case "ccmp": String(localized: "Skládání znaků", comment: "OpenType feature ccmp (glyph composition)")
        default: tag
        }
    }
}

/// Several OpenType features for the filter: the chosen ones as chips, a field that suggests tags by code or name,
/// quick choices that switch on and off, and whether all or any one of them must be there.
private struct OpenTypeFeaturePicker: View {
    @Binding var feature: String
    @Binding var featureAny: Bool
    @Binding var draft: String
    @Environment(\.colorScheme) private var scheme
    @FocusState private var draftFocused: Bool

    private static let quick = ["liga", "dlig", "salt", "ss01", "smcp", "onum"]
    /// Tags offered while typing: the discretionary ones by name, plus the shaping features people look for.
    private static let known: [String] = ["liga", "dlig", "hlig", "calt", "clig", "salt", "swsh", "cswh", "smcp", "c2sc", "pcap", "c2pc",
                                          "unic", "titl", "case", "onum", "lnum", "pnum", "tnum", "frac", "afrc", "zero", "sups",
                                          "subs", "sinf", "ordn", "hist", "ornm", "nalt", "kern", "mark", "mkmk", "cpsp", "locl", "ccmp"]
        + (1...20).map { String(format: "ss%02d", $0) } + (1...20).map { String(format: "cv%02d", $0) }

    private var tags: [String] { FeatureTags.parse(feature) }

    private func set(_ tags: [String]) {
        feature = FeatureTags.join(tags)
        if tags.count < 2 { featureAny = false }
    }

    private func toggle(_ tag: String) {
        set(tags.contains(tag) ? tags.filter { $0 != tag } : tags + [tag])
    }

    private var suggestions: [String] {
        let typed = draft.trimmingCharacters(in: .whitespaces).lowercased()
        guard !typed.isEmpty else { return [] }
        return Self.known.filter { tag in
            !tags.contains(tag) && (tag.hasPrefix(typed) || TypeSettings.title(of: tag).lowercased().contains(typed))
        }.prefix(6).map { $0 }
    }

    /// Valid tags typed in the field join the chosen ones; an unknown but valid tag is accepted as typed.
    private func commit() {
        let typed = FeatureTags.parse(draft)
        if typed.isEmpty, let first = suggestions.first { set(tags + [first]) } else { set(tags + typed.filter { !tags.contains($0) }) }
        draft = ""
    }

    var body: some View {
        let ink = LibraryTheme.ink(scheme)
        let secondary = LibraryTheme.secondary(scheme)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                LibraryIcon(name: "search", size: 13).foregroundStyle(secondary)
                TextField(String(localized: "Kód nebo název funkce", comment: "Placeholder of the OpenType feature field, which accepts a tag such as ss01 or a feature name"), text: $draft)
                    .accessibilityLabel(String(localized: "Přidat funkci OpenType", comment: "VoiceOver label of the OpenType feature field"))
                    .focused($draftFocused)
                    .onSubmit(commit)
            }
            .modifier(WorkspaceField())
            .onChange(of: draft) { _, value in
                // Do not turn a partial feature name such as "tabu " into a tag.
                if let last = value.last, last == " " || last == "," || last == "+" {
                    let typed = FeatureTags.parse(value)
                    if !typed.isEmpty && typed.allSatisfy(Self.known.contains) { commit() }
                }
            }

            if draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let quickChoices = Self.quick.filter { !tags.contains($0) }
                if !quickChoices.isEmpty {
                    FlowLayout(spacing: 5) {
                        ForEach(quickChoices, id: \.self) { tag in
                            featureChip(tag, removing: false)
                        }
                    }
                }
            } else if draftFocused {
                let matches = suggestions.isEmpty ? FeatureTags.parse(draft).filter { !tags.contains($0) } : suggestions
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(matches, id: \.self) { tag in
                        Button { set(tags + [tag]); draft = "" } label: {
                            HStack(spacing: 8) {
                                Text(verbatim: tag).font(.system(size: 11.5, weight: .semibold).monospaced())
                                if TypeSettings.title(of: tag) != tag {
                                    Text(TypeSettings.title(of: tag)).font(.system(size: 12)).foregroundStyle(secondary)
                                }
                                Spacer(minLength: 0)
                                LibraryIcon(name: "plus", size: 12).foregroundStyle(secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(WorkspaceButtonStyle(compact: true))
                    }
                }
            }

            if !tags.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(tags, id: \.self) { tag in
                        featureChip(tag, removing: true)
                    }
                }
            }
            if tags.count > 1 {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Písmo musí mít", comment: "Label of the choice whether a font needs all chosen OpenType features or any one of them")
                        .font(.system(size: 11.5)).foregroundStyle(secondary)
                    HStack(spacing: 3) {
                        matchOption(String(localized: "Všechny", comment: "OpenType filter: the font needs every chosen feature"), any: false)
                        matchOption(String(localized: "Kteroukoli", comment: "OpenType filter: any one of the chosen features is enough"), any: true)
                    }
                    .padding(3)
                    .background(ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 9))
                }
            }
        }
    }

    private func featureChip(_ tag: String, removing: Bool) -> some View {
        let ink = LibraryTheme.ink(scheme)
        let title = TypeSettings.title(of: tag)
        return Button { toggle(tag) } label: {
            HStack(spacing: 5) {
                LibraryIcon(name: removing ? "x" : "plus", size: 10)
                Text(verbatim: tag).font(.system(size: 11.5, weight: .semibold).monospaced())
            }
            .padding(.horizontal, 8)
            .frame(minHeight: 26)
            .foregroundStyle(removing ? LibraryTheme.accent(scheme) : ink)
            .background((removing ? LibraryTheme.accent(scheme) : ink).opacity(removing ? 0.12 : 0.06),
                        in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(removing
            ? String(localized: "Odebrat \(title) (\(tag))", comment: "VoiceOver label of a chosen OpenType feature chip; activating it removes the feature. First %@ the feature name, second its tag")
            : title)
    }

    private func matchOption(_ label: String, any: Bool) -> some View {
        let selected = featureAny == any
        return Button { featureAny = any } label: {
            HStack(spacing: 5) {
                if selected { LibraryIcon(name: "check", size: 11) }
                Text(label)
            }
            .font(.system(size: 11.5, weight: selected ? .semibold : .regular))
            .frame(maxWidth: .infinity, minHeight: 26)
            .foregroundStyle(selected ? LibraryTheme.accent(scheme) : LibraryTheme.ink(scheme))
            .background(selected ? LibraryTheme.card(scheme) : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

}

/// The Aa menu of a card: alignment, letter case, the font's own OpenType features and its axes.
struct TypographyPanel: View {
    let entry: LibraryFamily.Entry
    @Binding var settings: TypeSettings
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        SpecimenFaceView(entry: entry) { source in
            let features = FontCoverage(font: source.base).features.filter(TypeSettings.isDiscretionary).sorted(by: Self.order)
            content(features: features, axes: source.axes)
        }
        .frame(width: 300)
        .padding(18)
    }

    private func content(features: [String], axes: [FontAxis]) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            section(String(localized: "Zarovnání", comment: "Aa menu section: text alignment")) {
                HStack(spacing: 4) {
                    choice(icon: "align-left", label: String(localized: "Vlevo", comment: "Alignment option: left (leading)"), on: settings.alignment == .leading) { settings.alignment = .leading }
                    choice(icon: "align-center", label: String(localized: "Na střed", comment: "Alignment option: centre"), on: settings.alignment == .center) { settings.alignment = .center }
                    choice(icon: "align-right", label: String(localized: "Vpravo", comment: "Alignment option: right (trailing)"), on: settings.alignment == .trailing) { settings.alignment = .trailing }
                }
            }
            section(String(localized: "Velikost písmen", comment: "Aa menu section: letter case")) {
                HStack(spacing: 4) {
                    caseChoice("Aa", String(localized: "Jak je napsáno", comment: "Letter case option: as typed"), .asTyped)
                    caseChoice("AA", String(localized: "Verzálky", comment: "Letter case option: all capitals"), .upper)
                    caseChoice("aa", String(localized: "Minusky", comment: "Letter case option: all lowercase"), .lower)
                    if features.contains("smcp") {
                        caseChoice(String(localized: "Kap.", comment: "Short label of the small capitals option; keep very short"), String(localized: "Kapitálky", comment: "OpenType feature smcp (small capitals)"), .smallCaps)
                    }
                }
            }
            section(String(localized: "Funkce OpenType", comment: "Filter section title: filter by OpenType layout feature (ligatures, stylistic sets…)")) {
                let toggles = features.filter { $0 != "smcp" }
                if toggles.isEmpty {
                    Text(String(localized: "Písmo nemá volitelné funkce.", comment: "Aa menu: the font has no optional OpenType features"))
                        .font(.system(size: 11.5)).foregroundStyle(LibraryTheme.secondary(scheme))
                } else {
                    ScrollView {
                        VStack(spacing: 2) {
                            ForEach(toggles, id: \.self) { tag in
                                Toggle(isOn: Binding(get: { settings.isOn(tag) }, set: { on in
                                    settings.features[tag] = on == TypeSettings.onByDefault.contains(tag) ? nil : on
                                })) {
                                    HStack(spacing: 8) {
                                        Text(TypeSettings.title(of: tag)).font(.system(size: 12.5)).lineLimit(1)
                                        Spacer(minLength: 4)
                                        Text(verbatim: tag).font(.system(size: 10.5).monospaced()).foregroundStyle(LibraryTheme.secondary(scheme))
                                    }
                                }
                                .toggleStyle(.switch)
                                .controlSize(.mini)
                                .tint(LibraryTheme.accent(scheme))
                                .frame(minHeight: 24)
                            }
                        }
                    }
                    // A popover gives a scroll view no height of its own, so it is sized to its rows, up to nine.
                    .frame(height: CGFloat(min(toggles.count, 9)) * 26)
                }
            }
            AxisControls(axes: axes, values: $settings.axes)
            if !settings.isDefault {
                Hairline()
                Button { settings = TypeSettings() } label: {
                    IconLabel(icon: "x", title: String(localized: "Obnovit výchozí sazbu", comment: "Aa menu button that resets alignment, case, features and axes"), size: 12)
                }
                .buttonStyle(WorkspaceButtonStyle())
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) { SectionLabel(title); content() }
    }

    private func choice(icon: String, label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { LibraryIcon(name: icon, size: 15).frame(width: 30, height: 20) }
            .buttonStyle(WorkspaceButtonStyle(prominent: on, compact: true))
            .help(label)
            .accessibilityLabel(label)
            .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func caseChoice(_ short: String, _ label: String, _ value: TypeSettings.LetterCase) -> some View {
        Button { settings.letterCase = value } label: {
            Text(verbatim: short).font(.system(size: 12, weight: .semibold)).frame(minWidth: 30, minHeight: 20)
        }
        .buttonStyle(WorkspaceButtonStyle(prominent: settings.letterCase == value, compact: true))
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(settings.letterCase == value ? .isSelected : [])
    }

    /// Named features first in a reading order, then stylistic sets and character variants by number.
    private static func order(_ a: String, _ b: String) -> Bool {
        func rank(_ tag: String) -> Int { tag.hasPrefix("ss") ? 1 : tag.hasPrefix("cv") ? 2 : 0 }
        return rank(a) != rank(b) ? rank(a) < rank(b) : a < b
    }
}

/// Switching single styles of a library family, handed down by the library so the style list need not know the model.
struct StyleActivation {
    var state: @MainActor (LibraryFamily.Entry) -> StyleActivationState? = { _ in nil }
    var set: @MainActor (LibraryFamily.Entry, Bool) -> Void = { _, _ in }
    var only: @MainActor (LibraryFamily.Entry) -> Void = { _ in }
    var remove: (@MainActor (LibraryFamily.Entry) -> Void)? = nil
}

extension EnvironmentValues {
    @Entry var styleActivation = StyleActivation()
}

/// Every style of a family under one another, ordered by width, then weight, uprights before their italics.
struct FontStyleLabel: View {
    let name: String
    let weight: Int?
    var selected = false
    let secondary: Color

    var body: some View {
        Text(name).font(.system(size: 11.5, weight: selected ? .semibold : .medium))
        if let weight, weight > 0 {
            Text(verbatim: "\(weight)").font(.system(size: 11).monospacedDigit())
                .foregroundStyle(secondary)
        }
    }
}

struct FamilyStyles: View {
    private struct Order: Sendable { let id: String; let weight: Int; let width: Int; let italic: Bool }

    @ViewBuilder private func styleMenu(_ entry: LibraryFamily.Entry, _ style: StyleActivationState) -> some View {
        if style.isOn {
            Button(String(localized: "Deaktivovat tento řez", comment: "Menu item switching one style of a family off")) { activation.set(entry, false) }
        } else {
            Button(String(localized: "Aktivovat tento řez", comment: "Menu item switching one style of a family on, leaving the others as they are")) { activation.set(entry, true) }
        }
        Button(String(localized: "Aktivovat jen tento řez", comment: "Menu item switching one style on and every other style of the family off")) { activation.only(entry) }
        if entry.file != nil, let remove = activation.remove {
            Divider()
            Button(String(localized: "Odebrat z knihovny", comment: "Menu action to deactivate and trash the managed font file"), role: .destructive) { remove(entry) }
        }
    }

    /// The tooltip of a style's bolt; a style sharing its file says that the others come with it.
    private static func help(_ entry: LibraryFamily.Entry, _ style: StyleActivationState) -> String {
        let action = style.isOn
            ? String(localized: "Řez \(entry.face.style) je aktivní. Kliknutím ho deaktivujete.", comment: "Tooltip of a style's bolt when on. %@ is the style name")
            : String(localized: "Aktivovat jen řez \(entry.face.style)", comment: "Tooltip of a style's bolt when off. %@ is the style name")
        guard style.sharedFile > 0 else { return action }
        return action + "\n" + String(localized: "Je v jednom souboru s dalšími řezy (\(style.sharedFile)), macOS je přepne spolu s ním.", comment: "Tooltip addition when a style shares its font file (variable font or collection) with others. The number counts the other styles")
    }

    /// The OS/2 width class (1…9) nearest to a wdth axis value in percent.
    nonisolated static func widthClass(_ percent: Double) -> Int {
        let classes: [Double] = [50, 62.5, 75, 87.5, 100, 112.5, 125, 150, 200]
        return (classes.enumerated().min { abs($0.element - percent) < abs($1.element - percent) }?.offset ?? 4) + 1
    }

    let entries: [LibraryFamily.Entry]
    let text: String
    var language: String? = nil
    let color: NSColor
    let size: CGFloat
    let settings: TypeSettings
    let secondaryOpacity: Double
    var wrapsPreview = false
    var inspectorInset: CGFloat? = nil
    @Binding var selectedID: String
    @State private var order: [Order] = []
    @State private var hovered: String?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.styleActivation) private var activation

    var body: some View {
        let highlightInset = inspectorInset ?? 18
        let ranked = order.compactMap { item in entries.first { $0.id == item.id }.map { ($0, item) } }
        VStack(alignment: .leading, spacing: 4) {
            ForEach(ranked, id: \.0.id) { entry, item in
                let current = entry.id == selectedID
                let style = activation.state(entry)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        FontStyleLabel(name: entry.face.style, weight: item.weight, selected: current,
                                       secondary: Color(color).opacity(secondaryOpacity))
                        if let style {
                            // Each style can be switched on its own, right beside its name, so the switch reads as
                            // part of the label. An inactive bolt stays out of sight until the row is pointed at,
                            // so a long family is not a column of grey outlines.
                            ActivationBolt(kind: .library(style.isOn ? .on : .off), busy: style.busy,
                                           styleHelp: Self.help(entry, style)) { activation.set(entry, !style.isOn) }
                                .frame(height: 16)
                                .padding(.leading, -2)
                                .opacity(style.isOn || current || hovered == entry.id ? 1 : 0)
                        }
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Color(color))
                    // The dot hangs in the margin, centred on the label line, with as much room before the field's edge as after.
                    .overlay(alignment: .leading) {
                        if current { Circle().fill(LibraryTheme.accent(scheme)).frame(width: 6, height: 6).offset(x: -12) }
                    }
                    FontPreview(entry: entry, text: text, language: language, feature: nil, featureText: "", color: color, size: size,
                                settings: settings, wraps: wrapsPreview)
                }
                // The style shown in the card above sits on a quiet field, like a selected row in a list, with a coral
                // dot in the margin: no line of its own, so nothing meets the coral rule of the open tab above.
                // Extend the field into the margin while keeping the sample aligned with the tabs.
                .padding(.horizontal, highlightInset)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(color).opacity(current ? 0.07 : (hovered == entry.id ? 0.035 : 0)),
                            in: RoundedRectangle(cornerRadius: inspectorInset == nil ? 10 : 0, style: .continuous))
                .padding(.horizontal, -highlightInset)
                .contentShape(Rectangle())
                .onHover { hovered = $0 ? entry.id : (hovered == entry.id ? nil : hovered) }
                .onTapGesture { selectedID = entry.id }
                .contextMenu { if let style { styleMenu(entry, style) } }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(current ? .isSelected : [])
                .accessibilityValue(style.map { $0.isOn ? String(localized: "Aktivní", comment: "Switch label: the font is active in macOS for other apps")
                                                       : String(localized: "Neaktivní", comment: "Switch label: the font is not active in macOS") } ?? "")
                .accessibilityAction { selectedID = entry.id }
                .accessibilityActions { if let style { styleMenu(entry, style) } }
            }
        }
        .task(id: entries.map(\.id)) {
            let items = entries.map { ($0.id, $0.searchEntry) }
            let result = await Task.detached(priority: .userInitiated) {
                items.map { id, item -> Order in
                    guard let font = FontSearch.font(for: item, size: 12) else { return Order(id: id, weight: 0, width: 5, italic: false) }
                    let italic = CTFontGetSymbolicTraits(font).contains(.traitItalic)
                    // A named instance of a variable font shares the default's OS/2 table, so every style would read
                    // 400: its own wght and wdth axis values say where it really sits.
                    let variation = CTFontCopyVariation(font) as? [NSNumber: NSNumber] ?? [:]
                    let wght = variation[NSNumber(value: 0x77676874)]?.doubleValue
                    let wdth = variation[NSNumber(value: 0x77647468)]?.doubleValue
                    if wght != nil || wdth != nil {
                        let os2 = (CTFontCopyTable(font, CTFontTableTag(kCTFontTableOS2), []) as Data?).map { [UInt8]($0.prefix(8)) }
                        let tableWeight = os2.map { $0.count >= 8 ? Int($0[4]) << 8 | Int($0[5]) : 0 } ?? 0
                        let tableWidth = os2.map { $0.count >= 8 ? Int($0[6]) << 8 | Int($0[7]) : 5 } ?? 5
                        return Order(id: id, weight: wght.map { Int($0.rounded()) } ?? tableWeight,
                                     width: wdth.map(Self.widthClass) ?? tableWidth, italic: italic)
                    }
                    if let table = CTFontCopyTable(font, CTFontTableTag(kCTFontTableOS2), []) as Data?, table.count >= 8 {
                        let bytes = [UInt8](table.prefix(8))
                        return Order(id: id, weight: Int(bytes[4]) << 8 | Int(bytes[5]), width: Int(bytes[6]) << 8 | Int(bytes[7]), italic: italic)
                    }
                    // No OS/2 table: fall back to Core Text's weight trait, -1…1 mapped onto 100…900.
                    let traits = CTFontCopyTraits(font) as? [String: Any]
                    let weight = (traits?[kCTFontWeightTrait as String] as? Double).map { Int(500 + $0 * 400) } ?? 0
                    return Order(id: id, weight: weight, width: 5, italic: italic)
                }
                .sorted {
                    // Normal width first, then narrower to wider; within a width, light to heavy, roman before italic.
                    let a = (abs($0.width - 5), $0.width, $0.weight, $0.italic ? 1 : 0)
                    let b = (abs($1.width - 5), $1.width, $1.weight, $1.italic ? 1 : 0)
                    return a < b
                }
            }.value
            guard !Task.isCancelled else { return }
            order = result
        }
    }
}
