import SwiftUI

/// The list of families: its cards, the keyboard and the selection.
extension LibraryView {
    @ViewBuilder var content: some View {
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

    @ViewBuilder var results: some View {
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

    func familyList(_ families: [LibraryFamily], current: SearchRequest) -> some View {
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

    /// One card or row of the library. A function of its own keeps each expression small enough to type-check.
    func familyCard(_ family: LibraryFamily, in families: [LibraryFamily], sample: String, sampleLanguage: String?,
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
                         openCheck: { panel = .family(family.name); familyInspectorTab = .check },
                         revealTop: { withAnimation(.easeOut(duration: 0.18)) { proxy.scrollTo(family.name, anchor: .top) } },
                         expanded: expandedBinding(key),
                         settings: typeSettingsBinding(for: key))
            .id(family.name)
    }

    func cardTags(_ family: LibraryFamily) -> Set<String> {
        showsSystem ? [] : model.tagsByFamily[family.name, default: []]
    }

    func negativeBinding(_ key: String) -> Binding<Bool> {
        Binding(get: { allNegative != negativeFamilies.contains(key) },
                set: { if $0 != allNegative { negativeFamilies.insert(key) } else { negativeFamilies.remove(key) } })
    }

    func expandedBinding(_ key: String) -> Binding<Bool> {
        Binding(get: { expandedFamilies.contains(key) },
                set: { if $0 { expandedFamilies.insert(key) } else { expandedFamilies.remove(key) } })
    }

    func inspectorToggle(_ family: LibraryFamily) -> (() -> Void)? {
        familyLayout == .cards ? { toggleFamilyInspector(family.name) } : nil
    }

    func cardActivation(_ family: LibraryFamily) -> ActivationState? {
        if showsSystem { return nil }
        return activeProject == nil ? model.activation(of: family) : model.activation(of: [family], exact: true)
    }

    func setCardActive(_ family: LibraryFamily, _ value: Bool) {
        Task {
            if projectID == nil { await model.setActive(family, value) }
            else { await model.setActive(styles: family.entries, value) }
        }
    }

    func activationOfShown(_ family: LibraryFamily) -> (() -> Void)? {
        guard !showsSystem, model.showsPart(of: family) else { return nil }
        return { Task { await model.setActive(styles: family.entries, true) } }
    }

    func removalOfSelection(_ family: LibraryFamily, in families: [LibraryFamily]) -> (() -> Void)? {
        guard !showsSystem, !model.busy, selection.contains(family.name), selection.count > 1 else { return nil }
        return { requestRemoval(families.filter { selection.contains($0.name) }.compactMap { currentEntry(of: $0) }) }
    }

    /// The cross on a card of the open project; nil anywhere else.
    func removalFromProject(_ family: LibraryFamily) -> (() -> Void)? {
        guard let projectID else { return nil }
        let ids = Set(family.entries.map(\.id))
        return { projects.remove(ids, from: projectID) }
    }

    // MARK: Selection

    /// Click selects one card, ⌘-click adds or removes one, ⇧-click selects a range from the anchor.
    func click(_ family: LibraryFamily, in families: [LibraryFamily]) {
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

    func moveSelection(by offset: Int, extend: Bool = false, in families: [LibraryFamily], proxy: ScrollViewProxy) -> KeyPress.Result {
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

    func changeStyle(by offset: Int, in families: [LibraryFamily]) -> KeyPress.Result {
        guard let anchor = selectionAnchor, let family = families.first(where: { $0.name == anchor }),
              family.entries.count > 1, let entry = currentEntry(of: family),
              let index = family.entries.firstIndex(where: { $0.id == entry.id }) else { return .ignored }
        let next = (index + offset + family.entries.count) % family.entries.count
        selectedFaces[selectionKey(for: family.name)] = family.entries[next].id
        return .handled
    }
}
