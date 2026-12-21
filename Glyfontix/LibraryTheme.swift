import AppKit
import CoreText
import SwiftUI

/// Swiss-grid layout on a soft bento palette:
/// Soft Linen paper, Alabaster Grey sidebar, Carbon/Graphite ink, Coral Glow accent, Tuscan Sun highlight.
enum LibraryTheme {
    static let radius: CGFloat = 10
    static let cardRadius: CGFloat = 18
    static let sidebarWidth: CGFloat = 248
    static let inspectorWidth: CGFloat = 348

    private static func rgb(_ hex: UInt32) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }

    static let coral = rgb(0xFF7247)
    static let sun = rgb(0xF5CB5C)
    /// Sun darkened at the same hue and saturation, for yellow marks on light paper: at least 3 : 1 on card,
    /// surface and alabaster (4.0, 3.7, 3.1), as WCAG 1.4.11 asks of a control's state.
    static let sunDeep = rgb(0x9A7209)
    static let carbon = rgb(0x242423)
    static let linen = rgb(0xE8EDDF)

    /// Window paper.
    static func surface(_ scheme: ColorScheme) -> Color { scheme == .dark ? rgb(0x242423) : rgb(0xE8EDDF) }
    /// Raised bento tile.
    static func card(_ scheme: ColorScheme) -> Color { scheme == .dark ? rgb(0x333533) : rgb(0xF4F6EF) }
    /// Sidebar tint.
    static func alabaster(_ scheme: ColorScheme) -> Color { scheme == .dark ? rgb(0x2C2E2D) : rgb(0xCFDBD5) }

    static func ink(_ scheme: ColorScheme) -> Color { Color(inkColor(scheme)) }

    static func inkColor(_ scheme: ColorScheme) -> NSColor {
        scheme == .dark ? NSColor(srgbRed: 0xE8 / 255, green: 0xED / 255, blue: 0xDF / 255, alpha: 1) :
            NSColor(srgbRed: 0x24 / 255, green: 0x24 / 255, blue: 0x23 / 255, alpha: 1)
    }

    /// Accent for text, icons, fills and state graphics. Coral Glow itself is too light on paper
    /// (2.5 : 1), so light mode uses a deeper coral that reaches 4.6 : 1 on cards; dark mode keeps Coral Glow.
    static func accent(_ scheme: ColorScheme) -> Color { scheme == .dark ? coral : rgb(0xC2461F) }
    /// Text on an accent fill: white 5.0 : 1 on the deep coral, Carbon 5.7 : 1 on Coral Glow.
    static func onAccent(_ scheme: ColorScheme) -> Color { scheme == .dark ? carbon : .white }
    /// Boundary of a control (field, outline button, chip): at least 3 : 1 against paper (WCAG 1.4.11).
    static func control(_ scheme: ColorScheme) -> Color { ink(scheme).opacity(scheme == .dark ? 0.42 : 0.55) }
    static func rule(_ scheme: ColorScheme) -> Color { ink(scheme).opacity(scheme == .dark ? 0.14 : 0.1) }
    /// Secondary text: at least 4.5 : 1 on paper, cards and the sidebar (WCAG 1.4.3).
    static func secondary(_ scheme: ColorScheme) -> Color { ink(scheme).opacity(secondaryOpacity(scheme)) }
    static func secondaryOpacity(_ scheme: ColorScheme) -> Double { scheme == .dark ? 0.6 : 0.68 }

    static func heading(size: CGFloat) -> Font {
        .system(size: size, weight: .semibold)
    }
}

/// Small uppercase label for sections and metadata.
struct SectionLabel: View {
    let text: String
    var color: Color? = nil
    @Environment(\.colorScheme) private var scheme

    init(_ text: String, color: Color? = nil) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .tracking(0.9)
            .foregroundStyle(color ?? LibraryTheme.secondary(scheme))
            .accessibilityAddTraits(.isHeader)
    }
}

struct Hairline: View {
    var vertical = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Rectangle()
            .fill(LibraryTheme.rule(scheme))
            .frame(width: vertical ? 1 : nil, height: vertical ? nil : 1)
            .allowsHitTesting(false)
    }
}

struct LibraryIcon: View {
    let name: String
    var size: CGFloat = 15

    var body: some View {
        Image(name)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// The one look of every slider, taken from the Filters' range slider: a 4 pt track, the filled part in coral,
/// a light knob with a coral rim. The rim keeps the knob at 3 : 1 against the window (WCAG 1.4.11).
enum SliderLook {
    static let knob: CGFloat = 16
    static let track: CGFloat = 4

    struct Track: View {
        @Environment(\.colorScheme) private var scheme
        var body: some View { Capsule().fill(LibraryTheme.ink(scheme).opacity(0.14)).frame(height: SliderLook.track) }
    }

    struct Fill: View {
        let width: CGFloat
        @Environment(\.colorScheme) private var scheme
        var body: some View { Capsule().fill(LibraryTheme.accent(scheme)).frame(width: max(0, width), height: SliderLook.track) }
    }

    struct Knob: View {
        var dragging = false
        @Environment(\.colorScheme) private var scheme
        var body: some View {
            Circle()
                .fill(LibraryTheme.surface(scheme))
                .overlay(Circle().strokeBorder(LibraryTheme.accent(scheme), lineWidth: 2))
                .frame(width: SliderLook.knob, height: SliderLook.knob)
                .scaleEffect(dragging ? 1.12 : 1)
                .animation(.easeOut(duration: 0.12), value: dragging)
        }
    }
}

/// Icon followed by a text label: the standard content of every command button.
struct IconLabel: View {
    let icon: String
    let title: String
    var size: CGFloat = 14

    var body: some View {
        HStack(spacing: 7) {
            LibraryIcon(name: icon, size: size)
            Text(title).lineLimit(1)
        }
    }
}

/// Pill buttons. `prominent` is a solid Carbon pill that glows coral on hover,
/// regular buttons carry a hairline outline, `compact` ones are borderless rows that tint on hover.
struct WorkspaceButtonStyle: ButtonStyle {
    var prominent = false
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        FlatButton(configuration: configuration, prominent: prominent, compact: compact)
    }

    private struct FlatButton: View {
        let configuration: ButtonStyleConfiguration
        let prominent: Bool
        let compact: Bool
        @State private var hovering = false
        @Environment(\.colorScheme) private var scheme
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            let ink = LibraryTheme.ink(scheme)
            let shape = RoundedRectangle(cornerRadius: compact && !prominent ? LibraryTheme.radius : 100, style: .continuous)
            configuration.label
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(prominent ? (hovering && !configuration.isPressed ? LibraryTheme.onAccent(scheme) : LibraryTheme.surface(scheme)) : ink)
                .padding(.horizontal, compact ? 10 : 15)
                .frame(minHeight: compact ? 28 : 34)
                .background {
                    if prominent {
                        shape.fill(hovering && !configuration.isPressed ? LibraryTheme.accent(scheme) : ink.opacity(configuration.isPressed ? 0.8 : 1))
                    } else {
                        shape.fill(ink.opacity(configuration.isPressed ? 0.1 : (hovering ? 0.05 : 0)))
                    }
                }
                .overlay {
                    if !prominent && !compact {
                        shape.strokeBorder(LibraryTheme.control(scheme)).allowsHitTesting(false)
                    }
                }
                .shadow(color: prominent && hovering ? LibraryTheme.coral.opacity(0.45) : .clear, radius: 10, y: 3)
                .contentShape(shape)
                .opacity(enabled ? 1 : 0.4)
                .onHover { hovering = enabled && $0 }
                .animation(.easeOut(duration: 0.15), value: hovering)
        }
    }
}

/// Primary call to action: a Carbon pill with a round icon button seated inside its right end,
/// inset by the same margin on the top, right and bottom.
struct PillActionButtonStyle: ButtonStyle {
    let icon: String
    var height: CGFloat = 46
    var inset: CGFloat = 5

    func makeBody(configuration: Configuration) -> some View {
        PillBody(configuration: configuration, icon: icon, height: height, inset: inset)
    }

    private struct PillBody: View {
        let configuration: ButtonStyleConfiguration
        let icon: String
        let height: CGFloat
        let inset: CGFloat
        @State private var hovering = false
        @Environment(\.isEnabled) private var enabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            PillGoo(progress: hovering && !reduceMotion ? 1 : 0, glow: hovering ? 1 : 0,
                    squeeze: configuration.isPressed ? 1 : 0, icon: icon, height: height) {
                configuration.label
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(LibraryTheme.linen)
                    .lineLimit(1)
            }
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .contentShape(Capsule())
            .opacity(enabled ? 1 : 0.4)
            .onHover { hovering = enabled && $0 }
            .animation(.spring(duration: 0.55, bounce: 0.28), value: hovering)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
        }
    }
}

/// A capsule, a circle and, while they are close, the soft neck between them, drawn as one exact outline.
/// The neck is the classic metaball connector: two cubic curves between points on both circles,
/// spread halfway between the touching and the tangent angle.
struct MetaballOutline: Shape {
    let pill: CGRect
    let center: CGPoint
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        // A true union, so overlapping parts never cancel out whichever way each outline runs.
        var path = Path(roundedRect: pill, cornerRadius: pill.height / 2, style: .circular)
            .union(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)))
        // The neck leaves the pill from its rounded end.
        let end = CGPoint(x: pill.maxX - pill.height / 2, y: pill.midY)
        if let neck = Self.neck(end, pill.height / 2, center, radius) { path = path.union(neck) }
        return path
    }

    static func neck(_ c1: CGPoint, _ r1: CGFloat, _ c2: CGPoint, _ r2: CGFloat, spread v: CGFloat = 0.38, handle: CGFloat = 2.4) -> Path? {
        let d = hypot(c2.x - c1.x, c2.y - c1.y)
        guard r2 > 0.5, d > abs(r1 - r2), d < r1 + r2 * 2.5 else { return nil }
        let u1 = d < r1 + r2 ? acos((r1 * r1 + d * d - r2 * r2) / (2 * r1 * d)) : 0
        let u2 = d < r1 + r2 ? acos((r2 * r2 + d * d - r1 * r1) / (2 * r2 * d)) : 0
        let between = atan2(c2.y - c1.y, c2.x - c1.x)
        let maxSpread = acos(min(max((r1 - r2) / d, -1), 1))
        let a1 = between + u1 + (maxSpread - u1) * v
        let a2 = between - u1 - (maxSpread - u1) * v
        let a3 = between + .pi - u2 - (.pi - u2 - maxSpread) * v
        let a4 = between - .pi + u2 + (.pi - u2 - maxSpread) * v
        func point(_ c: CGPoint, _ angle: CGFloat, _ r: CGFloat) -> CGPoint { CGPoint(x: c.x + r * cos(angle), y: c.y + r * sin(angle)) }
        let p1 = point(c1, a1, r1), p2 = point(c1, a2, r1), p3 = point(c2, a3, r2), p4 = point(c2, a4, r2)
        let base = min(v * handle, hypot(p1.x - p3.x, p1.y - p3.y) / (r1 + r2)) * min(1, d * 2 / (r1 + r2))
        let h1 = point(p1, a1 - .pi / 2, r1 * base), h2 = point(p2, a2 + .pi / 2, r1 * base)
        let h3 = point(p3, a3 + .pi / 2, r2 * base), h4 = point(p4, a4 - .pi / 2, r2 * base)
        var path = Path()
        path.move(to: p1)
        path.addCurve(to: p3, control1: h1, control2: h3)
        path.addLine(to: p4)
        path.addCurve(to: p2, control1: h4, control2: h2)
        path.closeSubpath()
        return path
    }
}

/// The pill and its plus as metaballs. At rest the plus sits at the end of the dark pill. On hover the pill
/// draws back and the plus swells out to the right into a coral circle, still joined by a soft neck in which
/// the dark runs into the coral. The colour is a gradient masked by the outline, so the neck carries the
/// short blend.
struct PillGoo<Label: View>: View, @preconcurrency Animatable {
    var progress: Double
    var glow: Double
    var squeeze: Double
    let icon: String
    let height: CGFloat
    @ViewBuilder let label: () -> Label

    var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
        get { AnimatablePair(progress, AnimatablePair(glow, squeeze)) }
        set { progress = newValue.first; glow = newValue.second.first; squeeze = newValue.second.second }
    }

    /// Room around the shapes, so the blur is not clipped flat at the frame.
    private static var margin: CGFloat { 8 }
    private static var gap: CGFloat { 7 }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let circle = height
            let p = progress
            // The pill gives back the circle's width and the gap; the circle's centre travels from the plus at the
            // end of the pill to the far right, growing as it goes.
            let pillEnd = width - (circle + Self.gap) * p
            let restCenter = width - height / 2
            let center = restCenter + (width - circle / 2 - restCenter) * p
            let radius = circle / 2 * (1 - 0.06 * squeeze) * (0.55 + 0.45 * p)
            let coral = NSColor(LibraryTheme.carbon).blended(withFraction: p, of: NSColor(LibraryTheme.coral)) ?? .orange
            let m = Self.margin
            let full = width + m * 2
            // The blend runs over the neck only: dark up to the pill's end, coral from the circle's edge.
            let from = min(max((pillEnd - 1 + m) / full, 0), 0.998)
            // At least 6 pt of blend, so it never shows as a hard seam while the circle is still small.
            let to = min(max((center - radius + 2 + m) / full, from + 6 / full), 1)
            LinearGradient(stops: [.init(color: LibraryTheme.carbon, location: from), .init(color: Color(nsColor: coral), location: to)],
                           startPoint: .leading, endPoint: .trailing)
                .mask {
                    // An exact vector outline, so the edges stay sharp at rest and in motion.
                    MetaballOutline(pill: CGRect(x: m, y: m + height * 0.02 * squeeze, width: max(pillEnd, height), height: height * (1 - 0.04 * squeeze)),
                                    center: CGPoint(x: center + m, y: m + height / 2), radius: radius)
                        .fill(.black)
                }
                .padding(-m)
                .shadow(color: LibraryTheme.coral.opacity(0.35 * glow), radius: 12, y: 4)
                .overlay(alignment: .leading) {
                    label().padding(.leading, 20).padding(.trailing, circle + 8)
                }
                .overlay(alignment: .topLeading) {
                    LibraryIcon(name: icon, size: 16)
                        // Light on the dark and on the half-mixed circle, dark only once the coral is bright enough.
                        .foregroundStyle(Color(nsColor: NSColor(LibraryTheme.linen).blended(withFraction: min(max((p - 0.6) / 0.3, 0), 1), of: NSColor(LibraryTheme.carbon)) ?? .white))
                        .position(x: center, y: height / 2)
                }
        }
    }
}

/// Pill text field. The plain style drops the system focus ring, so focus is drawn here as a
/// 2 pt accent outline (WCAG 2.4.7) and the resting outline keeps 3 : 1 (WCAG 1.4.11).
struct WorkspaceField: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .focused($focused)
            .font(.system(size: 13))
            .textFieldStyle(.plain)
            .padding(.horizontal, 14)
            .frame(minHeight: 34)
            .background(LibraryTheme.card(scheme).opacity(0.85), in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(focused ? LibraryTheme.accent(scheme) : LibraryTheme.control(scheme), lineWidth: focused ? 2 : 1)
                    .allowsHitTesting(false)
            }
    }
}

/// Backdrop blur tinted with a palette colour. `behindWindow` blurs the desktop, as macOS sidebars do;
/// otherwise a SwiftUI material blurs the window content scrolling underneath (satin glass).
struct FrostedSurface: View {
    var opacity = 0.72
    var behindWindow = false
    var tint: Color? = nil
    /// Keep at 1 for real frosting: below 1 the sharp content leaks through and it reads as plain
    /// transparency. Tune the strength with `opacity` (the paper tint over the blur) instead.
    var glass: Double = 1
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            if reduceTransparency {
                (tint ?? LibraryTheme.surface(scheme))
            } else if behindWindow {
                WindowBackdrop(behindWindow: true)
            } else {
                Rectangle().fill(.ultraThinMaterial).opacity(glass)
            }
            (tint ?? LibraryTheme.surface(scheme)).opacity(opacity)
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}

private struct WindowBackdrop: NSViewRepresentable {
    let behindWindow: Bool

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.state = .active
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.blendingMode = behindWindow ? .behindWindow : .withinWindow
        view.material = behindWindow ? .sidebar : .headerView
    }
}

/// Wrapping row layout for pills.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, point) in zip(subviews, arrange(width: bounds.width, subviews: subviews).points) {
            subview.place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (size: CGSize, points: [CGPoint]) {
        var points: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += line + spacing
                line = 0
            }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            line = max(line, size.height)
            widest = max(widest, x - spacing)
        }
        return (CGSize(width: widest, height: y + line), points)
    }
}

/// Counted phrases. Each key carries a plural variation in Localizable.xcstrings
/// (Czech: 1 rodina · 2 rodiny · 5 rodin), so never build these from a number and a fixed word.
enum Plural {
    static func families(_ count: Int) -> String {
        String(localized: "\(count) rodin", comment: "Number of font families, e.g. in the sidebar and the page header. Needs plural forms")
    }

    static func styles(_ count: Int) -> String {
        String(localized: "\(count) řezů", comment: "Number of font styles (Regular, Bold…) active in macOS. Needs plural forms")
    }

    static func glyphs(_ count: Int) -> String {
        String(localized: "\(count) glyfů", comment: "Number of glyphs in a font, in the font info. Needs plural forms")
    }

    static func characters(_ count: Int) -> String {
        String(localized: "\(count) znaků", comment: "Number of characters shown in a font's glyph grid. Needs plural forms")
    }

    static func foundries(_ count: Int) -> String {
        String(localized: "\(count) písmolijen", comment: "Number of type foundries in the Foundries workspace. Needs plural forms")
    }

    static func articles(_ count: Int) -> String {
        String(localized: "\(count) článků", comment: "Number of articles in the typography workspace header. Needs plural forms")
    }

    static func files(_ count: Int) -> String {
        String(localized: "\(count) souborů", comment: "Number of font files in the library. Needs plural forms")
    }
}

/// Enlarges the hit area of a small icon button to the WCAG 2.5.8 minimum of 24 × 24 points.
struct MinimumTarget: ViewModifier {
    func body(content: Content) -> some View {
        content.frame(minWidth: 24, minHeight: 24).contentShape(Rectangle())
    }
}

/// The Glyfontix symbol: a G whose crossbar doubles as the stroke of an f.
/// Drawn from the vector master in Design/glyfontix-symbol.svg (bounds -74…884 × 11…759).
struct GlyfontixMark: Shape {
    static let aspectRatio: CGFloat = 958 / 748

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / 958, rect.height / 748)
        let dx = rect.midX - 405 * scale
        let dy = rect.midY - 385 * scale
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: dx + x * scale, y: dy + y * scale) }
        return Path { path in
            path.move(to: p(794, 298))
            path.addLine(to: p(362, 298))
            path.addLine(to: p(322, 420))
            path.addLine(to: p(530, 420))
            path.addCurve(to: p(307, 629), control1: p(521, 549), control2: p(435, 629))
            path.addCurve(to: p(51, 385), control1: p(158, 629), control2: p(51, 522))
            path.addCurve(to: p(307, 141), control1: p(51, 248), control2: p(158, 141))
            path.addLine(to: p(839, 141))
            path.addLine(to: p(884, 11))
            path.addLine(to: p(307, 11))
            path.addCurve(to: p(-74, 385), control1: p(90, 11), control2: p(-74, 176))
            path.addCurve(to: p(292, 759), control1: p(-74, 594), control2: p(85, 759))
            path.addCurve(to: p(544, 634), control1: p(405, 759), control2: p(484, 711))
            path.addLine(to: p(555, 755))
            path.addLine(to: p(669, 755))
            path.addLine(to: p(647, 472))
            path.addCurve(to: p(559, 420), control1: p(612, 461), control2: p(584, 444))
            path.addLine(to: p(760, 420))
            path.addLine(to: p(794, 298))
            path.closeSubpath()
        }
    }

}

/// The symbol in one colour, the current ink, as on the app icon.
struct GlyfontixLogo: View {
    var height: CGFloat = 24
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            context.fill(GlyfontixMark().path(in: rect), with: .color(LibraryTheme.ink(scheme)))
        }
        .frame(width: height * GlyfontixMark.aspectRatio, height: height)
        .accessibilityHidden(true)
    }
}

/// Activation at a glance, set before a family name everywhere: a bolt filled with sun when the family
/// is active in macOS, half-filled when only some of its styles are, a quiet outline when it is not.
/// With an action it is a toggle; without one it only shows the state.
struct ActivationBolt: View {
    enum Kind {
        /// A library family: a click switches it on or off.
        case library(ActivationState)
        /// Not in the library yet (Discover): a click adds and activates it.
        case absent
        /// A font macOS provides itself: shown, not switched.
        case system
    }

    let kind: Kind
    var busy = false
    /// Switches a whole smart set (a project) rather than one family.
    var project = false
    /// Switches one style of a family; the text is its tooltip.
    var styleHelp: String? = nil
    var action: (() -> Void)? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let action {
            Button(action: action) { bolt }
                .buttonStyle(.plain)
                .disabled(busy)
                .help(help)
                .accessibilityLabel(actionLabel)
                .accessibilityValue(stateText)
        } else {
            bolt
                .help(help)
                .accessibilityElement()
                .accessibilityLabel(stateText)
        }
    }

    private var state: ActivationState {
        switch kind {
        case .library(let state): state
        case .absent: .off
        case .system: .on
        }
    }

    /// VoiceOver names the button by what it will do.
    private var actionLabel: String {
        if styleHelp != nil {
            return state == .on ? String(localized: "Deaktivovat řez", comment: "VoiceOver label of a style's bolt when the style is active")
                                : String(localized: "Aktivovat řez", comment: "VoiceOver label of a style's bolt when the style is not active")
        }
        if project {
            return state == .on ? String(localized: "Deaktivovat všechna písma sady", comment: "VoiceOver label of a smart set's bolt when all its fonts are active")
                                : String(localized: "Aktivovat všechna písma sady", comment: "Tooltip of a smart set's bolt when none of its fonts is active")
        }
        return switch kind {
        case .absent: String(localized: "Přidat do knihovny a aktivovat", comment: "Tooltip of the Discover bolt: download the family and activate it")
        case .library(.on): String(localized: "Deaktivovat", comment: "VoiceOver label of the activation bolt of an active family")
        case .library, .system: String(localized: "Aktivovat v macOS", comment: "VoiceOver label of the activation bolt next to a family name")
        }
    }

    private var stateText: String {
        if busy { return String(localized: "Probíhá…", comment: "VoiceOver value of the activation bolt while the change runs") }
        switch state {
        case .on: return String(localized: "Aktivní", comment: "Switch label: the font is active in macOS for other apps")
        case .off: return String(localized: "Neaktivní", comment: "Switch label: the font is not active in macOS")
        case let .partial(active, total): return String(localized: "Aktivní \(active) z \(total) řezů", comment: "VoiceOver value of the activation bolt when only some styles are active. First number active styles, second all styles")
        }
    }

    private var help: String {
        if let styleHelp { return styleHelp }
        if project, case .library(let state) = kind {
            switch state {
            case .on: return String(localized: "Všechna písma sady jsou aktivní. Kliknutím je deaktivujete.", comment: "Tooltip of a smart set's bolt when all its fonts are active")
            case .off: return String(localized: "Aktivovat všechna písma sady", comment: "Tooltip of a smart set's bolt when none of its fonts is active")
            case let .partial(active, total):
                return String(localized: "Aktivní je \(active) z \(total) řezů sady. Kliknutím aktivujete všechny.", comment: "Tooltip of a smart set's bolt when some of its fonts are active. First number active styles, second all styles")
            }
        }
        switch kind {
        case .absent: return String(localized: "Přidat do knihovny a aktivovat", comment: "Tooltip of the Discover bolt: download the family and activate it")
        case .system: return String(localized: "Písmo je aktivní v macOS.", comment: "Tooltip of the Discover bolt for a family macOS already provides")
        case .library(.on): return String(localized: "Písmo je aktivní. Kliknutím ho deaktivujete.", comment: "Tooltip of the activation bolt when on")
        case .library(.off): return ActivationScope.current.activateHelp
        case let .library(.partial(active, total)):
            return String(localized: "Aktivní je jen \(active) z \(total) řezů. Kliknutím aktivujete všechny.", comment: "Tooltip of the activation bolt when only some styles are active. First number active styles, second all styles")
        }
    }

    private var bolt: some View {
        // Active is one flat colour with no outline; inactive is the grey outline alone.
        let fill = scheme == .dark ? LibraryTheme.sun : LibraryTheme.sunDeep
        return ZStack {
            switch state {
            case .on:
                LibraryIcon(name: "zap-fill", size: 14).foregroundStyle(fill)
            case .partial:
                // Half: the lower half full, the upper half a pale tint of the same colour, like a level not full yet.
                LibraryIcon(name: "zap-fill", size: 14).foregroundStyle(fill.opacity(0.3))
                LibraryIcon(name: "zap-fill", size: 14).foregroundStyle(fill)
                    .mask(alignment: .bottom) { Rectangle().frame(height: 7) }
            case .off:
                LibraryIcon(name: "zap", size: 14).foregroundStyle(LibraryTheme.secondary(scheme))
            }
        }
        .frame(width: 18, height: 18)
        .opacity(busy ? 0.45 : 1)
        // A comfortable target around a small mark.
        .frame(width: 28, height: 28)
        .contentShape(Rectangle())
    }
}

/// A native confirmation for a step that cannot be undone. Works from menus too, where a SwiftUI dialog has no window.
@MainActor enum Confirm {
    static func destructive(_ title: String, message: String, action: String) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: action).hasDestructiveAction = true
        alert.addButton(withTitle: String(localized: "Zrušit", comment: "Cancel button of a confirmation")).keyEquivalent = "\u{1b}"
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn
    }
}
