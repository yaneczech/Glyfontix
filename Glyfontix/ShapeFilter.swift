import SwiftUI

/// Ranges of measured letter shape a family must fall into. An axis left at nil does not filter.
/// Values are the pairing profile's measures of the regular style; contrast is kept as a logarithm,
/// so a step on the slider means as much for a grotesque as for a didone.
struct ShapeFilter: Codable, Hashable, Sendable {
    var weight: ClosedRange<Double>?
    var width: ClosedRange<Double>?
    var xHeight: ClosedRange<Double>?
    var contrast: ClosedRange<Double>?

    enum Axis: String, CaseIterable, Identifiable, Sendable {
        case weight, width, xHeight, contrast
        var id: String { rawValue }

        var title: String {
            switch self {
            case .weight: String(localized: "Tloušťka", comment: "Shape filter axis: how dark the regular style is")
            case .width: String(localized: "Šířka", comment: "Shape filter axis: how wide the letters are")
            case .xHeight: String(localized: "Výška x", comment: "Shape filter axis: height of lowercase letters against the em")
            case .contrast: String(localized: "Kontrast", comment: "Shape filter axis: difference between thick and thin strokes")
            }
        }

        /// Words for the low and high end of the slider.
        var ends: (low: String, high: String) {
            switch self {
            case .weight: (String(localized: "Lehké", comment: "Low end of the weight shape filter"), String(localized: "Tučné", comment: "High end of the weight shape filter"))
            case .width: (String(localized: "Úzké", comment: "Low end of the width shape filter"), String(localized: "Široké", comment: "High end of the width shape filter"))
            case .xHeight: (String(localized: "Nízká", comment: "Low end of the x-height shape filter"), String(localized: "Vysoká", comment: "High end of the x-height shape filter"))
            case .contrast: (String(localized: "Jednotný tah", comment: "Low end of the contrast shape filter: strokes of even thickness"), String(localized: "Vysoký", comment: "High end of the contrast shape filter"))
            }
        }

        /// A word for a narrowed range in a filter chip or a set name: the side the range keeps.
        var keptLow: String {
            switch self {
            case .weight: String(localized: "lehčí", comment: "Filter chip: weight range keeps the lighter families")
            case .width: String(localized: "užší", comment: "Filter chip: width range keeps the narrower families")
            case .xHeight: String(localized: "nižší", comment: "Filter chip: x-height range keeps the lower ones")
            case .contrast: String(localized: "nižší", comment: "Filter chip: contrast range keeps the lower ones")
            }
        }
        var keptHigh: String {
            switch self {
            case .weight: String(localized: "tučnější", comment: "Filter chip: weight range keeps the heavier families")
            case .width: String(localized: "širší", comment: "Filter chip: width range keeps the wider families")
            case .xHeight: String(localized: "vyšší", comment: "Filter chip: x-height range keeps the higher ones")
            case .contrast: String(localized: "vyšší", comment: "Filter chip: contrast range keeps the higher ones")
            }
        }

        /// Nil for a family without Latin letters: the filter then leaves it out only while this axis narrows.
        func value(of profile: PairProfile) -> Double? {
            guard profile.latin else { return nil }
            switch self {
            case .weight: return profile.darkness
            case .width: return profile.widthPerEm
            case .xHeight: return profile.xHeight
            case .contrast: return profile.measurements.map { log(max(0.5, $0.contrast)) }
            }
        }

        /// Where text faces usually fall, for a source too small to measure its own spread.
        var reference: ClosedRange<Double> {
            switch self {
            case .weight: 0.15...0.5
            case .width: 0.4...0.62
            case .xHeight: 0.38...0.58
            case .contrast: 0...log(4.0)
            }
        }
    }

    subscript(axis: Axis) -> ClosedRange<Double>? {
        get {
            switch axis {
            case .weight: weight
            case .width: width
            case .xHeight: xHeight
            case .contrast: contrast
            }
        }
        set {
            switch axis {
            case .weight: weight = newValue
            case .width: width = newValue
            case .xHeight: xHeight = newValue
            case .contrast: contrast = newValue
            }
        }
    }

    /// Stands for an open end: a thumb at the slider's end lets through everything past it.
    static let open = 1e9

    var isEmpty: Bool { Axis.allCases.allSatisfy { self[$0] == nil } }
    var activeAxes: [Axis] { Axis.allCases.filter { self[$0] != nil } }

    func matches(_ profile: PairProfile) -> Bool {
        Axis.allCases.allSatisfy { axis in
            guard let range = self[axis] else { return true }
            guard let value = axis.value(of: profile) else { return false }
            return range.contains(value)
        }
    }

    /// What a narrowed axis keeps, in a word: the lower side, the upper side or the middle.
    func summary(_ axis: Axis, domain: ClosedRange<Double>?) -> String {
        guard let range = self[axis] else { return axis.title }
        let middle = String(localized: "střední", comment: "Filter chip: a shape range that keeps the middle values")
        guard let domain, domain.upperBound > domain.lowerBound else {
            let word = range.lowerBound <= -Self.open ? axis.keptLow : range.upperBound >= Self.open ? axis.keptHigh : middle
            return "\(axis.title): \(word)"
        }
        let span = domain.upperBound - domain.lowerBound
        let lowOpen = range.lowerBound <= -Self.open || range.lowerBound <= domain.lowerBound + span * 0.02
        let highOpen = range.upperBound >= Self.open || range.upperBound >= domain.upperBound - span * 0.02
        let word = lowOpen && !highOpen ? axis.keptLow : highOpen && !lowOpen ? axis.keptHigh : middle
        return "\(axis.title): \(word)"
    }
}

// MARK: Filters panel section

/// Four range sliders over the measured shapes of the families in the current source.
struct ShapeFilterSection: View {
    @Binding var shape: ShapeFilter
    /// Smallest and largest value of each axis among the families on show; nil while they are measured.
    let domains: [ShapeFilter.Axis: ClosedRange<Double>]?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let domains {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(ShapeFilter.Axis.allCases) { axis in
                    if let domain = domains[axis], domain.upperBound > domain.lowerBound {
                        row(axis, domain: domain)
                    }
                }
            }
        } else {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(String(localized: "Měřím tvary písem…", comment: "Progress while families are measured to find look-alikes"))
                    .font(.system(size: 11.5)).foregroundStyle(LibraryTheme.secondary(scheme))
            }
        }
    }

    private func row(_ axis: ShapeFilter.Axis, domain: ClosedRange<Double>) -> some View {
        let binding = Binding<ClosedRange<Double>>(
            get: { (shape[axis] ?? domain).clamped(to: domain) },
            set: { value in
                // A thumb at an end leaves that side open; both at the ends filter nothing.
                let span = domain.upperBound - domain.lowerBound
                let lowOpen = value.lowerBound <= domain.lowerBound + span * 0.001
                let highOpen = value.upperBound >= domain.upperBound - span * 0.001
                shape[axis] = lowOpen && highOpen ? nil
                    : (lowOpen ? -ShapeFilter.open : value.lowerBound)...(highOpen ? ShapeFilter.open : value.upperBound)
            })
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(axis.title).font(.system(size: 12, weight: .medium))
                Spacer()
                if shape[axis] != nil {
                    Button { shape[axis] = nil } label: { LibraryIcon(name: "x", size: 10).modifier(MinimumTarget()) }
                        .buttonStyle(.plain)
                        .foregroundStyle(LibraryTheme.secondary(scheme))
                        .help(String(localized: "Zrušit omezení", comment: "Tooltip of the button that resets one shape range"))
                        .accessibilityLabel(String(localized: "Zrušit omezení: \(axis.title)", comment: "VoiceOver label of the button that resets one shape range. %@ is the axis, such as Width"))
                }
            }
            RangeSlider(range: binding, bounds: domain, label: axis.title)
            HStack {
                Text(axis.ends.low)
                Spacer()
                Text(axis.ends.high)
            }
            .font(.system(size: 10.5))
            .foregroundStyle(LibraryTheme.secondary(scheme))
            .accessibilityHidden(true)
        }
    }
}

/// A slider with two thumbs. Each thumb is its own adjustable element for VoiceOver.
struct RangeSlider: View {
    @Binding var range: ClosedRange<Double>
    let bounds: ClosedRange<Double>
    let label: String
    @Environment(\.colorScheme) private var scheme
    private let thumb: CGFloat = 16
    /// Where the dragged thumb sat when the drag began; the thumb moves under the pointer, so it cannot be read live.
    @State private var dragStart: CGFloat?

    var body: some View {
        GeometryReader { geometry in
            let track = max(1, geometry.size.width - thumb)
            let low = position(range.lowerBound, in: track)
            let high = position(range.upperBound, in: track)
            ZStack(alignment: .leading) {
                Capsule().fill(LibraryTheme.ink(scheme).opacity(0.14))
                    .frame(height: 4)
                    .padding(.horizontal, thumb / 2)
                Capsule().fill(LibraryTheme.accent(scheme))
                    .frame(width: max(0, high - low), height: 4)
                    .offset(x: low + thumb / 2)
                handle(at: low, track: track, lower: true)
                handle(at: high, track: track, lower: false)
            }
            .frame(height: geometry.size.height)
        }
        .frame(height: 22)
    }

    private func position(_ value: Double, in track: CGFloat) -> CGFloat {
        CGFloat((value - bounds.lowerBound) / (bounds.upperBound - bounds.lowerBound)) * track
    }

    private func value(at x: CGFloat, track: CGFloat) -> Double {
        let fraction = Double(min(max(0, x / track), 1))
        return bounds.lowerBound + fraction * (bounds.upperBound - bounds.lowerBound)
    }

    private func handle(at x: CGFloat, track: CGFloat, lower: Bool) -> some View {
        let step = (bounds.upperBound - bounds.lowerBound) / 20
        return Circle()
            .fill(LibraryTheme.surface(scheme))
            .overlay(Circle().strokeBorder(LibraryTheme.accent(scheme), lineWidth: 2))
            .frame(width: thumb, height: thumb)
            .contentShape(Rectangle().inset(by: -6))
            .offset(x: x)
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    let start = dragStart ?? x
                    dragStart = start
                    set(value(at: start + drag.translation.width, track: track), lower: lower)
                }
                .onEnded { _ in dragStart = nil })
            .accessibilityElement()
            .accessibilityLabel(lower ? String(localized: "\(label), od", comment: "VoiceOver label of the lower thumb of a range slider. %@ is the slider name")
                                      : String(localized: "\(label), do", comment: "VoiceOver label of the upper thumb of a range slider. %@ is the slider name"))
            .accessibilityValue(Text(verbatim: "\(Int(((lower ? range.lowerBound : range.upperBound) - bounds.lowerBound) / (bounds.upperBound - bounds.lowerBound) * 100)) %"))
            .accessibilityAdjustableAction { direction in
                let delta = direction == .increment ? step : -step
                set((lower ? range.lowerBound : range.upperBound) + delta, lower: lower)
            }
    }

    private func set(_ value: Double, lower: Bool) {
        let clamped = min(max(value, bounds.lowerBound), bounds.upperBound)
        if lower { range = min(clamped, range.upperBound)...range.upperBound }
        else { range = range.lowerBound...max(clamped, range.lowerBound) }
    }
}
