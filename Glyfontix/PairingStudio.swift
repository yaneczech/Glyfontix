import CoreText
import SwiftUI

/// The two workspaces of the main column.
enum Workspace: Hashable { case fonts, foundries, pairing, discover, typography }

/// Text tabs above the page title. The current one is ink with a coral rule; ⌘1 to ⌘5 switch.
struct WorkspaceTabs: View {
    @Binding var selection: Workspace
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 22) {
            tab(.fonts, String(localized: "Písma", comment: "Workspace tab: the list of font cards"), key: "1")
            tab(.foundries, String(localized: "Písmolijny", comment: "Workspace tab: fonts organised in folders by foundry"), key: "2")
            tab(.pairing, String(localized: "Párování", comment: "Workspace tab: Pairing Studio, which suggests font combinations"), key: "3")
            tab(.discover, "Google Fonts", key: "4")
            tab(.typography, String(localized: "Typografie", comment: "Workspace tab: short articles about typography, with buttons that set filters in the library"), key: "5")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Pracoviště", comment: "VoiceOver label of the workspace tabs"))
    }

    private func tab(_ value: Workspace, _ title: String, key: KeyEquivalent) -> some View {
        let current = selection == value
        return Button { selection = value } label: {
            VStack(spacing: 5) {
                Text(title).font(.system(size: 13, weight: current ? .semibold : .medium))
                    .foregroundStyle(current ? LibraryTheme.ink(scheme) : LibraryTheme.secondary(scheme))
                // The rule marks the current tab by shape as well as colour (WCAG 1.4.1).
                Capsule().fill(current ? LibraryTheme.accent(scheme) : .clear).frame(height: 2)
            }
            .fixedSize()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // ⌘1 to ⌘5 live in the View menu, where they can be found.
        .help(Text(verbatim: "\(title) (⌘\(key.character))"))
        .accessibilityAddTraits(current ? [.isSelected, .isButton] : .isButton)
    }
}

/// Pairing Studio: pick a font, say which role it plays, and get partners ranked with their reasons,
/// shown set together as heading, lead, paragraph and caption.
struct PairingStudio: View {
    let model: LibraryModel
    @Binding var workspace: Workspace
    @Binding var anchor: String?
    let compare: ([LibraryFamily.Entry]) -> Void
    /// What the user is looking for: a text face to the anchor heading, or a heading to the anchor text.
    @AppStorage("PairingRole") private var role = PairRole.text
    @State private var suggestions: [PairSuggestion] = []
    /// The suggestions for the current choice are not ready yet; the list still shows the previous ones.
    @State private var suggesting = true
    @State private var chosenID: String?
    @State private var choosing = false
    @State private var targeted = false
    /// A pair the user put together, swapped or reopened from the saved ones. It shows while it contains the anchor.
    @State private var custom: SavedPair?
    @State private var pickingPartner = false
    @State private var editingSample = false
    @State private var editingPalette = false
    @State private var listTab = ListTab.suggestions
    @AppStorage("SavedPairs") private var savedData = Data()
    @AppStorage("PairingSampleHeading") private var sampleHeading = ""
    @AppStorage("PairingSampleLead") private var sampleLead = ""
    @AppStorage("PairingSampleBody") private var sampleBody = ""
    @AppStorage("PairingSampleCaption") private var sampleCaption = ""
    @AppStorage("PairingInk") private var previewInk = ""
    @AppStorage("PairingPaper") private var previewPaper = ""
    @AppStorage("PairingColumnWidth") private var columnWidth = PairColumnWidth.regular
    @Environment(\.colorScheme) private var scheme

    private enum ListTab { case suggestions, saved }

    private var secondary: Color { LibraryTheme.secondary(scheme) }
    private var palette: SpecimenPalette { .preview(ink: previewInk, paper: previewPaper, dark: scheme == .dark) }
    private var chosen: PairSuggestion? { suggestions.first { $0.id == chosenID } ?? suggestions.first }

    /// The built-in copy, with any part the user rewrote.
    private var sample: PairingSample {
        let base = PairingSample.current
        func pick(_ own: String, _ fallback: String) -> String { own.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? fallback : own }
        return PairingSample(heading: pick(sampleHeading, base.heading), lead: pick(sampleLead, base.lead), body: pick(sampleBody, base.body),
                             caption: pick(sampleCaption, base.caption), language: base.language)
    }

    private var saved: [SavedPair] {
        get { SavedPair.readable(in: savedData).pairs }
        nonmutating set {
            guard let data = try? JSONEncoder().encode(newValue) else { return }
            // Before the first write over pairs this build could not read, keep the original aside.
            if !SavedPair.readable(in: savedData).complete {
                UserDefaults.standard.set(savedData, forKey: "SavedPairs.unreadable")
            }
            savedData = data
        }
    }

    private var customShown: PairSuggestion? {
        guard let custom, let anchor, custom.heading == anchor || custom.text == anchor else { return nil }
        return model.pairEvaluation(heading: custom.heading, text: custom.text, sample: sample.coverage)
    }

    /// The pair on show: the user's own, or the chosen suggestion.
    private var shown: PairSuggestion? { customShown ?? chosen }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Hairline()
            if anchor == nil {
                placeholder(icon: "type", title: String(localized: "Vyberte výchozí písmo", comment: "Pairing Studio empty state title"),
                            detail: String(localized: "Zvolte písmo nahoře, nebo sem přetáhněte kartu ze seznamu písem. Glyfontix k němu najde vhodné dvojice z knihovny i aktivních písem.", comment: "Pairing Studio empty state text"))
            } else if suggestions.isEmpty && customShown == nil
                        && (suggesting || model.profilingPairs || anchor.map { model.pairProfiles[$0] == nil } == true) {
                // Measuring, or about to: without the anchor's profile nothing can be shown yet.
                VStack(spacing: 12) {
                    ProgressView().controlSize(.small)
                    Text(String(localized: "Měřím proporce písem…", comment: "Pairing Studio: shown while fonts are measured for the first time")).foregroundStyle(secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if suggestions.isEmpty && customShown == nil && saved.isEmpty {
                placeholder(icon: "search", title: String(localized: "Žádná vhodná dvojice", comment: "Pairing Studio: no suggestion found"),
                            detail: String(localized: "V této roli nevyhovuje žádná dvojice. Text potřebuje řez běžné tloušťky a obě písma musí umět napsat ukázku. Zkuste druhou roli nebo jiné písmo.", comment: "Pairing Studio: explanation when no suggestion is found"),
                            offersPartner: true)
            } else {
                HStack(spacing: 0) {
                    specimen
                    Hairline(vertical: true)
                    suggestionList.frame(width: 320)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(LibraryTheme.surface(scheme))
        .onComparisonDrop(isTargeted: $targeted) { items in
            guard let id = items.first?.entryID, let found = model.lookup(entryID: id) else { return false }
            anchor = found.family.name
            return true
        }
        .overlay {
            if targeted {
                RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous)
                    .strokeBorder(LibraryTheme.accent(scheme), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                    .padding(10)
                    .allowsHitTesting(false)
            }
        }
        .task { await model.preparePairing() }
        .task(id: SuggestionKey(anchor: anchor, role: role, profiles: model.pairProfiles.count, ratings: model.pairing.ratings, sample: sample.coverage)) {
            guard let anchor else { suggestions = []; return }
            suggesting = true
            guard let found = await model.pairSuggestions(for: anchor, role: role, sample: sample.coverage) else { return }
            suggestions = found
            suggesting = false
            if let chosenID, !suggestions.contains(where: { $0.id == chosenID }) { self.chosenID = nil }
        }
        .onChange(of: anchor) { chosenID = nil }
        .onChange(of: role) { chosenID = nil }
    }

    private struct SuggestionKey: Equatable {
        let anchor: String?
        let role: PairRole
        let profiles: Int
        let ratings: [String: Bool]
        let sample: String
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            WorkspaceTabs(selection: $workspace)
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text(String(localized: "Párování písem", comment: "Pairing Studio page title")).font(LibraryTheme.heading(size: 32)).accessibilityAddTraits(.isHeader)
                if !model.pairProfiles.isEmpty {
                    Text(Plural.families(model.pairProfiles.count)).font(LibraryTheme.heading(size: 22)).foregroundStyle(secondary).monospacedDigit()
                }
            }
            .lineLimit(1)
            HStack(spacing: 10) {
                anchorButton
                rolePicker
                Spacer(minLength: 8)
                Button { editingSample.toggle() } label: {
                    IconLabel(icon: "pencil", title: String(localized: "Text ukázky", comment: "Pairing Studio button: edit the sample text of the specimen"), size: 13)
                }
                .buttonStyle(WorkspaceButtonStyle(prominent: !(sampleHeading + sampleLead + sampleBody + sampleCaption).isEmpty, compact: true))
                .help(String(localized: "Vlastní nadpis, perex, odstavec a popisek ukázky", comment: "Tooltip of the sample text button in Pairing Studio"))
                .popover(isPresented: $editingSample, arrowEdge: .bottom) {
                    SampleEditor(heading: $sampleHeading, lead: $sampleLead, paragraph: $sampleBody, caption: $sampleCaption, defaults: PairingSample.current)
                }
                if model.pairing.hasLearned {
                    Button {
                        guard Confirm.destructive(String(localized: "Zapomenout všechna hodnocení?", comment: "Confirmation title before forgetting pairing ratings"),
                                                  message: String(localized: "Smaže všechna 👍 a 👎 i to, co se z nich párování naučilo. Návrhy se vrátí k výchozímu pořadí.", comment: "Confirmation message before forgetting pairing ratings"),
                                                  action: String(localized: "Zapomenout", comment: "Confirms forgetting pairing ratings")) else { return }
                        model.forgetPairingRatings()
                    } label: {
                        IconLabel(icon: "rotate-ccw", title: String(localized: "Zapomenout hodnocení", comment: "Pairing Studio button: forget all thumbs up/down and learned weights"), size: 13)
                    }
                    .buttonStyle(WorkspaceButtonStyle(compact: true))
                    .help(String(localized: "Smaže 👍 a 👎 i to, co se z nich párování naučilo.", comment: "Tooltip of the forget ratings button"))
                }
            }
        }
        .padding(.horizontal, 32)
        .padding(.top, 40)
        .padding(.bottom, 16)
    }

    private var anchorButton: some View {
        Button { choosing.toggle() } label: {
            HStack(spacing: 8) {
                // Both labels take the space of the longer one, so switching the role leaves the row in place.
                let heading = String(localized: "Nadpis", comment: "Pairing Studio: label before the chosen heading font")
                let text = String(localized: "Text", comment: "Pairing Studio: label before the chosen text font")
                ZStack(alignment: .trailing) {
                    Text(heading).hidden()
                    Text(text).hidden()
                    Text(role == .text ? heading : text)
                }
                .foregroundStyle(secondary)
                Text(anchor ?? String(localized: "Vybrat písmo…", comment: "Pairing Studio: button to choose the starting font"))
                    .font(.system(size: 12.5, weight: .semibold))
                LibraryIcon(name: "chevron-down", size: 11).foregroundStyle(secondary)
            }
        }
        .buttonStyle(WorkspaceButtonStyle(compact: true))
        .popover(isPresented: $choosing, arrowEdge: .bottom) {
            FamilyPicker(families: model.pairingFamilies.map(\.name).sorted { $0.localizedStandardCompare($1) == .orderedAscending }) { name in
                anchor = name
                choosing = false
            }
        }
        .help(String(localized: "Písmo, ke kterému hledáte dvojici. Můžete sem také přetáhnout kartu.", comment: "Tooltip of the starting font button in Pairing Studio"))
    }

    private var rolePicker: some View {
        HStack(spacing: 4) {
            Text(String(localized: "Hledám", comment: "Pairing Studio: label before the role choice (I am looking for: text / heading)")).foregroundStyle(secondary).padding(.trailing, 4)
            roleChoice(.text, String(localized: "Text", comment: "Pairing role: body text"))
            roleChoice(.heading, String(localized: "Nadpis", comment: "Pairing role: heading"))
        }
        .font(.system(size: 12))
        .accessibilityElement(children: .contain)
    }

    private func roleChoice(_ value: PairRole, _ title: String) -> some View {
        Button { role = value } label: { Text(title) }
            .buttonStyle(WorkspaceButtonStyle(prominent: role == value, compact: true))
            .accessibilityAddTraits(role == value ? .isSelected : [])
    }

    // MARK: Specimen

    private var specimenControls: some View {
        HStack(spacing: 8) {
            Picker(String(localized: "Šířka sloupce", comment: "Pairing specimen control: width of the typeset column"), selection: $columnWidth) {
                ForEach(PairColumnWidth.allCases, id: \.self) { width in
                    Text(width.title).tag(width)
                }
            }
            .pickerStyle(.menu)
            .controlSize(.small)
            .fixedSize()
            Spacer(minLength: 0)
            Button { editingPalette.toggle() } label: {
                HStack(spacing: 6) {
                    PaletteSwatch(palette: palette, size: 17)
                    Text(String(localized: "Paleta a kontrast", comment: "Button opening ink/paper colour and contrast settings"))
                }
            }
            .buttonStyle(WorkspaceButtonStyle(compact: true))
            .fixedSize()
            .popover(isPresented: $editingPalette, arrowEdge: .bottom) {
                SpecimenPaletteEditor(ink: $previewInk, paper: $previewPaper)
                    .padding(16)
                    .frame(width: 290)
            }
        }
    }

    @ViewBuilder private var specimen: some View {
        if let shown, let pair = PairFaces(suggestion: shown, model: model) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        specimenControls
                        PairSpecimen(pair: pair, sample: sample, palette: palette, columnWidth: columnWidth)
                            .padding(24)
                            .background(palette.paper.color, in: RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous))
                            .overlay { RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous).strokeBorder(LibraryTheme.rule(scheme)).allowsHitTesting(false) }
                    }
                    footer(shown, pair: pair)
                }
                .padding(24)
            }
            .frame(maxWidth: .infinity)
        } else {
            // Never a blank half: say why nothing is set.
            VStack(spacing: 8) {
                Text(shown == nil ? String(localized: "Vyberte dvojici v seznamu vpravo.", comment: "Pairing Studio: no pair chosen yet, the list on the right has saved pairs")
                                  : String(localized: "Tuto dvojici nejde vysázet: některé písmo nemá řez, který ukázka potřebuje.", comment: "Pairing Studio: the pair cannot be set, e.g. a family with italics only"))
                    .font(.system(size: 12.5)).foregroundStyle(secondary).multilineTextAlignment(.center).frame(maxWidth: 320)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func footer(_ suggestion: PairSuggestion, pair: PairFaces) -> some View {
        let rating = model.pairing.ratings[suggestion.id]
        let pairKey = SavedPair(heading: suggestion.heading, text: suggestion.text)
        let isSaved = saved.contains(pairKey)
        return HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "Nadpis \(pair.heading.face.family) \(pair.heading.face.style) · text \(pair.text.face.family) \(pair.text.face.style)", comment: "Pairing Studio: which styles the specimen uses. Arguments: heading family, heading style, text family, text style"))
                    .font(.system(size: 12, weight: .medium))
                if suggestion.score.isNaN {
                    Text(String(localized: "Vlastní dvojice mimo pravidla párování: písmo pro text není knižní, nebo některé písmo nepokryje ukázku.", comment: "Pairing Studio: a pair the user put together that the engine cannot score"))
                        .font(.system(size: 11.5)).foregroundStyle(secondary)
                } else {
                    Text(([customShown != nil ? String(localized: "Vlastní dvojice · \(Int(suggestion.score.rounded())) %", comment: "Pairing Studio: a pair the user put together, with its score. %lld is the score") : nil].compactMap { $0 }
                          + suggestion.reasons.map(\.title)).joined(separator: " · "))
                        .font(.system(size: 11.5)).foregroundStyle(secondary)
                }
            }
            Spacer(minLength: 8)
            Button { custom = SavedPair(heading: suggestion.text, text: suggestion.heading) } label: { LibraryIcon(name: "arrow-left-right", size: 14).frame(width: 18, height: 18) }
                .buttonStyle(WorkspaceButtonStyle(compact: true))
                .help(String(localized: "Prohodit nadpis a text", comment: "Pairing Studio: swap which font sets the heading and which the text"))
                .accessibilityLabel(String(localized: "Prohodit nadpis a text", comment: "Pairing Studio: swap which font sets the heading and which the text"))
            Button {
                saved = isSaved ? saved.filter { $0 != pairKey } : [pairKey] + saved
            } label: { LibraryIcon(name: "bookmark", size: 14).frame(width: 18, height: 18) }
                .buttonStyle(WorkspaceButtonStyle(prominent: isSaved, compact: true))
                .help(isSaved ? String(localized: "Odebrat z uložených", comment: "Pairing Studio: remove the pair from the saved ones")
                              : String(localized: "Uložit dvojici", comment: "Pairing Studio: save the pair"))
                .accessibilityLabel(isSaved ? String(localized: "Odebrat z uložených", comment: "Pairing Studio: remove the pair from the saved ones")
                                            : String(localized: "Uložit dvojici", comment: "Pairing Studio: save the pair"))
                .accessibilityAddTraits(isSaved ? .isSelected : [])
            if !suggestion.score.isNaN {
            rateButton(icon: "thumbs-up", on: rating == true, label: String(localized: "Líbí se mi", comment: "Pairing Studio: thumbs up for a pair")) {
                model.rate(suggestion, liked: rating == true ? nil : true)
            }
            rateButton(icon: "thumbs-down", on: rating == false, label: String(localized: "Nelíbí se mi", comment: "Pairing Studio: thumbs down for a pair")) {
                model.rate(suggestion, liked: rating == false ? nil : false)
            }
            }
            Button { compare([pair.heading, pair.text]) } label: {
                IconLabel(icon: "columns-2", title: String(localized: "Porovnat", comment: "Pairing Studio: put both fonts of the pair on the comparison shelf"), size: 13)
            }
            .buttonStyle(WorkspaceButtonStyle(compact: true))
        }
        .padding(.horizontal, 4)
    }

    private func rateButton(icon: String, on: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { LibraryIcon(name: icon, size: 14).frame(width: 18, height: 18) }
            .buttonStyle(WorkspaceButtonStyle(prominent: on, compact: true))
            .help(label)
            .accessibilityLabel(label)
            .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: Suggestions

    private var suggestionList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 18) {
                listTabButton(.suggestions, String(localized: "Návrhy", comment: "Pairing Studio list tab: suggested partners"))
                listTabButton(.saved, String(localized: "Uložené (\(saved.count))", comment: "Pairing Studio list tab: saved pairs. %lld is how many"))
            }
            .padding(.horizontal, 24).padding(.top, 20).padding(.bottom, 4)
            if listTab == .saved { savedList } else { suggestionsColumn }
        }
    }

    private func listTabButton(_ value: ListTab, _ title: String) -> some View {
        let current = listTab == value
        return Button { listTab = value } label: {
            VStack(spacing: 4) {
                Text(title).font(.system(size: 12, weight: current ? .semibold : .medium))
                    .foregroundStyle(current ? LibraryTheme.ink(scheme) : secondary)
                Capsule().fill(current ? LibraryTheme.accent(scheme) : .clear).frame(height: 2)
            }
            .fixedSize()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(current ? [.isSelected, .isButton] : .isButton)
    }

    private var savedList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                if saved.isEmpty {
                    Text(String(localized: "Dvojici uložíte záložkou pod ukázkou.", comment: "Pairing Studio: empty list of saved pairs"))
                        .font(.system(size: 12)).foregroundStyle(secondary).padding(14)
                }
                ForEach(saved) { pair in
                    SavedPairRow(pair: pair, model: model, current: customShown.map { SavedPair(heading: $0.heading, text: $0.text) } == pair,
                                 open: { anchor = pair.heading; custom = pair },
                                 remove: { saved = saved.filter { $0 != pair } })
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 10)
        }
    }

    private var suggestionsColumn: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                HStack {
                    SectionLabel(role == .text ? String(localized: "Písma pro text", comment: "Pairing Studio: title of the list of suggested text fonts")
                                               : String(localized: "Písma pro nadpis", comment: "Pairing Studio: title of the list of suggested heading fonts"))
                    Spacer()
                    partnerButton(prominent: false) {
                        IconLabel(icon: "plus", title: String(localized: "Vlastní", comment: "Pairing Studio: choose any family as the partner"), size: 12)
                    }
                }
                .padding(.horizontal, 14).padding(.top, 10).padding(.bottom, 8)
                // A reason most suggestions share ("serif × sans" for every sans) tells them apart from nothing,
                // so each row leads with its first reason the others mostly lack.
                let common = Set(Dictionary(grouping: suggestions.flatMap(\.reasons), by: { $0 })
                    .filter { $0.value.count * 2 > suggestions.count }.keys)
                ForEach(suggestions) { suggestion in
                    SuggestionRow(suggestion: suggestion, role: role, model: model,
                                  reason: suggestion.reasons.first { !common.contains($0) } ?? suggestion.reasons.first,
                                  current: customShown == nil && suggestion.id == chosen?.id,
                                  rating: model.pairing.ratings[suggestion.id]) { chosenID = suggestion.id; custom = nil }
                }
            }
            .padding(.bottom, 20)
            .padding(.horizontal, 10)
        }
    }

    /// Any family as the partner: in the suggestion list, and in the empty state, where it matters most.
    private func partnerButton<Label: View>(prominent: Bool, @ViewBuilder label: () -> Label) -> some View {
        Button { pickingPartner.toggle() } label: { label() }
            .buttonStyle(WorkspaceButtonStyle(prominent: prominent, compact: !prominent))
            .help(String(localized: "Zkusit libovolné písmo jako partnera", comment: "Tooltip of the custom partner button in Pairing Studio"))
            .popover(isPresented: $pickingPartner, arrowEdge: .bottom) {
                FamilyPicker(families: model.pairingFamilies.map(\.name).filter { $0 != anchor }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }) { name in
                    if let anchor { custom = role == .text ? SavedPair(heading: anchor, text: name) : SavedPair(heading: name, text: anchor) }
                    pickingPartner = false
                }
            }
    }

    private func placeholder(icon: String, title: String, detail: String, offersPartner: Bool = false) -> some View {
        VStack(spacing: 12) {
            LibraryIcon(name: icon, size: 28).foregroundStyle(secondary)
            Text(title).font(LibraryTheme.heading(size: 17))
            Text(detail).font(.system(size: 12.5)).foregroundStyle(secondary).multilineTextAlignment(.center).frame(maxWidth: 380)
            if anchor == nil {
                Button { choosing = true } label: { Text(String(localized: "Vybrat písmo…", comment: "Pairing Studio: button to choose the starting font")) }
                    .buttonStyle(WorkspaceButtonStyle(prominent: true))
                    .padding(.top, 6)
            } else if offersPartner {
                partnerButton(prominent: true) {
                    Text(String(localized: "Vybrat vlastní dvojici…", comment: "Pairing Studio: button in the empty state to choose any family as the partner"))
                }
                .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }
}

/// A pair the user saved or put together.
struct SavedPair: Codable, Hashable, Identifiable {
    let heading: String
    let text: String
    var id: String { "\(heading)|\(text)" }

    private struct Lossy: Decodable {
        let pair: SavedPair?
        init(from decoder: Decoder) throws { pair = try? decoder.singleValueContainer().decode(SavedPair.self) }
    }

    /// Each pair on its own, so one unreadable pair does not empty the list; `complete` is false when any was lost.
    static func readable(in data: Data) -> (pairs: [SavedPair], complete: Bool) {
        guard !data.isEmpty else { return ([], true) }
        guard let stored = try? JSONDecoder().decode([Lossy].self, from: data) else { return ([], false) }
        let pairs = stored.compactMap(\.pair)
        return (pairs, pairs.count == stored.count)
    }
}

/// A saved pair: the heading family set in its heading face over the text family in its text face.
private struct SavedPairRow: View {
    let pair: SavedPair
    let model: LibraryModel
    let current: Bool
    let open: () -> Void
    let remove: () -> Void
    @State private var hovering = false
    @Environment(\.colorScheme) private var scheme

    private func entry(_ family: String, _ role: PairRole) -> LibraryFamily.Entry? {
        model.pairProfiles[family].flatMap { $0.face(for: role) }.flatMap { id in model.pairingFamily(named: family)?.entries.first { $0.id == id } }
    }

    var body: some View {
        HStack(spacing: 6) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: 2) {
                    if let heading = entry(pair.heading, .heading) {
                        FontPreview(entry: heading, text: pair.heading, feature: nil, featureText: "", size: 18).frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text(pair.heading).font(.system(size: 15, weight: .semibold))
                    }
                    if let text = entry(pair.text, .text) {
                        FontPreview(entry: text, text: pair.text, feature: nil, featureText: "", size: 13).frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text(pair.text).font(.system(size: 12)).foregroundStyle(LibraryTheme.secondary(scheme))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: "\(pair.heading) + \(pair.text)"))
            .accessibilityAddTraits(current ? [.isSelected, .isButton] : .isButton)
            Button(action: remove) { LibraryIcon(name: "x", size: 12).modifier(MinimumTarget()) }
                .buttonStyle(.plain)
                .foregroundStyle(LibraryTheme.secondary(scheme))
                .opacity(hovering ? 1 : 0)
                .help(String(localized: "Odebrat z uložených", comment: "Pairing Studio: remove the pair from the saved ones"))
                .accessibilityLabel(String(localized: "Odebrat z uložených", comment: "Pairing Studio: remove the pair from the saved ones"))
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(current ? LibraryTheme.card(scheme) : hovering ? LibraryTheme.card(scheme).opacity(0.5) : .clear))
        .overlay(alignment: .leading) {
            Capsule().fill(current ? LibraryTheme.accent(scheme) : .clear).frame(width: 3).padding(.vertical, 10)
        }
        .onHover { hovering = $0 }
    }
}

/// The four parts of the specimen copy; an empty field falls back to the built-in text.
private struct SampleEditor: View {
    @Binding var heading: String
    @Binding var lead: String
    @Binding var paragraph: String
    @Binding var caption: String
    let defaults: PairingSample

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(String(localized: "Text ukázky", comment: "Pairing Studio button: edit the sample text of the specimen"))
            field(String(localized: "Nadpis", comment: "Pairing Studio: label before the chosen heading font"), $heading, defaults.heading)
            field(String(localized: "Perex", comment: "Pairing sample editor: the lead paragraph"), $lead, defaults.lead, lines: 3)
            field(String(localized: "Odstavec", comment: "Pairing sample editor: the body paragraph"), $paragraph, defaults.body, lines: 6)
            field(String(localized: "Popisek", comment: "Pairing sample editor: the caption"), $caption, defaults.caption)
            HStack {
                Text(String(localized: "Prázdné pole použije výchozí text.", comment: "Pairing sample editor hint"))
                    .font(.system(size: 11.5)).foregroundStyle(.secondary)
                Spacer()
                Button(String(localized: "Obnovit výchozí", comment: "Pairing sample editor: clear all custom text")) { heading = ""; lead = ""; paragraph = ""; caption = "" }
                    .buttonStyle(WorkspaceButtonStyle(compact: true))
                    .disabled((heading + lead + paragraph + caption).isEmpty)
            }
        }
        .padding(16)
        .frame(width: 420)
    }

    private func field(_ title: String, _ value: Binding<String>, _ placeholder: String, lines: Int = 1) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 11.5, weight: .medium)).foregroundStyle(.secondary)
            TextField(text: value, axis: .vertical) { Text(placeholder) }
                .lineLimit(lines...max(lines, 8))
                .textFieldStyle(.roundedBorder)
        }
    }
}

/// One suggestion: the partner's name set in its own face, the score and the leading reasons.
private struct SuggestionRow: View {
    let suggestion: PairSuggestion
    let role: PairRole
    let model: LibraryModel
    let reason: PairReason?
    let current: Bool
    let rating: Bool?
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let partner = role == .text ? suggestion.text : suggestion.heading
        let entry = model.pairProfiles[partner].flatMap { $0.face(for: role) }
            .flatMap { id in model.pairingFamily(named: partner)?.entries.first { $0.id == id } }
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .center, spacing: 8) {
                    if let entry {
                        FontPreview(entry: entry, text: partner, feature: nil, featureText: "", size: 19)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text(partner).font(.system(size: 15, weight: .medium)).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let rating { LibraryIcon(name: rating ? "thumbs-up" : "thumbs-down", size: 12).foregroundStyle(LibraryTheme.secondary(scheme)) }
                    Text(suggestion.score, format: .number.precision(.fractionLength(0)))
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundStyle(LibraryTheme.secondary(scheme))
                }
                if let reason {
                    Text(reason.title).font(.system(size: 11.5)).foregroundStyle(LibraryTheme.secondary(scheme)).lineLimit(1)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(current ? LibraryTheme.card(scheme) : hovering ? LibraryTheme.card(scheme).opacity(0.5) : .clear))
            .overlay(alignment: .leading) {
                // A bar marks the pair on show, not colour alone (WCAG 1.4.1).
                Capsule().fill(current ? LibraryTheme.accent(scheme) : .clear).frame(width: 3).padding(.vertical, 10)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(partner), \(Int(suggestion.score.rounded())) %, \(suggestion.reasons.map(\.title).joined(separator: ", "))"))
        .accessibilityAddTraits(current ? [.isSelected, .isButton] : .isButton)
    }
}

/// Searchable list of families for the starting font.
private struct FamilyPicker: View {
    let families: [String]
    let choose: (String) -> Void
    @State private var query = ""
    @FocusState private var focused: Bool

    var body: some View {
        let key = query.searchKey
        let shown = key.isEmpty ? families : families.filter { $0.searchKey.contains(key) }
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                LibraryIcon(name: "search", size: 13)
                TextField(String(localized: "Hledat rodinu", comment: "Placeholder of the family search in Pairing Studio"), text: $query)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .onSubmit { if let first = shown.first { choose(first) } }
            }
            .modifier(WorkspaceField())
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(shown, id: \.self) { name in
                        Button { choose(name) } label: {
                            Text(name).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 5).padding(.horizontal, 8).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(height: 300)
        }
        .padding(14)
        .frame(width: 280)
        .onAppear { focused = true }
    }
}

/// The entries a suggestion is set in: a heading style, and the text family's regular and italic.
struct PairFaces {
    let heading: LibraryFamily.Entry
    let text: LibraryFamily.Entry
    let italic: LibraryFamily.Entry

    @MainActor init?(suggestion: PairSuggestion, model: LibraryModel) {
        func entry(_ family: String, _ role: PairRole, italic: Bool = false) -> LibraryFamily.Entry? {
            guard let id = model.pairProfiles[family]?.face(for: role, italic: italic) else { return nil }
            return model.pairingFamily(named: family)?.entries.first { $0.id == id }
        }
        guard let heading = entry(suggestion.heading, .heading), let text = entry(suggestion.text, .text) else { return nil }
        self.heading = heading
        self.text = text
        italic = entry(suggestion.text, .text, italic: true) ?? text
    }
}

/// Sample copy for the specimen, in the app's language.
struct PairingSample {
    let heading: String
    let lead: String
    let body: String
    let caption: String
    let language: String?

    /// Every character the pair must contain.
    var coverage: String { heading + lead + body + caption }

    static var current: PairingSample {
        PairingSample(
            heading: String(localized: "Písmo, které unese myšlenku", comment: "Pairing Studio sample heading. Write a short, natural headline in your language"),
            lead: String(localized: "Dobrá dvojice písem funguje jako rozhovor: nadpis zvedne hlas, text v klidu vypráví dál a čtenář nepozná, kde jedno končí a druhé začíná.", comment: "Pairing Studio sample lead paragraph, one or two sentences"),
            body: String(localized: "Typografie je služba textu. Nadpis má zaujmout na první pohled, odstavec musí vydržet dlouhé čtení bez únavy. Proto se dvojice skládají z písem, která se liší charakterem, ale sdílejí rytmus, výšku malých písmen a proporce. Šedá plocha odstavce má být klidná a rovnoměrná, bez děr a tmavých skvrn; kurzíva a tučný řez pak nesou důraz, aniž by rozbily řádek.", comment: "Pairing Studio sample body paragraph, about 60 words of natural prose with all letters of your language"),
            caption: String(localized: "Ukázka sazby: nadpis, perex, odstavec a popisek.", comment: "Pairing Studio sample caption, set in italic"),
            language: Locale.current.language.languageCode?.identifier)
    }
}

private enum PairColumnWidth: String, CaseIterable {
    case narrow, regular, wide

    var title: String {
        switch self {
        case .narrow: String(localized: "Úzký", comment: "Pairing specimen column width: narrow")
        case .regular: String(localized: "Běžný", comment: "Pairing specimen column width: regular")
        case .wide: String(localized: "Široký", comment: "Pairing specimen column width: wide")
        }
    }

    func limit(in available: CGFloat) -> CGFloat {
        switch self {
        case .narrow: min(360, available * 0.72)
        case .regular: min(540, available * 0.88)
        case .wide: min(720, available)
        }
    }
}

private enum PairBlock: String {
    case heading, lead, paragraph, caption

    var title: String {
        switch self {
        case .heading: String(localized: "Nadpis", comment: "Pairing Studio: label before the chosen heading font")
        case .lead: String(localized: "Perex", comment: "Pairing sample editor: the lead paragraph")
        case .paragraph: String(localized: "Odstavec", comment: "Pairing sample editor: the body paragraph")
        case .caption: String(localized: "Popisek", comment: "Pairing sample editor: the caption")
        }
    }

    var defaultSize: Double {
        switch self {
        case .heading: 46
        case .lead: 20
        case .paragraph: 15
        case .caption: 12
        }
    }

    var defaultLeading: Double {
        switch self {
        case .heading: 1.08
        case .lead, .caption: 1.4
        case .paragraph: 1.55
        }
    }
}

/// Heading, lead, paragraph and caption set in the pair, with the fonts loaded off the main thread.
private struct PairSpecimen: View {
    let pair: PairFaces
    let sample: PairingSample
    let palette: SpecimenPalette
    let columnWidth: PairColumnWidth
    /// Core Text fonts are immutable and safe to hand between threads.
    private struct Loaded: @unchecked Sendable { let heading: CTFont, text: CTFont, italic: CTFont }
    @State private var fonts: Loaded?
    @State private var availableWidth: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let fonts {
                PairSpecimenBlock(.heading, text: sample.heading, font: fonts.heading, language: sample.language, ink: palette.ink)
                PairSpecimenBlock(.lead, text: sample.lead, font: fonts.text, language: sample.language, ink: palette.ink)
                PairSpecimenBlock(.paragraph, text: sample.body, font: fonts.text, language: sample.language, ink: palette.ink)
                PairSpecimenBlock(.caption, text: sample.caption, font: fonts.italic, language: sample.language, ink: palette.ink)
            } else {
                Color.clear.frame(height: 320)
            }
        }
        .frame(maxWidth: availableWidth > 0 ? columnWidth.limit(in: availableWidth) : .infinity, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
        .task(id: [pair.heading.id, pair.text.id, pair.italic.id]) {
            let entries = (pair.heading.searchEntry, pair.text.searchEntry, pair.italic.searchEntry)
            let result = await Task.detached(priority: .userInitiated) { () -> Loaded? in
                guard let heading = FontSearch.font(for: entries.0, size: 46), let text = FontSearch.font(for: entries.1, size: 15) else { return nil }
                return Loaded(heading: heading, text: text, italic: FontSearch.font(for: entries.2, size: 12) ?? text)
            }.value
            guard !Task.isCancelled else { return }
            fonts = result
        }
    }
}

private struct PairSpecimenBlock: View {
    let block: PairBlock
    let text: String
    let font: CTFont
    let language: String?
    let ink: PaletteColor
    @AppStorage private var size: Double
    @AppStorage private var tracking: Double
    @AppStorage private var leading: Double
    @State private var editing = false
    @Environment(\.colorScheme) private var scheme

    init(_ block: PairBlock, text: String, font: CTFont, language: String?, ink: PaletteColor) {
        self.block = block
        self.text = text
        self.font = font
        self.language = language
        self.ink = ink
        let key = "PairingTypography.\(block.rawValue)"
        _size = AppStorage(wrappedValue: block.defaultSize, "\(key).size")
        _tracking = AppStorage(wrappedValue: 0.0, "\(key).tracking")
        _leading = AppStorage(wrappedValue: block.defaultLeading, "\(key).leading")
    }

    private var isCustomized: Bool { size != block.defaultSize || tracking != 0 || leading != block.defaultLeading }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            SetText(text: text, font: CTFontCreateCopyWithAttributes(font, size, nil, nil), leading: leading,
                    tracking: tracking, language: language, ink: ink.inkColor.cgColor)
            let label = String(localized: "Sazba: \(block.title)", comment: "Pairing type controls button. %@ is the name of the text block")
            Button { editing.toggle() } label: {
                LibraryIcon(name: "sliders-horizontal", size: 13)
            }
            .buttonStyle(WorkspaceButtonStyle(compact: true))
            .background(LibraryTheme.surface(scheme), in: RoundedRectangle(cornerRadius: 6))
            .help(label)
            .accessibilityLabel(label)
            .popover(isPresented: $editing, arrowEdge: .trailing) {
                typographyEditor
            }
        }
    }

    private var typographyEditor: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionLabel(block.title)
            AxisSlider(title: String(localized: "Velikost písma", comment: "Pairing typography control: font size"), suffix: "pt", limits: 8...120, value: $size)
            AxisSlider(title: String(localized: "Prostrkání", comment: "Pairing typography control: tracking"), suffix: "pt", limits: -2...6, value: $tracking)
            AxisSlider(title: String(localized: "Proklad", comment: "Pairing typography control: line height multiplier"), suffix: "×", limits: 1...2.5, value: $leading)
            Button(String(localized: "Obnovit výchozí", comment: "Pairing sample editor: clear all custom text")) {
                size = block.defaultSize
                tracking = 0
                leading = block.defaultLeading
            }
            .buttonStyle(WorkspaceButtonStyle(compact: true))
            .disabled(!isCustomized)
        }
        .padding(16)
        .frame(width: 248)
    }
}

/// A paragraph set with Core Text at a fixed line height and drawn by the strict renderer, so missing
/// characters show as crossed boxes. Its height follows the available width.
private struct SetText: View {
    let text: String
    let font: CTFont
    let leading: CGFloat
    let tracking: CGFloat
    let language: String?
    let ink: CGColor
    @State private var width: CGFloat = 0

    var body: some View {
        let attributed = attributedText
        let setter = CTFramesetterCreateWithAttributedString(attributed)
        Canvas { context, size in
            context.withCGContext { graphics in
                draw(setter, in: graphics, size: size)
            }
        }
        .frame(height: width > 0 ? height(setter, width: width) : CTFontGetSize(font) * leading)
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityElement()
        .accessibilityLabel(Text(text))
    }

    private var attributedText: NSAttributedString {
        let line = CTFontGetSize(font) * leading
        let style = withUnsafeBytes(of: line) { bytes in
            let settings = [
                CTParagraphStyleSetting(spec: .minimumLineHeight, valueSize: MemoryLayout<CGFloat>.size, value: bytes.baseAddress!),
                CTParagraphStyleSetting(spec: .maximumLineHeight, valueSize: MemoryLayout<CGFloat>.size, value: bytes.baseAddress!)
            ]
            return CTParagraphStyleCreate(settings, settings.count)
        }
        var attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink,
            NSAttributedString.Key(kCTParagraphStyleAttributeName as String): style
        ]
        if let language { attributes[NSAttributedString.Key(kCTLanguageAttributeName as String)] = language }
        if tracking != 0 { attributes[NSAttributedString.Key(kCTTrackingAttributeName as String)] = tracking }
        return NSAttributedString(string: text, attributes: attributes)
    }

    private func height(_ setter: CTFramesetter, width: CGFloat) -> CGFloat {
        let size = CTFramesetterSuggestFrameSizeWithConstraints(setter, CFRange(), nil, CGSize(width: width, height: .greatestFiniteMagnitude), nil)
        return size.height.rounded(.up) + 2
    }

    private func draw(_ setter: CTFramesetter, in graphics: CGContext, size: CGSize) {
        let frame = CTFramesetterCreateFrame(setter, CFRange(), CGPath(rect: CGRect(origin: .zero, size: size), transform: nil), nil)
        let lines = CTFrameGetLines(frame) as! [CTLine]
        var origins = [CGPoint](repeating: .zero, count: lines.count)
        CTFrameGetLineOrigins(frame, CFRange(), &origins)
        graphics.translateBy(x: 0, y: size.height)
        graphics.scaleBy(x: 1, y: -1)
        StrictText.prepare(graphics, font: font, ink: ink, scale: 1)
        let source = text as NSString
        for (line, origin) in zip(lines, origins) {
            for run in CTLineGetGlyphRuns(line) as! [CTRun] {
                StrictText.draw(run, of: source, font: font, at: origin, in: graphics)
            }
        }
    }
}
