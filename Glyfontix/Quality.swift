import CoreText
import SwiftUI

/// The traffic light of a style for one language: the worst finding decides, never an average.
/// It rates workmanship, not taste, so faces that break the rules by design are left out.
enum QualityVerdict: String, CaseIterable, Sendable {
    case good, check, fault, unsupported, unrated

    /// Groups whose letters follow common proportions. Scripts and display faces join, tilt and roughen letters on purpose.
    static let rated: Set<FontCategory> = [.sans, .serif, .slab, .mono]

    init(_ report: DiacriticsTest.Report, category: FontCategory) {
        if !report.supported { self = .unsupported }
        else if !Self.rated.contains(category) { self = .unrated }
        else {
            self = switch report.findings.map(\.level.rawValue).min().flatMap(DiacriticsTest.Level.init) {
            case .fault: .fault
            case .check: .check
            case .note, nil: .good
            }
        }
    }

    var title: String {
        switch self {
        case .good: String(localized: "Připravené k sazbě", comment: "Quality mark: the font has no serious finding")
        case .check: String(localized: "Zkontrolujte před použitím", comment: "Quality mark: something in the font may disturb a text")
        case .fault: String(localized: "Má vadu", comment: "Quality mark: the font has a fault that will be seen")
        case .unsupported: String(localized: "Neumí tento jazyk", comment: "Quality mark: the font lacks letters of the chosen language")
        case .unrated: String(localized: "Nehodnotí se", comment: "Quality mark: script, decorative and symbol fonts are not rated")
        }
    }

    /// At least 3 : 1 on the cards of both appearances (WCAG 1.4.11). Nil takes the card's secondary ink.
    /// The ink tells the paper: a negative card is dark in the light appearance.
    func color(ink: NSColor) -> Color? {
        let onDark = (ink.usingColorSpace(.sRGB)?.brightnessComponent ?? 0) > 0.5
        return switch self {
        case .good: onDark ? Color(red: 0.43, green: 0.77, blue: 0.55) : Color(red: 0.16, green: 0.47, blue: 0.29)
        case .check: onDark ? Color(red: 0.96, green: 0.64, blue: 0.30) : Color(red: 0.70, green: 0.35, blue: 0)
        case .fault: onDark ? Color(red: 1, green: 0.55, blue: 0.51) : Color(red: 0.70, green: 0.13, blue: 0.11)
        case .unsupported, .unrated: nil
        }
    }
}

/// The mark itself: one small circle that fills up as trouble grows, so it reads without colour and a sound font stays quiet.
/// A missing language strikes the circle through, a font that is not rated has only a dash.
struct QualityShape: Shape {
    let verdict: QualityVerdict

    func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height), line = size * 0.14
        let box = CGRect(x: rect.midX - size / 2, y: rect.midY - size / 2, width: size, height: size)
        let ring = Path(ellipseIn: box.insetBy(dx: line / 2, dy: line / 2)).strokedPath(StrokeStyle(lineWidth: line))
        switch verdict {
        case .good: return ring
        case .check:
            return ring.union(Path(ellipseIn: box).intersection(Path(CGRect(x: box.minX, y: box.midY, width: size, height: size / 2))))
        case .fault: return Path(ellipseIn: box)
        case .unsupported:
            var slash = Path()
            let reach = size / 2 * 0.62
            slash.move(to: CGPoint(x: box.midX - reach, y: box.midY + reach)); slash.addLine(to: CGPoint(x: box.midX + reach, y: box.midY - reach))
            return ring.union(slash.strokedPath(StrokeStyle(lineWidth: line)))
        case .unrated: return Path(roundedRect: CGRect(x: box.minX + size * 0.12, y: box.midY - line / 2, width: size * 0.76, height: line), cornerRadius: line / 2)
        }
    }
}

/// The language the check runs in, shared by the cards, the Check tab and Settings.
enum QualityLanguage {
    static let key = "DiacriticsLanguage"
    static let marksKey = "ShowsQualityMark"

    /// The picked language, or the first language of macOS the test knows.
    static func code(_ picked: String) -> String {
        let known = Set(DiacriticsTest.languages.map(\.code))
        if known.contains(picked) { return picked }
        return Locale.preferredLanguages.compactMap { Locale(identifier: $0).language.languageCode?.identifier }.first(where: known.contains) ?? "cs"
    }

    static func name(_ code: String) -> String {
        Locale.current.localizedString(forLanguageCode: code)?.localizedCapitalized ?? code
    }
}

struct QualityLanguagePicker: View {
    @AppStorage(QualityLanguage.key) private var picked = ""
    let title: String

    var body: some View {
        Picker(title, selection: Binding(get: { QualityLanguage.code(picked) }, set: { picked = $0 })) {
            ForEach(DiacriticsTest.languages.sorted { QualityLanguage.name($0.code).localizedStandardCompare(QualityLanguage.name($1.code)) == .orderedAscending }) { language in
                Text(verbatim: QualityLanguage.name(language.code)).tag(language.code)
            }
        }
    }
}

/// Facts about the drawing and the file that do not decide the light: many good fonts differ here on purpose.
struct QualityFacts: Sendable, Equatable {
    /// Whether common pairs such as AV or To are kerned. Nil for a fixed-width font, which has no use for it.
    var kerned: Bool?
    /// How much the straight stems of h, n, m, u, l and i differ, in percent. Nil for a slanted face.
    var stemSpread: Int?
    /// Letters and figures with a slight break where a curve should run on smoothly.
    var broken: [Character] = []
    /// How much the line height differs between macOS and Windows, in percent of the type size.
    var lineDifference: Int?

    static func read(_ source: CTFont) -> QualityFacts {
        let font = DiacriticsTest.measuring(source), traits = CTFontGetSymbolicTraits(font)
        var facts = QualityFacts()
        func path(_ character: Character) -> CGPath? { DiacriticsTest.glyphs(String(character), font)?.first?.path }

        if !traits.contains(.traitMonoSpace) {
            func width(_ text: String, kerned: Bool) -> Double {
                var attributes: [NSAttributedString.Key: Any] = [.init(kCTFontAttributeName as String): font]
                if !kerned { attributes[.init(kCTKernAttributeName as String)] = 0 }
                return CTLineGetTypographicBounds(CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes)), nil, nil, nil)
            }
            facts.kerned = ["AV", "To", "Te", "VA", "Ty", "LT", "AT", "P,"].contains { abs(width($0, kerned: true) - width($0, kerned: false)) > 1 }
        }
        if abs(CTFontGetSlantAngle(font)) < 1, !traits.contains(.traitItalic) {
            let stems = "hnmuli".compactMap { path($0).flatMap { stem($0, at: CTFontGetXHeight(font) * 0.4) } }
            if stems.count == 6, let low = stems.min(), let high = stems.max(), low > 0 {
                facts.stemSpread = Int(((high - low) / (stems.reduce(0, +) / 6) * 100).rounded())
            }
        }
        facts.broken = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".filter { path($0).map(breaks) ?? false }
        facts.lineDifference = lineDifference(font)
        return facts
    }

    /// The width of the first stroke a horizontal line meets.
    static func stem(_ path: CGPath, at y: CGFloat) -> CGFloat? {
        var hits: [CGFloat] = []
        for points in DiacriticsTest.polygons(path) {
            for (a, b) in zip(points, points.dropFirst() + points.prefix(1)) where (a.y <= y) != (b.y <= y) {
                hits.append(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x))
            }
        }
        hits.sort()
        return hits.count > 1 ? hits[1] - hits[0] : nil
    }

    /// True when a curve turns by 3° to 10° at a point: too much for a smooth joint, too little for a corner.
    static func breaks(_ path: CGPath) -> Bool {
        struct Segment { let start: CGPoint, leaves: CGPoint, arrives: CGPoint, end: CGPoint, curved: Bool }
        var contours: [[Segment]] = [], current: [Segment] = [], first = CGPoint.zero, last = CGPoint.zero
        func line(to point: CGPoint) {
            if hypot(point.x - last.x, point.y - last.y) > 0.01 { current.append(Segment(start: last, leaves: point, arrives: last, end: point, curved: false)) }
            last = point
        }
        func finish() { if current.count > 1 { contours.append(current) }; current = [] }
        path.applyWithBlock { element in
            let p = element.pointee.points
            switch element.pointee.type {
            case .moveToPoint: finish(); first = p[0]; last = p[0]
            case .addLineToPoint: line(to: p[0])
            case .addQuadCurveToPoint: current.append(Segment(start: last, leaves: p[0], arrives: p[0], end: p[1], curved: true)); last = p[1]
            case .addCurveToPoint: current.append(Segment(start: last, leaves: p[0], arrives: p[1], end: p[2], curved: true)); last = p[2]
            case .closeSubpath: line(to: first)
            @unknown default: break
            }
        }
        finish()
        return contours.contains { contour in
            contour.indices.contains { i in
                let a = contour[i], b = contour[(i + 1) % contour.count]
                guard a.curved || b.curved else { return false }
                let into = CGVector(dx: a.end.x - a.arrives.x, dy: a.end.y - a.arrives.y), out = CGVector(dx: b.leaves.x - b.start.x, dy: b.leaves.y - b.start.y)
                guard hypot(into.dx, into.dy) > 15, hypot(out.dx, out.dy) > 15 else { return false }
                var turn = abs(atan2(into.dy, into.dx) - atan2(out.dy, out.dx))
                if turn > .pi { turn = 2 * .pi - turn }
                return turn > 3 * .pi / 180 && turn < 10 * .pi / 180
            }
        }
    }

    private static func lineDifference(_ font: CTFont) -> Int? {
        func table(_ name: String) -> [UInt8] {
            (CTFontCopyTable(font, name.utf8.reduce(0) { $0 << 8 | CTFontTableTag($1) }, []) as Data?).map([UInt8].init) ?? []
        }
        let mac = table("hhea"), windows = table("OS/2"), units = Double(CTFontGetUnitsPerEm(font))
        guard mac.count >= 10, windows.count >= 78, units > 0 else { return nil }
        func unsigned(_ bytes: [UInt8], _ i: Int) -> Int { Int(bytes[i]) << 8 | Int(bytes[i + 1]) }
        func signed(_ bytes: [UInt8], _ i: Int) -> Int { Int(Int16(truncatingIfNeeded: unsigned(bytes, i))) }
        let onMac = signed(mac, 4) - signed(mac, 6) + signed(mac, 8)
        // Bit 7 of fsSelection asks Windows to take the typographic values instead of the clipping ones.
        let onWindows = unsigned(windows, 62) & 0x80 != 0
            ? signed(windows, 68) - signed(windows, 70) + signed(windows, 72)
            : max(unsigned(windows, 74) + unsigned(windows, 76), onMac)
        return Int((Double(abs(onMac - onWindows)) / units * 100).rounded())
    }
}

/// Measures styles off the main thread and remembers the reports of this run; a changed file has another key.
@MainActor enum QualityStore {
    /// Core Text fonts are immutable and safe to hand between threads.
    struct Measured: @unchecked Sendable {
        let key: String
        let font: CTFont?
        let report: DiacriticsTest.Report?
        var facts: QualityFacts?
    }

    private static var reports: [String: DiacriticsTest.Report] = [:]

    static func measure(_ entry: LibraryFamily.Entry, language code: String, facts: Bool = false, priority: TaskPriority) async -> Measured {
        let source = entry.searchEntry, file = entry.file ?? entry.systemSource?.file, id = entry.id, known = reports
        let result = await Task.detached(priority: priority) { () -> Measured in
            let changed = file.flatMap { try? FileManager.default.attributesOfItem(atPath: $0.path)[.modificationDate] as? Date }?.timeIntervalSince1970 ?? 0
            let key = "\(id)|\(changed)|\(code)"
            // A card needs no font once its report is known.
            if !facts, let report = known[key] { return Measured(key: key, font: nil, report: report) }
            guard let font = FontSearch.font(for: source, size: 40) else { return Measured(key: key, font: nil, report: nil) }
            return Measured(key: key, font: font, report: known[key] ?? DiacriticsTest.shared?.measure(font, language: code), facts: facts ? QualityFacts.read(font) : nil)
        }.value
        if let report = result.report {
            if reports.count >= 5000 { reports.removeAll() }
            reports[result.key] = report
        }
        return result
    }
}

/// The mark on a card. It keeps its place while the style is measured, so names do not jump.
struct QualityMark: View {
    let entry: LibraryFamily.Entry
    let category: FontCategory?
    let ink: NSColor
    let secondaryOpacity: Double
    let open: () -> Void
    @AppStorage(QualityLanguage.key) private var picked = ""
    @State private var measured: (request: Request, report: DiacriticsTest.Report)?

    private struct Request: Equatable { let entry: String, language: String }

    var body: some View {
        let code = QualityLanguage.code(picked), request = Request(entry: entry.id, language: code)
        ZStack {
            if let measured, measured.request == request, let category {
                let verdict = QualityVerdict(measured.report, category: category), text = summary(verdict, measured.report, code)
                Button(action: open) {
                    QualityShape(verdict: verdict)
                        .fill(verdict.color(ink: ink) ?? Color(ink).opacity(secondaryOpacity))
                        .frame(width: 10, height: 10)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(text)
                .accessibilityLabel(Text(verbatim: text))
                .accessibilityHint(Text("Otevře záložku Kontrola.", comment: "VoiceOver hint of the quality mark on a card"))
            }
        }
        .frame(width: 24, height: 24)
        .task(id: request) {
            let result = await QualityStore.measure(entry, language: code, priority: .utility)
            guard !Task.isCancelled, let report = result.report else { return }
            measured = (request, report)
        }
    }

    private func summary(_ verdict: QualityVerdict, _ report: DiacriticsTest.Report, _ code: String) -> String {
        let reasons = [.check, .fault].contains(verdict) ? report.findings.filter { $0.level != .note }.prefix(3).map(\.kind.title) : []
        let head = "\(QualityLanguage.name(code)): \(verdict.title)"
        return reasons.isEmpty ? head : head + "\n" + reasons.joined(separator: ", ")
    }
}
