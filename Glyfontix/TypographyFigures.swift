import SwiftUI

/// A sample drawn with real fonts inside a typography article. Only fonts that come with macOS are used.
struct TypographyFigure: View {
    let figure: GuideFigure
    let caption: String
    let labels: [String]
    let language: String
    @Environment(\.colorScheme) private var scheme
    private var secondary: Color { LibraryTheme.secondary(scheme) }
    private var accent: Color { LibraryTheme.accent(scheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            content
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LibraryTheme.rule(scheme).opacity(0.35), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text(caption).font(.system(size: 12.5)).foregroundStyle(secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(caption + ": " + labels.joined(separator: ", "))
    }

    @ViewBuilder private var content: some View {
        switch figure {
        case .anatomy: AnatomyFigure(labels: labels)
        case .kerning: pair { kerned($0) }
        case .ligature: pair { ligature($0) }
        case .italic: italic
        case .numerals: numerals
        case .dashes: dashes
        case .leading: pair { paragraph(spacing: $0 == 0 ? -1 : 6) }
        case .alignment: pair { ragged in ParagraphSample(text: sample, justified: ragged == 1) }
        case .contrast: contrast
        case .strokes: pair { Text(verbatim: "Hamburg").font(.custom($0 == 0 ? "Didot" : "Helvetica Neue", size: 40)) }
        case .legibility: pair { lookalikes(in: $0 == 0 ? "Gill Sans" : "Verdana") }
        case .classes: classes
        case .pairing: pair { pairing(body: $0 == 0 ? "Helvetica Neue" : "Arial", heading: $0 == 0 ? "Georgia" : "Helvetica Neue") }
        case .margins: pair { margins(airy: $0 == 1) }
        }
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.system(size: 11, weight: .semibold)).foregroundStyle(secondary)
    }

    /// Two samples side by side, each under its label.
    private func pair<Sample: View>(@ViewBuilder _ sample: @escaping (Int) -> Sample) -> some View {
        HStack(alignment: .top, spacing: 24) {
            ForEach(0..<2, id: \.self) { index in
                VStack(alignment: .leading, spacing: 8) {
                    label(labels[index])
                    sample(index)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Capital i, small L and one, each named: in a face that confuses them the reader cannot tell which
    /// is which. Sized to one x-height, so neither face looks better only for being bigger.
    private func lookalikes(in name: String) -> some View {
        let font = NSFont(name: name, size: 100)
        let size = 30 / max(0.3, (font?.xHeight ?? 50) / 100)
        return HStack(alignment: .firstTextBaseline, spacing: 4) {
            ForEach(Array(["I", "l", "1"].enumerated()), id: \.offset) { index, glyph in
                VStack(spacing: 4) {
                    Text(verbatim: glyph).font(.custom(name, size: size))
                    Text(labels[2 + index]).font(.system(size: 10)).foregroundStyle(secondary)
                }
                .frame(width: 66)
            }
        }
    }

    /// Letters set one by one cannot kern; set together, the font kerns them.
    @ViewBuilder private func kerned(_ index: Int) -> some View {
        let font = Font.custom("Times New Roman", size: 54)
        if index == 0 {
            HStack(spacing: 0) { ForEach(Array("AVATA".enumerated()), id: \.offset) { Text(String($0.element)).font(font) } }
        } else {
            Text(verbatim: "AVATA").font(font)
        }
    }

    @ViewBuilder private func ligature(_ index: Int) -> some View {
        let font = Font.custom("Hoefler Text", size: 54)
        if index == 0 {
            HStack(spacing: 14) {
                HStack(spacing: 0) { Text(verbatim: "f").font(font); Text(verbatim: "i").font(font) }
                HStack(spacing: 0) { Text(verbatim: "f").font(font); Text(verbatim: "l").font(font) }
            }
        } else {
            HStack(spacing: 14) { Text(verbatim: "fi").font(font); Text(verbatim: "fl").font(font) }
        }
    }

    private var italic: some View {
        HStack(alignment: .top, spacing: 16) {
            ForEach(0..<3, id: \.self) { index in
                VStack(alignment: .leading, spacing: 8) {
                    label(labels[index])
                    Group {
                        switch index {
                        case 0: Text(verbatim: "afgk").font(.custom("Georgia", size: 46))
                        case 1: Text(verbatim: "afgk").font(.custom("Georgia-Italic", size: 46))
                        default: Text(verbatim: "afgk").font(.custom("Georgia", size: 46))
                                .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.22, d: 1, tx: 9, ty: 0))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var numerals: some View {
        pair { index in
            VStack(alignment: .trailing, spacing: 3) {
                ForEach(["1 111,11", "4 807,00", "9 990,70", "711,17"], id: \.self) { number in
                    let text = Text(verbatim: number).font(.system(size: 22))
                    if index == 0 { text } else { text.monospacedDigit() }
                }
            }
        }
    }

    private var dashes: some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(Array(["-", "–", "—", "−"].enumerated()), id: \.offset) { index, mark in
                VStack(spacing: 6) {
                    Text(verbatim: "H\(mark)H").font(.custom("Georgia", size: 34))
                    label(labels[index])
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var sample: String {
        language == "cs"
            ? "Sazba má čtenáři pomáhat, ne ho zdržovat. Klidný sloupec, rozumná délka řádku a dost místa mezi řádky dělají víc než ozdobné písmo."
            : "Typesetting should help the reader, not slow them down. A calm column, a sensible line length and enough space between lines do more than a fancy face."
    }

    private func paragraph(spacing: CGFloat) -> some View {
        Text(GuideParser.typeset(sample, language: language)).font(.custom("Georgia", size: 13.5))
            .lineSpacing(spacing).fixedSize(horizontal: false, vertical: true)
    }

    private var contrast: some View {
        HStack(spacing: 10) {
            ForEach(Array([0.22, 0.56, 0.72].enumerated()), id: \.offset) { index, grey in
                VStack(spacing: 4) {
                    Text(verbatim: "Aa").font(.custom("Georgia", size: 34))
                    Text(labels[index]).font(.system(size: 11, weight: .semibold)).multilineTextAlignment(.center)
                }
                .foregroundStyle(Color(white: grey))
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var classes: some View {
        let fonts = ["Hoefler Text", "Baskerville", "Didot", "Rockwell", "Helvetica Neue",
                     "Futura", "Gill Sans", "Optima", "Snell Roundhand", "Bradley Hand"]
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible())], alignment: .leading, spacing: 14) {
            ForEach(Array(fonts.enumerated()), id: \.offset) { index, name in
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: "Raben ag").font(.custom(name, size: 28)).lineLimit(1)
                    label("\(labels[index]) · \(name)")
                }
            }
        }
    }

    private func pairing(body: String, heading: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(verbatim: language == "cs" ? "Klidná sazba" : "A calm page").font(.custom(heading, size: 21))
            Text(GuideParser.typeset(sample, language: language)).font(.custom(body, size: 12)).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func margins(airy: Bool) -> some View {
        paragraph(spacing: airy ? 5 : 0)
            .padding(airy ? 18 : 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay { Rectangle().strokeBorder(accent.opacity(0.6)) }
    }
}

/// The word Hxbp with the five lines of a typeface, placed by the font's own measures.
private struct AnatomyFigure: View {
    let labels: [String]
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let font = CTFontCreateWithName("Georgia" as CFString, 88, nil)
            let baseline: CGFloat = 92
            // Ascender and descender are read from the letters that have them.
            func ink(_ letter: Character) -> CGRect {
                var character = Array(String(letter).utf16), glyph = [CGGlyph](repeating: 0, count: 1)
                CTFontGetGlyphsForCharacters(font, &character, &glyph, 1)
                return CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyph, nil, 1)
            }
            let measures = [baseline, baseline - CTFontGetXHeight(font), baseline - CTFontGetCapHeight(font),
                            baseline - ink("b").maxY, baseline - ink("p").minY]
            for (index, y) in measures.enumerated() {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y))
                line.addLine(to: CGPoint(x: size.width, y: y))
                context.stroke(line, with: .color(LibraryTheme.accent(scheme).opacity(index == 0 ? 0.9 : 0.45)), lineWidth: 1)
            }
            context.draw(Text(verbatim: "Hxbp").font(Font(font)), at: CGPoint(x: 8, y: baseline + CTFontGetDescent(font)), anchor: .bottomLeading)
            // Cap height and ascender lie close together: its label goes under the line, in a column of its own.
            for (index, y) in measures.enumerated() {
                let name = Text(labels[index]).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(LibraryTheme.secondary(scheme))
                if index == 2 { context.draw(name, at: CGPoint(x: size.width - 130, y: y + 1), anchor: .topTrailing) }
                else { context.draw(name, at: CGPoint(x: size.width, y: y - 1), anchor: .bottomTrailing) }
            }
        }
        .frame(height: 122)
    }
}

/// A paragraph set ragged or justified by AppKit; SwiftUI text cannot justify.
private struct ParagraphSample: NSViewRepresentable {
    let text: String
    let justified: Bool

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: "")
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    /// Without this the field takes its one-line height and hides the rest of the paragraph.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView field: NSTextField, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0, width.isFinite else { return nil }
        field.preferredMaxLayoutWidth = width
        let bounds = NSRect(x: 0, y: 0, width: width, height: .greatestFiniteMagnitude)
        return CGSize(width: width, height: field.cell?.cellSize(forBounds: bounds).height ?? field.intrinsicContentSize.height)
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        let style = NSMutableParagraphStyle()
        style.alignment = justified ? .justified : .left
        field.attributedStringValue = NSAttributedString(string: text, attributes: [
            .font: NSFont(name: "Georgia", size: 13.5) ?? .systemFont(ofSize: 13.5),
            .foregroundColor: NSColor.labelColor, .paragraphStyle: style
        ])
    }
}
