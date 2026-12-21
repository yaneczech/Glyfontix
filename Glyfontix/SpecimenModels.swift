import CoreGraphics
import CoreText
import Foundation
import SwiftUI
import UniformTypeIdentifiers

typealias AxisValues = [UInt32: Double]

struct FontAxis: Identifiable {
    let id: UInt32
    let name: String
    let minimum: Double
    let maximum: Double
    let initial: Double

    var tag: String {
        String(bytes: [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: id >> $0) }, encoding: .ascii) ?? String(id)
    }

    var range: ClosedRange<Double> { minimum...maximum }

    func clamped(_ value: Double) -> Double {
        value.isFinite ? min(maximum, max(minimum, value)) : initial
    }
}

struct SpecimenFont: @unchecked Sendable {
    // Core Text font objects are immutable and may be shared across work queues.
    let base: CTFont
    let axes: [FontAxis]

    init?(entry: FontSearchEntry) {
        guard let font = FontSearch.font(for: entry, size: 48) else { return nil }
        base = font
        let variations = CTFontCopyVariation(font) as? [NSNumber: NSNumber] ?? [:]
        let records = CTFontCopyVariationAxes(font) as? [[String: Any]] ?? []
        axes = records.compactMap { record in
            guard let identifier = record[kCTFontVariationAxisIdentifierKey as String] as? NSNumber,
                  let minimum = record[kCTFontVariationAxisMinimumValueKey as String] as? Double,
                  let maximum = record[kCTFontVariationAxisMaximumValueKey as String] as? Double,
                  minimum.isFinite, maximum.isFinite, minimum < maximum,
                  (record[kCTFontVariationAxisHiddenKey as String] as? Bool) != true else { return nil }
            let defaultValue = record[kCTFontVariationAxisDefaultValueKey as String] as? Double ?? minimum
            let variation = variations[identifier]?.doubleValue ?? defaultValue
            return FontAxis(id: identifier.uint32Value, name: record[kCTFontVariationAxisNameKey as String] as? String ?? "",
                            minimum: minimum, maximum: maximum, initial: variation.isFinite ? min(maximum, max(minimum, variation)) : minimum)
        }
    }

    func font(at size: CGFloat, values: AxisValues) -> CTFont {
        let changes = axes.reduce(into: [NSNumber: NSNumber]()) { result, axis in
            if let value = values[axis.id] {
                result[NSNumber(value: axis.id)] = NSNumber(value: axis.clamped(value))
            }
        }
        let attributes: CTFontDescriptor? = changes.isEmpty ? nil : CTFontDescriptorCreateWithAttributes([
            kCTFontVariationAttribute as String: changes
        ] as CFDictionary)
        return CTFontCreateCopyWithAttributes(base, size, nil, attributes)
    }
}

struct PaletteColor: Equatable, Hashable, Sendable {
    let rgb: UInt32

    init(_ rgb: UInt32) { self.rgb = rgb }

    init?(hex: String) {
        var input = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if input.first == "#" { input.removeFirst() }
        guard input.utf8.count == 6, input.utf8.allSatisfy({
            (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0)
        }), let rgb = UInt32(input, radix: 16) else { return nil }
        self.rgb = rgb
    }

    var hex: String { String(format: "#%06X", rgb) }
    private var red: Double { Double((rgb >> 16) & 255) / 255 }
    private var green: Double { Double((rgb >> 8) & 255) / 255 }
    private var blue: Double { Double(rgb & 255) / 255 }

    var color: Color { Color(.sRGB, red: red, green: green, blue: blue, opacity: 1) }
    var inkColor: NSColor { NSColor(srgbRed: red, green: green, blue: blue, alpha: 1) }

    private var luminance: Double {
        func linear(_ component: Double) -> Double {
            component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    func contrast(against other: Self) -> Double {
        let a = luminance
        let b = other.luminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}

struct SpecimenPalette: Identifiable, Equatable {
    let name: String
    let ink: PaletteColor
    let paper: PaletteColor
    var id: String { name }

    /// Until colours are chosen, specimens follow the appearance: dark ink on paper, or linen on carbon.
    static func preview(ink: String, paper: String, dark: Bool) -> Self {
        let preset = presets.first { dark ? $0.ink.rgb == 0xE8EDDF : $0.ink.rgb == 0x34384D } ?? presets[0]
        return Self(name: preset.name, ink: PaletteColor(hex: ink) ?? preset.ink, paper: PaletteColor(hex: paper) ?? preset.paper)
    }

    /// Twenty pairs in five groups. Every pair outside the stress tests reaches AAA (7 : 1) for body text;
    /// the stress tests sit below it on purpose, to show where thin strokes give way.
    static let groups: [(title: String, palettes: [SpecimenPalette])] = [
        (
            title: String(localized: "Papír a tisk", comment: "Preset palette group title: paper and print"),
            palettes: [
                SpecimenPalette(name: String(localized: "Papír", comment: "Preset palette name: dark ink on paper"), ink: PaletteColor(0x34384D), paper: PaletteColor(0xF4F2ED)),
                SpecimenPalette(name: String(localized: "Noviny", comment: "Preset palette name: dark ink on gray-beige newsprint"), ink: PaletteColor(0x282724), paper: PaletteColor(0xC5BEB0)),
                SpecimenPalette(name: String(localized: "Karton", comment: "Preset palette name: dark brown ink on kraft stock"), ink: PaletteColor(0x24160F), paper: PaletteColor(0xD3A675)),
                SpecimenPalette(name: String(localized: "Rubín", comment: "Preset palette name: ruby spot ink on a light card"), ink: PaletteColor(0x95002D), paper: PaletteColor(0xF4F6EF)),
            ]
        ),
        (
            title: String(localized: "Tmavé plochy", comment: "Preset palette group title: dark surfaces"),
            palettes: [
                SpecimenPalette(name: String(localized: "Inkoust", comment: "Preset palette name: pale ink on a dark navy ground"), ink: PaletteColor(0xF3F4F7), paper: PaletteColor(0x172439)),
                SpecimenPalette(name: String(localized: "Břidlice", comment: "Preset palette name: pale blue ink on a slate-gray card"), ink: PaletteColor(0xB4DDF2), paper: PaletteColor(0x333533)),
                SpecimenPalette(name: String(localized: "Uhel", comment: "Preset palette name: brand linen ink on carbon"), ink: PaletteColor(0xE8EDDF), paper: PaletteColor(0x242423)),
                SpecimenPalette(name: String(localized: "Terminál", comment: "Preset palette name: bright green terminal text on dark green"), ink: PaletteColor(0x95F48E), paper: PaletteColor(0x1B3122)),
            ]
        ),
        (
            title: String(localized: "Barvy a značka", comment: "Preset palette group title: color and brand"),
            palettes: [
                SpecimenPalette(name: String(localized: "Len", comment: "Preset palette name: brand carbon ink on linen"), ink: PaletteColor(0x242423), paper: PaletteColor(0xE8EDDF)),
                SpecimenPalette(name: String(localized: "Švestka", comment: "Preset palette name: plum ink on pale pink stock"), ink: PaletteColor(0x422A45), paper: PaletteColor(0xF2E9F0)),
                SpecimenPalette(name: String(localized: "Mech", comment: "Preset palette name: moss-green ink on pale green stock"), ink: PaletteColor(0x20352A), paper: PaletteColor(0xE7EFE6)),
                SpecimenPalette(name: String(localized: "Slunce", comment: "Preset palette name: brand carbon ink on sun yellow"), ink: PaletteColor(0x242423), paper: PaletteColor(0xF5CB5C)),
            ]
        ),
        (
            title: String(localized: "Vysoký kontrast", comment: "Preset palette group title: high contrast"),
            palettes: [
                SpecimenPalette(name: String(localized: "Saze", comment: "Preset palette name: pure black ink on white"), ink: PaletteColor(0x000000), paper: PaletteColor(0xFFFFFF)),
                SpecimenPalette(name: String(localized: "Reflektor", comment: "Preset palette name: black lettering on a bright yellow safety-sign ground"), ink: PaletteColor(0x000000), paper: PaletteColor(0xF3FF87)),
                SpecimenPalette(name: String(localized: "Smalt", comment: "Preset palette name: white lettering on saturated blue enamel"), ink: PaletteColor(0xFFFFFF), paper: PaletteColor(0x142BB8)),
                SpecimenPalette(name: String(localized: "Laguna", comment: "Preset palette name: deep blue-green lettering on a bright cyan ground"), ink: PaletteColor(0x0F2E3A), paper: PaletteColor(0xA9EDF3)),
            ]
        ),
        (
            title: String(localized: "Zátěžové testy", comment: "Preset palette group title: deliberate contrast stress tests"),
            palettes: [
                SpecimenPalette(name: String(localized: "Korál", comment: "Preset palette name: brand coral ink on carbon for an AA contrast test"), ink: PaletteColor(0xFF7247), paper: PaletteColor(0x242423)),
                SpecimenPalette(name: String(localized: "Prach", comment: "Preset palette name: warm gray ink on a dusty pink-gray ground for a large-text contrast test"), ink: PaletteColor(0x68605D), paper: PaletteColor(0xD8CAC3)),
                SpecimenPalette(name: String(localized: "Mlha", comment: "Preset palette name: gray ink on a cool misty ground for a low-contrast test"), ink: PaletteColor(0x868A88), paper: PaletteColor(0xD1DBD8)),
                SpecimenPalette(name: String(localized: "Jíl", comment: "Preset palette name: clay tones for a very low-contrast test"), ink: PaletteColor(0xA77261), paper: PaletteColor(0xC99A85)),
            ]
        ),
    ]

    static let presets: [SpecimenPalette] = groups.flatMap(\.palettes)
}

/// A dragged font card or comparison card. `others` carries the rest of a multiple selection,
/// so one drag can tag, group or compare several families at once.
struct ComparisonDrag: Codable, Transferable {
    static let contentType = UTType(exportedAs: "org.glyfontix.comparison-face")

    let entryID: String
    var candidateID: UUID? = nil
    var axes: AxisValues = [:]
    var others: [String]? = nil
    var otherAxes: [String: AxisValues]? = nil

    var entryIDs: [String] { [entryID] + (others ?? []) }

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: contentType)
    }
}

extension View {
    /// Accepts an in-window font-card drag or a SwiftUI Transferable source.
    func onComparisonDrop(isTargeted: Binding<Bool>? = nil, receive: @escaping ([ComparisonDrag]) -> Bool) -> some View {
        background { FamilyDropSurface(isTargeted: isTargeted, receive: receive) }
        .onDrop(of: [ComparisonDrag.contentType], isTargeted: isTargeted) { providers in
            let identifier = ComparisonDrag.contentType.identifier
            let matching = providers.filter { $0.hasItemConformingToTypeIdentifier(identifier) }
            guard !matching.isEmpty else { return false }
            let (stream, continuation) = AsyncStream<(Int, ComparisonDrag?)>.makeStream()
            for (index, provider) in matching.enumerated() {
                _ = provider.loadDataRepresentation(forTypeIdentifier: identifier) { data, _ in
                    continuation.yield((index, data.flatMap { try? JSONDecoder().decode(ComparisonDrag.self, from: $0) }))
                }
            }
            let count = matching.count
            Task { @MainActor in
                var ordered = [Int: ComparisonDrag]()
                for await (index, item) in stream.prefix(count) { ordered[index] = item }
                continuation.finish()
                let items = (0..<count).compactMap { ordered[$0] }
                if !items.isEmpty { _ = receive(items) }
            }
            return true
        }
    }
}

struct FamilyDropSurface: NSViewRepresentable {
    let isTargeted: Binding<Bool>?
    let receive: ([ComparisonDrag]) -> Bool

    func makeNSView(context: Context) -> Target { Target() }

    func updateNSView(_ view: Target, context: Context) {
        view.receive = receive
        view.highlight = { isTargeted?.wrappedValue = $0 }
    }

    final class Target: NSView {
        var highlight: ((Bool) -> Void)?
        var receive: (([ComparisonDrag]) -> Bool)?
        var area: CGFloat { bounds.width * bounds.height }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        /// Only the part of the view that is on screen counts. `visibleRect` alone is not enough: for a view
        /// SwiftUI places outside a clipping scroll view it can reach far past the view's own bounds, and then
        /// a small target such as the Compare button would claim drops anywhere in the window.
        func contains(_ point: NSPoint, in window: NSWindow?) -> Bool {
            self.window === window && !isHiddenOrHasHiddenAncestor
                && bounds.intersection(visibleRect).contains(convert(point, from: nil))
        }

        static func all(in view: NSView) -> [Target] {
            if let target = view as? Target { return [target] }
            return view.subviews.flatMap { all(in: $0) }
        }
    }
}

struct ComparisonCandidate: Identifiable {
    let id = UUID()
    let entry: LibraryFamily.Entry
    var axes: AxisValues
}

struct ComparisonBoard {
    var candidates: [ComparisonCandidate] = []

    mutating func add(_ entry: LibraryFamily.Entry, axes: AxisValues = [:], before target: UUID? = nil) {
        let candidate = ComparisonCandidate(entry: entry, axes: axes)
        candidates.insert(candidate, at: candidates.firstIndex(where: { $0.id == target }) ?? candidates.endIndex)
    }

    @discardableResult
    mutating func move(_ id: UUID, onto target: UUID?) -> Bool {
        guard let index = candidates.firstIndex(where: { $0.id == id }) else { return false }
        if target == id { return true }
        let destination = candidates.firstIndex { $0.id == target } ?? candidates.count - 1
        let candidate = candidates.remove(at: index)
        candidates.insert(candidate, at: destination)
        return true
    }

    mutating func nudge(_ index: Int, by offset: Int) {
        let other = index + offset
        guard candidates.indices.contains(index), candidates.indices.contains(other) else { return }
        candidates.swapAt(index, other)
    }
}
