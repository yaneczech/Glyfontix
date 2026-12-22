import SwiftUI
import UniformTypeIdentifiers

/// The sidebar: sources, groups, projects, smart sets and tags.
extension LibraryView {
    // MARK: Sidebar

    var sidebar: some View {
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
    @ViewBuilder var categoryList: some View {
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

    /// Like a family's bolt: anything not fully on is switched on, a fully active project off.
    func switchProject(_ families: [LibraryFamily], _ state: ActivationState, key: String, exact: Bool = false) {
        Task { await model.setActive(families, state != .on, project: key, exact: exact) }
    }

    @ViewBuilder func projectMenu(_ families: [LibraryFamily], _ state: ActivationState, key: String, exact: Bool = false) -> some View {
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
    func chooseCategory(_ value: FontCategory, shown: [FontCategory]) {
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

    func openProject(_ project: ProjectFontFolder) {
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

    func projectSelection(in families: [LibraryFamily], including entry: LibraryFamily.Entry? = nil) -> Set<String> {
        let names = entry.map { selection.contains($0.face.family) ? selection : [$0.face.family] } ?? selection
        var entries = Set(families.filter { names.contains($0.name) }.compactMap { family -> String? in
            let chosen = entry?.face.family == family.name ? entry : currentEntry(of: family)
            guard let chosen else { return nil }
            return chosen.id
        })
        if let entry { entries.insert(entry.id) }
        return entries
    }

    func projectIDs(_ ids: some Sequence<String>) -> Set<String> {
        Set(ids.compactMap(model.projectEntryID))
    }

    var projectList: some View {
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

    func projectFolderRow(_ project: ProjectFontFolder) -> some View {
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
    @ViewBuilder var smartSetList: some View {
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
                    let matches = model.families(of: set)
                    // The bolt switches exactly what the set counts. Fonts already active in macOS have nothing to switch.
                    let project = set.system ? nil : matches
                    let state = project.flatMap { model.activation(of: $0) }
                    CategoryRow(title: set.name, count: matches?.count, selected: smartSet == set.id, leadingInset: state == nil ? 0 : 22) { open(set) }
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

    var wordmark: some View {
        Text(verbatim: "Glyfontix").font(LibraryTheme.heading(size: 24)).fixedSize()
    }

    var descriptor: some View {
        Text(verbatim: "Font manager") // The same in every language, like the app name beside it.
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(secondary)
            .fixedSize()
    }

    func select(system: Bool, tag: String?) {
        projectID = nil
        specimen = nil
        if system != showsSystem { selection = []; selectionAnchor = nil; categories = []; categoryAnchor = nil; foundry = nil }
        smartSet = nil
        showsSystem = system
        self.tag = tag
        panel = nil
        if workspace != .foundries { workspace = .fonts }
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

struct DropTarget<S: InsettableShape>: ViewModifier {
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
