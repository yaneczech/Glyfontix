import CoreText
import SwiftUI

struct FamilySpecimen: View {
    let family: LibraryFamily
    let text: String
    let onBack: () -> Void
    let onPin: (LibraryFamily.Entry, AxisValues) -> Void
    @State private var selectedID: String
    @State private var settings: [String: AxisValues] = [:]
    @State private var pointSize: Double = 76
    @Environment(\.colorScheme) private var colorScheme

    init(family: LibraryFamily, selectedID: String, axes: AxisValues = [:], text: String, onBack: @escaping () -> Void,
         onPin: @escaping (LibraryFamily.Entry, AxisValues) -> Void) {
        self.family = family
        self.text = text
        self.onBack = onBack
        self.onPin = onPin
        _selectedID = State(initialValue: selectedID)
        _settings = State(initialValue: [selectedID: axes])
    }

    var body: some View {
        if let entry = family.entries.first(where: { $0.id == selectedID }) ?? family.entries.first {
            let values = Binding(get: { settings[entry.id, default: [:]] }, set: { settings[entry.id] = $0 })
            ScrollView {
                VStack(alignment: .leading, spacing: 23) {
                    HStack {
                        Button(action: onBack) {
                            HStack(spacing: 6) { LibraryIcon(name: "arrow-left", size: 15); Text(String(localized: "Zpět k přehledu", comment: "Button leaving the specimen view back to the library list")) }
                        }.buttonStyle(WorkspaceButtonStyle(compact: true))
                        Spacer()
                        Button { onPin(entry, values.wrappedValue) } label: {
                            HStack(spacing: 6) { LibraryIcon(name: "pin", size: 15); Text(String(localized: "Připnout do porovnání", comment: "Button adding the current style to the comparison shelf")) }
                        }
                        .buttonStyle(WorkspaceButtonStyle(prominent: true))
                        .draggable(ComparisonDrag(entryID: entry.id, axes: values.wrappedValue))
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Text(family.name).font(LibraryTheme.heading(size: 34)).accessibilityAddTraits(.isHeader)
                        Text(verbatim: "\(entry.face.style) · \(entry.face.postScriptName)")
                            .font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                    if family.entries.count > 1 { styleList }
                    SpecimenFaceView(entry: entry) { source in
                        VStack(alignment: .leading, spacing: 24) {
                            VStack(alignment: .leading, spacing: 7) {
                                specimenLabel(String(localized: "Titulek", comment: "Specimen section label: headline size"))
                                FontLine(text: text, language: TextLanguage.detect(text), font: source.font(at: pointSize, values: values.wrappedValue),
                                         height: pointSize * 1.24)
                            }
                            AxisSlider(title: String(localized: "Velikost titulku", comment: "Slider label: headline point size"), suffix: "pt", limits: 26...116, value: $pointSize)
                                .frame(maxWidth: 430)
                            AxisControls(axes: source.axes, values: values)
                                .frame(maxWidth: 510)
                            Divider()
                            VStack(alignment: .leading, spacing: 9) {
                                specimenLabel(String(localized: "Souvislá sazba · 18 pt", comment: "Specimen section label: running text at 18 points"))
                                FontParagraph(text: "V 7.30 se otevírají první kavárny. Vůně čerstvého pečiva se mísí s ranním chladem a na nábřeží přibývá lidí.",
                                              font: source.font(at: 18, values: values.wrappedValue), height: 110)
                                    .frame(maxWidth: 680, alignment: .leading)
                            }
                            VStack(alignment: .leading, spacing: 8) {
                                specimenLabel(String(localized: "Česká diakritika", comment: "Specimen section label for the Czech diacritics sample line"))
                                // A paragraph, not a line: the sentence is long enough to wrap at this size instead of being cut off.
                                FontParagraph(text: "Vlaďka s taťkou míří z Kóbe domů a čtou rýmovanou báseň", font: source.font(at: 29, values: values.wrappedValue), height: 84, language: "cs")
                                    .frame(maxWidth: 680, alignment: .leading)
                            }
                            VStack(alignment: .leading, spacing: 8) {
                                specimenLabel(String(localized: "Číslice a interpunkce", comment: "Specimen section label: figures and punctuation"))
                                FontLine(text: "0123456789   „ & @ % € — ? ! “", font: source.font(at: 26, values: values.wrappedValue), height: 44)
                            }
                        }
                    }
                }
                .padding(.horizontal, 28).padding(.vertical, 23)
            }
        }
    }

    private var styleList: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 7) {
                ForEach(family.entries) { entry in
                    Button(entry.face.style) { selectedID = entry.id }
                        .buttonStyle(WorkspaceButtonStyle(prominent: selectedID == entry.id, compact: true))
                        .accessibilityAddTraits(selectedID == entry.id ? .isSelected : [])
                        .help(String(localized: "\(entry.face.style) · Přetáhnout do porovnání", comment: "Tooltip of a specimen style. %@ is the style name; dragging adds it to the comparison"))
                        .draggable(ComparisonDrag(entryID: entry.id, axes: settings[entry.id, default: [:]]))
                }
            }
        }.scrollIndicators(.hidden)
    }

    private func specimenLabel(_ title: String) -> some View {
        Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(LibraryTheme.ink(colorScheme).opacity(0.7))
            .accessibilityAddTraits(.isHeader)
    }
}

struct SpecimenFaceView<Content: View>: View {
    let entry: LibraryFamily.Entry
    @ViewBuilder let content: (SpecimenFont) -> Content
    @State private var source: SpecimenFont?
    @State private var loadedID: String?

    var body: some View {
        Group {
            if loadedID == entry.id, let source {
                content(source)
            } else if loadedID == entry.id {
                HStack(spacing: 7) { LibraryIcon(name: "triangle-alert"); Text(String(localized: "Řez není dostupný", comment: "Shown when a font style cannot be loaded in the specimen")) }
                    .foregroundStyle(.secondary).padding(.vertical, 15)
            } else {
                ProgressView().controlSize(.small).padding(.vertical, 15)
            }
        }
        .task(id: entry.id) {
            let item = entry.searchEntry
            let result = await Task.detached(priority: .userInitiated) { SpecimenFont(entry: item) }.value
            guard !Task.isCancelled else { return }
            source = result
            loadedID = entry.id
        }
    }
}

struct FontParagraph: View {
    let text: String
    let font: CTFont
    let height: CGFloat
    var color: NSColor? = nil
    var language: String? = nil
    var alignment: TypeSettings.Alignment = .leading
    /// Specimens of a whole sentence shrink until the longest word fits, rather than break inside it.
    var keepsWordsWhole = false
    /// `height` is then only the most the paragraph may take; a shorter text takes what it needs.
    var fitsText = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let ink = color ?? LibraryTheme.inkColor(colorScheme)
        let missing = FontSearch.missingCharacters(in: text, using: font)
        HStack(alignment: .top, spacing: 4) {
            FittedHeight(measure: { fitsText ? min(textHeight(width: $0), height) : height }) {
            Canvas { context, size in
                context.withCGContext { graphics in
                    draw(text, ink: ink.cgColor, in: graphics, size: size)
                }
            }
            .clipped()
            .accessibilityLabel(Text(text))
            }
            if !missing.isEmpty {
                LibraryIcon(name: "triangle-alert", size: 14)
                    .foregroundStyle(Color(ink))
                    .help(String(localized: "Písmo neobsahuje znaky \(missing.prefix(12).joined(separator: " ")). Jsou zobrazené jako přeškrtnutý obdélník.", comment: "Tooltip on a comparison sample. %@ lists the characters the font lacks, drawn as crossed-out boxes"))
                    .accessibilityLabel(String(localized: "Písmo neobsahuje znaky \(missing.joined(separator: ", "))", comment: "VoiceOver label. %@ lists the characters the font does not contain"))
            }
        }
    }

    /// Height of the laid out paragraph, with a little room for accents and descenders.
    private func textHeight(width: CGFloat) -> CGFloat {
        let font = keepsWordsWhole ? fitting(text, width: width) : self.font
        var attributes: [NSAttributedString.Key: Any] = [NSAttributedString.Key(kCTFontAttributeName as String): font]
        if let language { attributes[NSAttributedString.Key(kCTLanguageAttributeName as String)] = language }
        let setter = CTFramesetterCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        let size = CTFramesetterSuggestFrameSizeWithConstraints(setter, CFRange(), nil, CGSize(width: width, height: .greatestFiniteMagnitude), nil)
        return size.height.rounded(.up) + 6
    }

    /// The font at the size where the widest word of `text` fits into `width`.
    private func fitting(_ text: String, width: CGFloat) -> CTFont {
        // A bound pair counts as one word.
        let widest = text.split(whereSeparator: { $0.isWhitespace && $0 != "\u{00A0}" }).map { word in
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: String(word), attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): font
            ]))
            return CTLineGetTypographicBounds(line, nil, nil, nil)
        }.max() ?? 0
        let room = Double(width) - 2
        guard widest > room, room > 0 else { return font }
        return CTFontCreateCopyWithAttributes(font, CTFontGetSize(font) * room / widest, nil, nil)
    }

    /// Lays the paragraph out with Core Text, then draws it line by line through the strict renderer.
    private func draw(_ text: String, ink: CGColor, in graphics: CGContext, size: CGSize) {
        let font = keepsWordsWhole ? fitting(text, width: size.width) : self.font
        var attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink
        ]
        if let language { attributes[NSAttributedString.Key(kCTLanguageAttributeName as String)] = language }
        let paragraph = NSMutableParagraphStyle()
        let rtl = TextLanguage.isRightToLeft(language)
        if let rtl { paragraph.baseWritingDirection = rtl ? .rightToLeft : .leftToRight }
        paragraph.alignment = switch alignment {
        case .leading: .natural
        case .center: .center
        case .trailing: rtl == true ? .left : .right
        }
        attributes[.paragraphStyle] = paragraph
        let attributed = NSAttributedString(string: text, attributes: attributes)
        let setter = CTFramesetterCreateWithAttributedString(attributed)
        let frame = CTFramesetterCreateFrame(setter, CFRange(), CGPath(rect: CGRect(origin: .zero, size: size), transform: nil), nil)
        let lines = CTFrameGetLines(frame) as! [CTLine]
        var origins = [CGPoint](repeating: .zero, count: lines.count)
        CTFrameGetLineOrigins(frame, CFRange(), &origins)
        let source = text as NSString
        // The frame is laid out bottom-up, like the flipped context.
        graphics.translateBy(x: 0, y: size.height)
        graphics.scaleBy(x: 1, y: -1)
        StrictText.prepare(graphics, font: font, ink: ink, scale: 1)
        for (line, origin) in zip(lines, origins) {
            for run in CTLineGetGlyphRuns(line) as! [CTRun] {
                StrictText.draw(run, of: source, font: font, at: origin, in: graphics)
            }
        }
    }
}

struct AxisControls: View {
    let axes: [FontAxis]
    @Binding var values: AxisValues

    var body: some View {
        if !axes.isEmpty {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Text(String(localized: "Osy písma", comment: "Panel title: variable-font axes")).font(LibraryTheme.heading(size: 14)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    if !values.isEmpty {
                        Button(String(localized: "Obnovit hodnoty řezu", comment: "Button resetting variable axes to the style defaults")) { values = [:] }.buttonStyle(WorkspaceButtonStyle(compact: true))
                    }
                }
                ForEach(axes) { axis in
                    AxisSlider(title: axis.name.isEmpty ? axis.tag : axis.name, suffix: axis.tag, limits: axis.range,
                               value: Binding(get: { axis.clamped(values[axis.id] ?? axis.initial) },
                                              set: { values[axis.id] = axis.clamped($0) }))
                }
            }
        }
    }
}

struct AxisSlider: View {
    let title: String
    let suffix: String
    let limits: ClosedRange<Double>
    @Binding var value: Double
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isEditing: Bool
    @State private var typedValue = ""

    var body: some View {
        let span = limits.upperBound - limits.lowerBound
        let fraction = (value - limits.lowerBound) / span
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(title).font(.system(size: 12, weight: .medium))
                Text(suffix).font(.caption.monospaced()).foregroundStyle(.secondary)
                Spacer()
                TextField(title, text: $typedValue)
                    .focused($isEditing)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .modifier(WorkspaceField()).frame(width: 78)
                    .accessibilityLabel(String(localized: "Hodnota: \(title)", comment: "VoiceOver label of an axis value field. %@ is the axis name"))
                    .onSubmit { commit() }
                    .onChange(of: isEditing) { wasEditing, editing in if wasEditing && !editing { commit() } }
                    .onChange(of: value, initial: true) { _, value in if !isEditing { typedValue = formatted(value) } }
            }
            GeometryReader { geometry in
                let knob = SliderLook.knob
                let travel = max(1, geometry.size.width - knob)
                ZStack(alignment: .leading) {
                    SliderLook.Track().padding(.horizontal, knob / 2)
                    SliderLook.Fill(width: fraction * travel).offset(x: knob / 2)
                    SliderLook.Knob().offset(x: fraction * travel)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { touch in
                    let portion = min(1, max(0, (touch.location.x - knob / 2) / travel))
                    let next = limits.lowerBound + portion * span
                    value = span >= 40 ? next.rounded() : (next * 100).rounded() / 100
                })
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(title)
                .accessibilityValue(formatted(value))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: value = min(limits.upperBound, value + span / 20)
                    case .decrement: value = max(limits.lowerBound, value - span / 20)
                    @unknown default: break
                    }
                }
            }.frame(height: 22)
        }
    }

    private func formatted(_ amount: Double) -> String {
        amount.formatted(.number.grouping(.never).precision(.fractionLength(0...2)))
    }

    private func commit() {
        let number = typedValue.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        if let next = Double(number), next.isFinite {
            value = min(limits.upperBound, max(limits.lowerBound, next))
        }
        typedValue = formatted(value)
    }
}

/// Gives its only child the offered width and the height `measure` asks for at that width.
private struct FittedHeight: Layout {
    // Reads only values the view already holds, and SwiftUI lays this out on the main thread.
    nonisolated(unsafe) let measure: (CGFloat) -> CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 300, height: 0)).width
        return CGSize(width: width, height: width.isFinite && width > 0 ? measure(width) : 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
