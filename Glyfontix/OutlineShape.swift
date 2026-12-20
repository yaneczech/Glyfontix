import CoreText
import Foundation

/// Letter proportions read from the glyph outlines themselves, not from the font's metric tables,
/// which some fonts fill wrongly (DIN Alternate reports an x-height of 0.72 em). Lengths are in em.
/// Any value the font cannot give (a missing glyph, a symbol font) is nil and is left out of comparisons.
struct OutlineShape: Codable, Sendable, Hashable {
    /// Median top of x, z, v and w.
    var xHeight: Double?
    /// Median top of H, E, I and T against the x-height.
    var capRatio: Double?
    /// Median top of b, d, h, k and l above the x-height, against the x-height.
    var ascender: Double?
    /// Median depth of p and q below the baseline, against the x-height.
    var descender: Double?
    /// Width against height of o: about 0.9 for a geometric round o, less for a narrow one.
    var roundness: Double?
    /// Opening of c and e on their right side against their height: wide in humanist designs, narrow in grotesques.
    var aperture: Double?
    /// 1 for a double-storey a, 0 for a single-storey one.
    var aStorey: Double?
    /// 1 for a binocular g, 0 for a single-storey one.
    var gStorey: Double?

    static func measure(_ source: CTFont) -> OutlineShape {
        let font = CTFontCreateCopyWithAttributes(source, 1000, nil, nil)
        var shape = OutlineShape()
        let x = median(bounds(font, "xzvw").map(\.maxY))
        guard let x, x > 150 else { return shape }
        shape.xHeight = x / 1000
        shape.capRatio = median(bounds(font, "HEIT").map(\.maxY)).map { $0 / x }
        shape.ascender = median(bounds(font, "bdhkl").map(\.maxY)).map { ($0 - x) / x }
        shape.descender = median(bounds(font, "pq").map(\.minY)).map { -$0 / x }
        if let o = bounds(font, "o").first, o.height > 0 { shape.roundness = o.width / o.height }
        let openings = ["c", "e"].compactMap { aperture(font, $0) }
        if !openings.isEmpty { shape.aperture = openings.reduce(0, +) / Double(openings.count) }
        shape.aStorey = runs(font, "a").map { $0 >= 3 ? 1 : 0 }
        shape.gStorey = runs(font, "g").map { $0 >= 4 ? 1 : 0 }
        return shape
    }

    // MARK: Reading glyphs

    private static func glyph(_ font: CTFont, _ character: Character) -> CGGlyph? {
        var units = Array(String(character).utf16)
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        guard units.count == 1, CTFontGetGlyphsForCharacters(font, &units, &glyphs, 1), glyphs[0] != 0 else { return nil }
        return glyphs[0]
    }

    /// Tight outline bounds of each letter the font has; a letter with no outline (an empty glyph) is skipped.
    private static func bounds(_ font: CTFont, _ letters: String) -> [CGRect] {
        letters.compactMap { letter in
            guard let glyph = glyph(font, letter), let path = CTFontCreatePathForGlyph(font, glyph, nil) else { return nil }
            let box = path.boundingBoxOfPath
            return box.isEmpty ? nil : box
        }
    }

    private static func median(_ values: [CGFloat]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        return Double(sorted[sorted.count / 2])
    }

    /// The letter drawn white on black into a bitmap 64 px tall, cropped to its outline. Rows run top to bottom.
    private static func bitmap(_ font: CTFont, _ letter: Character) -> (width: Int, height: Int, ink: [Bool])? {
        guard let glyph = glyph(font, letter), let path = CTFontCreatePathForGlyph(font, glyph, nil) else { return nil }
        let box = path.boundingBoxOfPath
        guard box.height > 0, box.width > 0 else { return nil }
        let scale = 64 / box.height
        let pixelsWide = (box.width * scale).rounded(.up)
        guard pixelsWide.isFinite, (0...4094).contains(pixelsWide) else { return nil }
        let width = max(4, Int(pixelsWide) + 2), height = 66
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        context.setFillColor(gray: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(gray: 1, alpha: 1)
        context.translateBy(x: 1, y: 1)
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -box.minX, y: -box.minY)
        context.addPath(path)
        context.fillPath()
        guard let data = context.data else { return nil }
        let pixels = data.bindMemory(to: UInt8.self, capacity: width * height)
        // CGContext memory starts at the top row.
        let ink = (0 ..< width * height).map { pixels[$0] > 127 }
        return (width, height, ink)
    }

    /// The widest vertical gap between ink in the right fifth of c or e, against the letter's height.
    private static func aperture(_ font: CTFont, _ letter: Character) -> Double? {
        guard let map = bitmap(font, letter) else { return nil }
        var widest = 0
        for column in Int(Double(map.width) * 0.78) ..< max(Int(Double(map.width) * 0.78) + 1, map.width - 1) {
            var gap = 0, seenInk = false
            for row in 0 ..< map.height {
                if map.ink[row * map.width + column] {
                    if seenInk { widest = max(widest, gap) }
                    seenInk = true
                    gap = 0
                } else if seenInk {
                    gap += 1
                }
            }
        }
        return Double(widest) / 64
    }

    /// Separate stretches of ink met going down the middle of the letter: three for a double-storey a,
    /// two for a single-storey one; four or more for a binocular g.
    private static func runs(_ font: CTFont, _ letter: Character) -> Int? {
        guard let map = bitmap(font, letter) else { return nil }
        var best = 0
        // A few columns around the middle, so one thin hairline missed by the raster does not decide.
        for column in [0.42, 0.5, 0.58].map({ Int(Double(map.width) * $0) }) {
            var count = 0, inside = false
            for row in 0 ..< map.height {
                let ink = map.ink[row * map.width + column]
                if ink && !inside { count += 1 }
                inside = ink
            }
            best = max(best, count)
        }
        return best
    }
}
