import CoreText
import SwiftUI

struct FontPreview: View {
    @AppStorage(SampleText.overridesKey) private var languageSamples = ""
    let entry: LibraryFamily.Entry
    let text: String
    /// Language of `text`; the automatic sample brings its own.
    var language: String? = nil
    let feature: String?
    let featureText: String
    var featureLanguage: String? = nil
    var color: NSColor? = nil
    /// Point size of the main sample; the line is a little taller for ascenders and descenders.
    var size: CGFloat = 72
    /// Alignment, letter case, OpenType features and axes chosen in the card's Aa menu.
    var settings = TypeSettings()
    var wraps = false
    private var height: CGFloat { (size * 1.55).rounded() }
    @State private var font: CTFont?
    @State private var fallbackSample = ""
    @State private var fallbackLanguage: String?
    @State private var loadedEntry: String?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if loadedEntry == entry.id, let font {
                VStack(alignment: .leading, spacing: 14) {
                    let lineLanguage = text.isEmpty ? fallbackLanguage : language
                    let sample = settings.transform(text.isEmpty ? fallbackSample : text, language: lineLanguage)
                    let previewFont = settings.apply(to: CTFontCreateCopyWithAttributes(font, size, nil, nil))
                    if wraps {
                        FontParagraph(text: sample, font: previewFont, height: (size * 3.1).rounded(), color: color,
                                      language: lineLanguage, alignment: settings.alignment, hyphenates: true)
                    } else {
                        FontLine(text: sample, language: lineLanguage, font: previewFont, height: height, color: color, alignment: settings.alignment)
                    }
                    if let feature, !featureText.isEmpty {
                        // Several requested features are shown switched off and on together.
                        let tags = FeatureTags.parse(feature)
                        let label = tags.joined(separator: " + ")
                        HStack(alignment: .top, spacing: 24) {
                            example(String(localized: "Bez \(label)", comment: "Label above the sample WITHOUT an OpenType feature. %@ is a four-letter feature tag such as liga"), font: FontSearch.setting(tags, enabled: false, on: font))
                            example(String(localized: "S \(label)", comment: "Label above the sample WITH an OpenType feature. %@ is a four-letter feature tag such as liga"), font: FontSearch.setting(tags, enabled: true, on: font))
                        }
                    }
                }
            } else if loadedEntry == entry.id {
                HStack(spacing: 6) { LibraryIcon(name: "triangle-alert", size: 13); Text(String(localized: "Náhled není dostupný", comment: "Shown in a font card when the font cannot be loaded for preview")) }
                    .font(.system(size: 12))
                    .opacity(0.55)
                    .frame(maxWidth: .infinity, minHeight: height, alignment: .leading)
            } else {
                ProgressView().controlSize(.small).frame(maxWidth: .infinity, minHeight: height, alignment: .leading)
            }
        }
        // Edited language sentences (Settings → Samples) pick the card's sample anew.
        .task(id: "\(entry.id)|\(languageSamples)") {
            let item = entry.searchEntry
            // With no custom text, each font gets a sample in a language it fully covers.
            let result = await Task.detached(priority: .userInitiated) {
                FontSearch.font(for: item, size: 72).map { (PreviewFont(value: $0), SampleText.best(for: $0)) }
            }.value
            guard !Task.isCancelled else { return }
            font = result?.0.value
            fallbackSample = result?.1.text ?? ""
            fallbackLanguage = result?.1.language
            loadedEntry = entry.id
        }
    }

    private func example(_ title: String, font: CTFont) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            SectionLabel(title)
            if wraps {
                FontParagraph(text: featureText, font: CTFontCreateCopyWithAttributes(font, min(size, 24), nil, nil),
                              height: 64, color: color, language: featureLanguage, hyphenates: true)
            } else {
                FontLine(text: featureText, language: featureLanguage, font: font, height: 56, color: color)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Draws one line of text strictly in `font`. Characters the font lacks are not borrowed from a
/// fallback font: each is shown as a crossed-out box, so a missing glyph is never mistaken for a real one.
///
/// The line is composed like a world-ready paragraph composer would: it carries its language, so the
/// font's localized forms (`locl`) apply, complex scripts are shaped by Core Text, and right-to-left
/// text is laid out with the Unicode bidi algorithm and aligned to the right edge.
struct FontLine: View {
    let text: String
    var language: String? = nil
    let font: CTFont
    let height: CGFloat
    var color: NSColor? = nil
    var alignment: TypeSettings.Alignment = .leading
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let ink = color ?? LibraryTheme.inkColor(colorScheme)
        let missing = FontSearch.missingCharacters(in: text, using: font)
        Canvas { context, size in
            context.withCGContext { graphics in
                Self.draw(text, language: language, font: font, ink: ink.cgColor, alignment: alignment, in: graphics, size: size)
            }
        }
        .frame(height: height)
        .clipped()
        .accessibilityLabel(Text(text))
        .overlay(alignment: .topTrailing) {
            if !missing.isEmpty {
                Text(String(localized: "Chybí \(missing.prefix(12).joined(separator: " "))", comment: "Top-right note on a preview. %@ lists the characters the font does not contain"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Color(ink).opacity(LibraryTheme.secondaryOpacity(colorScheme)))
                    .lineLimit(1)
                    .help(String(localized: "Písmo tyto znaky neobsahuje. Jsou zobrazené jako přeškrtnutý obdélník.", comment: "Tooltip explaining the crossed-out boxes drawn for missing characters"))
                    .accessibilityLabel(String(localized: "Písmo neobsahuje znaky \(missing.joined(separator: ", "))", comment: "VoiceOver label. %@ lists the characters the font does not contain"))
            }
        }
    }

    private static func draw(_ text: String, language: String?, font: CTFont, ink: CGColor, alignment: TypeSettings.Alignment,
                             in graphics: CGContext, size: CGSize) {
        var attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink
        ]
        if let language { attributes[NSAttributedString.Key(kCTLanguageAttributeName as String)] = language }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        let width = CTLineGetTypographicBounds(line, &ascent, &descent, nil)
        let scale = min(1, max(0.55, size.width / max(1, width)), size.height / max(1, ascent + descent))
        graphics.translateBy(x: 0, y: size.height)
        graphics.scaleBy(x: scale, y: -scale)
        // "Leading" follows the writing direction: right-to-left text starts at the right edge,
        // and if it is too long, its end is clipped on the left.
        let rightToLeft = TextLanguage.isRightToLeft(language) ?? isMostlyRightToLeft(line)
        let free = size.width / scale - width
        let x: CGFloat = switch alignment {
        case .center: free / 2
        case .leading: rightToLeft ? free : 0
        case .trailing: rightToLeft ? 0 : free
        }
        let origin = CGPoint(x: x, y: max(descent, (size.height / scale - ascent + descent) / 2))

        StrictText.prepare(graphics, font: font, ink: ink, scale: scale)
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            StrictText.draw(run, of: text as NSString, font: font, at: origin, in: graphics)
        }
    }

    /// For text of unknown language: whether most glyphs were laid out right to left.
    private static func isMostlyRightToLeft(_ line: CTLine) -> Bool {
        var rightToLeft = 0
        var total = 0
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let count = CTRunGetGlyphCount(run)
            total += count
            if CTRunGetStatus(run).contains(.rightToLeft) { rightToLeft += count }
        }
        return rightToLeft * 2 > total
    }
}

/// Draws laid-out text strictly in one font, for both the one-line previews and comparison paragraphs.
/// Runs Core Text set in a fallback font, and glyphs the font maps to `.notdef`, become crossed-out boxes,
/// so a glyph from another typeface is never shown as if it belonged to this one.
enum StrictText {
    /// Stroke and fill for the boxes and for glyphs drawn one by one.
    static func prepare(_ graphics: CGContext, font: CTFont, ink: CGColor, scale: CGFloat) {
        graphics.setStrokeColor(ink)
        graphics.setFillColor(ink)
        graphics.setLineWidth(max(1 / scale, CTFontGetSize(font) * 0.022))
    }

    /// Draws one run of a line whose origin is `origin`.
    static func draw(_ run: CTRun, of source: NSString, font: CTFont, at origin: CGPoint, in graphics: CGContext) {
        let count = CTRunGetGlyphCount(run)
        guard count > 0 else { return }
        let attributes = CTRunGetAttributes(run) as NSDictionary
        let runFont = attributes[kCTFontAttributeName].map { $0 as! CTFont }
        let own = runFont.map { FontSearch.isSameFont($0, as: font) } ?? false
        var glyphs = [CGGlyph](repeating: 0, count: count)
        CTRunGetGlyphs(run, CFRange(), &glyphs)
        if own, !glyphs.contains(0) {
            graphics.textPosition = origin
            CTRunDraw(run, graphics, CFRange())
            return
        }
        var positions = [CGPoint](repeating: .zero, count: count)
        var advances = [CGSize](repeating: .zero, count: count)
        var indices = [CFIndex](repeating: 0, count: count)
        CTRunGetPositions(run, CFRange(), &positions)
        CTRunGetAdvances(run, CFRange(), &advances)
        CTRunGetStringIndices(run, CFRange(), &indices)
        let boxHeight = CTFontGetCapHeight(font) > 0 ? CTFontGetCapHeight(font) : CTFontGetSize(font) * 0.7
        for index in 0..<count {
            let point = CGPoint(x: origin.x + positions[index].x, y: origin.y + positions[index].y)
            if own, glyphs[index] != 0, let runFont {
                CTFontDrawGlyphs(runFont, [glyphs[index]], [point], 1, graphics)
                continue
            }
            // A space the font lacks is still a space: leave it blank, as the "missing" note does.
            if let scalar = Unicode.Scalar(source.character(at: indices[index])), scalar.properties.isWhitespace { continue }
            // A fallback mark with no width still stands for a missing character: give it a narrow box.
            let advance = advances[index].width > 0 ? advances[index].width : CTFontGetSize(font) * 0.3
            let inset = advance * 0.1
            let box = CGRect(x: point.x + inset, y: origin.y, width: max(1, advance - inset * 2), height: boxHeight)
            graphics.stroke(box)
            graphics.strokeLineSegments(between: [
                CGPoint(x: box.minX, y: box.minY), CGPoint(x: box.maxX, y: box.maxY),
                CGPoint(x: box.minX, y: box.maxY), CGPoint(x: box.maxX, y: box.minY)
            ])
        }
    }
}
