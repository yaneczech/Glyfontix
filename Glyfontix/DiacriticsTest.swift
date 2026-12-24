import CoreGraphics
import CoreText
import Foundation

/// Measures how a font handles accented letters: where the marks sit, how big they are and what they hit in real words.
/// The findings are places to look at, not a verdict: an unusual accent may be on purpose.
/// Outlines are read at 1000 units to the em, so every distance is in thousandths of the type size.
struct DiacriticsTest: Sendable {
    /// Letters come from the app's own language data; the words hold the neighbours that collide most often.
    struct Language: Sendable, Identifiable {
        let code: String, iso: String, sample: String, words: String, kerning: [String]
        var id: String { code }
    }

    static let languages = [
        Language(code: "cs", iso: "ces", sample: "Příliš žluťoučký kůň", words: "fiala Vlaďka taťkou zveď Vlaďkou Ďábel ďolíku míře loďka baťka šťáva ťal žeď! choť! leť? zeď“ síť) hoďme Tři Věž Těšín Ďábel Řím díl", kerning: ["Tá", "Tě", "Tř", "Vá", "Vě", "Pá", "Tý"]),
        Language(code: "sk", iso: "slk", sample: "Kŕdeľ šťastných ďatľov", words: "fialka fľašky ľahký soľ! chuť! ďalší veľký vŕba stĺp kôň Ľudmila päť? buď“ voľba mäkčeň CHVÁĽTE ĽVOV", kerning: ["Tá", "Tŕ", "Vä", "Vá", "Pá", "Tý"]),
        Language(code: "pl", iso: "pol", sample: "Zażółć gęślą jaźń", words: "firma fjord łódź część mógł żółć będą ją! sięgnął ąę źdźbło Łódź Tę żółty żółw pełny Płock", kerning: ["Tę", "Tą", "Wą", "Tó", "Pó"]),
        Language(code: "hu", iso: "hun", sample: "Árvíztűrő tükörfúrógép", words: "fiú fűtő őrült hívő tűlő ídő kőfű Tőke Vő", kerning: ["Tő", "Té", "Vé", "Vá", "Vö"]),
        Language(code: "ro", iso: "ron", sample: "Știință și țărână", words: "știință îți sfînt țări încă Țară Vîlcea fânț", kerning: ["Tă", "Tâ", "Vă", "Vâ", "Pă"]),
        Language(code: "tr", iso: "tur", sample: "Pijamalı hasta yağız şoföre", words: "fikir fırın dağ İğne ışık çiğ şifa Tür Vö", kerning: ["Tü", "Tö", "Vö", "Yü", "Yö"]),
        Language(code: "de", iso: "deu", sample: "Zwölf Boxkämpfer jagen Größe", words: "finden fähig für Föhn Größe fü Tür Väter Öfter", kerning: ["Tü", "Tö", "Vä", "Vö", "Wä"]),
        Language(code: "fr", iso: "fra", sample: "Dès Noël où un zéphyr haï", words: "fille naïf fît île fête flûte maïs œuf Tête Évêque", kerning: ["Té", "Tê", "Vé", "Pâ", "Pé"]),
        Language(code: "es", iso: "spa", sample: "El pingüino Wenceslao hizo", words: "fí día allí título fútbol niño río lí Tú", kerning: ["Té", "Tú", "Vé", "Pá"]),
        Language(code: "sv", iso: "swe", sample: "Flygande bäckasiner söka hwila", words: "fin fjäll få fåtölj fält för kål Tåg Våt", kerning: ["Tå", "Tä", "Tö", "Vå", "Vä"]),
        Language(code: "lv", iso: "lav", sample: "Glāžšķūņa rūķīši", words: "ģimene ķīlis ļoti tēvs fī Tīģeris šķīvis lī", kerning: ["Tā", "Tē", "Vā", "Vē", "Pā"]),
        Language(code: "lt", iso: "lit", sample: "Įlinkdama fechtuotojo špaga", words: "įkišk fį žąsis jį ūkis šių Tė jėgą", kerning: ["Tė", "Tą", "Vė", "Vą"]),
        Language(code: "hr", iso: "hrv", sample: "Gojazni đačić s biciklom", words: "film đak kišu tuđ što žlič ćud Tčk", kerning: ["Tč", "Tć"]),
        Language(code: "vi", iso: "vie", sample: "Tiếng Việt đẹp: ước gì ngữ", words: "người được ước mười những trường ngừng lưới Tiếng Việt thời lì kỳ Từ Tổ Vẫn bơi rượu ưỡn cửa! ở? tờ) kỹ lĩnh tỉnh", kerning: ["Tạ", "Tế", "Tổ", "Tờ", "Từ", "Và", "Về", "Vẫ"]),
    ]

    struct Placed { let path: CGPath, x: CGFloat, advance: CGFloat }

    /// Glyphs of a string as the font sets it in a language, kerning included. Nil when another font has to help.
    static func glyphs(_ text: String, _ font: CTFont, _ language: String = "en") -> [Placed]? {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            .init(kCTFontAttributeName as String): font, .init(kCTLanguageAttributeName as String): language]))
        var placed: [Placed] = []
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            guard let used = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String],
                  CTFontCopyPostScriptName(used as! CTFont) == CTFontCopyPostScriptName(font) else { return nil }
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count), points = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs); CTRunGetPositions(run, CFRange(), &points)
            for (glyph, point) in zip(glyphs, points) {
                guard glyph != 0 else { return nil }
                var one = glyph, size = CGSize.zero
                CTFontGetAdvancesForGlyphs(font, .horizontal, &one, &size, 1)
                var move = CGAffineTransform(translationX: point.x, y: point.y)
                placed.append(Placed(path: CTFontCreatePathForGlyph(font, glyph, &move) ?? CGMutablePath(), x: point.x, advance: size.width))
            }
        }
        return placed
    }

    static func parts(_ path: CGPath) -> [CGPath] { path.componentsSeparated(using: .winding).filter { $0.boundingBoxOfPath.width > 4 && $0.boundingBoxOfPath.height > 4 } }

    /// Outline as closed polygons.
    static func polygons(_ path: CGPath) -> [[CGPoint]] {
        var all: [[CGPoint]] = [], current: [CGPoint] = []
        path.applyWithBlock { element in
            let e = element.pointee, p = e.points
            func curve(_ point: (CGFloat) -> CGPoint) { for i in 1...8 { current.append(point(CGFloat(i) / 8)) } }
            switch e.type {
            case .moveToPoint: if current.count > 2 { all.append(current) }; current = [p[0]]
            case .addLineToPoint: current.append(p[0])
            case .addQuadCurveToPoint:
                guard let a = current.last else { return }; let b = p[0], c = p[1]
                curve { (t: CGFloat) -> CGPoint in
                    let u: CGFloat = 1 - t
                    let i: CGFloat = u * u, j: CGFloat = 2 * u * t, k: CGFloat = t * t
                    let x: CGFloat = i * a.x + j * b.x + k * c.x
                    let y: CGFloat = i * a.y + j * b.y + k * c.y
                    return CGPoint(x: x, y: y)
                }
            case .addCurveToPoint:
                guard let a = current.last else { return }; let b = p[0], c = p[1], d = p[2]
                curve { (t: CGFloat) -> CGPoint in
                    let u: CGFloat = 1 - t
                    let i: CGFloat = u * u * u, j: CGFloat = 3 * u * u * t
                    let k: CGFloat = 3 * u * t * t, l: CGFloat = t * t * t
                    let x1: CGFloat = i * a.x + j * b.x, x2: CGFloat = k * c.x + l * d.x
                    let y1: CGFloat = i * a.y + j * b.y, y2: CGFloat = k * c.y + l * d.y
                    return CGPoint(x: x1 + x2, y: y1 + y2)
                }
            default: break
            }
        }
        if current.count > 2 { all.append(current) }
        return all
    }

    /// The middle of the ink: where the shape balances, which the middle of its box is not for c, e or r.
    static func balance(_ path: CGPath) -> CGPoint? {
        var area: CGFloat = 0, x: CGFloat = 0, y: CGFloat = 0
        for polygon in polygons(path) {
            for (a, b) in zip(polygon, polygon.dropFirst() + [polygon[0]]) {
                let cross = a.x * b.y - b.x * a.y
                area += cross; x += (a.x + b.x) * cross; y += (a.y + b.y) * cross
            }
        }
        return abs(area) > 1 ? CGPoint(x: x / area / 3, y: y / area / 3) : nil
    }
    /// The part of a shape between two heights, given as shares of its own height.
    static func band(_ path: CGPath, _ low: CGFloat, _ high: CGFloat) -> CGPath {
        let box = path.boundingBoxOfPath
        return path.intersection(CGPath(rect: CGRect(x: box.minX - 10, y: box.minY + box.height * low, width: box.width + 20, height: box.height * (high - low)), transform: nil), using: .winding)
    }
    /// Ways to guess the optical middle of a letter, compared by Tools/Prototypes/diacritics.swift --calibrate. Each is moved along the slant to height zero.
    static func axes(_ path: CGPath, slant: CGFloat, below: Bool = false) -> [CGFloat] {
        let box = path.boundingBoxOfPath
        func flat(_ point: CGPoint?) -> CGFloat { (point?.x ?? box.midX) - slant * (point?.y ?? box.midY) }
        let middle = box.midX - slant * box.midY, ink = flat(balance(path)), half = flat(balance(below ? band(path, 0, 0.5) : band(path, 0.5, 1)))
        let edge = flat(balance(below ? band(path, 0, 0.2) : band(path, 0.8, 1)))
        return [middle, ink, half, edge, (middle + ink) / 2, (middle + half) / 2]
    }

    /// Average thickness of a stroke: twice the area over the outline's length.
    static func stroke(_ path: CGPath) -> CGFloat {
        var area: CGFloat = 0, length: CGFloat = 0
        for polygon in polygons(path) {
            for (a, b) in zip(polygon, polygon.dropFirst() + [polygon[0]]) { area += a.x * b.y - b.x * a.y; length += hypot(b.x - a.x, b.y - a.y) }
        }
        return length > 0 ? abs(area) / length : 0
    }

    static func area(_ path: CGPath) -> CGFloat {
        abs(polygons(path).reduce(0) { total, polygon in total + zip(polygon, polygon.dropFirst() + [polygon[0]]).reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y } }) / 2
    }
    /// How much of two shapes is common when one is laid over the other: 1 is the same shape in the same size.
    static func overlap(_ a: CGPath, _ b: CGPath) -> CGFloat {
        let from = b.boundingBoxOfPath, to = a.boundingBoxOfPath
        var move = CGAffineTransform(translationX: to.midX - from.midX, y: to.midY - from.midY)
        guard let laid = b.copy(using: &move) else { return 0 }
        let union = area(a.union(laid, using: .winding))
        return union > 0 ? area(a.intersection(laid, using: .winding)) / union : 0
    }
    /// Text of 10 points on a Retina display: 20 pixels to the em. Returns how dark every pixel is.
    static func pixels(_ glyphs: [Placed]) -> [CGFloat] {
        let side = 64
        var data = [UInt8](repeating: 0, count: side * side)
        data.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0) else { return }
            context.translateBy(x: 12, y: 20); context.scaleBy(x: 0.02, y: 0.02)
            context.setFillColor(gray: 1, alpha: 1)
            for glyph in glyphs { context.addPath(glyph.path); context.fillPath() }
        }
        return data.map { CGFloat($0) / 255 }
    }
    /// Pixels' worth of ink by which two settings differ in small text.
    static func smallDifference(_ a: [Placed], _ b: [Placed]) -> CGFloat { zip(pixels(a), pixels(b)).reduce(0) { $0 + abs($1.0 - $1.1) } }

    /// Letters of a language that only their marks tell apart.
    static let twins: [String: [String]] = [
        "cs": ["úů", "uú", "uů", "eě", "cč", "rř"], "sk": ["oô", "aä", "cč"], "pl": ["źż", "zż", "oó", "ŹŻ"], "hu": ["öő", "üű", "ÖŐ", "óö"], "ro": ["ăâ", "aă", "sș"],
        "tr": ["ıi", "gğ", "oö", "sş"], "de": ["oö", "uü", "aä"], "fr": ["éè", "éê", "èê", "cç"], "es": ["nñ", "ií"], "sv": ["åä", "aå"],
        "lv": ["aā", "sš"], "lt": ["eė", "eę", "uų"], "hr": ["čć", "dđ"], "vi": ["ảã", "áả", "ẩẫ", "ấẩ", "ăâ", "oơ", "ơở", "ấầ", "aạ"]]

    // Combining marks by what is expected of them.
    static let marksAbove: [Unicode.Scalar: Int] = ["\u{300}": 1, "\u{301}": 1, "\u{302}": 1, "\u{303}": 1, "\u{304}": 1, "\u{306}": 1, "\u{307}": 1, "\u{308}": 2, "\u{309}": 1, "\u{30A}": 1, "\u{30B}": 2, "\u{30C}": 1]
    static let marksBelow: [Unicode.Scalar: Int] = ["\u{323}": 1, "\u{326}": 1]
    /// Usually grown into the letter: cedilla, ogonek and horn.
    static let attached: Set<Unicode.Scalar> = ["\u{327}", "\u{328}", "\u{31B}"]
    /// Marks with an axis of their own; an acute or a grave leans, so its middle says little.
    static let centred: Set<Unicode.Scalar> = ["\u{302}", "\u{303}", "\u{304}", "\u{306}", "\u{307}", "\u{308}", "\u{30A}", "\u{30C}"]

    static func marks(_ character: Character) -> (base: Character, marks: [Unicode.Scalar])? {
        let all = Array(String(character).decomposedStringWithCanonicalMapping.unicodeScalars)
        guard all.count > 1 else { return nil }
        return (Character(all[0]), Array(all.dropFirst()))
    }
    /// The words without marks, the dots of i and j included, to tell a colliding mark from letters that join anyway.
    static func undotted(_ text: String, _ font: CTFont) -> String { glyphs("ı", font) == nil ? text : text.replacingOccurrences(of: "i", with: "ı") }
    static func plain(_ text: String) -> String { String(text.map { marks($0)?.base ?? ["đ": "d", "ł": "l", "Đ": "D", "Ł": "L"][$0] ?? $0 }) }

    /// One accented letter taken apart. `upper` and `lower` are the shapes clear of the letter, nearest first.
    struct Letter {
        let character: Character, base: Character, marks: [Unicode.Scalar]
        let body: CGRect, upper: [CGPath], lower: [CGPath]
        /// The letter itself without its marks, in its place in this glyph.
        let shape: CGPath
        /// Separate shapes found and expected beyond the letter itself.
        let found: Int, expected: Int
        /// Where the marks above and below sit against every guess of the letter's optical middle.
        func sides(slant: CGFloat) -> [(key: String, below: Bool, offsets: [CGFloat])] {
            [(upper, false), (lower, true)].compactMap { shapes, below in
                guard !shapes.isEmpty else { return nil }
                // Of two marks above only the one next to the letter keeps its axis; the tone may stand on it or beside it.
                let joined = CGMutablePath(); (tone != nil && !below ? [shapes[0]] : shapes).forEach { joined.addPath($0) }
                guard let middle = balance(joined) else { return nil }
                // A horn moves the tone, so it is a part of the key.
                let kind = String(String.UnicodeScalarView(marks.filter { (below ? marksBelow : marksAbove)[$0] != nil || (!below && $0 == "\u{31B}") }.sorted { $0.value < $1.value }))
                guard !kind.isEmpty else { return nil }
                return (String(base) + kind + (below ? "_" : ""), below, axes(shape, slant: slant, below: below).map { middle.x - slant * middle.y - $0 })
            }
        }
        /// The second mark above a Vietnamese vowel: ấ, ề, ổ, ẵ.
        var tone: Unicode.Scalar? {
            let high = marks.filter { marksAbove[$0] != nil }
            return high.count == 2 && upper.count == 2 ? high[1] : nil
        }
        /// An ogonek apart from its letter. One that only meets it edge to edge is joined, so a hair of space does not count.
        var looseOgonek: Bool {
            guard found > 0 else { return false }
            var raised = CGAffineTransform(translationX: 0, y: 3)
            return !lower.contains { $0.copy(using: &raised)?.intersects(shape, using: .winding) ?? false }
        }
        var upperBox: CGRect { upper.reduce(CGRect.null) { $0.union($1.boundingBoxOfPath) } }
    }

    static func take(_ character: Character, _ font: CTFont, _ language: String) -> Letter? {
        if character == "i" || character == "j" {
            // The dot is a mark like any other: the letter is what stands under it.
            guard let glyph = glyphs(String(character), font, language), glyph.count == 1 else { return nil }
            let all = parts(glyph[0].path).sorted { $0.boundingBoxOfPath.midY < $1.boundingBoxOfPath.midY }
            guard let stem = all.first else { return nil }
            return Letter(character: character, base: character == "i" ? "ı" : "ȷ", marks: ["\u{307}"], body: stem.boundingBoxOfPath, upper: Array(all.dropFirst()), lower: [], shape: stem,
                          found: all.count - 1, expected: 1)
        }
        guard let split = marks(character), let glyph = glyphs(String(character), font, language), glyph.count == 1 else { return nil }
        let hasUpper = split.marks.contains { marksAbove[$0] != nil }
        // An accent above takes the place of the dot.
        let base: Character = split.base == "i" && hasUpper ? "ı" : split.base
        guard let bare = glyphs(String(base), font, language) ?? glyphs(String(split.base), font, language), bare.count == 1, !bare[0].path.isEmpty else { return nil }
        let letter = bare[0].path.boundingBoxOfPath, all = parts(glyph[0].path)
        guard let main = all.max(by: { $0.boundingBoxOfPath.width * $0.boundingBoxOfPath.height < $1.boundingBoxOfPath.width * $1.boundingBoxOfPath.height }) else { return nil }
        let edge = letter.minY + letter.height * 0.55
        let rest = all.filter { $0 != main }
        let upper = rest.filter { $0.boundingBoxOfPath.midY > max(edge, letter.maxY - letter.height * ("dtlL".contains(split.base) ? 0.45 : 0.25)) }.sorted { $0.boundingBoxOfPath.minY < $1.boundingBoxOfPath.minY }
        let lower = rest.filter { $0.boundingBoxOfPath.midY < letter.minY + letter.height * 0.1 }.sorted { $0.boundingBoxOfPath.maxY > $1.boundingBoxOfPath.maxY }
        // The letter's own place in this glyph: its width without grown-in marks, its height from the plain letter.
        let own = split.marks.contains(where: attached.contains) ? letter : main.boundingBoxOfPath
        return Letter(character: character, base: split.base, marks: split.marks, body: CGRect(x: own.minX, y: letter.minY, width: own.width, height: letter.height),
                      upper: upper, lower: lower, shape: split.marks.contains(where: attached.contains) ? bare[0].path : main, found: all.count - parts(bare[0].path).count,
                      expected: split.marks.reduce(0) { $0 + (marksAbove[$1] ?? marksBelow[$1] ?? 0) })
    }

    /// What is usual for a letter with a mark: the guess of the middle its designers follow, the usual offset and the spread.
    struct Norm: Decodable, Sendable { let axis: Int, offset: Double, spread: Double }

    enum Level: Int, CaseIterable, Sendable { case fault, check, note }

    /// Everything the test can say, in the order it is shown within a level.
    enum Kind: String, CaseIterable, Sendable {
        case joined, plainCaron, capitalCaron, cedilla, looseOgonek, ligature, overlap
        case caronHole, caronTight, caronLevel, caronSmall, caronLarge, caronWeight, caronUneven, caronAsApostrophe
        case collision, offCentre, offCentreBelow, unevenHeight, wanderingTone, unevenHorns, stackedJoined, barOff, blurred, lightAccent, heavyAccent, lostKerning
        case touch, apostropheShape, lightDot, longHorn, largeDotBelow, nearDotBelow, unevenAcute, overhang, tallCapitals
        case smallAccents, nearAccents, farAccents, ogonekOut, ogonekShort, dotLevel

        /// How much it matters in a running text. Collisions are judged by their depth instead, see `Finding.level`.
        var level: Level {
            switch self {
            case .joined, .plainCaron, .capitalCaron, .cedilla, .looseOgonek, .ligature, .overlap: .fault
            case .caronTight, .caronLevel, .caronSmall, .caronLarge, .caronWeight, .caronUneven, .lostKerning,
                 .touch, .apostropheShape, .lightDot, .longHorn, .largeDotBelow, .nearDotBelow, .unevenAcute, .overhang, .tallCapitals,
                 .smallAccents, .nearAccents, .farAccents, .ogonekOut, .ogonekShort, .dotLevel: .note
            default: .check
            }
        }

        var title: String {
            switch self {
            case .joined: String(localized: "Akcent splývá s písmenem", comment: "Diacritics test finding: an accent grows into its letter")
            case .plainCaron: String(localized: "Obyčejný háček u ď, ť, ľ", comment: "Diacritics test finding: ď, ť, ľ carry the caron on top instead of beside the stem")
            case .capitalCaron: String(localized: "Svislý háček u Ď, Ť", comment: "Diacritics test finding: the capitals Ď, Ť carry the upright caron of ď, ť beside the letter instead of the ordinary caron on top")
            case .cedilla: String(localized: "Cedilla místo čárky", comment: "Diacritics test finding: Romanian ș ț drawn with a cedilla")
            case .looseOgonek: String(localized: "Odtržený ocásek", comment: "Diacritics test finding: the ogonek of ą ę is not joined to the letter")
            case .ligature: String(localized: "Slitek bere tečku", comment: "Diacritics test finding: the fi ligature drops the dot of i in Turkish")
            case .overlap: String(localized: "Akcent zajíždí do vedlejšího znaku", comment: "Diacritics test finding: an accent deeply overlaps the next character")
            case .caronHole: String(localized: "Díra za háčkem", comment: "Diacritics test finding: too much space after ď, ť, ľ")
            case .caronTight: String(localized: "Těsno mezi háčkem a dotahem", comment: "Diacritics test finding: the caron of ď ť ľ nearly touches the ascender of the next letter")
            case .caronLevel: String(localized: "Háček mimo výšku dotahu", comment: "Diacritics test finding: the caron of ď or ľ is not level with the ascender")
            case .caronSmall: String(localized: "Malý háček", comment: "Diacritics test finding: the caron of ď ť ľ is too small")
            case .caronLarge: String(localized: "Velký háček", comment: "Diacritics test finding: the caron of ď ť ľ is too large")
            case .caronWeight: String(localized: "Jiná síla háčku", comment: "Diacritics test finding: the caron of ď ť ľ is lighter or heavier than the caron of č")
            case .caronUneven: String(localized: "Nestejné háčky", comment: "Diacritics test finding: the carons of ď, ť and ľ differ in size or height")
            case .caronAsApostrophe: String(localized: "Háček k nerozeznání od apostrofu", comment: "Diacritics test finding: in small text ď looks like d and an apostrophe")
            case .collision: String(localized: "Srážka v textu", comment: "Diacritics test finding: an accent collides with the next character")
            case .offCentre: String(localized: "Akcent mimo optický střed", comment: "Diacritics test finding: an accent is not over the optical middle of its letter")
            case .offCentreBelow: String(localized: "Znaménko dole mimo střed", comment: "Diacritics test finding: a mark below is not under the middle of its letter")
            case .unevenHeight: String(localized: "Různá výška akcentů", comment: "Diacritics test finding: one accent stands at different distances from different letters")
            case .wanderingTone: String(localized: "Tón kolísá", comment: "Diacritics test finding: a Vietnamese tone mark stands elsewhere on each letter")
            case .unevenHorns: String(localized: "Nestejné rohy", comment: "Diacritics test finding: the horns of Vietnamese ơ and ư differ in height")
            case .stackedJoined: String(localized: "Slepené dvojité akcenty", comment: "Diacritics test finding: two stacked accents run together")
            case .barOff: String(localized: "Příčka Đ mimo střed", comment: "Diacritics test finding: the bar of Đ is not in the middle")
            case .blurred: String(localized: "Splývá v malé velikosti", comment: "Diacritics test finding: accented letters look alike in small text")
            case .lightAccent: String(localized: "Slabý akcent", comment: "Diacritics test finding: an accent is too light")
            case .heavyAccent: String(localized: "Těžký akcent", comment: "Diacritics test finding: an accent is too heavy")
            case .lostKerning: String(localized: "Chybí kerning", comment: "Diacritics test finding: pairs with accents are not kerned like those without")
            case .touch: String(localized: "Lehký dotyk", comment: "Diacritics test finding: an accent just touches the next character")
            case .apostropheShape: String(localized: "Háček má tvar apostrofu", comment: "Diacritics test finding: the caron of ď ť ľ is the apostrophe reused")
            case .lightDot: String(localized: "Slabá tečka", comment: "Diacritics test finding: the dot of i is thinner than the stem")
            case .longHorn: String(localized: "Dlouhý roh", comment: "Diacritics test finding: the horn of Vietnamese Ư tears a gap before the next letter")
            case .largeDotBelow: String(localized: "Velká tečka dole", comment: "Diacritics test finding: the dot below is larger than the full stop")
            case .nearDotBelow: String(localized: "Tečka dole nalepená", comment: "Diacritics test finding: the dot below nearly touches the letter")
            case .unevenAcute: String(localized: "Nesouměrné čárky", comment: "Diacritics test finding: acute and grave are not mirror images")
            case .overhang: String(localized: "Akcent přečnívá", comment: "Diacritics test finding: an accent reaches past the side of its letter")
            case .tallCapitals: String(localized: "Verzálky přesahují řádek", comment: "Diacritics test finding: accented capitals are taller than the line height the font reports")
            case .smallAccents: String(localized: "Nízké akcenty", comment: "Diacritics test finding: all accents are small against the letters")
            case .nearAccents: String(localized: "Akcenty těsně nad písmenem", comment: "Diacritics test finding: accents stand very close to the letters")
            case .farAccents: String(localized: "Akcenty daleko od písmene", comment: "Diacritics test finding: accents stand far above the letters")
            case .ogonekOut: String(localized: "Ocásek přesahuje písmeno", comment: "Diacritics test finding: the ogonek reaches past the right edge of its letter")
            case .ogonekShort: String(localized: "Krátký ocásek", comment: "Diacritics test finding: the ogonek ends well above the descender line")
            case .dotLevel: String(localized: "Přehláska jinde než tečka", comment: "Diacritics test finding: the two dots of ä ö ü stand at another height than the dot of i")
            }
        }
    }

    /// One kind of finding with everything it concerns.
    struct Finding: Identifiable, Sendable {
        let kind: Kind
        var note: String
        /// Short text that shows it, and the parts of that text to point out.
        var specimen: String
        var marked: [String]
        /// Real words with the same letters, for the sample text.
        var preview: String
        /// The kind's own level, or for collisions one by how much ink they share.
        var level: Level
        var id: Kind { kind }
    }

    struct Report: Sendable {
        /// False when the font lacks letters of the language: then there is nothing to measure.
        let supported: Bool
        var findings: [Finding] = []
        /// Where Vietnamese tones stand against the circumflex. All the ways are right.
        var stacking: String?
    }

    private let norms: [String: Norm]
    private let alphabets: [String: [Character]]

    init?(norms: Data, languages: Data) {
        struct Alphabet: Decodable { let id: String, orthographies: [[String]] }
        guard let norms = try? JSONDecoder().decode([String: Norm].self, from: norms), let all = try? JSONDecoder().decode([Alphabet].self, from: languages) else { return nil }
        self.norms = norms
        var letters: [String: [Character]] = [:]
        for language in Self.languages {
            letters[language.code] = all.first { $0.id == language.iso }?.orthographies.first?.filter { $0.count == 1 }.map { Character($0) }
        }
        alphabets = letters
    }

    static let shared: DiacriticsTest? = {
        guard let norms = Bundle.main.url(forResource: "DiacriticsNorms", withExtension: "json"), let languages = Bundle.main.url(forResource: "LatinLanguages", withExtension: "json"),
              let a = try? Data(contentsOf: norms), let b = try? Data(contentsOf: languages) else { return nil }
        return DiacriticsTest(norms: a, languages: b)
    }()

    private static let besideStem: Set<Character> = ["ď", "ť", "ľ", "Ľ"]

    /// The font at 1000 units, with its design for text: Core Text would pick the display cut for so large a size.
    static func measuring(_ font: CTFont) -> CTFont {
        let descriptor = CTFontDescriptorCreateWithAttributes([kCTFontOpticalSizeAttribute: "none"] as CFDictionary)
        return CTFontCreateCopyWithAttributes(font, 1000, nil, descriptor)
    }

    private static func listed(_ letters: some Sequence<Character>) -> String { letters.map(String.init).joined(separator: ", ") }

    func measure(_ source: CTFont, language code: String) -> Report {
        guard let language = Self.languages.first(where: { $0.code == code }), let alphabet = alphabets[code] else { return Report(supported: false) }
        let font = Self.measuring(source)
        func set(_ text: String) -> [Placed]? { Self.glyphs(text, font, code) }
        func box(_ text: String) -> CGRect? { set(text)?.first?.path.boundingBoxOfPath }
        let slant = tan(-CTFontGetSlantAngle(font) * .pi / 180)
        let characters = CTFontCopyCharacterSet(font) as CharacterSet
        guard alphabet.allSatisfy({ $0.unicodeScalars.allSatisfy(characters.contains) }), !placeholder(alphabet, set) else { return Report(supported: false) }

        var report = Report(supported: true)
        let vocabulary = (language.words + " " + language.sample).split(separator: " ").map(String.init)
        /// Real words that hold any of the letters or pairs.
        func words(_ parts: [String]) -> String {
            var picked: [String] = []
            for part in parts { if let word = vocabulary.first(where: { $0.contains(part) }), !picked.contains(word) { picked.append(word) } }
            return picked.isEmpty ? parts.joined(separator: " ") : picked.prefix(5).joined(separator: " ")
        }
        func add(_ kind: Kind, _ note: String, _ specimen: String, marked: [String] = [], preview: String? = nil) {
            if let known = report.findings.firstIndex(where: { $0.kind == kind }) {
                report.findings[known].note += " " + note
                report.findings[known].specimen += " " + specimen
                report.findings[known].marked += marked
                let more = preview ?? words(marked)
                if !report.findings[known].preview.contains(more) { report.findings[known].preview += " " + more }
            } else { report.findings.append(Finding(kind: kind, note: note, specimen: specimen, marked: marked, preview: preview ?? words(marked.isEmpty ? specimen.map(String.init) : marked), level: kind.level)) }
        }

        /// Capitals in place of small letters: ď is then drawn as Ď, with its caron on top.
        let small = box("x")?.height ?? 0, onlyCapitals = small > min(box("H")?.height ?? 0, box("d")?.height ?? 0) * 0.9
        let letters = alphabet.compactMap { Self.take($0, font, code) }
        func letter(_ character: Character) -> Letter? { letters.first { $0.character == character } }

        // 1. Accents apart from the letter and from each other.
        var stuck: [Character] = [], glued: [Character] = []
        // Without dots on both i and j the face has none by design.
        let dotless = letters.filter { "ij".contains($0.character) && $0.found == 0 }.count == 2
        // The ring of Å grows into the letter by tradition.
        for letter in letters where letter.found < letter.expected && !(letter.base == "A" && letter.marks.first == "\u{30A}") && !(dotless && "ıȷ".contains(letter.base)) && !letter.marks.contains("\u{326}") {
            if letter.marks.filter({ Self.marksAbove[$0] != nil }).count > 1 { glued.append(letter.character) } else { stuck.append(letter.character) }
        }
        // A script or a very heavy face that joins most of its accents does so on purpose.
        if stuck.count * 2 <= letters.filter({ $0.expected > 0 && $0.marks.count == 1 }).count {
            if !stuck.isEmpty { add(.joined, String(localized: "Akcent se dotýká písmene u: \(Self.listed(stuck)).", comment: "Diacritics test note. %@ is a list of letters"), String(stuck.prefix(8))) }
            if !glued.isEmpty { add(.stackedJoined, String(localized: "Dva akcenty nad sebou splývají u: \(Self.listed(glued)).", comment: "Diacritics test note. %@ is a list of letters"), String(glued.prefix(8))) }
        }

        // 2. The caron of ď, ť and ľ stands beside the stem.
        let ordinary = letters.filter {
            guard Self.besideStem.contains($0.character), !(onlyCapitals && "ďť".contains($0.character)), $0.upper.count == 1 else { return false }
            let caron = $0.upper[0].boundingBoxOfPath
            return (caron.width - slant * caron.height) / caron.height > 1.1 && caron.midX < $0.body.maxX
        }.map(\.character)
        if !ordinary.isEmpty { add(.plainCaron, String(localized: "Háček leží nad písmenem místo vedle dříku. Týká se: \(Self.listed(ordinary)).", comment: "Diacritics test note. %@ is a list of letters"), String(ordinary)) }
        // The other way round: capitals have room for the ordinary caron and need it.
        // A slanted face carries it to the right too, so its shape is judged against the caron of Č.
        let usual = letters.first { $0.character == "Č" && $0.upper.count == 1 }.map { $0.upper[0].boundingBoxOfPath }
        let upright = letters.filter {
            guard "ĎŤ".contains($0.character), $0.upper.count == 1, let usual, usual.height > 0 else { return false }
            let caron = $0.upper[0].boundingBoxOfPath
            return caron.midX > $0.body.midX + $0.body.width * 0.3 && caron.width / caron.height < usual.width / usual.height * 0.7
        }.map(\.character)
        if !upright.isEmpty { add(.capitalCaron, String(localized: "Verzálky mají mít obyčejný háček nad písmenem. Týká se: \(Self.listed(upright)).", comment: "Diacritics test note. %@ is a list of letters"), String(upright)) }
        if ["cs", "sk"].contains(code), !onlyCapitals { carons(letters, font, code, slant, set, { add($0, $1, $2, marked: $3, preview: $4) }) }

        // 3. Marks over (or under) the optical middle of the letter, as other fonts place this very mark on this letter.
        var stray: [(character: Character, off: CGFloat, below: Bool)] = []
        for letter in letters where letter.found == letter.expected && !Self.besideStem.contains(letter.character) && !upright.contains(letter.character) {
            for side in letter.sides(slant: slant) where !(side.below && "yY".contains(letter.base)) && letter.base != "L" {
                guard let norm = norms[side.key.precomposedStringWithCanonicalMapping], side.offsets.indices.contains(norm.axis) else { continue }
                let off = side.offsets[norm.axis] - norm.offset
                // The norms come from upright styles; an italic gets twice the room.
                // The Polish kreska is steeper than an acute and stands further right (Twardoch, Gaultney).
                let kreska = code == "pl" && letter.marks == ["\u{301}"] && off > 0
                if abs(off) > max(35, 5 * norm.spread) * (abs(slant) < 0.02 ? 1 : 2) * (kreska ? 2 : 1) { stray.append((letter.character, off, side.below)) }
            }
        }
        for (below, kind) in [(false, Kind.offCentre), (true, .offCentreBelow)] {
            let bad = stray.filter { $0.below == below }.sorted { abs($0.off) > abs($1.off) }
            guard let worst = bad.first else { continue }
            let distance = Int(abs(worst.off))
            add(kind, worst.off < 0
                ? String(localized: "Nejvíc u \(String(worst.character)): proti běžnému usazení o \(distance) ‰ doleva.", comment: "Diacritics test note. %1$@ is a letter, %2$lld thousandths of the type size")
                : String(localized: "Nejvíc u \(String(worst.character)): proti běžnému usazení o \(distance) ‰ doprava.", comment: "Diacritics test note. %1$@ is a letter, %2$lld thousandths of the type size"),
                String(bad.map(\.character).prefix(8)))
        }

        // 4. One mark at one distance from every letter.
        for capital in [false, true] {
            let group = letters.filter { $0.character.isUppercase == capital && !Self.besideStem.contains($0.character) && !"lthdkfb".contains($0.base) && $0.found == $0.expected && !$0.upper.isEmpty }
            for mark in Self.centred.union(["\u{300}", "\u{301}", "\u{309}"]).sorted(by: { $0.value < $1.value }) {
                let gaps = group.filter { $0.marks == [mark] }.map { ($0.character, $0.upperBox.minY - $0.body.maxY) }
                guard gaps.count >= 3, let low = gaps.min(by: { $0.1 < $1.1 }), let high = gaps.max(by: { $0.1 < $1.1 }), high.1 - low.1 > 60 else { continue }
                add(.unevenHeight, String(localized: "\(Self.name(mark)) u \(String(high.0)) je o \(Int(high.1 - low.1)) ‰ dál od písmene než u \(String(low.0)).", comment: "Diacritics test note. %1$@ is a mark such as Caron, %2$@ and %4$@ letters, %3$lld thousandths of the type size"), String([low.0, high.0]))
            }
        }
        if code == "vi" { report.stacking = vietnamese(letters, slant, set, { add($0, $1, $2, marked: $3, preview: $4) }) }

        // 5. Acute and grave mirror each other; neither they nor the circumflex reach past the letter.
        if abs(slant) < 0.02 {
            if let acute = letter("é")?.upper.first?.boundingBoxOfPath, let grave = letter("è")?.upper.first?.boundingBoxOfPath {
                let uneven = max(abs(acute.width - grave.width) / max(acute.width, grave.width), abs(acute.height - grave.height) / max(acute.height, grave.height))
                if uneven > 0.25 { add(.unevenAcute, String(localized: "Čárka a opačná čárka se liší velikostí o \(Int(uneven * 100)) %.", comment: "Diacritics test note: acute and grave accents"), "éè") }
            }
            let out = letters.filter { $0.marks.count == 1 && ["\u{300}", "\u{301}", "\u{302}"].contains($0.marks[0]) && "aeouAEOU".contains($0.base) && !$0.upper.isEmpty && $0.found == $0.expected }
                .map { ($0.character, max($0.upperBox.maxX - $0.body.maxX, $0.body.minX - $0.upperBox.minX)) }.filter { $0.1 > 40 }
            if let worst = out.max(by: { $0.1 < $1.1 }) {
                add(.overhang, String(localized: "Akcent u \(String(worst.0)) sahá \(Int(worst.1)) ‰ vedle písmene.", comment: "Diacritics test note. %1$@ is a letter, %2$lld thousandths of the type size"), String(out.map(\.0).prefix(6)))
            }
        }
        // The bar of Đ crosses the middle of the capital.
        if alphabet.contains("Đ"), !onlyCapitals, abs(slant) < 0.02, let barred = set("Đ")?.first?.path, let bare = set("D")?.first?.path {
            let bar = barred.subtracting(bare, using: .winding).boundingBoxOfPath, whole = bare.boundingBoxOfPath
            let off = (bar.midY - whole.midY) / whole.height
            if bar.width > 20, bar.height > 5, bar.height < whole.height * 0.4, abs(off) > 0.12 {
                add(.barOff, String(localized: "Příčka leží \(Int(abs(off) * 100)) % výšky verzálky od středu.", comment: "Diacritics test note: the bar of Đ"), "Đ")
            }
        }

        // 6. Small text: letters that only a mark tells apart have to differ by enough ink.
        var blurred: [(pair: String, difference: CGFloat)] = []
        for pair in Self.twins[code] ?? [] {
            guard let first = pair.first, let last = pair.last, let a = set(String(first)), let b = set(String(last)), a.count == 1, b.count == 1 else { continue }
            let difference = Self.smallDifference(a, b)
            // Too little ink to see at all, or lost beside the ink of the letter.
            if difference < 1.5 || difference / max(1, Self.pixels(a).reduce(0, +)) < 0.035 { blurred.append((pair, difference)) }
        }
        if !blurred.isEmpty {
            blurred.sort { $0.difference < $1.difference }
            add(.blurred, String(localized: "Při 10 bodech se skoro neliší: \(blurred.map { $0.pair.map(String.init).joined(separator: " × ") }.joined(separator: ", ")).", comment: "Diacritics test note. %@ is a list of letter pairs"), blurred.prefix(4).map(\.pair).joined(separator: " "))
        }

        // 7. Marks below: the comma not a cedilla, the ogonek joined.
        if code == "ro" {
            let fake = letters.filter { $0.marks.contains("\u{326}") && $0.found < 1 }.map(\.character)
            if !fake.isEmpty { add(.cedilla, String(localized: "Rumunština potřebuje čárku pod písmenem, ne přirostlou cedillu.", comment: "Diacritics test note"), String(fake)) }
        }
        let loose = letters.filter { $0.marks == ["\u{328}"] && $0.looseOgonek }.map(\.character)
        if !loose.isEmpty { add(.looseOgonek, String(localized: "Ocásek není spojený s písmenem u: \(Self.listed(loose)).", comment: "Diacritics test note. %@ is a list of letters"), String(loose.prefix(8))) }

        // 8. Weight of the accents against the strokes of the letters.
        if let stem = set("l")?.first?.path, let bowl = set("c")?.first?.path {
            if let dot = letter("i")?.upper.first {
                let ratio = Self.stroke(dot) * 2 / max(1, Self.stroke(stem))
                if ratio < 0.9 { add(.lightDot, String(localized: "Tečka na i má \(Int(ratio * 100)) % tloušťky dříku.", comment: "Diacritics test note"), "ini", preview: vocabulary.prefix(4).joined(separator: " ")) }
            }
            let thin = max(1, min(Self.stroke(stem), Self.stroke(bowl)))
            for mark in ["\u{30C}", "\u{302}", "\u{301}", "\u{303}", "\u{306}"] as [Unicode.Scalar] {
                guard let letter = letters.first(where: { $0.marks == [mark] && $0.upper.count == 1 && $0.character.isLowercase && !Self.besideStem.contains($0.character) }) else { continue }
                let ratio = Self.stroke(letter.upper[0]) / thin
                guard ratio < 0.4 || ratio > 1.35 else { continue }
                add(ratio < 0.4 ? .lightAccent : .heavyAccent, String(localized: "\(Self.name(mark)) má \(Int(ratio * 100)) % síly tahu písmene.", comment: "Diacritics test note. %1$@ is a mark such as Caron"), String([letter.character, letter.base]), marked: [String(letter.character)])
            }
        }

        if small > 0, !onlyCapitals { proportions(letters, font, code, small, slant, box, { add($0, $1, $2, marked: $3, preview: $4) }) }

        for (kind, level) in collisions(vocabulary, font, code, set, { add($0, $1, $2, marked: $3, preview: $4) }) {
            if let index = report.findings.firstIndex(where: { $0.kind == kind }) { report.findings[index].level = level }
        }

        // 10. Kerning carried over to the accented letters.
        var kerned = 0, lost: [String] = []
        for pair in language.kerning {
            guard let a = set(Self.plain(pair)), let b = set(pair), a.count == 2, b.count == 2, a[1].x - a[0].advance < -20 else { continue }
            // An accent that would run into the first letter is a good reason not to kern (Březina on Tě).
            var closer = CGAffineTransform(translationX: a[1].x - a[0].advance - (b[1].x - b[0].advance) - Self.kerningRoom, y: 0)
            if let moved = b[1].path.copy(using: &closer), moved.intersects(b[0].path, using: .winding) { continue }
            kerned += 1
            if abs(b[1].x - b[0].advance) < 1 { lost.append(pair) }
        }
        if kerned >= 2, lost.count * 2 > kerned {
            add(.lostKerning, String(localized: "Bez akcentu písmo tyto dvojice přisazuje, s akcentem ne: \(lost.joined(separator: ", ")).", comment: "Diacritics test note. %@ is a list of letter pairs"),
                lost.prefix(2).map { Self.plain($0) + " " + $0 }.joined(separator: " "), marked: Array(lost.prefix(2)))
        }

        // 11. Capitals against the font's own ascent: many apps cut off or overlap what stands above it.
        let ascent = CTFontGetAscent(font) + CTFontGetLeading(font)
        let tall = letters.filter { $0.character.isUppercase && !$0.upper.isEmpty }.map { ($0.character, $0.upperBox.maxY) }.filter { $0.1 > ascent + 60 }
        if let top = tall.max(by: { $0.1 < $1.1 }) {
            add(.tallCapitals, String(localized: "Akcent u \(String(top.0)) sahá \(Int(top.1 - ascent)) ‰ nad výšku řádku, kterou písmo hlásí. Může se uříznout nebo narazit do řádku nad ním.", comment: "Diacritics test note. %1$@ is a letter, %2$lld thousandths of the type size"), String(tall.map(\.0).prefix(6)))
        }
        let order = Kind.allCases
        report.findings.sort { ($0.level.rawValue, order.firstIndex(of: $0.kind)!) < ($1.level.rawValue, order.firstIndex(of: $1.kind)!) }
        return report
    }

    /// The room an accent needs beside the letter before it.
    private static let kerningRoom: CGFloat = 20

    /// Size and place of the accents against the letters. Every limit lies outside what fonts by Czech, Slovak and Polish designers
    /// and the reference fonts of the literature do, so these are notes: a flat accent or a short ogonek may be the style of the face.
    /// Sources: J. V. Gaultney, Problems of diacritic design (2002); D. Březina, On Diacritics (2009); A. Twardoch, Polish diacritics: how to?;
    /// the Diacritics Project of TYPO; Microsoft, Character design standards.
    /// Smaller accents on capitals are not reported: Gaultney calls them a sound choice, and equal ones are common too.
    private func proportions(_ letters: [Letter], _ font: CTFont, _ code: String, _ small: CGFloat, _ slant: CGFloat, _ box: (String) -> CGRect?,
                             _ add: (Kind, String, String, [String], String?) -> Void) {
        func percent(_ share: CGFloat) -> Int { Int((share * 100).rounded()) }
        let plain = letters.filter { $0.marks.count == 1 && $0.found == $0.expected && $0.upper.count == 1 && !Self.besideStem.contains($0.character) && !"lthdkfbij".contains($0.base) }
        let tall = plain.filter { ["\u{300}", "\u{301}", "\u{302}", "\u{30C}"].contains($0.marks[0]) }

        // The tallest of the marks: a face may draw one of them flat.
        let lower = tall.filter { $0.character.isLowercase }
        if let top = lower.max(by: { $0.upperBox.height < $1.upperBox.height }), top.upperBox.height / small < 0.25 {
            add(.smallAccents, String(localized: "I nejvyšší akcent má jen \(percent(top.upperBox.height / small)) % výšky písmene x, běžně to bývá 28 až 45 %. V malém textu se může ztrácet.", comment: "Diacritics test note"), String(lower.map(\.character).prefix(4)), [], nil)
        }
        for capital in [false, true] {
            let group = tall.filter { $0.character.isUppercase == capital }
            let gaps = group.map { ($0.upperBox.minY - $0.body.maxY) / small }.sorted()
            guard gaps.count >= 3 else { continue }
            let gap = gaps[gaps.count / 2], specimen = String(group.map(\.character).prefix(4))
            if gap < (capital ? 0.03 : 0.07) {
                add(.nearAccents, capital
                    ? String(localized: "Nad verzálkami je mezera jen \(percent(gap)) % výšky písmene x, běžně 5 až 12 %.", comment: "Diacritics test note: space between capitals and their accents")
                    : String(localized: "Nad malými písmeny je mezera jen \(percent(gap)) % výšky písmene x, běžně 10 až 17 %.", comment: "Diacritics test note: space between small letters and their accents"), specimen, [], nil)
            } else if gap > (capital ? 0.18 : 0.21) {
                add(.farAccents, capital
                    ? String(localized: "Nad verzálkami je mezera \(percent(gap)) % výšky písmene x, běžně 5 až 12 %.", comment: "Diacritics test note: space between capitals and their accents")
                    : String(localized: "Nad malými písmeny je mezera \(percent(gap)) % výšky písmene x, běžně 10 až 17 %.", comment: "Diacritics test note: space between small letters and their accents"), specimen, [], nil)
            }
        }

        // The ogonek keeps within its letter and reaches the descender line.
        if abs(slant) < 0.02, let descender = box("p")?.minY, descender < -50 {
            let hooks = letters.filter { $0.marks == ["\u{328}"] && "ae".contains($0.base) }
                .compactMap { letter in box(String(letter.character)).map { (letter.character, out: $0.maxX - letter.body.maxX, depth: $0.minY / descender) } }
            if let worst = hooks.max(by: { $0.out < $1.out }), worst.out > 25 {
                add(.ogonekOut, String(localized: "Ocásek u \(String(worst.0)) sahá \(Int(worst.out)) ‰ za pravý okraj písmene. Doporučuje se, aby ho nepřesahoval.", comment: "Diacritics test note. %1$@ is a letter, %2$lld thousandths of the type size"), String(hooks.map(\.0)), [String(worst.0)], nil)
            }
            if let worst = hooks.min(by: { $0.depth < $1.depth }), worst.depth < 0.8 {
                add(.ogonekShort, String(localized: "Ocásek u \(String(worst.0)) sahá do \(percent(worst.depth)) % dolní délky. Většinou na ni má dosáhnout.", comment: "Diacritics test note. %1$@ is a letter; the descender is the depth of p"), String(hooks.map(\.0)), [String(worst.0)], nil)
            }
        }

        // The two dots stand level with the dot of i.
        if let dot = letters.first(where: { $0.character == "i" })?.upper.first?.boundingBoxOfPath,
           let pair = letters.first(where: { $0.marks == ["\u{308}"] && $0.character.isLowercase && $0.upper.count == 2 }) {
            let off = pair.upperBox.midY - dot.midY
            if abs(off) / small > 0.12 {
                add(.dotLevel, off > 0
                    ? String(localized: "Dvě tečky u \(String(pair.character)) jsou o \(Int(off)) ‰ výš než tečka na i.", comment: "Diacritics test note. %1$@ is a letter, %2$lld thousandths of the type size")
                    : String(localized: "Dvě tečky u \(String(pair.character)) jsou o \(Int(-off)) ‰ níž než tečka na i.", comment: "Diacritics test note. %1$@ is a letter, %2$lld thousandths of the type size"),
                    "i" + String(pair.character), [String(pair.character)], nil)
            }
        }
    }

    /// The same shape drawn for several letters means the font only claims to have them.
    private func placeholder(_ letters: [Character], _ set: (String) -> [Placed]?) -> Bool {
        var seen: [CGPath: Character] = [:]
        for letter in letters {
            guard let base = Self.marks(letter)?.base else { continue }
            guard let shape = set(String(letter))?.first?.path else { return true }
            if let other = seen[shape], other.lowercased() != letter.lowercased(), let otherBase = Self.marks(other)?.base, otherBase.lowercased() != base.lowercased(), !"ijIJ".contains(base) { return true }
            seen[shape] = letter
        }
        return false
    }

    private typealias Add = (_ kind: Kind, _ note: String, _ specimen: String, _ marked: [String], _ preview: String?) -> Void

    /// The caron of ď, ť and ľ: where it ends, how big it is, what it does to the space after it and whether it is just an apostrophe.
    private func carons(_ letters: [Letter], _ font: CTFont, _ code: String, _ slant: CGFloat, _ set: (String) -> [Placed]?, _ add: Add) {
        let words: [Character: String] = ["ď": "Vlaďka hoďme", "ť": "taťka labuťa", "ľ": "ľad voľba"]
        let space = max(1, set("n n").flatMap { $0.count == 3 ? $0[1].advance : nil } ?? 250)
        var tops: [(letter: Character, value: CGFloat)] = [], sizes: [(letter: Character, value: CGFloat)] = []
        var holes: [(letter: Character, share: CGFloat, automatic: Bool)] = [], tight: [(pair: String, gap: CGFloat)] = []
        var alike: [(letter: Character, small: CGFloat, same: CGFloat)] = []
        let plainCaron = letters.first { $0.character == "č" && $0.found == 1 }?.upper.first
        for letter in letters where Self.besideStem.contains(letter.character) && letter.upper.count == 1 {
            let name = String(letter.character), base = String(letter.base), shape = letter.upper[0], caron = shape.boundingBoxOfPath
            // Standing where the apostrophe would, the caron cannot be told from it; elsewhere only the shape is borrowed.
            if let apostrophe = set("’")?.first?.path, !apostrophe.isEmpty, let whole = set(name), let typed = set(base + "’"), typed.count == 2 {
                let same = Self.overlap(shape, apostrophe), small = Self.smallDifference(whole, typed)
                if same > 0.8 || small < 2.5 { alike.append((letter.character, small, same)) }
            }
            // The ordinary caron over the letter is a finding of its own.
            guard letter.character != "Ľ", caron.midX > letter.body.midX, caron.width < caron.height * (1.1 + slant) else { continue }
            tops.append((letter.character, caron.maxY))
            // Level with the ascender or a hair above it. The t is shorter, its caron follows ď.
            let off = caron.maxY - letter.body.maxY
            if letter.character != "ť", off < -20 || off > 40 {
                add(.caronLevel, off < 0
                    ? String(localized: "Háček u \(name) končí \(Int(-off)) ‰ pod dotahem. Má být s ním v rovině nebo nepatrně výš.", comment: "Diacritics test note. %1$@ is a letter, %2$lld thousandths of the type size")
                    : String(localized: "Háček u \(name) končí \(Int(off)) ‰ nad dotahem. Má být s ním v rovině nebo nepatrně výš.", comment: "Diacritics test note. %1$@ is a letter, %2$lld thousandths of the type size"),
                    name + base, [name], words[letter.character])
            }
            // In proportion to the letter and to the carons of the other letters.
            if let plainCaron {
                let share = letter.character == "ť" ? 0.3 : caron.height / letter.body.height
                let size = Self.area(shape) / max(1, Self.area(plainCaron)), weight = Self.stroke(shape) / max(1, Self.stroke(plainCaron))
                sizes.append((letter.character, size))
                let bySize = size < 0.5 || size > 1.2
                if bySize || share < 0.19 || share > 0.42 {
                    add(size < 0.5 || (!bySize && share < 0.19) ? .caronSmall : .caronLarge, bySize
                        ? String(localized: "U \(name) má \(Int(size * 100)) % plochy háčku u č, běžně to bývá kolem 70 %.", comment: "Diacritics test note: size of the caron. %1$@ is a letter")
                        : String(localized: "U \(name) zabírá \(Int(share * 100)) % výšky písmene, běžně to bývá kolem 30 %.", comment: "Diacritics test note: height of the caron. %1$@ is a letter"),
                        name + "č", [name], words[letter.character])
                } else if weight < 0.78 || weight > 1.35 {
                    add(.caronWeight, String(localized: "Háček u \(name) má \(Int(weight * 100)) % síly háčku u č.", comment: "Diacritics test note. %1$@ is a letter"), name + "č", [name], words[letter.character])
                }
            }
            // The space after it. A low letter belongs close to the stem, under the caron.
            guard let bare = set(base)?.first else { continue }
            var worst: (share: CGFloat, automatic: Bool)?
            for next in ["a", "m", "o", "k"] {
                guard let with = set(name + next), let without = set(base + next), with.count == 2, without.count == 2 else { continue }
                let hole = (with[1].x - without[1].x) / space
                var open = hole > 0.5
                if next == "k" {
                    // An ascender has to be cleared, so what counts is the white between it and the caron.
                    // An italic is set upright first, or its slant would eat the gap.
                    var upright = CGAffineTransform(a: 1, b: 0, c: -slant, d: 1, tx: 0, ty: 0)
                    let left = with[0].path.copy(using: &upright) ?? with[0].path, right = with[1].path.copy(using: &upright) ?? with[1].path
                    let gap = Self.band(right, 0.75, 1).boundingBoxOfPath.minX - Self.band(left, 0.75, 1).boundingBoxOfPath.maxX
                    open = open && gap > 100
                    if gap < 18, !with[0].path.intersects(with[1].path, using: .winding) { tight.append((name + next, max(0, gap))) }
                }
                guard open, hole > worst?.share ?? 0 else { continue }
                let unkerned = abs(with[1].x - with[0].advance) <= 1
                let sameBearing = abs((with[0].advance - with[0].path.boundingBoxOfPath.maxX) - (bare.advance - bare.path.boundingBoxOfPath.maxX)) < 12
                worst = (hole, unkerned && sameBearing)
            }
            if let worst { holes.append((letter.character, worst.share, worst.automatic)) }
        }
        if let worst = holes.max(by: { $0.share < $1.share }) {
            let share = Int(worst.share * 100), name = String(worst.letter)
            add(.caronHole, worst.automatic
                ? String(localized: "Za \(name) je navíc \(share) % mezislovní mezery. Odsazení je stejné jako u písmene bez háčku a kerning chybí, mezeru tedy nejspíš nikdo neladil.", comment: "Diacritics test note. %1$@ is a letter, %2$lld percent of a word space")
                : String(localized: "Za \(name) je navíc \(share) % mezislovní mezery. Další písmeno patří blíž k dříku.", comment: "Diacritics test note. %1$@ is a letter, %2$lld percent of a word space"),
                // Only low letters after the caron: before an ascender the same gap may be needed.
                holes.map { ["ď": "Naďa hoďme", "ť": "labuťa", "ľ": "ľad voľba"][$0.letter]! }.joined(separator: " "), holes.map { String($0.letter) }, code == "cs" ? "Naďa hoďme, Vlaďka s taťkou" : nil)
        }
        if let worst = tight.min(by: { $0.gap < $1.gap }) {
            add(.caronTight, worst.gap < 1
                ? String(localized: "V „\(worst.pair)“ nezbývá mezi háčkem a dotahem žádné místo.", comment: "Diacritics test note. %@ is a letter pair")
                : String(localized: "V „\(worst.pair)“ zbývá mezi háčkem a dotahem jen \(Int(worst.gap)) ‰.", comment: "Diacritics test note. %1$@ is a letter pair, %2$lld thousandths of the type size"),
                tight.map { ["ď": "Vlaďka", "ť": "taťka", "ľ": "veľký"][$0.pair.first!]! }.joined(separator: " "), tight.map(\.pair), code == "cs" ? "Vlaďka s taťkou" : nil)
        }
        // The caron of ť may stand higher than that of ď, above all in heavy styles.
        if let low = tops.min(by: { $0.value < $1.value }), let high = tops.filter({ $0.letter != "ť" }).max(by: { $0.value < $1.value }), high.value - low.value > 80 {
            add(.caronUneven, String(localized: "Háček u \(String(high.letter)) končí o \(Int(high.value - low.value)) ‰ výš než u \(String(low.letter)).", comment: "Diacritics test note. %1$@ and %3$@ are letters, %2$lld thousandths of the type size"), String([high.letter, low.letter]), [], [low, high].map { words[$0.letter]! }.joined(separator: " "))
        }
        if let least = sizes.min(by: { $0.value < $1.value }), let most = sizes.max(by: { $0.value < $1.value }), most.value > least.value * 1.3 {
            add(.caronUneven, String(localized: "Háček u \(String(most.letter)) má o \(Int((most.value / least.value - 1) * 100)) % větší plochu než u \(String(least.letter)).", comment: "Diacritics test note. %1$@ and %3$@ are letters"), String([most.letter, least.letter]), [], [least, most].map { words[$0.letter]! }.joined(separator: " "))
        }
        if let worst = alike.min(by: { $0.small < $1.small }) {
            let name = String(worst.letter), base = Self.plain(name)
            if worst.small < 2.5 {
                add(.caronAsApostrophe, String(localized: "Při 10 bodech vypadá \(name) skoro stejně jako \(base)’. Týká se: \(Self.listed(alike.filter { $0.small < 2.5 }.map(\.letter))).", comment: "Diacritics test note. %1$@ is a letter such as ď, %2$@ its base letter, %3$@ a list of letters"), "\(name) \(base)’", [name], "rozhoď rozhod’")
            } else {
                add(.apostropheShape, String(localized: "Háček a apostrof mají stejný tvar i velikost, liší se jen polohou. Týká se: \(Self.listed(alike.map(\.letter))).", comment: "Diacritics test note. %@ is a list of letters"), "\(name) \(base)’", [name], "rozhoď rozhod’")
            }
        }
    }

    /// Vietnamese puts two marks on one vowel. Returns where its tones stand.
    private func vietnamese(_ letters: [Letter], _ slant: CGFloat, _ set: (String) -> [Placed]?, _ add: Add) -> String? {
        func shift(_ letter: Letter) -> CGFloat {
            let first = letter.upper[0].boundingBoxOfPath, second = letter.upper[1].boundingBoxOfPath
            return second.midX - first.midX - slant * (second.midY - first.midY)
        }
        // The tone stands right of the circumflex, on its sides or on top of it. All three are right, but one face keeps to one.
        var places: [String: [(Character, CGFloat)]] = [:]
        for letter in letters where letter.tone != nil && letter.found == letter.expected {
            places[(letter.character.isUppercase ? "V" : "m") + String(String.UnicodeScalarView(letter.marks.filter { Self.marksAbove[$0] != nil })), default: []].append((letter.character, shift(letter)))
        }
        for (_, group) in places.sorted(by: { $0.key < $1.key }) where group.count == 3 {
            guard let low = group.min(by: { $0.1 < $1.1 }), let high = group.max(by: { $0.1 < $1.1 }), high.1 - low.1 > 60 else { continue }
            add(.wanderingTone, String(localized: "Druhý akcent stojí u \(String(high.0)) o \(Int(high.1 - low.1)) ‰ víc vpravo než u \(String(low.0)).", comment: "Diacritics test note. %1$@ and %3$@ are letters, %2$lld thousandths of the type size"), String([low.0, high.0]), [], nil)
        }
        // The horns of ơ and ư meet in ươ: one height, and not so long that they tear a gap before the next letter.
        for (o, u, word) in [("ơ", "ư", "ươ"), ("Ơ", "Ư", "ƯƠ")] {
            guard let a = set(o)?.first?.path.boundingBoxOfPath, let b = set(u)?.first?.path.boundingBoxOfPath, abs(a.maxY - b.maxY) > 50 else { continue }
            add(.unevenHorns, String(localized: "Roh u \(a.maxY > b.maxY ? o : u) sahá o \(Int(abs(a.maxY - b.maxY))) ‰ výš než u \(a.maxY > b.maxY ? u : o).", comment: "Diacritics test note. %1$@ and %3$@ are letters, %2$lld thousandths of the type size"), word, [], word == "ươ" ? "người được trường" : "NGƯỜI ĐƯỢC TRƯỜNG")
        }
        if let horned = set("ƯT"), let bare = set("UT"), let space = set("n n"), horned.count == 2, bare.count == 2, space.count == 3,
           (horned[1].path.boundingBoxOfPath.minX - horned[0].x) - (bare[1].path.boundingBoxOfPath.minX - bare[0].x) > space[1].advance * 0.9 {
            add(.longHorn, String(localized: "Roh u Ư odsune další písmeno skoro o celou mezislovní mezeru.", comment: "Diacritics test note"), "ƯTU", ["Ư"], "MƯỢT NGƯỜI")
        }
        // The dot below is the dot of i, never larger than the full stop, and clear of the letter.
        if let stop = set(".")?.first?.path, !stop.isEmpty, let dot = letters.first(where: { $0.character == "ạ" })?.lower.first {
            let ratio = dot.boundingBoxOfPath.width / stop.boundingBoxOfPath.width
            if ratio > 1.15 { add(.largeDotBelow, String(localized: "Tečka pod písmenem je o \(Int(ratio * 100) - 100) % širší než tečka za větou.", comment: "Diacritics test note"), "ạ.", ["ạ"], nil) }
        }
        let dots = letters.filter { $0.marks.contains("\u{323}") && $0.lower.count == 1 && $0.base != "y" }.map { ($0.character, $0.body.minY - $0.lower[0].boundingBoxOfPath.maxY) }
        if let near = dots.min(by: { $0.1 < $1.1 }), near.1 < 25 {
            add(.nearDotBelow, String(localized: "Mezi \(String(near.0)) a tečkou zbývá jen \(Int(max(0, near.1))) ‰.", comment: "Diacritics test note. %1$@ is a letter, %2$lld thousandths of the type size"), String(near.0), [], nil)
        }
        func side(_ character: Character) -> CGFloat? {
            guard let letter = letters.first(where: { $0.character == character }), letter.tone != nil else { return nil }
            return shift(letter) / letter.upper[0].boundingBoxOfPath.width
        }
        guard let acute = side("ấ"), let grave = side("ầ") else { return nil }
        if acute > 0.2 && grave > 0.2 { return String(localized: "Tóny stojí vpravo od stříšky.", comment: "Diacritics test: how a Vietnamese font stacks its marks") }
        if acute * grave < 0 && min(abs(acute), abs(grave)) > 0.2 { return String(localized: "Tóny stojí po stranách stříšky.", comment: "Diacritics test: how a Vietnamese font stacks its marks") }
        if max(abs(acute), abs(grave)) <= 0.2 { return String(localized: "Tóny stojí nad stříškou.", comment: "Diacritics test: how a Vietnamese font stacks its marks") }
        return String(localized: "Tóny stojí každý jinak.", comment: "Diacritics test: how a Vietnamese font stacks its marks")
    }

    /// 9. Collisions inside real words that the same words without accents do not have, by how deep they go.
    private func collisions(_ vocabulary: [String], _ font: CTFont, _ code: String, _ set: (String) -> [Placed]?, _ add: Add) -> [Kind: Level] {
        var found: [Kind: [(pair: String, word: String)]] = [:], seen: Set<String> = [], levels: [Kind: Level] = [:]
        let stem = max(1, set("l")?.first.map { Self.stroke($0.path) } ?? 1)
        for word in vocabulary {
            guard let line = set(word) else { continue }
            let text = Array(word)
            guard line.count == text.count else {
                if code == "tr", word.hasPrefix("fi"), set("fı")?.count == 2, let joined = set("fi"), joined.count == 1, Self.parts(joined[0].path).count == 1, seen.insert("fi").inserted {
                    add(.ligature, String(localized: "Slitek fi smaže v turečtině rozdíl mezi i a ı.", comment: "Diacritics test note"), "fikir", ["fi"], "fikir fırın")
                }
                continue
            }
            let bare = set(Self.undotted(Self.plain(word), font))
            for i in 0..<(line.count - 1) where [text[i], text[i + 1]].contains(where: { Self.marks($0) != nil || "ijłŁđĐ".contains($0) }) {
                let pair = String(text[i...(i + 1)])
                guard !seen.contains(pair), line[i].path.intersects(line[i + 1].path, using: .winding) else { continue }
                if let bare, bare.count == line.count, bare[i].path.intersects(bare[i + 1].path, using: .winding) { continue }
                seen.insert(pair)
                let common = line[i].path.intersection(line[i + 1].path, using: .winding).boundingBoxOfPath
                let depth = min(common.width, common.height), kind: Kind = depth < 15 ? .touch : depth < 45 ? .collision : .overlap
                found[kind, default: []].append((pair, word))
                // The shared ink against a square of the stem. A capital over an accent (Tř) is kerned close on purpose,
                // and of punctuation only ! and ? follow a word often enough to matter.
                let ink = Self.area(line[i].path.intersection(line[i + 1].path, using: .winding)) / (stem * stem)
                let letters = text[i].isLetter && text[i + 1].isLetter
                let level: Level = ink < 0.05 || !(letters || "!?".contains(text[i + 1])) ? .note : letters && text[i].isLowercase && ink >= 0.25 ? .fault : .check
                if level.rawValue < levels[kind]?.rawValue ?? .max { levels[kind] = level }
            }
        }
        for (kind, hits) in found {
            let pairs = hits.map(\.pair).joined(separator: ", ")
            var words: [String] = []
            for hit in hits where !words.contains(hit.word) { words.append(hit.word) }
            let note = switch kind {
            case .touch: String(localized: "Sotva se dotýkají: \(pairs).", comment: "Diacritics test note. %@ is a list of character pairs")
            case .collision: String(localized: "Narážejí do sebe: \(pairs).", comment: "Diacritics test note. %@ is a list of character pairs")
            default: String(localized: "Překrývají se: \(pairs).", comment: "Diacritics test note. %@ is a list of character pairs")
            }
            let shown = words.prefix(3).joined(separator: " ")
            add(kind, note, shown, hits.map(\.pair).filter(shown.contains), words.prefix(6).joined(separator: " "))
        }
        return levels
    }

    private static func name(_ mark: Unicode.Scalar) -> String {
        switch mark {
        case "\u{300}": String(localized: "Opačná čárka", comment: "Name of a diacritical mark: grave accent")
        case "\u{301}": String(localized: "Čárka", comment: "Name of a diacritical mark: acute accent")
        case "\u{302}": String(localized: "Stříška", comment: "Name of a diacritical mark: circumflex")
        case "\u{303}": String(localized: "Vlnka", comment: "Name of a diacritical mark: tilde")
        case "\u{304}": String(localized: "Vodorovná čárka", comment: "Name of a diacritical mark: macron")
        case "\u{306}": String(localized: "Oblouček", comment: "Name of a diacritical mark: breve")
        case "\u{307}": String(localized: "Tečka", comment: "Name of a diacritical mark: dot above")
        case "\u{308}": String(localized: "Přehláska", comment: "Name of a diacritical mark: diaeresis")
        case "\u{309}": String(localized: "Horní háček", comment: "Name of a diacritical mark: Vietnamese hook above")
        case "\u{30A}": String(localized: "Kroužek", comment: "Name of a diacritical mark: ring above")
        case "\u{30B}": String(localized: "Dvojitá čárka", comment: "Name of a diacritical mark: double acute")
        case "\u{30C}": String(localized: "Háček", comment: "Name of a diacritical mark: caron")
        default: String(mark)
        }
    }
}
