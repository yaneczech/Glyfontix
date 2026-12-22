import SwiftUI

/// The header above the list: title, search, preview text, filters and view controls.
extension LibraryView {
    var titleText: some View {
        Text(title).font(LibraryTheme.heading(size: 32)).lineLimit(1).fixedSize().accessibilityAddTraits(.isHeader)
    }

    var countsText: some View {
        Text(subtitle ?? " ")
            .font(LibraryTheme.heading(size: 22))
            .foregroundStyle(secondary)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
    }

    var header: some View {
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
                    Text(String(localized: "Poškozené soubory v knihovně: \(model.unreadableItems)", comment: "Warning in the header. %lld is the number of damaged library items"))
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

    var familyLayoutPicker: some View {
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

    var toolbar: some View {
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
    var previewSamplesMenu: some View {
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

    func pangramMenu(_ code: String) -> some View {
        Menu(languageName(code)) {
            ForEach(SampleText.previewChoices(for: code), id: \.text) { sampleButton($0.text, language: $0.language) }
        }
    }

    func sampleButton(_ text: String, language: String) -> some View {
        Button {
            previewText = text
            previewLanguage = language
        } label: {
            if previewText == text { Label(text, systemImage: "checkmark") } else { Text(verbatim: text) }
        }
    }

    /// The language the preview is typeset in. Picking one also fills in its sample sentence
    /// unless the field holds the user's own text.
    var languageMenu: some View {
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
    var secondaryBar: some View {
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
    @ViewBuilder var smartSetButtons: some View {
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
    var negativeToggle: some View {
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

    var sizeControl: some View {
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

    var compareToggle: some View {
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

    var filterChips: some View {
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
}
