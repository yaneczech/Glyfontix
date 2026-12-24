// Draws the README banner and badges into Design/readme, light and dark.
// Every text is turned into outlines in the system fonts the app uses (SF Pro, New York for the specimen),
// so the images look the same in every browser, with or without those fonts installed.
//
// The specimen on the card is EB Garamond (SIL Open Font License), which is not in the repository. Download
// EBGaramond[wght].ttf and EBGaramond-Italic[wght].ttf from github.com/google/fonts (ofl/ebgaramond) into a folder.
//
// Run from the repository root:  swift Tools/ReadmeArt/make-readme-art.swift <folder with EB Garamond>
// Update `version` with every version bump.
import AppKit
import CoreText

let version = "0.8.0"
let claim = "The font manager you deserve and desire."

let mark = "M794,298L362,298L322,420L530,420C521,549 435,629 307,629C158,629 51,522 51,385C51,248 158,141 307,141L839,141L884,11L307,11C90,11 -74,176 -74,385C-74,594 85,759 292,759C405,759 484,711 544,634L555,755L669,755L647,472C612,461 584,444 559,420L760,420L794,298Z"
let zap = "M4 14a1 1 0 0 1-.78-1.63l9.9-10.2a.5.5 0 0 1 .86.46l-1.92 6.02A1 1 0 0 0 13 10h7a1 1 0 0 1 .78 1.63l-9.9 10.2a.5.5 0 0 1-.86-.46l1.92-6.02A1 1 0 0 0 11 14z"

struct Palette {
    let background, card, ink, secondary, accent, rule, bolt, hover: String
    static let light = Palette(background: "#E8EDDF", card: "#F4F6EF", ink: "#242423", secondary: "#5E615A", accent: "#C2461F",
                               rule: "#D3D8C9", bolt: "#9A7209", hover: "rgba(36,36,35,0.06)")
    static let dark = Palette(background: "#242423", card: "#333533", ink: "#F4F6EF", secondary: "#A7AA9F", accent: "#FF7247",
                              rule: "#4A4C48", bolt: "#F5CB5C", hover: "rgba(244,246,239,0.08)")
}

enum Face { case sans, serif }

/// EB Garamond from the folder given on the command line: upright and italic.
let garamondFolder = CommandLine.arguments.dropFirst().first.map { URL(fileURLWithPath: $0, isDirectory: true) }
func garamond(_ size: CGFloat, italic: Bool = false) -> CTFont {
    guard let folder = garamondFolder,
          let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil),
          let file = files.first(where: { $0.pathExtension.lowercased() == "ttf" && $0.lastPathComponent.contains("Italic") == italic }),
          let descriptor = (CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor])?.first else {
        fatalError("EB Garamond not found. Pass the folder with EBGaramond[wght].ttf and EBGaramond-Italic[wght].ttf.")
    }
    return CTFontCreateWithFontDescriptor(descriptor, size, nil)
}

func font(_ size: CGFloat, _ weight: NSFont.Weight = .regular, _ face: Face = .sans, italic: Bool = false) -> CTFont {
    var descriptor = NSFont.systemFont(ofSize: size, weight: weight).fontDescriptor
    if face == .serif, let serif = descriptor.withDesign(.serif) { descriptor = serif }
    if italic { descriptor = descriptor.withSymbolicTraits(.italic) }
    return (NSFont(descriptor: descriptor, size: size) ?? NSFont.systemFont(ofSize: size)) as CTFont
}

func n(_ value: CGFloat) -> String { String(format: "%.2f", value).replacingOccurrences(of: ".00", with: "") }

/// Width of a line set in `font`, with optional tracking in points.
func width(_ text: String, _ font: CTFont, tracking: CGFloat = 0) -> CGFloat {
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, .kern: tracking]))
    return CTLineGetTypographicBounds(line, nil, nil, nil)
}

/// The line as one SVG path, its baseline at `y`. `anchor` 0.5 centres it on `x`.
func text(_ string: String, x: CGFloat, y: CGFloat, font: CTFont, fill: String, tracking: CGFloat = 0, anchor: CGFloat = 0) -> String {
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: [.font: font, .kern: tracking]))
    let start = x - CTLineGetTypographicBounds(line, nil, nil, nil) * anchor
    var d = ""
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        let runFont = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
        let count = CTRunGetGlyphCount(run)
        var glyphs = [CGGlyph](repeating: 0, count: count)
        var positions = [CGPoint](repeating: .zero, count: count)
        CTRunGetGlyphs(run, CFRange(), &glyphs)
        CTRunGetPositions(run, CFRange(), &positions)
        for (glyph, position) in zip(glyphs, positions) {
            guard let path = CTFontCreatePathForGlyph(runFont, glyph, nil) else { continue }
            // Core Text is y-up; SVG is y-down.
            let ox = start + position.x, oy = y - position.y
            path.applyWithBlock { element in
                let e = element.pointee
                func p(_ i: Int) -> String { "\(n(ox + e.points[i].x)) \(n(oy - e.points[i].y))" }
                switch e.type {
                case .moveToPoint: d += "M\(p(0))"
                case .addLineToPoint: d += "L\(p(0))"
                case .addQuadCurveToPoint: d += "Q\(p(0)) \(p(1))"
                case .addCurveToPoint: d += "C\(p(0)) \(p(1)) \(p(2))"
                case .closeSubpath: d += "Z"
                @unknown default: break
                }
            }
        }
    }
    return "<path fill=\"\(fill)\" d=\"\(d)\"/>"
}

func banner(_ c: Palette) -> String {
    var s = """
    <svg xmlns="http://www.w3.org/2000/svg" width="1280" height="420" viewBox="0 0 1280 420" role="img" aria-label="Glyfontix. \(claim)">
      <rect width="1280" height="420" rx="28" fill="\(c.background)"/>
      <rect x="72" y="92" width="132" height="132" rx="30" fill="#F5CB5C"/>
      <svg x="94" y="118" width="88" height="80" viewBox="-74 11 958 748"><path fill="#242423" d="\(mark)"/></svg>

    """
    s += text("Glyfontix", x: 70, y: 306, font: font(76, .semibold), fill: c.ink, tracking: -1.5) + "\n"
    s += text(claim, x: 73, y: 350, font: font(25), fill: c.secondary) + "\n"
    s += "<rect x=\"74\" y=\"370\" width=\"56\" height=\"3\" rx=\"1.5\" fill=\"\(c.accent)\"/>\n"
    // A font card as in the app.
    s += "<g transform=\"translate(720 56)\">\n<rect width=\"488\" height=\"308\" rx=\"18\" fill=\"\(c.card)\"/>\n"
    // Active family: one flat colour, no outline.
    s += "<svg x=\"24\" y=\"25\" width=\"18\" height=\"18\" viewBox=\"0 0 24 24\"><path fill=\"\(c.bolt)\" stroke=\"\(c.bolt)\" stroke-width=\"2\" stroke-linejoin=\"round\" d=\"\(zap)\"/></svg>\n"
    let name = font(15, .semibold)
    s += text("EB Garamond", x: 52, y: 40, font: name, fill: c.ink) + "\n"
    s += text("·  Regular  ·  10 styles", x: 52 + width("EB Garamond", name) + 10, y: 40, font: font(15), fill: c.secondary) + "\n"
    // The specimen in the family itself, as every card in the app.
    s += text("Aa", x: 24, y: 168, font: garamond(128), fill: c.ink) + "\n"
    s += text("Fňukající úhoř", x: 190, y: 118, font: garamond(27), fill: c.ink) + "\n"
    s += text("quick daft zebras", x: 190, y: 150, font: garamond(27, italic: true), fill: c.ink) + "\n"
    s += text("0123456789 & ?!", x: 190, y: 182, font: garamond(27), fill: c.secondary) + "\n"
    s += "<rect x=\"26\" y=\"214\" width=\"436\" height=\"1\" fill=\"\(c.rule)\"/>\n"
    // Text tabs: the current one semibold ink over a 2 pt coral rule.
    var x: CGFloat = 26
    for (title, current) in [("Styles", false), ("Glyphs", true), ("Info", false)] {
        let f = font(15, current ? .semibold : .medium)
        s += text(title, x: x, y: 258, font: f, fill: current ? c.ink : c.secondary) + "\n"
        if current { s += "<rect x=\"\(n(x))\" y=\"266\" width=\"\(n(width(title, f)))\" height=\"2\" rx=\"1\" fill=\"\(c.accent)\"/>\n" }
        x += width(title, f) + 22
    }
    // Compact button, as the header's Compare: rounded, no outline, the hover tint.
    let label = font(13, .medium)
    let buttonWidth = 31 + width("Compare", label) + 12
    s += "<g transform=\"translate(\(n(462 - buttonWidth)) 238)\"><rect width=\"\(n(buttonWidth))\" height=\"28\" rx=\"8\" fill=\"\(c.hover)\"/>"
    s += "<g fill=\"none\" stroke=\"\(c.ink)\" stroke-width=\"1.5\"><rect x=\"11\" y=\"8\" width=\"12\" height=\"12\" rx=\"2\"/><line x1=\"17\" y1=\"8\" x2=\"17\" y2=\"20\"/></g>"
    s += text("Compare", x: 31, y: 19, font: label, fill: c.ink) + "</g>\n</g>\n</svg>\n"
    return s
}

func badges(_ c: Palette) -> String {
    let f = font(14, .medium)
    var x: CGFloat = 0
    var parts = ""
    for label in ["macOS 14+", "Swift 6", "SwiftUI", "GPL v3", "Version \(version)"] {
        let w = (width(label, f) + 32).rounded()
        parts += "<g transform=\"translate(\(n(x)) 0)\"><rect width=\"\(n(w))\" height=\"30\" rx=\"15\" fill=\"\(c.card)\"/>"
        parts += text(label, x: w / 2, y: 20, font: f, fill: c.ink, anchor: 0.5) + "</g>"
        x += w + 8
    }
    return "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(n(x - 8))\" height=\"30\" viewBox=\"0 0 \(n(x - 8)) 30\" role=\"img\" aria-label=\"macOS 14+, Swift 6, SwiftUI, GPL v3, version \(version)\">\(parts)</svg>\n"
}

let folder = URL(fileURLWithPath: "Design/readme", isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for (name, palette) in [("light", Palette.light), ("dark", Palette.dark)] {
    try banner(palette).write(to: folder.appending(path: "banner-\(name).svg"), atomically: true, encoding: .utf8)
    try badges(palette).write(to: folder.appending(path: "badges-\(name).svg"), atomically: true, encoding: .utf8)
}
print("Wrote banner and badges, light and dark, version \(version).")
