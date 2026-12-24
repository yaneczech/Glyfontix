import CoreText
import SwiftUI

/// The Check tab of a family: the verdict on the shown style in one language, what decided it, and facts about the drawing.
struct DiacriticsView: View {
    let entry: LibraryFamily.Entry
    let color: NSColor
    let secondaryOpacity: Double
    /// The typeface group decides whether the style is rated at all. Nil while the family is being sorted.
    var category: FontCategory? = nil
    /// The language the user picked; empty follows macOS. Never the sample text: a click on a finding
    /// changes that text, and the test must not jump to another language.
    @AppStorage(QualityLanguage.key) private var picked = ""
    @AppStorage("PreviewText") private var previewText = ""
    @State private var loaded: QualityStore.Measured?

    private struct Request: Equatable { let entry: String, language: String }

    var body: some View {
        let secondary = Color(color).opacity(secondaryOpacity)
        let code = QualityLanguage.code(picked)
        VStack(alignment: .leading, spacing: 16) {
            QualityLanguagePicker(title: String(localized: "Jazyk", comment: "Diacritics tab: label of the language picker"))
            .pickerStyle(.menu)
            .controlSize(.small)
            .fixedSize()
            if let loaded {
                if let report = loaded.report, let font = loaded.font {
                    if let category { verdict(QualityVerdict(report, category: category), secondary: secondary) }
                    result(report, font: font, code: code, secondary: secondary)
                    if let facts = loaded.facts { self.facts(facts, secondary: secondary) }
                } else {
                    Text("Písmo se nepodařilo přečíst.", comment: "Diacritics tab: the font file could not be opened").font(.system(size: 12.5)).foregroundStyle(secondary)
                }
            } else {
                Color.clear.frame(height: 120)
            }
        }
        .foregroundStyle(Color(color))
        .task(id: Request(entry: entry.id, language: code)) { await measure(code) }
    }

    private func verdict(_ verdict: QualityVerdict, secondary: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            QualityShape(verdict: verdict).fill(verdict.color(ink: color) ?? secondary).frame(width: 11, height: 11)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: verdict.title).font(.system(size: 15, weight: .semibold))
                Text(verbatim: Self.explanation(verdict)).font(.system(size: 12)).foregroundStyle(secondary)
                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: 560, alignment: .leading)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private static func explanation(_ verdict: QualityVerdict) -> String {
        switch verdict {
        case .good: String(localized: "V akcentech není nic, co by v textu rušilo. Drobnosti najdete v poznámkách.", comment: "Check tab: explanation of the green mark")
        case .check: String(localized: "Něco může v textu rušit. Podívejte se na nálezy níže.", comment: "Check tab: explanation of the orange mark")
        case .fault: String(localized: "V běžném textu bude vidět chyba.", comment: "Check tab: explanation of the red mark")
        case .unsupported: String(localized: "Není to vada, písmo jen nepočítá se zvoleným jazykem.", comment: "Check tab: explanation of the mark for a missing language")
        case .unrated: String(localized: "Písaná, lomená, ozdobná a symbolová písma mívají odchylky schválně. Nálezy berte jako upozornění.", comment: "Check tab: explanation of the mark for fonts that are not rated")
        }
    }

    /// Numbers without a colour: they inform and do not decide the verdict.
    private func facts(_ facts: QualityFacts, secondary: Color) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            SectionLabel(String(localized: "Další údaje, bez vlivu na hodnocení", comment: "Check tab: heading of facts that do not decide the verdict"), color: secondary)
            if let kerned = facts.kerned {
                fact(String(localized: "Kerning", comment: "Check tab: fact label"), kerned
                     ? String(localized: "má", comment: "Check tab: the font has kerning") : String(localized: "nemá", comment: "Check tab: the font has no kerning"), secondary)
            }
            if let spread = facts.stemSpread {
                fact(String(localized: "Síla dříků", comment: "Check tab: fact label, thickness of vertical strokes"), spread < 2
                     ? String(localized: "stejná", comment: "Check tab: the stems of the font are equally thick")
                     : String(localized: "liší se o \(spread) %", comment: "Check tab: the stems of the font differ by this many percent"), secondary)
            }
            fact(String(localized: "Zlomy v křivkách", comment: "Check tab: fact label, slight breaks in curves that should be smooth"), facts.broken.isEmpty
                 ? String(localized: "žádné", comment: "Check tab: no breaks in the curves")
                 : facts.broken.count > 12 ? String(localized: "u \(facts.broken.count) z 62 znaků", comment: "Check tab: how many of 62 letters and figures have a break in a curve")
                 : facts.broken.map(String.init).joined(separator: " "), secondary)
            if let line = facts.lineDifference {
                fact(String(localized: "Výška řádku na Macu a ve Windows", comment: "Check tab: fact label"), line < 2
                     ? String(localized: "stejná", comment: "Check tab: the stems of the font are equally thick")
                     : String(localized: "liší se o \(line) % velikosti písma", comment: "Check tab: the line height differs by this many percent of the type size"), secondary)
            }
        }
        .frame(maxWidth: 420, alignment: .leading)
    }

    private func fact(_ label: String, _ value: String, _ secondary: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(verbatim: label).foregroundStyle(secondary)
            Spacer(minLength: 0)
            Text(verbatim: value).multilineTextAlignment(.trailing)
        }
        .font(.system(size: 12))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func result(_ report: DiacriticsTest.Report, font: CTFont, code: String, secondary: Color) -> some View {
        if !report.supported {
            Text("Písmo nemá všechna písmena tohoto jazyka, není tedy co měřit.", comment: "Diacritics tab: the font does not cover the chosen language")
                .font(.system(size: 12.5)).foregroundStyle(secondary).fixedSize(horizontal: false, vertical: true)
        } else {
            if report.findings.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Bez nálezu", comment: "Diacritics tab: the test found nothing").font(.system(size: 13, weight: .semibold))
                    Text("Akcenty sedí, kde mají, a v běžných slovech do ničeho nenarážejí.", comment: "Diacritics tab: explanation when the test found nothing")
                        .font(.system(size: 12)).foregroundStyle(secondary).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
            ForEach(DiacriticsTest.Level.allCases, id: \.self) { level in
                let findings = report.findings.filter { $0.level == level }
                if !findings.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        SectionLabel("\(Self.title(level)) · \(findings.count)", color: secondary)
                        ForEach(findings) { finding in
                            FindingRow(finding: finding, font: font, language: code, color: color, secondary: secondary, shown: previewText == finding.preview) {
                                previewText = finding.preview
                            }
                        }
                    }
                }
            }
            if let stacking = report.stacking {
                Text(verbatim: stacking).font(.system(size: 12)).foregroundStyle(secondary)
            }
            Text("Měří se vybraný řez. Neobvyklý akcent může být záměr. Kliknutím vložíte slova z nálezu do textu náhledu. Značka ‰ znamená tisíciny velikosti písma.", comment: "Diacritics tab: explanation under the findings")
                .font(.system(size: 11)).foregroundStyle(secondary).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 620, alignment: .leading)
        }
    }

    private static func title(_ level: DiacriticsTest.Level) -> String {
        switch level {
        case .fault: String(localized: "Vada", comment: "Diacritics tab: heading of the most serious findings")
        case .check: String(localized: "Ke kontrole", comment: "Diacritics tab: heading of findings worth a look")
        case .note: String(localized: "Poznámka", comment: "Diacritics tab: heading of minor findings")
        }
    }

    private func measure(_ code: String) async {
        // The detached work outlives a cancelled task: a quick switch must not let an older style's findings land.
        let result = await QualityStore.measure(entry, language: code, facts: true, priority: .userInitiated)
        guard !Task.isCancelled else { return }
        loaded = result
    }
}

private struct FindingRow: View {
    let finding: DiacriticsTest.Finding
    let font: CTFont
    let language: String
    let color: NSColor
    let secondary: Color
    let shown: Bool
    let use: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: use) {
            VStack(alignment: .leading, spacing: 4) {
                Specimen(text: finding.specimen, marked: finding.marked, font: font, language: language, color: color)
                    .frame(maxWidth: 420, alignment: .leading)
                    .padding(.bottom, 4)
                Text(verbatim: finding.kind.title).font(.system(size: 12.5, weight: .semibold))
                Text(verbatim: finding.note).font(.system(size: 12)).foregroundStyle(secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 620, alignment: .leading)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(color).opacity(shown ? 0.08 : hovering ? 0.05 : 0), in: RoundedRectangle(cornerRadius: LibraryTheme.radius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -10)
        .onHover { hovering = $0 }
        .help(String(localized: "Vložit do textu náhledu: \(finding.preview)", comment: "Diacritics tab: tooltip of a finding. %@ are words"))
        // The button stays the element: a new one in its place would lose its press action.
        .accessibilityLabel(Text(verbatim: "\(finding.kind.title). \(finding.note)"))
        .accessibilityHint(Text("Vloží slova z nálezu do textu náhledu.", comment: "Diacritics tab: VoiceOver hint of a finding"))
        .accessibilityAddTraits(shown ? .isSelected : [])
    }
}

/// One line set in the font, with the letters in question in the accent colour. It shrinks to fit and leaves room for tall accents.
/// The line is laid out whole and coloured glyph by glyph: colours in the text itself would break its kerning.
private struct Specimen: View {
    let text: String
    let marked: [String]
    let font: CTFont
    let language: String
    let color: NSColor
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            .init(kCTFontAttributeName as String): font, .init(kCTLanguageAttributeName as String): language]))
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        let accent = NSColor(LibraryTheme.accent(scheme)).cgColor, plain = color.cgColor
        Canvas { context, size in
            guard ink.width > 0, ink.height > 0 else { return }
            let scale = min(1, size.width / (ink.width + 2), size.height / (ink.height + 2))
            context.withCGContext { target in
                target.translateBy(x: 1 - ink.minX * scale, y: size.height - 1 + ink.minY * scale)
                target.scaleBy(x: scale, y: -scale)
                target.textMatrix = .identity
                let ranges = marks
                for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
                    guard let used = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String] else { continue }
                    let count = CTRunGetGlyphCount(run)
                    var glyphs = [CGGlyph](repeating: 0, count: count), points = [CGPoint](repeating: .zero, count: count), places = [CFIndex](repeating: 0, count: count)
                    CTRunGetGlyphs(run, CFRange(), &glyphs); CTRunGetPositions(run, CFRange(), &points); CTRunGetStringIndices(run, CFRange(), &places)
                    for i in 0..<count {
                        target.setFillColor(ranges.contains { NSLocationInRange(places[i], $0) } ? accent : plain)
                        CTFontDrawGlyphs(used as! CTFont, &glyphs[i], &points[i], 1, target)
                    }
                }
            }
        }
        .frame(height: min(64, max(24, ink.height + 2)))
        .accessibilityHidden(true)
    }

    private var marks: [NSRange] {
        let whole = text as NSString
        return marked.flatMap { part in
            var found: [NSRange] = [], from = 0
            while from < whole.length {
                let range = whole.range(of: part, range: NSRange(location: from, length: whole.length - from))
                guard range.location != NSNotFound, range.length > 0 else { break }
                found.append(range); from = NSMaxRange(range)
            }
            return found
        }
    }
}
