import SwiftUI

struct ComparisonShelf: View {
    @Binding var board: ComparisonBoard
    @Binding var text: String
    let palette: SpecimenPalette
    let height: CGFloat
    let onClose: () -> Void
    let showPalette: () -> Void
    let showAxes: (UUID) -> Void
    let receive: ([ComparisonDrag], UUID?) -> Bool
    @State private var targeted = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                LibraryIcon(name: "columns-2", size: 18)
                Text(String(localized: "Porovnání", comment: "Title of the comparison shelf where pinned font styles are shown side by side")).font(LibraryTheme.heading(size: 17)).accessibilityAddTraits(.isHeader)
                if !board.candidates.isEmpty { Text(verbatim: "\(board.candidates.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
                Spacer(minLength: 0)
                TextField(String(localized: "Stejný text pro všechny řezy", comment: "Placeholder of the shared sample text field in the comparison shelf"), text: $text)
                    .accessibilityLabel(String(localized: "Společný text porovnání", comment: "VoiceOver label of the shared comparison text field"))
                    .modifier(WorkspaceField()).frame(maxWidth: 350)
                Button(action: showPalette) {
                    HStack(spacing: 6) {
                        PaletteSwatch(palette: palette, size: 17)
                        Text(String(localized: "Paleta a kontrast", comment: "Button opening ink/paper colour and contrast settings"))
                    }
                }.buttonStyle(WorkspaceButtonStyle(compact: true))
                Button(action: onClose) { LibraryIcon(name: "x", size: 15) }
                    .accessibilityLabel(String(localized: "Skrýt porovnání", comment: "VoiceOver label of the button hiding the comparison shelf")).buttonStyle(WorkspaceButtonStyle(compact: true))
            }
            .padding(.horizontal, 22).padding(.vertical, 9)
            if board.candidates.isEmpty {
                VStack(spacing: 7) {
                    LibraryIcon(name: "pin", size: 24).opacity(0.66)
                    Text(String(localized: "Přetáhněte sem řezy k porovnání", comment: "Empty comparison shelf title")).font(LibraryTheme.heading(size: 17))
                    Text(String(localized: "Nebo na kartě písma klikněte na ikonu porovnání či stiskněte P.", comment: "Empty comparison shelf hint: the compare icon on a font card, or the P key, also adds a style")).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.secondary.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 22).padding(.bottom, 12)
            } else {
                GeometryReader { geometry in
                    let columns = min(3, max(2, board.candidates.count))
                    let width = max(220, (geometry.size.width - 44 - CGFloat(columns - 1) * 10) / CGFloat(columns))
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 10) {
                            ForEach(Array(board.candidates.enumerated()), id: \.element.id) { index, candidate in
                                ComparisonCard(candidate: candidate, text: text.isEmpty ? SampleText.forInterfaceLanguage.text : String(text.prefix(300)), palette: palette,
                                               canMoveLeft: index > 0, canMoveRight: index < board.candidates.count - 1,
                                               move: { board.nudge(index, by: $0) },
                                               remove: { board.candidates.removeAll { $0.id == candidate.id } },
                                               showAxes: { showAxes(candidate.id) },
                                               receive: { receive($0, candidate.id) })
                                    .frame(width: width)
                            }
                        }.padding(.horizontal, 22).padding(.bottom, 12)
                    }
                }
            }
        }
        .frame(height: height)
        .background { FrostedSurface() }
        .overlay(alignment: .top) { Rectangle().fill(LibraryTheme.ink(colorScheme).opacity(0.17)).frame(height: 1) }
        .overlay {
            if targeted {
                RoundedRectangle(cornerRadius: 11).strokeBorder(LibraryTheme.ink(colorScheme).opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                    .padding(3).allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
        .dropDestination(for: ComparisonDrag.self, action: { items, _ in receive(items, nil) }, isTargeted: { targeted = $0 })
    }
}

private struct ComparisonCard: View {
    let candidate: ComparisonCandidate
    let text: String
    let palette: SpecimenPalette
    let canMoveLeft: Bool
    let canMoveRight: Bool
    let move: (Int) -> Void
    let remove: () -> Void
    let showAxes: () -> Void
    let receive: ([ComparisonDrag]) -> Bool
    @State private var targeted = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                LibraryIcon(name: "grip-vertical", size: 16)
                    .frame(width: 19, height: 29)
                    .contentShape(Rectangle())
                    .draggable(ComparisonDrag(entryID: candidate.entry.id, candidateID: candidate.id))
                    .help(String(localized: "Přetáhnout pro změnu pořadí", comment: "Tooltip of the drag handle on a comparison card"))
                VStack(alignment: .leading, spacing: 2) {
                    Text(candidate.entry.face.family).font(LibraryTheme.heading(size: 13)).lineLimit(1)
                    Text(candidate.entry.face.style).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                if canMoveLeft { iconButton("arrow-left", String(localized: "Posunout řez doleva", comment: "Button moving a comparison card one place left")) { move(-1) } }
                if canMoveRight { iconButton("arrow-right", String(localized: "Posunout řez doprava", comment: "Button moving a comparison card one place right")) { move(1) } }
                iconButton("x", String(localized: "Odebrat z porovnání", comment: "Button removing a style from the comparison"), action: remove)
            }.padding(.horizontal, 10).padding(.vertical, 7)
            SpecimenFaceView(entry: candidate.entry) { source in
                GeometryReader { geometry in
                    FontParagraph(text: text, font: source.font(at: 32, values: candidate.axes), height: max(45, geometry.size.height), color: palette.ink.inkColor)
                }
                .padding(13)
                // Square on top where it meets the card header, rounded below like the card.
                .background(palette.paper.color, in: UnevenRoundedRectangle(bottomLeadingRadius: source.axes.isEmpty ? 11 : 0,
                                                                             bottomTrailingRadius: source.axes.isEmpty ? 11 : 0, style: .continuous))
                if !source.axes.isEmpty {
                    Button(action: showAxes) {
                        HStack(spacing: 5) {
                            LibraryIcon(name: "list-filter", size: 13)
                            Text(String(localized: "Osy", comment: "Label before the variable-font axis values on a comparison card"))
                            let changes = source.axes.filter { candidate.axes[$0.id] != nil }
                            if !changes.isEmpty {
                                Text(changes.map { "\($0.tag) \($0.clamped(candidate.axes[$0.id] ?? $0.initial).formatted(.number.precision(.fractionLength(0...1))))" }.joined(separator: " · "))
                                    .font(.caption.monospacedDigit()).lineLimit(1)
                            }
                        }
                    }
                    .buttonStyle(WorkspaceButtonStyle(compact: true))
                    .padding(.horizontal, 9).padding(.vertical, 5)
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(LibraryTheme.surface(colorScheme), in: RoundedRectangle(cornerRadius: 11))
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .overlay {
            RoundedRectangle(cornerRadius: 11).strokeBorder(LibraryTheme.ink(colorScheme).opacity(targeted ? 0.62 : 0.14), lineWidth: targeted ? 2 : 1)
                .allowsHitTesting(false)
        }
        .contentShape(Rectangle())
        .dropDestination(for: ComparisonDrag.self, action: { items, _ in receive(items) }, isTargeted: { targeted = $0 })
    }

    private func iconButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { LibraryIcon(name: icon, size: 13) }
            .buttonStyle(WorkspaceButtonStyle(compact: true)).accessibilityLabel(label).help(label)
    }
}

struct PaletteSwatch: View {
    let palette: SpecimenPalette
    var size: CGFloat = 32

    var body: some View {
        Circle().fill(palette.paper.color)
            .overlay {
                Text(verbatim: "A").font(.system(size: size * 0.57, weight: .semibold)).foregroundStyle(palette.ink.color)
            }
            .overlay { Circle().strokeBorder(.primary.opacity(0.22)) }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct ComparisonPaletteEditor: View {
    @Binding var ink: String
    @Binding var paper: String
    @State private var inkDraft = ""
    @State private var paperDraft = ""
    @State private var showsPresets = false

    private var palette: SpecimenPalette {
        SpecimenPalette(name: String(localized: "Vlastní", comment: "Name of a user-defined colour palette"), ink: PaletteColor(hex: ink) ?? SpecimenPalette.presets[0].ink,
                        paper: PaletteColor(hex: paper) ?? SpecimenPalette.presets[0].paper)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            presetPicker
            colorField(String(localized: "Barva textu", comment: "Colour field label: ink colour"), effective: palette.ink, draft: $inkDraft, saved: $ink)
            Button(action: swap) { IconLabel(icon: "arrow-left-right", title: String(localized: "Prohodit barvy", comment: "Button that swaps the ink and paper colours"), size: 12) }
                .buttonStyle(WorkspaceButtonStyle(compact: true))
                .help(String(localized: "Prohodit barvu textu a pozadí", comment: "Tooltip of the button that swaps the ink and paper colours"))
            colorField(String(localized: "Barva pozadí", comment: "Colour field label: paper colour"), effective: palette.paper, draft: $paperDraft, saved: $paper)
            VStack(alignment: .leading, spacing: 8) {
                let ratio = palette.ink.contrast(against: palette.paper)
                Text(String(localized: "Kontrast \((floor(ratio * 100) / 100).formatted(.number.precision(.fractionLength(2)))) : 1", comment: "Contrast ratio between ink and paper. %@ is a number such as 4.53"))
                    .font(LibraryTheme.heading(size: 19)).monospacedDigit()
                criterion(String(localized: "AAA běžný text", comment: "WCAG AAA contrast criterion for body text; keep AAA"), threshold: 7, ratio: ratio)
                criterion(String(localized: "AA běžný text", comment: "WCAG AA contrast criterion for body text; keep AA"), threshold: 4.5, ratio: ratio)
                criterion(String(localized: "AA velký text", comment: "WCAG AA contrast criterion for large text; keep AA"), threshold: 3, ratio: ratio)
            }
        }
        .onAppear { inkDraft = palette.ink.hex; paperDraft = palette.paper.hex }
    }

    /// The preset that matches the current colours, if any.
    private var selectedPreset: SpecimenPalette? {
        SpecimenPalette.presets.first { $0.ink == palette.ink && $0.paper == palette.paper }
    }

    private func apply(_ preset: SpecimenPalette) {
        inkDraft = preset.ink.hex; paperDraft = preset.paper.hex; ink = preset.ink.hex; paper = preset.paper.hex
    }

    private func swap() {
        let (newInk, newPaper) = (palette.paper.hex, palette.ink.hex)
        inkDraft = newInk; paperDraft = newPaper; ink = newInk; paper = newPaper
    }

    /// One row shows the current pair; the twenty presets wait in a grouped popover, so the panel stays short.
    private var presetPicker: some View {
        Button { showsPresets.toggle() } label: {
            HStack(spacing: 8) {
                PaletteSwatch(palette: palette, size: 22)
                Text(selectedPreset?.name ?? String(localized: "Vlastní", comment: "Name of a user-defined colour palette"))
                Spacer(minLength: 0)
                LibraryIcon(name: "chevron-down", size: 11)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(WorkspaceButtonStyle())
        .accessibilityLabel(String(localized: "Předvolby barev", comment: "VoiceOver label of the colour preset picker"))
        .accessibilityValue(selectedPreset?.name ?? String(localized: "Vlastní", comment: "Name of a user-defined colour palette"))
        .popover(isPresented: $showsPresets, arrowEdge: .bottom) {
            PalettePresetGrid(selected: selectedPreset) { preset in apply(preset) }
        }
    }

    private func colorField(_ label: String, effective: PaletteColor, draft: Binding<String>, saved: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 12, weight: .semibold))
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 5).fill(effective.color)
                    .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.primary.opacity(0.2)) }
                    .frame(width: 27, height: 27).accessibilityHidden(true)
                TextField(String(localized: "#RRGGBB", comment: "Placeholder of a hex colour field. Keep as is unless your language writes hex colours differently"), text: draft).monospaced()
                    .accessibilityLabel(label)
                    .modifier(WorkspaceField())
                    .onChange(of: draft.wrappedValue) { _, value in
                        if let color = PaletteColor(hex: value) { saved.wrappedValue = color.hex }
                    }
                    .onSubmit { draft.wrappedValue = effective.hex }
            }
            if PaletteColor(hex: draft.wrappedValue) == nil {
                Text(String(localized: "Zadejte šest hexadecimálních číslic, například #34384D.", comment: "Validation hint of a hex colour field"))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func criterion(_ label: String, threshold: Double, ratio: Double) -> some View {
        HStack(spacing: 7) {
            LibraryIcon(name: ratio >= threshold ? "check" : "triangle-alert", size: 14)
            Text(label)
            Spacer()
            Text(ratio >= threshold ? String(localized: "Vyhovuje", comment: "Contrast criterion passes") : String(localized: "Nevyhovuje", comment: "Contrast criterion fails")).fontWeight(.medium)
        }.font(.caption)
    }
}

/// The preset library: five groups of four swatches. Hovering or focusing a swatch names it with its contrast,
/// so the grid itself stays quiet.
private struct PalettePresetGrid: View {
    let selected: SpecimenPalette?
    let choose: (SpecimenPalette) -> Void
    @State private var hovered: SpecimenPalette?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(SpecimenPalette.groups, id: \.title) { group in
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel(group.title)
                    HStack(spacing: 8) {
                        ForEach(group.palettes) { preset in swatch(preset) }
                    }
                }
            }
            Hairline()
            detail(hovered ?? selected)
        }
        .padding(16)
        .frame(width: 236)
    }

    private func swatch(_ preset: SpecimenPalette) -> some View {
        let isSelected = preset == selected
        return Button { choose(preset) } label: {
            PaletteSwatch(palette: preset, size: 34)
                .padding(3)
                .overlay { Circle().strokeBorder(isSelected ? LibraryTheme.accent(scheme) : .clear, lineWidth: 2) }
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside { hovered = preset } else if hovered == preset { hovered = nil }
        }
        .help(Self.summary(preset))
        .accessibilityLabel(Self.summary(preset))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder private func detail(_ preset: SpecimenPalette?) -> some View {
        Text(preset.map(Self.summary) ?? String(localized: "Vlastní barvy", comment: "Palette presets: the current colours match no preset"))
            .font(.system(size: 11.5))
            .foregroundStyle(LibraryTheme.secondary(scheme))
            .monospacedDigit()
            .lineLimit(1)
    }

    /// "Noviny · 8,08 : 1 · AAA"
    static func summary(_ preset: SpecimenPalette) -> String {
        let ratio = preset.ink.contrast(against: preset.paper)
        let value = (floor(ratio * 100) / 100).formatted(.number.precision(.fractionLength(2)))
        let level = ratio >= 7 ? "AAA" : ratio >= 4.5 ? "AA" : String(localized: "pod AA", comment: "Contrast level below WCAG AA; keep AA")
        return "\(preset.name) · \(value) : 1 · \(level)"
    }
}
