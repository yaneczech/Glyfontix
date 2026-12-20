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
    let shapeDomains: [ShapeFilter.Axis: ClosedRange<Double>]?
    @State private var languageSearch = ""
    @State private var showsLanguages = false
    /// The tag being typed, before it joins the chosen ones.
    @State private var featureDraft = ""
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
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
            section(String(localized: "Funkce OpenType", comment: "Filter section title: filter by OpenType layout feature (ligatures, stylistic sets…)"), hint: String(localized: "Napište kód nebo název funkce, například ss01 nebo číslice. Vybrat jde víc funkcí najednou.", comment: "Hint under the OpenType feature filter. ss01 is a feature tag; keep it. 'číslice' is an example of a feature name to search for")) {
                OpenTypeFeaturePicker(feature: $feature, featureAny: $featureAny, draft: $featureDraft)
                if !FeatureTags.parse(feature).isEmpty {
                    TextField(String(localized: "Text k ověření, například ffi", comment: "Placeholder: text used to check whether the feature changes the glyphs. Keep ffi or use a typical ligature of your language"), text: $context)
                        .accessibilityLabel(String(localized: "Text pro ověření alternativy OpenType", comment: "VoiceOver label of the OpenType check text field"))
                        .modifier(WorkspaceField())
                    Text(String(localized: "Prázdný text zobrazí všechny řezy s danou funkcí.", comment: "Hint: leaving the check text empty lists every style that has the feature"))
                        .font(.system(size: 11)).foregroundStyle(LibraryTheme.secondary(scheme))
                }
            }
            section(String(localized: "Tvar", comment: "Filter section title: filter fonts by measured letter shape"), hint: String(localized: "Měří se běžný řez každé rodiny. Rozsah posuvníků odpovídá písmům v aktuálním zdroji.", comment: "Hint under the Shape filter")) {
                ShapeFilterSection(shape: $shape, domains: shapeDomains)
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
            } label: { IconLabel(icon: "x", title: String(localized: "Vymazat filtry", comment: "Button that resets all filters"), size: 12) }
            .buttonStyle(WorkspaceButtonStyle())
        }
    }

    private func section<Content: View>(_ title: String, hint: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title)
            content()
            Text(hint).font(.system(size: 11)).foregroundStyle(LibraryTheme.secondary(scheme))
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
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).lineLimit(1).font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                    if let detail {
                        Text(detail).font(.system(size: 11)).foregroundStyle(LibraryTheme.secondary(scheme)).lineLimit(1)
                    }
                }
                Spacer()
                if selected { LibraryIcon(name: "check", size: 13).foregroundStyle(LibraryTheme.accent(scheme)) }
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
    var compare: () -> Void = {}
    var findSimilar: () -> Void = {}
    let openSpecimen: () -> Void
    /// Scrolls the card's top back into view, after it closed from far below.
    var revealTop: () -> Void = {}
    @Binding var expanded: Bool
    @Binding var settings: TypeSettings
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

    var body: some View {
        if let entry = family.entries.first(where: { $0.id == selectedID }) ?? family.entries.first {
            VStack(alignment: .leading, spacing: 18) {
                FontPreview(entry: entry, text: text, language: language, feature: feature, featureText: featureText,
                            featureLanguage: featureLanguage, color: inkColor, size: size, settings: settings)
                metadata(entry)
                if expanded {
                    // A single style has nothing to stack, so its card opens on the glyphs.
                    let current = (tab == .styles && family.entries.count < 2) || (tab == .axes && axes.isEmpty) ? CardTab.glyphs : tab
                    VStack(alignment: .leading, spacing: 16) {
                        // The same pull right under the row: a long open card closes where it was opened.
                        CardPull(expanded: $expanded, ink: ink, secondary: ink.opacity(secondaryOpacity), space: pullSpace)
                            .frame(maxWidth: .infinity)
                            .padding(.top, -14)
                            .padding(.bottom, -10)
                        CardTabs(selection: Binding(get: { current }, set: { tab = $0 }), showsStyles: family.entries.count > 1,
                                 showsAxes: !axes.isEmpty, ink: ink, secondary: ink.opacity(secondaryOpacity))
                        switch current {
                        case .styles:
                            FamilyStyles(entries: family.entries, text: text, language: language, color: inkColor,
                                         size: max(24, (size * 0.6).rounded()), settings: settings, secondaryOpacity: secondaryOpacity,
                                         selectedID: $selectedID)
                        case .glyphs:
                            GlyphGrid(entry: entry, color: inkColor, secondaryOpacity: secondaryOpacity)
                        case .info:
                            FontInfoView(entry: entry, color: inkColor, secondaryOpacity: secondaryOpacity)
                        case .axes:
                            AxisTester(axes: axes, values: $settings.axes)
                        }
                    }
                    .padding(.bottom, 8)
                    // The blind unrolls: the content settles down from the row while the card's edge moves down.
                    .transition(reduceMotion ? .identity : .opacity.combined(with: .offset(y: -8)))
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 26)
            // Room for the rail (16 pt) and 12 pt of air between it and the row above.
            .padding(.bottom, 28)
            // A variable font says so, faded, in the corner; the mark opens its axis tester.
            .overlay(alignment: .topTrailing) {
                if !axes.isEmpty {
                    VariableMark(axes: axes, ink: ink) { tab = .axes; expanded = true }
                        .padding(.top, 10).padding(.trailing, 14)
                }
            }
            .task(id: entry.id) {
                let item = entry.searchEntry
                let result = await Task.detached(priority: .utility) { SpecimenFont(entry: item)?.axes ?? [] }.value
                guard !Task.isCancelled else { return }
                axes = result
            }
            // The pull of a roller blind: the card opens downwards by its bottom edge.
            .overlay(alignment: .bottom) {
                CardPull(expanded: $expanded, ink: ink, secondary: ink.opacity(secondaryOpacity), afterClose: revealTop, rail: true, space: pullSpace)
            }
            .foregroundStyle(ink)
            .background(paper, in: RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous))
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous)
                        .strokeBorder(LibraryTheme.accent(scheme), lineWidth: 2)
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
    }

    private func metadataRow(_ entry: LibraryFamily.Entry, compact: Bool) -> some View {
        let secondary = ink.opacity(secondaryOpacity)
        return HStack(spacing: compact ? 8 : 14) {
            // The bolt's 28 pt target overhangs its 18 pt mark by 5 pt; the mark itself lines up with the card text.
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
            }
            // In a narrow window the name keeps its room longest; the source or tags give way first.
            .layoutPriority(1)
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
                    .font(.system(size: 12)).foregroundStyle(ink).lineLimit(1).fixedSize()
            }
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
}

/// The pull of a roller blind on a card's bottom edge: click it, or drag it down, to open the card on its styles,
/// glyphs and info. While the card is open the same pull also sits right under the row, where the eye still is,
/// so a long card closes without scrolling to its end. The arrow says which way the card will move.
private struct CardPull: View {
    @Binding var expanded: Bool
    let ink: Color
    let secondary: Color
    /// Runs after the pull at the bottom of an open card closed it, to bring the card back into view.
    var afterClose: () -> Void = {}
    /// The bottom rail of the blind: the full width of the card's bottom edge, not a pill in the middle.
    var rail = false
    /// Shared with the card's other pull, so the shape can move between them.
    var space: Namespace.ID? = nil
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
                       : String(localized: "Řezy, glyfy a informace o písmu (mezerník)", comment: "Tooltip of the button that expands a font card"))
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

/// "variable", faded, in a variable font's card corner. OpenType Font Variations has no standard mark;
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
                .foregroundStyle(ink.opacity(hovering ? 0.85 : 0.45))
                .padding(.horizontal, 6).frame(height: 17)
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(ink.opacity(hovering ? 0.6 : 0.25), lineWidth: 1))
                .frame(minWidth: 28, minHeight: 24)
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
private struct AxisTester: View {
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
        VStack(alignment: .leading, spacing: 8) {
            if !tags.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(tags, id: \.self) { tag in
                        Button { toggle(tag) } label: {
                            HStack(spacing: 5) {
                                Text(verbatim: tag).font(.system(size: 11.5, weight: .semibold).monospaced())
                                LibraryIcon(name: "x", size: 10)
                            }
                        }
                        .buttonStyle(WorkspaceButtonStyle(prominent: true, compact: true))
                        .help(TypeSettings.title(of: tag))
                        .accessibilityLabel(String(localized: "Odebrat \(TypeSettings.title(of: tag)) (\(tag))", comment: "VoiceOver label of a chosen OpenType feature chip; activating it removes the feature. First %@ the feature name, second its tag"))
                    }
                }
                if tags.count > 1 {
                    Picker(String(localized: "Písmo musí mít", comment: "Label of the choice whether a font needs all chosen OpenType features or any one of them"), selection: $featureAny) {
                        Text(String(localized: "Všechny", comment: "OpenType filter: the font needs every chosen feature")).tag(false)
                        Text(String(localized: "Kteroukoli", comment: "OpenType filter: any one of the chosen features is enough")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .controlSize(.small)
                }
            }
            TextField(String(localized: "Kód nebo název funkce", comment: "Placeholder of the OpenType feature field, which accepts a tag such as ss01 or a feature name"), text: $draft)
                .accessibilityLabel(String(localized: "Přidat funkci OpenType", comment: "VoiceOver label of the OpenType feature field"))
                .modifier(WorkspaceField())
                .onSubmit(commit)
                .onChange(of: draft) { _, value in
                    // A space or comma after a tag adds it, like typing several codes in a row.
                    if let last = value.last, last == " " || last == "," || last == "+" {
                        let typed = FeatureTags.parse(value)
                        // Only known tags: "tabu " on the way to "tabulkové" must not become a tag.
                        if !typed.isEmpty && typed.allSatisfy(Self.known.contains) { commit() }
                    }
                }
            if !suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(suggestions, id: \.self) { tag in
                        Button { set(tags + [tag]); draft = "" } label: {
                            HStack(spacing: 8) {
                                Text(verbatim: tag).font(.system(size: 11.5, weight: .semibold).monospaced())
                                Text(TypeSettings.title(of: tag) == tag ? "" : TypeSettings.title(of: tag))
                                    .font(.system(size: 12)).foregroundStyle(LibraryTheme.secondary(scheme))
                                Spacer(minLength: 0)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(WorkspaceButtonStyle(compact: true))
                    }
                }
            }
            HStack(spacing: 4) {
                ForEach(Self.quick, id: \.self) { code in
                    let on = tags.contains(code)
                    Button(code) { toggle(code) }
                        .font(.system(size: 11.5).monospaced())
                        .buttonStyle(WorkspaceButtonStyle(prominent: on, compact: true))
                        .help(TypeSettings.title(of: code))
                        .accessibilityLabel(TypeSettings.title(of: code))
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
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

/// Every style of a family under one another, ordered by width, then weight, uprights before their italics.
struct FamilyStyles: View {
    private struct Order: Sendable { let id: String; let weight: Int; let width: Int; let italic: Bool }

    let entries: [LibraryFamily.Entry]
    let text: String
    var language: String? = nil
    let color: NSColor
    let size: CGFloat
    let settings: TypeSettings
    let secondaryOpacity: Double
    @Binding var selectedID: String
    @State private var order: [Order] = []
    @State private var hovered: String?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let ranked = order.compactMap { item in entries.first { $0.id == item.id }.map { ($0, item) } }
        VStack(alignment: .leading, spacing: 4) {
            ForEach(ranked, id: \.0.id) { entry, item in
                let current = entry.id == selectedID
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(entry.face.style).font(.system(size: 11.5, weight: current ? .semibold : .medium))
                        if item.weight > 0 {
                            Text(verbatim: "\(item.weight)").font(.system(size: 11).monospacedDigit())
                                .foregroundStyle(Color(color).opacity(secondaryOpacity))
                        }
                    }
                    .foregroundStyle(Color(color))
                    // The dot hangs in the margin, centred on the label line, with as much room before the field's edge as after.
                    .overlay(alignment: .leading) {
                        if current { Circle().fill(LibraryTheme.accent(scheme)).frame(width: 6, height: 6).offset(x: -12) }
                    }
                    FontPreview(entry: entry, text: text, language: language, feature: nil, featureText: "", color: color, size: size, settings: settings)
                }
                // The style shown in the card above sits on a quiet field, like a selected row in a list, with a coral
                // dot in the margin: no line of its own, so nothing meets the coral rule of the open tab above.
                // The field bleeds 18 pt into the margin, so the type keeps its column with the tabs.
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(color).opacity(current ? 0.07 : (hovered == entry.id ? 0.035 : 0)),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.horizontal, -18)
                .contentShape(Rectangle())
                .onHover { hovered = $0 ? entry.id : (hovered == entry.id ? nil : hovered) }
                .onTapGesture { selectedID = entry.id }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(current ? .isSelected : [])
                .accessibilityAction { selectedID = entry.id }
            }
        }
        .task(id: entries.map(\.id)) {
            let items = entries.map { ($0.id, $0.searchEntry) }
            let result = await Task.detached(priority: .userInitiated) {
                items.map { id, item -> Order in
                    guard let font = FontSearch.font(for: item, size: 12) else { return Order(id: id, weight: 0, width: 5, italic: false) }
                    let italic = CTFontGetSymbolicTraits(font).contains(.traitItalic)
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
