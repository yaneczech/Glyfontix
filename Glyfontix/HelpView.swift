import SwiftUI

struct GlyfontixHelp: View {
    var shortcutsOnly = false
    var startTour: () -> Void = {}
    @Environment(\.colorScheme) private var scheme
    @Environment(\.openURL) private var openURL: OpenURLAction
    @State private var query = ""
    @State private var selection = "start"
    @FocusState private var focusedChapter: String?

    private static let shortcutsID = "shortcuts"

    private struct Shortcut {
        let keys: String
        let text: String
    }

    private var shortcutGroups: [(title: String, rows: [Shortcut])] {
        [
            (String(localized: "V hlavním okně"), [
                Shortcut(keys: "⌘O", text: String(localized: "Přidat písma")),
                Shortcut(keys: "⌘F", text: String(localized: "Přejít do hledání písem")),
                Shortcut(keys: "⌘,", text: String(localized: "Otevřít Nastavení")),
                Shortcut(keys: "⌘1", text: String(localized: "Otevřít Písma")),
                Shortcut(keys: "⌘2", text: String(localized: "Otevřít Písmolijny")),
                Shortcut(keys: "⌘3", text: String(localized: "Otevřít Párování")),
                Shortcut(keys: "⌘4", text: String(localized: "Otevřít Google Fonts")),
                Shortcut(keys: "⌘5", text: String(localized: "Otevřít Typografii")),
                Shortcut(keys: "⌘=", text: String(localized: "Zvětšit náhled o 8 bodů")),
                Shortcut(keys: "⌘-", text: String(localized: "Zmenšit náhled o 8 bodů")),
                Shortcut(keys: "⌘⇧N", text: String(localized: "Přepnout negativ všech náhledů")),
                Shortcut(keys: "⌘⇧P", text: String(localized: "Zobrazit nebo skrýt Porovnání")),
                Shortcut(keys: "⌘[", text: String(localized: "Vrátit se z písmolijny nebo z podobných písem")),
                Shortcut(keys: "Esc", text: String(localized: "Ukončit prohlídku, zavřít detail či vzorník nebo zrušit výběr")),
            ]),
            (String(localized: "Po kliknutí do seznamu písem"), [
                Shortcut(keys: "↑ / ↓", text: String(localized: "Vybrat rodinu nahoře nebo dole")),
                Shortcut(keys: "← / →", text: String(localized: "V Řádcích změnit řez, v Kartách vybrat sousední kartu")),
                Shortcut(keys: "⇧ + ↑ / ↓", text: String(localized: "Rozšířit výběr nahoru nebo dolů")),
                Shortcut(keys: "⇧ + ← / →", text: String(localized: "Rozšířit výběr doleva nebo doprava v Kartách")),
                Shortcut(keys: "⌘A", text: String(localized: "Vybrat všechny zobrazené rodiny")),
                Shortcut(keys: String(localized: "Mezerník"), text: String(localized: "V Řádcích rozbalit nebo sbalit vybrané rodiny, v Kartách otevřít nebo zavřít boční detail")),
                Shortcut(keys: "Return", text: String(localized: "Otevřít vzorník vybrané rodiny")),
                Shortcut(keys: "N", text: String(localized: "Přepnout světlý text na tmavém pozadí u výběru")),
                Shortcut(keys: "P", text: String(localized: "Přidat vybrané řezy do Porovnání")),
                Shortcut(keys: "S", text: String(localized: "Najít podobná písma")),
            ]),
            (String(localized: "V poli velikosti náhledu"), [
                Shortcut(keys: "↑ / ↓", text: String(localized: "Zvětšit nebo zmenšit náhled o 1 bod")),
            ]),
        ]
    }

    private func matches(_ text: String) -> Bool {
        let words = query.split(whereSeparator: \.isWhitespace)
        return words.allSatisfy { text.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    private var visibleShortcutGroups: [(title: String, rows: [Shortcut])] {
        shortcutGroups.compactMap { group in
            let rows = group.rows.filter { matches(group.title + " " + $0.keys + " " + $0.text) }
            return rows.isEmpty ? nil : (group.title, rows)
        }
    }

    private var visibleChapters: [HelpChapter] {
        HelpContent.chapters.compactMap { chapter in
            if query.isEmpty { return chapter }
            let sections = chapter.sections.filter { matches($0.title + " " + $0.text) }
            let titleHit = matches(chapter.title)
            if sections.isEmpty && !titleHit { return nil }
            return HelpChapter(id: chapter.id, icon: chapter.icon, title: chapter.title, sections: titleHit && sections.isEmpty ? chapter.sections : sections)
        }
    }

    private var showsShortcutsEntry: Bool { query.isEmpty || !visibleShortcutGroups.isEmpty || matches(String(localized: "Klávesové zkratky")) }

    private var visibleIDs: [String] {
        visibleChapters.map(\.id) + (showsShortcutsEntry ? [Self.shortcutsID] : [])
    }

    private var currentID: String {
        let ids = visibleIDs
        return ids.contains(selection) ? selection : (ids.first ?? selection)
    }

    private var manualURL: URL {
        let czech = Bundle.main.preferredLocalizations.first?.hasPrefix("cs") == true
        return URL(string: "https://github.com/yaneczech/Glyfontix/blob/main/docs/" + (czech ? "MANUAL.cs.md" : "MANUAL.md"))!
    }

    var body: some View {
        Group {
            if shortcutsOnly { shortcutsPage } else { helpBrowser }
        }
        .foregroundStyle(LibraryTheme.ink(scheme))
        .background(LibraryTheme.surface(scheme))
    }

    private var shortcutsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Klávesové zkratky").font(LibraryTheme.heading(size: 32)).accessibilityAddTraits(.isHeader)
                shortcutsTable(filtering: false)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(26)
        }
        .frame(minWidth: 570, minHeight: 400)
    }

    private func shortcutsTable(filtering: Bool) -> some View {
        let groups = filtering ? visibleShortcutGroups : shortcutGroups
        return VStack(alignment: .leading, spacing: 18) {
            Text(String(localized: "⌘ je Command, ⇧ je Shift a Esc je Escape. Klávesy ve zkratce stiskněte současně. Lomítko znamená, že si vyberete jednu z kláves."))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(groups.indices, id: \.self) { index in
                let group = groups[index]
                VStack(alignment: .leading, spacing: 8) {
                    Text(group.title).font(.headline).accessibilityAddTraits(.isHeader)
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                        ForEach(group.rows.indices, id: \.self) { rowIndex in
                            let row = group.rows[rowIndex]
                            GridRow(alignment: .firstTextBaseline) {
                                Text(row.keys).font(.system(.body, design: .monospaced))
                                    .frame(width: 105, alignment: .leading)
                                Text(row.text)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityElement(children: .combine)
                            if rowIndex < group.rows.count - 1 {
                                Divider().gridCellUnsizedAxes(.horizontal)
                            }
                        }
                    }
                }
            }
        }
    }

    private var helpBrowser: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 272)
            Divider()
            detail
        }
        .frame(minWidth: 800, minHeight: 500)
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                TextField("Hledat v nápovědě", text: $query).textFieldStyle(.roundedBorder)
                ScrollView {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(visibleChapters) { chapter in
                            chapterButton(chapter.title, icon: chapter.icon, id: chapter.id)
                        }
                        if showsShortcutsEntry {
                            chapterButton(String(localized: "Klávesové zkratky"), icon: "keyboard", id: Self.shortcutsID)
                        }
                    }
                }
            }
            .padding(14)
            Divider()
            VStack(alignment: .leading, spacing: 2) {
                footerButton(String(localized: "Spustit první kroky"), icon: "play.circle") { startTour() }
                footerButton(String(localized: "Otevřít úplný manuál online"), icon: "book") { openURL(manualURL) }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LibraryTheme.alabaster(scheme))
        }
    }

    /// An action under the chapter list, set on a darker band so it reads as separate from the chapters.
    private func footerButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).frame(width: 19).foregroundStyle(LibraryTheme.accent(scheme)).accessibilityHidden(true)
                Text(title).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .foregroundStyle(LibraryTheme.ink(scheme))
            .padding(.horizontal, 10).padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func chapterButton(_ title: String, icon: String, id: String) -> some View {
        let selected = currentID == id
        return Button {
            selection = id
            focusedChapter = id
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: icon)
                    .frame(width: 19)
                    .accessibilityHidden(true)
                Text(title)
                    .fontWeight(selected ? .semibold : .regular)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(selected ? LibraryTheme.onAccent(scheme) : LibraryTheme.ink(scheme))
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? LibraryTheme.accent(scheme) : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable()
        .focusEffectDisabled()
        .focused($focusedChapter, equals: id)
        .onKeyPress(keys: [.upArrow, .downArrow]) { press in
            let ids = visibleIDs
            guard let index = ids.firstIndex(of: id) else { return .ignored }
            let next = index + (press.key == .upArrow ? -1 : 1)
            guard ids.indices.contains(next) else { return .handled }
            selection = ids[next]
            focusedChapter = ids[next]
            return .handled
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if visibleChapters.isEmpty && !showsShortcutsEntry {
                    ContentUnavailableView("Žádné výsledky", systemImage: "magnifyingglass")
                } else if currentID == Self.shortcutsID {
                    Text("Klávesové zkratky").font(LibraryTheme.heading(size: 30)).accessibilityAddTraits(.isHeader)
                    shortcutsTable(filtering: !visibleShortcutGroups.isEmpty)
                } else if let chapter = visibleChapters.first(where: { $0.id == currentID }) {
                    Text(chapter.title).font(LibraryTheme.heading(size: 30)).accessibilityAddTraits(.isHeader)
                    ForEach(chapter.sections) { section in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(section.title).font(.headline).accessibilityAddTraits(.isHeader)
                            Text(section.text).foregroundStyle(LibraryTheme.secondary(scheme))
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(28)
        }
        .id(currentID)
    }
}

enum TourStep: Int, CaseIterable {
    case sources, importFonts, search, preview, layout, filters, compare

    var target: TourTarget {
        switch self {
        case .sources: .sources
        case .importFonts: .importFonts
        case .search: .search
        case .preview: .preview
        case .layout: .layout
        case .filters: .filters
        case .compare: .compare
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .sources: "Dva pohledy na písma"
        case .importFonts: "Přidejte písma"
        case .search: "Najděte rodinu nebo řez"
        case .preview: "Vyzkoušejte vlastní text"
        case .layout: "Řádky nebo karty"
        case .filters: "Najděte písmo podle znaků a funkcí"
        case .compare: "Připněte kandidáty vedle sebe"
        }
    }

    var instruction: LocalizedStringKey {
        switch self {
        case .sources: "Knihovna obsahuje vaše importovaná písma. V sekci Aktivní v macOS najdete i písma dostupná z jiných aplikací a služeb. Zkuste mezi oběma pohledy přepnout."
        case .importFonts: "Tady otevřete import písem OTF, TTF i celých složek. Soubory můžete také přetáhnout z Finderu do okna. Originály zůstanou na místě."
        case .search: "Zkuste napsat název rodiny nebo řezu. Hledání zúží aktuální knihovnu. Zkratka ⌘F vás sem vrátí kdykoli."
        case .preview: "Napište pár slov z vlastního projektu. Text se promítne do všech náhledů. Přes nabídku Ukázky si můžete vybrat připravený text."
        case .layout: "Přepněte zobrazení a uvidíte změnu přímo v knihovně. V řádcích se detail otevře pod rodinou, v kartách vpravo. V detailu najdete řezy, glyfy a informace o písmu."
        case .filters: "Otevřete Filtry. Hledejte podle jazyka, konkrétních znaků nebo funkcí OpenType, třeba liga. Často používaný výběr můžete uložit jako chytrou sadu."
        case .compare: "Otevřete Porovnání. Po prohlídce sem můžete přetáhnout řezy nebo na vybrané rodině stisknout P. Vedle sebe pak uvidíte stejný text ve všech připnutých řezech."
        }
    }
}

enum TourTarget: Hashable {
    case sources, importFonts, search, preview, layout, filters, filterPanel, compare
}

struct TourAnchors: PreferenceKey {
    static let defaultValue: [TourTarget: Anchor<CGRect>] = [:]

    static func reduce(value: inout [TourTarget: Anchor<CGRect>], nextValue: () -> [TourTarget: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

extension View {
    func tourTarget(_ target: TourTarget, active: Bool) -> some View {
        anchorPreference(key: TourAnchors.self, value: .bounds) { active ? [target: $0] : [:] }
    }
}

/// The dimmed window with a rounded hole around the target, or the outline of that hole. Both follow the target
/// with an animation, so the light glides from one control to the next instead of jumping.
private struct SpotlightFrame: Shape {
    var rect: CGRect
    var radius: CGFloat = 12
    /// True: the whole window minus the hole. False: only the rounded outline.
    var cutout: Bool

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(.init(rect.origin.x, rect.origin.y), .init(rect.size.width, rect.size.height)) }
        set { rect = CGRect(x: newValue.first.first, y: newValue.first.second, width: newValue.second.first, height: newValue.second.second) }
    }

    func path(in bounds: CGRect) -> Path {
        var path = Path()
        if cutout { path.addRect(bounds) }
        path.addRoundedRect(in: rect, cornerSize: CGSize(width: radius, height: radius), style: .continuous)
        return path
    }
}

struct LibraryTourOverlay: View {
    let step: TourStep
    let anchors: [TourTarget: Anchor<CGRect>]
    let previous: () -> Void
    let next: () -> Void
    let finish: () -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var headingFocused: Bool
    @State private var appeared = false
    @State private var glowing = false

    var body: some View {
        GeometryReader { proxy in
            let window = CGRect(origin: .zero, size: proxy.size)
            let anchor = step == .filters ? (anchors[.filterPanel] ?? anchors[.filters]) : anchors[step.target]
            let target = anchor.map { proxy[$0].insetBy(dx: -7, dy: -7).intersection(window) }.flatMap { $0.isNull ? nil : $0 }
            ZStack(alignment: .topLeading) {
                dimming(window: window, target: target)
                let width = min(360, max(0, window.width - 32))
                tip.frame(width: width)
                    .alignmentGuide(.leading) { _ in 0 }
                    .modifier(TourTipPosition(window: window, target: target, width: width))
            }
        }
        .onAppear {
            headingFocused = true
            withAnimation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.25)) { appeared = true }
            guard !reduceMotion else { return }
            // A few pulses draw the eye, then the ring rests: an endless one redraws the window all the time it is open.
            withAnimation(.easeInOut(duration: 1.6).repeatCount(5, autoreverses: true)) { glowing = true }
        }
        .onChange(of: step) { headingFocused = true }
    }

    private var dim: Color { LibraryTheme.carbon.opacity(scheme == .dark ? 0.72 : 0.6) }

    /// The visible dimming and ring never take clicks. Four clear panels around the hole catch them instead,
    /// so the real control inside the spotlight stays usable and nothing else is.
    @ViewBuilder
    private func dimming(window: CGRect, target: CGRect?) -> some View {
        if let target {
            SpotlightFrame(rect: target, cutout: true)
                .fill(dim, style: FillStyle(eoFill: true))
                .allowsHitTesting(false)
            SpotlightFrame(rect: target, cutout: false)
                .stroke(LibraryTheme.coral.opacity(glowing ? 0.5 : 0.1), lineWidth: 9)
                .blur(radius: 3)
                .allowsHitTesting(false)
            SpotlightFrame(rect: target, cutout: false)
                .stroke(LibraryTheme.coral, lineWidth: 2)
                .allowsHitTesting(false)
            blocker(CGRect(x: 0, y: 0, width: window.width, height: target.minY))
            blocker(CGRect(x: 0, y: target.maxY, width: window.width, height: window.height - target.maxY))
            blocker(CGRect(x: 0, y: target.minY, width: target.minX, height: target.height))
            blocker(CGRect(x: target.maxX, y: target.minY, width: window.width - target.maxX, height: target.height))
        } else {
            Rectangle().fill(dim)
                .frame(width: window.width, height: window.height)
                .contentShape(Rectangle())
                .accessibilityHidden(true)
        }
    }

    private func blocker(_ rect: CGRect) -> some View {
        Rectangle().fill(.clear)
            .frame(width: max(0, rect.width), height: max(0, rect.height))
            .contentShape(Rectangle())
            .offset(x: rect.minX, y: rect.minY)
            .accessibilityHidden(true)
    }

    private var isLast: Bool { step == TourStep.allCases.last }

    /// One dot per step. The current step is a coral capsule that stretches out of its neighbours and
    /// springs back, a small echo of the metaball buttons.
    private var progress: some View {
        HStack(spacing: 5) {
            ForEach(TourStep.allCases, id: \.rawValue) { item in
                Capsule()
                    .fill(item == step ? LibraryTheme.accent(scheme) : LibraryTheme.ink(scheme).opacity(item.rawValue < step.rawValue ? 0.42 : 0.16))
                    .frame(width: item == step ? 24 : 6, height: 6)
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.55, bounce: 0.4), value: step)
        .accessibilityHidden(true)
    }

    private var tip: some View {
        let shape = RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                SectionLabel(String(localized: "První kroky"), color: LibraryTheme.accent(scheme))
                Spacer()
                Text(verbatim: "\(step.rawValue + 1) / \(TourStep.allCases.count)")
                    .font(.system(size: 11, weight: .medium)).monospacedDigit()
                    .foregroundStyle(LibraryTheme.secondary(scheme))
                Button(action: finish) {
                    Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(LibraryTheme.ink(scheme).opacity(0.07)))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.escape, modifiers: [])
                .accessibilityLabel(Text("Ukončit prohlídku"))
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(step.title).font(LibraryTheme.heading(size: 22))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($headingFocused)
                Text(step.instruction).font(.system(size: 13)).lineSpacing(2)
                    .foregroundStyle(LibraryTheme.secondary(scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .id(step)
            .transition(reduceMotion ? .identity : .opacity.combined(with: .offset(y: 6)))
            Hairline()
            HStack {
                progress
                Spacer()
                if step != TourStep.allCases.first {
                    Button("Předchozí krok", action: previous)
                        .buttonStyle(WorkspaceButtonStyle(compact: true))
                }
                Button(isLast ? LocalizedStringKey("Hotovo") : LocalizedStringKey("Další"), action: next)
                    .buttonStyle(WorkspaceButtonStyle(prominent: true))
            }
        }
        .padding(20)
        .foregroundStyle(LibraryTheme.ink(scheme))
        .background(LibraryTheme.card(scheme), in: shape)
        .overlay { shape.strokeBorder(LibraryTheme.rule(scheme)).allowsHitTesting(false) }
        .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.22), radius: 22, y: 10)
        .opacity(appeared ? 1 : 0)
        .scaleEffect(appeared ? 1 : 0.95, anchor: .top)
    }
}

private struct TourTipPosition: ViewModifier {
    let window: CGRect
    let target: CGRect?
    let width: CGFloat
    @State private var height: CGFloat = 210

    func body(content: Content) -> some View {
        let margin: CGFloat = 16
        let target = target.flatMap { $0.isNull ? nil : $0 }
        let x: CGFloat
        let y: CGFloat
        if let target {
            let below = target.maxY + margin
            let above = target.minY - margin - height
            let aligned = min(max(margin, target.midX - width / 2), window.width - width - margin)
            if below + height <= window.height - margin {
                (x, y) = (aligned, below)
            } else if above >= margin {
                (x, y) = (aligned, above)
            } else if target.minX >= width + margin * 2 {
                (x, y) = (target.minX - width - margin, min(max(margin, target.minY), window.height - height - margin))
            } else if target.maxX + width + margin * 2 <= window.width {
                (x, y) = (target.maxX + margin, min(max(margin, target.minY), window.height - height - margin))
            } else {
                (x, y) = (aligned, max(margin, window.height - height - margin))
            }
        } else {
            (x, y) = ((window.width - width) / 2, max(margin, (window.height - height) / 2))
        }
        return content
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .offset(x: x, y: y)
    }
}
