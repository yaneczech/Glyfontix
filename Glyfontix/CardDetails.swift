import AppKit
import CoreText
import SwiftUI

/// The tabs of an expanded font card.
enum CardTab: Hashable { case styles, axes, glyphs, info }

/// Small text tabs inside a card: the current one is ink with a coral rule underneath.
struct CardTabs: View {
    @Binding var selection: CardTab
    let showsStyles: Bool
    var showsAxes = false
    let ink: Color
    let secondary: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 18) {
            if showsStyles { tab(.styles, String(localized: "Řezy", comment: "Card tab: every style of the family stacked")) }
            if showsAxes { tab(.axes, String(localized: "Osy", comment: "Card tab: sliders for the axes of a variable font")) }
            tab(.glyphs, String(localized: "Glyfy", comment: "Card tab: grid of every character in the font"))
            tab(.info, String(localized: "Info", comment: "Card tab: font details such as designer, version and licence"))
        }
        .accessibilityElement(children: .contain)
    }

    private func tab(_ value: CardTab, _ title: String) -> some View {
        let current = selection == value
        return Button { selection = value } label: {
            VStack(spacing: 4) {
                Text(title).font(.system(size: 12, weight: current ? .semibold : .medium)).foregroundStyle(current ? ink : secondary)
                Capsule().fill(current ? LibraryTheme.accent(scheme) : .clear).frame(height: 2)
            }
            .fixedSize()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(current ? [.isSelected, .isButton] : .isButton)
    }
}

// MARK: Glyphs

/// Every encoded character of a style. Click copies the character, dragging drops it into another app.
struct GlyphGrid: View {
    enum Filter: CaseIterable, Hashable {
        case all, letters, digits, punctuation, symbols, other

        var title: String {
            switch self {
            case .all: String(localized: "Vše", comment: "Glyph filter: all characters")
            case .letters: String(localized: "Písmena", comment: "Glyph filter: letters")
            case .digits: String(localized: "Číslice", comment: "Glyph filter: digits and numbers")
            case .punctuation: String(localized: "Interpunkce", comment: "Glyph filter: punctuation")
            case .symbols: String(localized: "Symboly", comment: "Glyph filter: symbols, currency, maths, arrows")
            case .other: String(localized: "Ostatní", comment: "Glyph filter: marks and everything else")
            }
        }

        static func of(_ scalar: Unicode.Scalar) -> Filter {
            switch scalar.properties.generalCategory {
            case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter: .letters
            case .decimalNumber, .letterNumber, .otherNumber: .digits
            case .connectorPunctuation, .dashPunctuation, .openPunctuation, .closePunctuation, .initialPunctuation, .finalPunctuation, .otherPunctuation: .punctuation
            case .mathSymbol, .currencySymbol, .modifierSymbol, .otherSymbol: .symbols
            default: .other
            }
        }
    }

    /// Core Text fonts are immutable and safe to hand between threads.
    private struct Loaded: @unchecked Sendable {
        let font: CTFont
        let items: [(scalar: Unicode.Scalar, glyph: CGGlyph, filter: Filter)]
    }

    let entry: LibraryFamily.Entry
    let color: NSColor
    let secondaryOpacity: Double
    @State private var loaded: Loaded?
    @State private var filter = Filter.all
    @State private var hovered: Unicode.Scalar?
    @State private var copied: Unicode.Scalar?
    /// The glyph opened in the detail beside the grid.
    @State private var selected: Unicode.Scalar?
    @Environment(\.colorScheme) private var scheme

    private static let cell = CGSize(width: 46, height: 52)

    var body: some View {
        let secondary = Color(color).opacity(secondaryOpacity)
        VStack(alignment: .leading, spacing: 10) {
            if let loaded {
                let present = Set(loaded.items.map(\.filter))
                let shown = filter == .all ? loaded.items : loaded.items.filter { $0.filter == filter }
                HStack(spacing: 6) {
                    ForEach(Filter.allCases.filter { $0 == .all || present.contains($0) }, id: \.self) { option in
                        Button { filter = option } label: { Text(option.title).font(.system(size: 11.5)) }
                            .buttonStyle(WorkspaceButtonStyle(prominent: filter == option, compact: true))
                            .accessibilityAddTraits(filter == option ? .isSelected : [])
                    }
                    Spacer(minLength: 8)
                    Text(Plural.characters(shown.count)).font(.system(size: 11.5).monospacedDigit()).foregroundStyle(secondary)
                }
                let open = shown.firstIndex { $0.scalar == selected }
                HStack(alignment: .top, spacing: 20) {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: Self.cell.width, maximum: Self.cell.width + 8), spacing: 2)], spacing: 2) {
                            ForEach(shown, id: \.scalar) { item in
                                GlyphCell(font: loaded.font, glyph: item.glyph, color: color,
                                          highlighted: hovered == item.scalar || selected == item.scalar,
                                          outlined: selected == item.scalar, size: Self.cell)
                                    .onHover { inside in if inside { hovered = item.scalar } else if hovered == item.scalar { hovered = nil } }
                                    .onTapGesture { selected = selected == item.scalar ? nil : item.scalar }
                                    .draggable(String(Character(item.scalar)))
                                    .contextMenu {
                                        Button(String(localized: "Kopírovat znak", comment: "Glyph menu and detail button: copy the character")) { copy(item.scalar) }
                                    }
                                    .help(Self.describe(item.scalar))
                                    .accessibilityElement()
                                    .accessibilityLabel(Text(verbatim: Self.describe(item.scalar)))
                                    .accessibilityAddTraits(selected == item.scalar ? [.isButton, .isSelected] : .isButton)
                                    .accessibilityAction { selected = item.scalar }
                                    .accessibilityAction(named: Text(String(localized: "Kopírovat znak", comment: "Glyph menu and detail button: copy the character"))) { copy(item.scalar) }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: open == nil ? min(320, CGFloat((shown.count + 11) / 12) * (Self.cell.height + 2) + 4) : 470)
                    if let open {
                        let item = shown[open]
                        GlyphDetail(font: loaded.font, scalar: item.scalar, glyph: item.glyph, color: color, secondaryOpacity: secondaryOpacity,
                                    copied: copied == item.scalar,
                                    previous: open > 0 ? { selected = shown[open - 1].scalar } : nil,
                                    next: open + 1 < shown.count ? { selected = shown[open + 1].scalar } : nil,
                                    copy: { copy(item.scalar) }, close: { selected = nil })
                            .frame(width: 340)
                            .transition(.opacity)
                    }
                }
                Text(status).font(.system(size: 11.5)).foregroundStyle(secondary).lineLimit(1)
            } else {
                Color.clear.frame(height: 120)
            }
        }
        .task(id: entry.id) {
            let source = entry.searchEntry
            // The detached work outlives a cancelled task: a quick switch must not let an older style's glyphs land.
            let result = await Task.detached(priority: .userInitiated) { () -> Loaded? in
                guard let font = FontSearch.font(for: source, size: 26) else { return nil }
                let set = CTFontCopyCharacterSet(font) as CharacterSet
                var items: [(Unicode.Scalar, CGGlyph, Filter)] = []
                for plane in UInt32(0)...16 where set.hasMember(inPlane: UInt8(plane)) {
                    for value in plane << 16 ... (plane << 16 | 0xFFFF) {
                        guard let scalar = Unicode.Scalar(value), set.contains(scalar),
                              !scalar.properties.isWhitespace, scalar.properties.generalCategory != .control,
                              scalar.properties.generalCategory != .format else { continue }
                        var units = Array(String(Character(scalar)).utf16)
                        var glyphs = [CGGlyph](repeating: 0, count: units.count)
                        guard CTFontGetGlyphsForCharacters(font, &units, &glyphs, units.count), glyphs[0] != 0 else { continue }
                        items.append((scalar, glyphs[0], Filter.of(scalar)))
                    }
                }
                return Loaded(font: font, items: items.map { (scalar: $0.0, glyph: $0.1, filter: $0.2) })
            }.value
            guard !Task.isCancelled else { return }
            loaded = result
            filter = .all
            selected = nil
        }
    }

    private var status: String {
        if let copied { return String(localized: "Zkopírováno: \(String(Character(copied)))", comment: "Glyph grid status after a character was copied. %@ is the character") }
        if let hovered { return Self.describe(hovered) }
        return String(localized: "Kliknutím otevřete detail znaku, tažením ho vložíte do jiné aplikace.", comment: "Glyph grid hint")
    }

    private func copy(_ scalar: Unicode.Scalar) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(String(Character(scalar)), forType: .string)
        copied = scalar
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            if copied == scalar { copied = nil }
        }
    }

    nonisolated static func describe(_ scalar: Unicode.Scalar) -> String {
        let code = String(format: "U+%04X", scalar.value)
        return scalar.properties.name.map { "\(code) · \($0.capitalized)" } ?? code
    }
}

/// One glyph, centred on its advance and set on a common baseline.
private struct GlyphCell: View {
    let font: CTFont
    let glyph: CGGlyph
    let color: NSColor
    let highlighted: Bool
    var outlined = false
    let size: CGSize
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, canvas in
            context.withCGContext { graphics in
                var glyph = glyph
                var advance = CGSize.zero
                CTFontGetAdvancesForGlyphs(font, .horizontal, &glyph, &advance, 1)
                var bounds = CGRect.zero
                CTFontGetBoundingRectsForGlyphs(font, .horizontal, &glyph, &bounds, 1)
                // Marks and other zero-width glyphs are centred on their ink instead of their advance.
                let x = advance.width > 0.5 ? (canvas.width - advance.width) / 2 : canvas.width / 2 - bounds.midX
                let baseline = canvas.height * 0.32
                graphics.translateBy(x: 0, y: canvas.height)
                graphics.scaleBy(x: 1, y: -1)
                graphics.setFillColor(color.cgColor)
                var position = CGPoint(x: x, y: baseline)
                CTFontDrawGlyphs(font, &glyph, &position, 1, graphics)
            }
        }
        .frame(width: size.width, height: size.height)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color(color).opacity(highlighted ? 0.1 : 0)))
        .overlay {
            if outlined {
                RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(LibraryTheme.accent(scheme), lineWidth: 1.5)
            }
        }
        .contentShape(Rectangle())
    }
}

/// One glyph up close: drawn large between its vertical metrics and side lines, each in its own
/// colour and dash, with its Unicode name, code point, glyph name and spacing in font units.
private struct GlyphDetail: View {
    let font: CTFont
    let scalar: Unicode.Scalar
    let glyph: CGGlyph
    let color: NSColor
    let secondaryOpacity: Double
    let copied: Bool
    let previous: (() -> Void)?
    let next: (() -> Void)?
    let copy: () -> Void
    let close: () -> Void
    @Environment(\.colorScheme) private var scheme

    /// A horizontal line of the font's vertical metrics, in font units above the baseline.
    private struct Line: Identifiable {
        let id: String
        let title: String
        let value: CGFloat
        let color: Color
        let dash: [CGFloat]
    }

    /// The glyph measured in font units: the font is set at its em size, so a point is a unit.
    private struct Measure {
        let font: CTFont
        let ascent, descent, capHeight, xHeight, advance: CGFloat
        let bounds: CGRect
    }

    private var measure: Measure {
        let em = CGFloat(CTFontGetUnitsPerEm(font))
        let unitFont = CTFontCreateCopyWithAttributes(font, em > 0 ? em : 1000, nil, nil)
        var glyph = glyph
        var advance = CGSize.zero
        CTFontGetAdvancesForGlyphs(unitFont, .horizontal, &glyph, &advance, 1)
        var bounds = CGRect.zero
        CTFontGetBoundingRectsForGlyphs(unitFont, .horizontal, &glyph, &bounds, 1)
        return Measure(font: unitFont, ascent: CTFontGetAscent(unitFont), descent: CTFontGetDescent(unitFont),
                       capHeight: CTFontGetCapHeight(unitFont), xHeight: CTFontGetXHeight(unitFont),
                       advance: advance.width, bounds: bounds)
    }

    /// One quiet colour for the horizontal metrics and another for the vertical ones; within each,
    /// only the baseline stands out, drawn solid.
    private var horizontalColor: Color { LibraryTheme.accent(scheme).opacity(scheme == .dark ? 0.6 : 0.7) }
    private var verticalColor: Color { Color(red: 0.42, green: 0.62, blue: 0.86).opacity(scheme == .dark ? 0.65 : 0.8) }
    private static let dotted: [CGFloat] = [1, 3]

    private func lines(_ m: Measure) -> [Line] {
        let tone = horizontalColor
        var lines = [Line(id: "ascender", title: String(localized: "Horní dotah", comment: "Glyph detail metric: ascender line"), value: m.ascent,
                          color: tone, dash: Self.dotted)]
        if m.capHeight > 0 {
            lines.append(Line(id: "cap", title: String(localized: "Výška verzálek", comment: "Glyph detail metric: cap height"), value: m.capHeight,
                              color: tone, dash: Self.dotted))
        }
        if m.xHeight > 0 {
            lines.append(Line(id: "x", title: String(localized: "Střední výška", comment: "Glyph detail metric: x-height"), value: m.xHeight,
                              color: tone, dash: Self.dotted))
        }
        lines.append(Line(id: "baseline", title: String(localized: "Účaří", comment: "Glyph detail metric: baseline"), value: 0, color: tone, dash: []))
        lines.append(Line(id: "descender", title: String(localized: "Dolní dotah", comment: "Glyph detail metric: descender line"), value: -m.descent,
                          color: tone, dash: Self.dotted))
        return lines
    }

    var body: some View {
        let m = measure
        let lines = lines(m)
        let ink = Color(color)
        let secondary = ink.opacity(secondaryOpacity)
        let sides = verticalColor
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text(scalar.properties.name?.capitalized ?? String(format: "U+%04X", scalar.value))
                    .font(.system(size: 13, weight: .semibold)).lineLimit(2)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 4)
                Button { previous?() } label: { LibraryIcon(name: "arrow-left", size: 13).modifier(MinimumTarget()) }
                    .disabled(previous == nil)
                    .help(String(localized: "Předchozí znak", comment: "Glyph detail: show the previous character"))
                    .accessibilityLabel(String(localized: "Předchozí znak", comment: "Glyph detail: show the previous character"))
                Button { next?() } label: { LibraryIcon(name: "arrow-right", size: 13).modifier(MinimumTarget()) }
                    .disabled(next == nil)
                    .help(String(localized: "Další znak", comment: "Glyph detail: show the next character"))
                    .accessibilityLabel(String(localized: "Další znak", comment: "Glyph detail: show the next character"))
                Button(action: close) { LibraryIcon(name: "x", size: 13).modifier(MinimumTarget()) }
                    .keyboardShortcut(.cancelAction)
                    .help(String(localized: "Zavřít detail", comment: "Glyph detail: close button"))
                    .accessibilityLabel(String(localized: "Zavřít detail", comment: "Glyph detail: close button"))
            }
            .buttonStyle(.plain)

            Canvas { context, size in
                let top = max(m.ascent, m.bounds.maxY)
                let bottom = min(-m.descent, m.bounds.minY)
                let left = min(0, m.bounds.minX)
                let right = max(m.advance, m.bounds.maxX)
                let pad: CGFloat = 18
                let scale = min((size.height - 2 * pad) / max(top - bottom, 1), (size.width - 2 * pad) / max(right - left, 1))
                let originX = (size.width - (right - left) * scale) / 2 - left * scale
                let baseline = (size.height - (top - bottom) * scale) / 2 + top * scale
                func y(_ units: CGFloat) -> CGFloat { baseline - units * scale }
                func x(_ units: CGFloat) -> CGFloat { originX + units * scale }

                // Side bearings: the advance starts at the origin and ends where the next glyph begins.
                for edge in [0, m.advance] {
                    var path = Path()
                    path.move(to: CGPoint(x: x(edge), y: 0))
                    path.addLine(to: CGPoint(x: x(edge), y: size.height))
                    context.stroke(path, with: .color(sides), style: StrokeStyle(lineWidth: 1, dash: Self.dotted))
                }
                if let outline = CTFontCreatePathForGlyph(m.font, glyph, nil) {
                    let placed = Path(outline).applying(CGAffineTransform(a: scale, b: 0, c: 0, d: -scale, tx: originX, ty: baseline))
                    context.fill(placed, with: .color(ink))
                }
                // The metric lines go over the glyph, so where they cross the outline stays readable.
                for line in lines {
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: y(line.value)))
                    path.addLine(to: CGPoint(x: size.width, y: y(line.value)))
                    context.stroke(path, with: .color(line.color), style: StrokeStyle(lineWidth: 1, dash: line.dash))
                }
            }
            .frame(height: 210)
            .background(ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityLabel(Text(verbatim: Self.describeCharacter(scalar)))

            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 5) {
                ForEach(lines) { line in
                    GridRow {
                        Canvas { context, size in
                            var path = Path()
                            path.move(to: CGPoint(x: 0, y: size.height / 2))
                            path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
                            context.stroke(path, with: .color(line.color), style: StrokeStyle(lineWidth: 1.25, dash: line.dash))
                        }
                        .frame(width: 22, height: 8)
                        .accessibilityHidden(true)
                        Text(line.title).foregroundStyle(secondary)
                        Text(Self.units(line.value)).monospacedDigit().gridColumnAlignment(.trailing)
                    }
                }
                GridRow {
                    Canvas { context, size in
                        var path = Path()
                        path.move(to: CGPoint(x: size.width / 2, y: 0))
                        path.addLine(to: CGPoint(x: size.width / 2, y: size.height))
                        context.stroke(path, with: .color(sides), style: StrokeStyle(lineWidth: 1.25, dash: Self.dotted))
                    }
                    .frame(width: 22, height: 12)
                    .accessibilityHidden(true)
                    Text(String(localized: "Šířka znaku", comment: "Glyph detail metric: advance width")).foregroundStyle(secondary)
                    Text(Self.units(m.advance)).monospacedDigit()
                }
                if !m.bounds.isEmpty {
                    GridRow {
                        Color.clear.frame(width: 22, height: 1)
                        Text(String(localized: "Levý · pravý okraj", comment: "Glyph detail metric: left and right side bearings")).foregroundStyle(secondary)
                        Text(verbatim: "\(Self.units(m.bounds.minX)) · \(Self.units(m.advance - m.bounds.maxX))").monospacedDigit()
                    }
                }
            }
            .font(.system(size: 11.5))

            Hairline()

            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 5) {
                row(String(localized: "Unicode", comment: "Glyph detail: code point"), String(format: "U+%04X", scalar.value), secondary)
                row(String(localized: "Skupina", comment: "Glyph detail: Unicode category such as letter or digit"), GlyphGrid.Filter.of(scalar).title, secondary)
                row(String(localized: "Glyf", comment: "Glyph detail: glyph name and number in the font"), glyphName.map { "\($0) · #\(glyph)" } ?? "#\(glyph)", secondary)
                row(Text(verbatim: "HTML"), "&#x\(String(scalar.value, radix: 16, uppercase: true));", secondary)
                row(Text(verbatim: "UTF-8"), Array(String(Character(scalar)).utf8).map { String(format: "%02X", $0) }.joined(separator: " "), secondary)
            }
            .font(.system(size: 11.5))
            .textSelection(.enabled)

            HStack(spacing: 6) {
                Button(action: copy) {
                    IconLabel(icon: copied ? "check" : "type", title: copied ? String(localized: "Zkopírováno", comment: "Glyph detail: the character was copied")
                                                                    : String(localized: "Kopírovat znak", comment: "Glyph menu and detail button: copy the character"), size: 12)
                }
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(String(format: "U+%04X", scalar.value), forType: .string)
                } label: { Text(String(localized: "Kopírovat kód", comment: "Glyph detail: copy the U+ code point")) }
            }
            .buttonStyle(WorkspaceButtonStyle(compact: true))
        }
        .foregroundStyle(ink)
    }

    private var glyphName: String? {
        let graphics = CTFontCopyGraphicsFont(font, nil)
        return graphics.name(for: glyph).map { $0 as String }
    }

    private func row(_ label: String, _ value: String, _ secondary: Color) -> some View {
        row(Text(label), value, secondary)
    }

    private func row(_ label: Text, _ value: String, _ secondary: Color) -> some View {
        GridRow {
            label.foregroundStyle(secondary)
            Text(value).lineLimit(1).truncationMode(.middle)
        }
    }

    private static func units(_ value: CGFloat) -> String {
        "\(Int(value.rounded()))"
    }

    private static func describeCharacter(_ scalar: Unicode.Scalar) -> String {
        GlyphGrid.describe(scalar)
    }
}

// MARK: Info

/// What the font says about itself: maker, designer, licence, version, coverage and file.
struct FontInfoView: View {
    private struct Row: Identifiable, Sendable {
        let id: String
        let label: String
        let value: String
        var link: URL? = nil
    }

    private struct Details: Sendable {
        let rows: [Row]
        let file: URL?
    }

    let entry: LibraryFamily.Entry
    let color: NSColor
    let secondaryOpacity: Double
    @State private var details: Details?

    var body: some View {
        let secondary = Color(color).opacity(secondaryOpacity)
        VStack(alignment: .leading, spacing: 12) {
            if let details {
                Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 18, verticalSpacing: 7) {
                    ForEach(details.rows) { row in
                        GridRow {
                            Text(row.label).font(.system(size: 11.5)).foregroundStyle(secondary).gridColumnAlignment(.trailing)
                            if let link = row.link {
                                Link(row.value, destination: link).font(.system(size: 12.5)).lineLimit(1)
                            } else {
                                Text(row.value).font(.system(size: 12.5)).lineLimit(4).textSelection(.enabled)
                                    .frame(maxWidth: 620, alignment: .leading)
                                    .help(row.value)
                            }
                        }
                    }
                }
                if let file = details.file {
                    Button { NSWorkspace.shared.activateFileViewerSelecting([file]) } label: {
                        IconLabel(icon: "search", title: String(localized: "Zobrazit soubor ve Finderu", comment: "Card Info tab button that reveals the font file"), size: 12)
                    }
                    .buttonStyle(WorkspaceButtonStyle(compact: true))
                }
            } else {
                Color.clear.frame(height: 120)
            }
        }
        .foregroundStyle(Color(color))
        .task(id: entry.id) {
            let source = entry.searchEntry
            let fileName = entry.fileName
            let libraryFile = entry.file
            let origin = entry.systemSource?.origin
            var read = await Task.detached(priority: .userInitiated) { Self.read(source, fileName: fileName, libraryFile: libraryFile) }.value
            guard !Task.isCancelled else { return }
            if let origin, let loaded = read {
                read = Details(rows: [Row(id: "origin", label: String(localized: "Zdroj", comment: "Font info: where an active font comes from, such as Adobe Fonts or macOS"), value: origin)] + loaded.rows, file: loaded.file)
            }
            details = read
        }
    }

    nonisolated private static func read(_ source: FontSearchEntry, fileName: String, libraryFile: URL?) -> Details? {
        guard let font = FontSearch.font(for: source, size: 12) else { return nil }
        func name(_ key: CFString) -> String? {
            (CTFontCopyName(font, key) as String?)?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        }
        func url(_ key: CFString) -> URL? {
            name(key).flatMap { URL(string: $0.hasPrefix("http") ? $0 : "https://\($0)") }.flatMap { $0.host != nil ? $0 : nil }
        }
        var rows: [Row] = []
        func add(_ id: String, _ label: String, _ value: String?, link: URL? = nil) {
            if let value { rows.append(Row(id: id, label: label, value: value, link: link)) }
        }
        var vendor: String?
        if let table = CTFontCopyTable(font, CTFontTableTag(kCTFontTableOS2), []) as Data?, table.count >= 62 {
            vendor = String(decoding: table[table.startIndex + 58 ..< table.startIndex + 62], as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters)).nilIfEmpty
        }
        let maker = [name(kCTFontManufacturerNameKey), vendor.map { "(\($0))" }].compactMap { $0 }.joined(separator: " ").nilIfEmpty
        add("maker", String(localized: "Výrobce", comment: "Font info: manufacturer / foundry"), maker, link: url(kCTFontVendorURLNameKey))
        add("designer", String(localized: "Autor", comment: "Font info: type designer"), name(kCTFontDesignerNameKey), link: url(kCTFontDesignerURLNameKey))
        add("version", String(localized: "Verze", comment: "Font info: font version"), name(kCTFontVersionNameKey))
        add("postscript", String(localized: "PostScriptový název", comment: "Font info: PostScript name"), CTFontCopyPostScriptName(font) as String)
        let glyphs = CTFontGetGlyphCount(font)
        let characters = (CTFontCopyCharacterSet(font) as CharacterSet).bitmapRepresentation.reduce(0) { $0 + $1.nonzeroBitCount }
        add("coverage", String(localized: "Rozsah", comment: "Font info: number of glyphs and characters"),
            "\(Plural.glyphs(glyphs)) · \(Plural.characters(characters))")
        let features = FontCoverage(font: font).features.filter(TypeSettings.isDiscretionary).sorted()
        if !features.isEmpty { add("features", String(localized: "Funkce OpenType", comment: "Filter section title: filter by OpenType layout feature (ligatures, stylistic sets…)"), features.joined(separator: " ")) }
        let axes = (CTFontCopyVariationAxes(font) as? [[String: Any]] ?? []).compactMap { $0[kCTFontVariationAxisNameKey as String] as? String }
        if !axes.isEmpty { add("axes", String(localized: "Osy písma", comment: "Panel title: variable-font axes"), axes.joined(separator: ", ")) }
        add("description", String(localized: "Popis", comment: "Font info: the font's own description"), name(kCTFontDescriptionNameKey))
        add("license", String(localized: "Licence", comment: "Font info: licence text"), name(kCTFontLicenseNameKey))
        if let link = url(kCTFontLicenseURLNameKey) {
            add("licenseURL", String(localized: "Licenční podmínky", comment: "Font info: link to the licence terms"), link.host() ?? link.absoluteString, link: link)
        }
        add("copyright", String(localized: "Copyright", comment: "Font info: copyright notice"), name(kCTFontCopyrightNameKey))
        let file = libraryFile ?? (CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL)
        add("file", String(localized: "Soubor", comment: "Font info: file name"), fileName)
        return Details(rows: rows, file: file)
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
