import CoreText
import SwiftUI

/// The Diacritics tab of a family: what the test found in the shown style, for one language at a time.
struct DiacriticsView: View {
    let entry: LibraryFamily.Entry
    let color: NSColor
    let secondaryOpacity: Double
    /// The language the user picked in this tab; empty follows macOS. Never the sample text: a click on a finding
    /// changes that text, and the test must not jump to another language.
    @AppStorage("DiacriticsLanguage") private var picked = ""
    @AppStorage("PreviewText") private var previewText = ""
    @State private var loaded: Loaded?

    /// Core Text fonts are immutable and safe to hand between threads.
    private struct Loaded: @unchecked Sendable {
        let key: String
        let font: CTFont?
        let report: DiacriticsTest.Report?
    }

    private struct Request: Equatable { let entry: String, language: String }

    /// Reports of files measured in this run; a changed file has another key.
    @MainActor private enum Memory {
        static var reports: [String: DiacriticsTest.Report] = [:]
        static func keep(_ report: DiacriticsTest.Report, for key: String) {
            if reports.count >= 500 { reports.removeAll() }
            reports[key] = report
        }
    }

    private var code: String {
        let known = Set(DiacriticsTest.languages.map(\.code))
        if known.contains(picked) { return picked }
        return Locale.preferredLanguages.compactMap { Locale(identifier: $0).language.languageCode?.identifier }.first(where: known.contains) ?? "cs"
    }

    private static func name(_ code: String) -> String {
        Locale.current.localizedString(forLanguageCode: code)?.localizedCapitalized ?? code
    }

    var body: some View {
        let secondary = Color(color).opacity(secondaryOpacity)
        let code = code
        VStack(alignment: .leading, spacing: 16) {
            Picker(String(localized: "Jazyk", comment: "Diacritics tab: label of the language picker"), selection: Binding(get: { code }, set: { picked = $0 })) {
                ForEach(DiacriticsTest.languages.sorted { Self.name($0.code).localizedStandardCompare(Self.name($1.code)) == .orderedAscending }) { language in
                    Text(verbatim: Self.name(language.code)).tag(language.code)
                }
            }
            .pickerStyle(.menu)
            .controlSize(.small)
            .fixedSize()
            if let loaded {
                if let report = loaded.report, let font = loaded.font {
                    result(report, font: font, code: code, secondary: secondary)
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
                let findings = report.findings.filter { $0.kind.level == level }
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
            Text("Měří se vybraný řez. Nález je místo ke kontrole, ne verdikt: neobvyklý akcent může být záměr. Kliknutím vložíte slova z nálezu do textu náhledu. Značka ‰ znamená tisíciny velikosti písma.", comment: "Diacritics tab: explanation under the findings")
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
        let source = entry.searchEntry, file = entry.file ?? entry.systemSource?.file, id = entry.id
        let known = Memory.reports
        // The detached work outlives a cancelled task: a quick switch must not let an older style's findings land.
        let result = await Task.detached(priority: .userInitiated) { () -> Loaded in
            let changed = file.flatMap { try? FileManager.default.attributesOfItem(atPath: $0.path)[.modificationDate] as? Date }?.timeIntervalSince1970 ?? 0
            let key = "\(id)|\(changed)|\(code)"
            guard let font = FontSearch.font(for: source, size: 40) else { return Loaded(key: key, font: nil, report: nil) }
            return Loaded(key: key, font: font, report: known[key] ?? DiacriticsTest.shared?.measure(font, language: code))
        }.value
        guard !Task.isCancelled else { return }
        if let report = result.report { Memory.keep(report, for: result.key) }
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
