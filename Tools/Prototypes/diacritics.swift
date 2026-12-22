// Prototype: how well a font draws the diacritics of a language, not just whether the characters exist.
// Measures outlines through Core Text and writes an HTML report with a picture of every finding.
// Run from the repository root:
//
//   swiftc -O Tools/Prototypes/diacritics.swift -o build/diacritics
//   build/diacritics build/diacritics.html            the regular style of every family active in macOS
//   build/diacritics build/diacritics.html font.ttf…  only these files
//   build/diacritics --calibrate x                    learn the usual places of marks from the active fonts again
//
// Not part of the app. All lengths are thousandths of an em.
import AppKit
import CoreText

let em: CGFloat = 1000

/// Letters come from the app's own language data; the words hold the neighbours that collide most often.
struct Language { let code: String, iso: String, name: String, sample: String, words: String, kerning: [String]; var letters: [Character] = [] }
var languages = [
    Language(code: "cs", iso: "ces", name: "čeština", sample: "Příliš žluťoučký kůň", words: "fiala Taťka zveď Vlaďkou Ďábel ďolíku míře loďka baťka šťáva ťal žeď! choť! leť? zeď“ síť) hoďme Tři Věž Těšín Ďábel Řím díl", kerning: ["Tá", "Tě", "Tř", "Vá", "Vě", "Pá", "Tý"]),
    Language(code: "sk", iso: "slk", name: "slovenština", sample: "Kŕdeľ šťastných ďatľov", words: "fialka fľašky ľahký soľ! chuť! ďalší vŕba stĺp kôň Ľudmila päť? buď“ voľba mäkčeň", kerning: ["Tá", "Tŕ", "Vä", "Vá", "Pá", "Tý"]),
    Language(code: "pl", iso: "pol", name: "polština", sample: "Zażółć gęślą jaźń", words: "firma fjord łódź część mógł żółć będą ją! sięgnął ąę źdźbło Łódź Tę", kerning: ["Tę", "Tą", "Wą", "Tó", "Pó"]),
    Language(code: "hu", iso: "hun", name: "maďarština", sample: "Árvíztűrő tükörfúrógép", words: "fiú fűtő őrült hívő tűlő ídő kőfű Tőke Vő", kerning: ["Tő", "Té", "Vé", "Vá", "Vö"]),
    Language(code: "ro", iso: "ron", name: "rumunština", sample: "Știință și țărână", words: "știință îți sfînt țări încă Țară Vîlcea fânț", kerning: ["Tă", "Tâ", "Vă", "Vâ", "Pă"]),
    Language(code: "tr", iso: "tur", name: "turečtina", sample: "Pijamalı hasta yağız şoföre", words: "fikir fırın dağ İğne ışık çiğ şifa Tür Vö", kerning: ["Tü", "Tö", "Vö", "Yü", "Yö"]),
    Language(code: "de", iso: "deu", name: "němčina", sample: "Zwölf Boxkämpfer jagen Größe", words: "finden fähig für Föhn Größe fü Tür Väter Öfter", kerning: ["Tü", "Tö", "Vä", "Vö", "Wä"]),
    Language(code: "fr", iso: "fra", name: "francouzština", sample: "Dès Noël où un zéphyr haï", words: "fille naïf fît île fête flûte maïs œuf Tête Évêque", kerning: ["Té", "Tê", "Vé", "Pâ", "Pé"]),
    Language(code: "es", iso: "spa", name: "španělština", sample: "El pingüino Wenceslao hizo", words: "fí día allí título fútbol niño río lí Tú", kerning: ["Té", "Tú", "Vé", "Pá"]),
    Language(code: "sv", iso: "swe", name: "švédština", sample: "Flygande bäckasiner söka hwila", words: "fin fjäll få fåtölj fält för kål Tåg Våt", kerning: ["Tå", "Tä", "Tö", "Vå", "Vä"]),
    Language(code: "lv", iso: "lav", name: "lotyština", sample: "Glāžšķūņa rūķīši", words: "ģimene ķīlis ļoti tēvs fī Tīģeris šķīvis lī", kerning: ["Tā", "Tē", "Vā", "Vē", "Pā"]),
    Language(code: "lt", iso: "lit", name: "litevština", sample: "Įlinkdama fechtuotojo špaga", words: "įkišk fį žąsis jį ūkis šių Tė jėgą", kerning: ["Tė", "Tą", "Vė", "Vą"]),
    Language(code: "hr", iso: "hrv", name: "chorvatština", sample: "Gojazni đačić s biciklom", words: "film đak kišu tuđ što žlič ćud Tčk", kerning: ["Tč", "Tć"]),
    Language(code: "vi", iso: "vie", name: "vietnamština", sample: "Tiếng Việt đẹp: ước gì ngữ", words: "người được ước mười những trường ngừng lưới Tiếng Việt thời lì kỳ Từ Tổ Vẫn bơi rượu ưỡn cửa! ở? tờ) kỹ lĩnh tỉnh", kerning: ["Tạ", "Tế", "Tổ", "Tờ", "Từ", "Và", "Về", "Vẫ"]),
]

struct Finding { let kind: String, note: String, sample: String; var languages: [String] }
struct Result { let name: String, font: CTFont; var tested: [String] = []; var findings: [Finding] = []; var stacking = ""; var numbers: [String: Double] = [:] }

struct Placed { let path: CGPath, x: CGFloat, advance: CGFloat }

/// Glyphs of a string as the font sets it in a language, kerning included. Nil when another font has to help.
func set(_ text: String, _ font: CTFont, _ language: String = "cs") -> [Placed]? {
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
        .init(kCTFontAttributeName as String): font, .init(kCTLanguageAttributeName as String): language]))
    var placed: [Placed] = []
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        let used = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String] as! CTFont
        guard CTFontCopyPostScriptName(used) == CTFontCopyPostScriptName(font) else { return nil }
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

func parts(_ path: CGPath) -> [CGPath] { path.componentsSeparated(using: .winding).filter { $0.boundingBoxOfPath.width > 4 && $0.boundingBoxOfPath.height > 4 } }

/// Outline as closed polygons.
func polygons(_ path: CGPath) -> [[CGPoint]] {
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
func balance(_ path: CGPath) -> CGPoint? {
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
func band(_ path: CGPath, _ low: CGFloat, _ high: CGFloat) -> CGPath {
    let box = path.boundingBoxOfPath
    return path.intersection(CGPath(rect: CGRect(x: box.minX - 10, y: box.minY + box.height * low, width: box.width + 20, height: box.height * (high - low)), transform: nil), using: .winding)
}
/// Ways to guess the optical middle of a letter, compared by `--calibrate`. Each is moved along the slant to height zero.
func axes(_ path: CGPath, slant: CGFloat, below: Bool = false) -> [CGFloat] {
    let box = path.boundingBoxOfPath
    func flat(_ point: CGPoint?) -> CGFloat { (point?.x ?? box.midX) - slant * (point?.y ?? box.midY) }
    let middle = box.midX - slant * box.midY, ink = flat(balance(path)), half = flat(balance(below ? band(path, 0, 0.5) : band(path, 0.5, 1)))
    let edge = flat(balance(below ? band(path, 0, 0.2) : band(path, 0.8, 1)))
    return [middle, ink, half, edge, (middle + ink) / 2, (middle + half) / 2]
}
let axisNames = ["rámeček", "hmota", "půlka", "okraj", "rám+hmota", "rám+půlka"]

/// Average thickness of a stroke: twice the area over the outline's length.
func stroke(_ path: CGPath) -> CGFloat {
    var area: CGFloat = 0, length: CGFloat = 0
    for polygon in polygons(path) {
        for (a, b) in zip(polygon, polygon.dropFirst() + [polygon[0]]) { area += a.x * b.y - b.x * a.y; length += hypot(b.x - a.x, b.y - a.y) }
    }
    return length > 0 ? abs(area) / length : 0
}

func area(_ path: CGPath) -> CGFloat {
    abs(polygons(path).reduce(0) { total, polygon in total + zip(polygon, polygon.dropFirst() + [polygon[0]]).reduce(0) { $0 + $1.0.x * $1.1.y - $1.1.x * $1.0.y } }) / 2
}
/// How much of two shapes is common when one is laid over the other: 1 is the same shape in the same size.
func overlap(_ a: CGPath, _ b: CGPath) -> CGFloat {
    let from = b.boundingBoxOfPath, to = a.boundingBoxOfPath
    var move = CGAffineTransform(translationX: to.midX - from.midX, y: to.midY - from.midY)
    guard let laid = b.copy(using: &move) else { return 0 }
    let union = area(a.union(laid, using: .winding))
    return union > 0 ? area(a.intersection(laid, using: .winding)) / union : 0
}
/// Text of 10 points on a Retina display: 20 pixels to the em. Returns how dark every pixel is.
func pixels(_ glyphs: [Placed]) -> [CGFloat] {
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
func smallDifference(_ a: [Placed], _ b: [Placed]) -> CGFloat { zip(pixels(a), pixels(b)).reduce(0) { $0 + abs($1.0 - $1.1) } }
/// Letters of a language that only their marks tell apart.
let twins: [String: [String]] = [
    "cs": ["úů", "uú", "uů", "eě", "cč", "rř"], "sk": ["oô", "aä", "cč"], "pl": ["źż", "zż", "oó", "ŹŻ"], "hu": ["öő", "üű", "ÖŐ", "óö"], "ro": ["ăâ", "aă", "sș"],
    "tr": ["ıi", "gğ", "oö", "sş"], "de": ["oö", "uü", "aä"], "fr": ["éè", "éê", "èê", "cç"], "es": ["nñ", "ií"], "sv": ["åä", "aå"],
    "lv": ["aā", "sš"], "lt": ["eė", "eę", "uų"], "hr": ["čć", "dđ"], "vi": ["ảã", "áả", "ẩẫ", "ấẩ", "ăâ", "oơ", "ơở", "ấầ", "aạ"]]

// Combining marks by what is expected of them.
let marksAbove: [Unicode.Scalar: Int] = ["\u{300}": 1, "\u{301}": 1, "\u{302}": 1, "\u{303}": 1, "\u{304}": 1, "\u{306}": 1, "\u{307}": 1, "\u{308}": 2, "\u{309}": 1, "\u{30A}": 1, "\u{30B}": 2, "\u{30C}": 1]
let marksBelow: [Unicode.Scalar: Int] = ["\u{323}": 1, "\u{326}": 1]
/// Usually grown into the letter: cedilla, ogonek and horn.
let attached: Set<Unicode.Scalar> = ["\u{327}", "\u{328}", "\u{31B}"]
/// Marks with an axis of their own; an acute or a grave leans, so its middle says little.
let centred: Set<Unicode.Scalar> = ["\u{302}", "\u{303}", "\u{304}", "\u{306}", "\u{307}", "\u{308}", "\u{30A}", "\u{30C}"]
let names: [Unicode.Scalar: String] = ["\u{300}": "Opačná čárka", "\u{301}": "Čárka", "\u{302}": "Stříška", "\u{303}": "Vlnka", "\u{304}": "Vodorovná čárka", "\u{306}": "Oblouček", "\u{307}": "Tečka", "\u{308}": "Přehláska", "\u{309}": "Háček shora", "\u{30A}": "Kroužek", "\u{30B}": "Dvojitá čárka", "\u{30C}": "Háček"]

func marks(_ character: Character) -> (base: Character, marks: [Unicode.Scalar])? {
    let all = Array(String(character).decomposedStringWithCanonicalMapping.unicodeScalars)
    guard all.count > 1 else { return nil }
    return (Character(all[0]), Array(all.dropFirst()))
}
/// The words without marks, the dots of i and j included, to tell a colliding mark from letters that join anyway.
func undotted(_ text: String, _ font: CTFont) -> String { set("ı", font) == nil ? text : text.replacingOccurrences(of: "i", with: "ı") }
func plain(_ text: String) -> String { String(text.map { marks($0)?.base ?? ["đ": "d", "ł": "l", "Đ": "D", "Ł": "L"][$0] ?? $0 }) }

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
    var upperBox: CGRect { upper.reduce(CGRect.null) { $0.union($1.boundingBoxOfPath) } }
}

func take(_ character: Character, _ font: CTFont, _ language: String) -> Letter? {
    if character == "i" || character == "j" {
        // The dot is a mark like any other: the letter is what stands under it.
        guard let glyph = set(String(character), font, language), glyph.count == 1 else { return nil }
        let all = parts(glyph[0].path).sorted { $0.boundingBoxOfPath.midY < $1.boundingBoxOfPath.midY }
        guard let stem = all.first else { return nil }
        return Letter(character: character, base: character == "i" ? "ı" : "ȷ", marks: ["\u{307}"], body: stem.boundingBoxOfPath, upper: Array(all.dropFirst()), lower: [], shape: stem,
                      found: all.count - 1, expected: 1)
    }
    guard let split = marks(character), let glyph = set(String(character), font, language), glyph.count == 1 else { return nil }
    let hasUpper = split.marks.contains { marksAbove[$0] != nil }
    // An accent above takes the place of the dot.
    let base: Character = split.base == "i" && hasUpper ? "ı" : split.base
    guard let bare = set(String(base), font, language) ?? set(String(split.base), font, language), bare.count == 1, !bare[0].path.isEmpty else { return nil }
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
struct Norm: Codable { let axis: Int, offset: Double, spread: Double, fonts: Int }
let normsFile = URL(fileURLWithPath: "Glyfontix/Resources/DiacriticsNorms.json")
let calibrating = CommandLine.arguments.contains("--calibrate")
let norms: [String: Norm] = calibrating ? [:] : (try? JSONDecoder().decode([String: Norm].self, from: Data(contentsOf: normsFile))) ?? [:]
let besideStem: Set<Character> = ["ď", "ť", "ľ", "Ľ"]

func measure(_ font: CTFont) -> Result? {
    var result = Result(name: CTFontCopyDisplayName(font) as String, font: font)
    let slant = tan(-CTFontGetSlantAngle(font) * .pi / 180)
    let characters = CTFontCopyCharacterSet(font) as CharacterSet
    let ascent = CTFontGetAscent(font) + CTFontGetLeading(font)
    var taken: [Character: Letter] = [:]
    if calibrating {
        for character in Swift.Set(languages.flatMap(\.letters)) where !besideStem.contains(character) && character.unicodeScalars.allSatisfy(characters.contains) {
            guard let letter = take(character, font, "en"), letter.found == letter.expected else { continue }
            for side in letter.sides(slant: slant) {
                for (name, value) in zip(axisNames, side.offsets) { result.numbers["\(side.key)|\(name)"] = Double(value) }
            }
        }
        return result.numbers.isEmpty ? nil : result
    }
    func number(_ key: String, _ value: CGFloat) { result.numbers[key] = max(result.numbers[key] ?? -.infinity, Double(value)) }

    func height(_ letter: String) -> CGFloat { set(letter, font)?.first?.path.boundingBoxOfPath.height ?? 0 }
    /// Capitals in place of small letters: ď is then drawn as Ď, with its caron on top.
    let onlyCapitals = height("x") > min(height("H"), height("d")) * 0.9
    /// A placeholder drawn for several letters means the font only claims to have them.
    func placeholder(_ letters: [Character]) -> Bool {
        var seen: [CGPath: Character] = [:]
        for letter in letters where marks(letter) != nil {
            guard let shape = set(String(letter), font)?.first?.path else { return true }
            if let other = seen[shape], other.lowercased() != letter.lowercased(), marks(other)!.base.lowercased() != marks(letter)!.base.lowercased(), !"ijIJ".contains(marks(letter)!.base) { return true }
            seen[shape] = letter
        }
        return false
    }
    for language in languages where language.letters.allSatisfy({ $0.unicodeScalars.allSatisfy(characters.contains) }) && !placeholder(language.letters) {
        result.tested.append(language.code)
        func add(_ kind: String, _ note: String, _ sample: String, once: Bool = false) {
            if let known = result.findings.firstIndex(where: { $0.kind == kind && (once || $0.sample == sample) }) {
                if !result.findings[known].languages.contains(language.code) { result.findings[known].languages.append(language.code) }
            } else { result.findings.append(Finding(kind: kind, note: note, sample: sample, languages: [language.code])) }
        }
        let letters = language.letters.compactMap { character -> Letter? in
            if let known = taken[character] { return known }
            let letter = take(character, font, language.code); taken[character] = letter; return letter
        }

        // 1. Accents apart from the letter and from each other.
        var stuck: [Character] = [], glued: [Character] = []
        // Without dots on both i and j the face has none by design.
        let dotless = letters.filter { ($0.character == "i" || $0.character == "j") && $0.found == 0 }.count == 2
        // The ring of Å grows into the letter by tradition.
        for letter in letters where letter.found < letter.expected && !(letter.base == "A" && letter.marks.first == "\u{30A}") && !(dotless && "ıȷ".contains(letter.base)) {
            if letter.marks.filter({ marksAbove[$0] != nil }).count > 1 { glued.append(letter.character) } else { stuck.append(letter.character) }
        }
        // A script or a very heavy face that joins most of its accents does so on purpose.
        let single = letters.filter { $0.expected > 0 && $0.marks.count == 1 }.count
        let joinsAll = single > 0 && stuck.count * 2 > single
        if joinsAll { number("spojené akcenty", 1) }
        if !joinsAll, !stuck.isEmpty { add("Akcent splývá s písmenem", "Akcent se dotýká písmene u: \(String(stuck)).", String(stuck.prefix(8))) }
        if !joinsAll, !glued.isEmpty { add("Slepené dvojité akcenty", "Dva akcenty nad sebou splývají u: \(String(glued)).", String(glued.prefix(8))) }

        // 2. The caron of ď, ť and ľ stands beside the stem.
        for letter in letters where besideStem.contains(letter.character) && !(onlyCapitals && letter.character != "Ľ" && letter.character != "ľ") {
            guard letter.upper.count == 1 else { continue }
            let box = letter.upper[0].boundingBoxOfPath, wide = (box.width - slant * box.height) / box.height
            number("tvar háčku", wide)
            if wide > 1.1, box.midX < letter.body.maxX { add("Obyčejný háček", "Háček u \(letter.character) leží nad písmenem místo vedle dříku.", String(letter.character) + "a") }
        }

        // 2a. Where that caron ends, how big it is and what it does to the space after it.
        if ["cs", "sk"].contains(language.code), !onlyCapitals {
            let space = set("n n", font).flatMap { $0.count == 3 ? $0[1].advance : nil } ?? 250
            let words: [Character: [String]] = ["ď": ["ďa", "ďm", "ďo"], "ť": ["ťa", "ťm", "ťo"], "ľ": ["ľa", "ľm", "ľo"]]
            var level: [(Character, CGFloat)] = [], sizes: [(Character, CGFloat)] = [], holes: [(pair: String, share: CGFloat, automatic: Bool)] = []
            let plainCaron = letters.first { $0.character == "č" && $0.found == 1 }?.upper.first
            for letter in letters where "ďťľ".contains(letter.character) && letter.upper.count == 1 {
                let caron = letter.upper[0].boundingBoxOfPath
                // The ordinary caron over the letter is a finding of its own.
                guard caron.midX > letter.body.midX, caron.width < caron.height * (1.1 + slant) else { continue }
                level.append((letter.character, caron.maxY))
                // Level with the ascender or a hair above it. The t is shorter, its caron follows ď.
                if letter.character != "ť" {
                    let off = caron.maxY - letter.body.maxY
                    number("háček nad dotahem", off); number("háček pod dotahem", -off)
                    if off < -20 || off > 40 { add("Háček mimo výšku dotahu", "Háček u \(letter.character) končí \(Int(abs(off))) ‰ \(off < 0 ? "pod" : "nad") dotahem. Má být s ním v rovině nebo nepatrně výš.", "\(letter.character)\(letter.base)") }
                }
                // In proportion to the letter and to the carons of the other letters.
                let share = caron.height / letter.body.height
                number("háček / písmeno", share)
                if let plainCaron {
                    let size = area(letter.upper[0]) / max(1, area(plainCaron)), weight = stroke(letter.upper[0]) / max(1, stroke(plainCaron))
                    sizes.append((letter.character, size))
                    number("háček / háček č", size); number("síla háčku / č", weight)
                    if size < 0.5 || (letter.character != "ť" && share < 0.19) { add("Malý háček", "Háček u \(letter.character) je drobný: \(size < 0.5 ? "má \(Int(size * 100)) % plochy háčku u č, běžně to bývá kolem 70 %" : "zabírá \(Int(share * 100)) % výšky písmene, běžně to bývá kolem 30 %").", "\(letter.character)č") }
                    else if size > 1.2 || (letter.character != "ť" && share > 0.42) { add("Velký háček", "Háček u \(letter.character) je velký: \(size > 1.2 ? "má \(Int(size * 100)) % plochy háčku u č, běžně to bývá kolem 70 %" : "zabírá \(Int(share * 100)) % výšky písmene, běžně to bývá kolem 30 %").", "\(letter.character)č") }
                    else if weight < 0.78 || weight > 1.35 { add("Jiná síla háčku", "Háček u \(letter.character) má \(Int(weight * 100)) % síly háčku u č.", "\(letter.character)č") }
                }
                // The space after it: the next letter belongs close to the stem, under the caron.
                for pair in words[letter.character]! {
                    guard let with = set(pair, font, language.code), let without = set(plain(pair), font, language.code), let bare = set(String(letter.base), font), with.count == 2, without.count == 2 else { continue }
                    let hole = (with[1].x - without[1].x) / space
                    let kerned = abs(with[1].x - with[0].advance) > 1
                    let sameBearing = abs((with[0].advance - with[0].path.boundingBoxOfPath.maxX) - (bare[0].advance - bare[0].path.boundingBoxOfPath.maxX)) < 12
                    number("díra za háčkem", hole)
                    if hole > 0.5 { holes.append((pair, hole, !kerned && sameBearing)) }
                }
            }
            if let worst = holes.max(by: { $0.share < $1.share }) {
                let sample = ["ď": "Naďa hoďme", "ť": "labuťa ťal", "ľ": "ľad voľmi"][worst.pair.first!]!
                add("Díra za háčkem", "Za \(worst.pair.first!) je navíc \(Int(worst.share * 100)) % mezislovní mezery.\(worst.automatic ? " Odsazení je stejné jako u písmene bez háčku a kerning chybí, mezeru tedy nejspíš nikdo neladil." : "")", sample)
            }
            if let low = level.min(by: { $0.1 < $1.1 }), let high = level.max(by: { $0.1 < $1.1 }) {
                number("háčky ď ť ľ výška", high.1 - low.1)
                if high.1 - low.1 > 80 { add("Háčky v různé výšce", "Háček u \(high.0) končí o \(Int(high.1 - low.1)) ‰ výš než u \(low.0).", "\(high.0)\(low.0)", once: true) }
            }
            if let small = sizes.min(by: { $0.1 < $1.1 }), let large = sizes.max(by: { $0.1 < $1.1 }) {
                number("háčky ď ť ľ velikost", large.1 / small.1)
                if large.1 / small.1 > 1.3 { add("Různě velké háčky", "Háček u \(large.0) má o \(Int((large.1 / small.1 - 1) * 100)) % větší plochu než u \(small.0).", "\(large.0)\(small.0)", once: true) }
            }
        }

        // 2b. That caron is a wedge of its own, not the apostrophe: rozhoď and rozhod’ are different words.
        if ["cs", "sk"].contains(language.code), !onlyCapitals {
            var alike: [(letter: Character, same: CGFloat, small: CGFloat)] = []
            for letter in letters where besideStem.contains(letter.character) && letter.upper.count == 1 {
                guard let apostrophe = set("’", font, language.code)?.first, !apostrophe.path.isEmpty,
                      let whole = set(String(letter.character), font, language.code), let typed = set(String(letter.base) + "’", font, language.code), typed.count == 2 else { continue }
                let same = overlap(letter.upper[0], apostrophe.path), small = smallDifference(whole, typed)
                number("háček × apostrof", same); number("ď × d’ px (záporně)", -small)
                if same > 0.8 || small < 2.5 { alike.append((letter.character, same, small)) }
            }
            // Standing where the apostrophe would, the caron cannot be told from it; elsewhere only the shape is borrowed.
            if let worst = alike.min(by: { $0.small < $1.small }) {
                let base = marks(worst.letter)!.base, all = String(alike.map(\.letter))
                if worst.small < 2.5 { add("Háček k nerozeznání od apostrofu", "V textu o 10 bodech vypadá \(worst.letter) skoro stejně jako \(base)’. Týká se: \(String(alike.filter { $0.small < 2.5 }.map(\.letter))).", "\(worst.letter) \(base)’", once: true) }
                else { add("Háček má tvar apostrofu", "Háček má stejný tvar i velikost jako apostrof (shoda \(Int(alike.map(\.same).max()! * 100)) %), liší se jen polohou. Týká se: \(all).", "\(worst.letter) \(base)’", once: true) }
            }
        }

        // 3. Marks over (or under) the optical middle of the letter, as other fonts place this very mark on this letter.
        var stray: [(character: Character, off: CGFloat, below: Bool)] = []
        for letter in letters where letter.found == letter.expected && !besideStem.contains(letter.character) {
            for side in letter.sides(slant: slant) where !(side.below && "yY".contains(letter.base)) && letter.base != "L" {
                guard let norm = norms[side.key.precomposedStringWithCanonicalMapping] else { continue }
                let off = side.offsets[norm.axis] - norm.offset, room = max(35, 5 * norm.spread)
                number(side.below ? "osa dole / mez" : "osa / mez", abs(off) / room)
                if abs(off) > room { stray.append((letter.character, off, side.below)) }
            }
        }
        for (below, kind) in [(false, "Akcent mimo optický střed"), (true, "Znaménko dole mimo střed")] {
            let bad = stray.filter { $0.below == below }.sorted { abs($0.off) > abs($1.off) }
            if let worst = bad.first { add(kind, "Nejvíc u \(worst.character): proti běžnému usazení o \(Int(abs(worst.off))) ‰ \(worst.off < 0 ? "doleva" : "doprava").", String(bad.map(\.character).prefix(8))) }
        }

        for capital in [false, true] {
            let group = letters.filter { $0.character.isUppercase == capital && !besideStem.contains($0.character) && !"lthdkfb".contains($0.base) && $0.found == $0.expected && !$0.upper.isEmpty }
            // 4. One mark at one distance from every letter.
            for mark in centred.union(["\u{300}", "\u{301}", "\u{309}"]) {
                let gaps = group.filter { $0.marks == [mark] }.map { ($0.character, $0.upperBox.minY - $0.body.maxY) }
                guard gaps.count >= 3, let low = gaps.min(by: { $0.1 < $1.1 }), let high = gaps.max(by: { $0.1 < $1.1 }) else { continue }
                number("výška", high.1 - low.1)
                if high.1 - low.1 > 60 { add("Různá výška", "\(names[mark]!): u \(high.0) o \(Int(high.1 - low.1)) ‰ dál od písmene než u \(low.0).", String([low.0, high.0])) }
            }
        }

        if language.code == "vi" {
            // 4b. The tone stands right of the circumflex, on its sides or on top of it. All three are right, but one face keeps to one.
            var places: [String: [(Character, CGFloat)]] = [:]
            for letter in letters where letter.tone != nil && letter.found == letter.expected {
                let first = letter.upper[0].boundingBoxOfPath, second = letter.upper[1].boundingBoxOfPath
                let key = (letter.character.isUppercase ? "V" : "m") + String(String.UnicodeScalarView(letter.marks.filter { marksAbove[$0] != nil }))
                places[key, default: []].append((letter.character, second.midX - first.midX - slant * (second.midY - first.midY)))
            }
            for (_, group) in places.sorted(by: { $0.key < $1.key }) where group.count == 3 {
                let low = group.min { $0.1 < $1.1 }!, high = group.max { $0.1 < $1.1 }!
                number("vi tón kolísá", high.1 - low.1)
                if high.1 - low.1 > 60 { add("Tón kolísá", "Druhý akcent stojí u \(high.0) o \(Int(high.1 - low.1)) ‰ víc vpravo než u \(low.0).", String([low.0, high.0])) }
            }
            func side(_ letter: Character) -> CGFloat? {
                guard let l = letters.first(where: { $0.character == letter }), l.tone != nil else { return nil }
                let first = l.upper[0].boundingBoxOfPath, second = l.upper[1].boundingBoxOfPath
                return (second.midX - first.midX - slant * (second.midY - first.midY)) / first.width
            }
            if let acute = side("ấ"), let grave = side("ầ") {
                result.stacking = acute > 0.2 && grave > 0.2 ? "akcenty vpravo od stříšky" : acute * grave < 0 && abs(acute) > 0.2 && abs(grave) > 0.2 ? "akcenty po stranách stříšky" : abs(acute) <= 0.2 && abs(grave) <= 0.2 ? "akcenty nad stříškou" : "akcenty smíšeně"
            }

            // 4c. The horns of ơ and ư meet in ươ: one height, and not so long that they tear a gap before the next letter.
            for (o, u, plainO, plainU, word) in [("ơ", "ư", "o", "u", "ươ"), ("Ơ", "Ư", "O", "U", "ƯƠ")] {
                guard let a = set(o, font)?.first?.path.boundingBoxOfPath, let b = set(u, font)?.first?.path.boundingBoxOfPath,
                      let c = set(plainO, font)?.first?.path.boundingBoxOfPath, let d = set(plainU, font)?.first?.path.boundingBoxOfPath else { continue }
                number("rohy výška", abs(a.maxY - b.maxY)); number("rohy délka", abs((a.maxX - c.maxX) - (b.maxX - d.maxX)))
                if abs(a.maxY - b.maxY) > 50 { add("Nestejné rohy", "Roh u \(a.maxY > b.maxY ? o : u) sahá o \(Int(abs(a.maxY - b.maxY))) ‰ výš než u \(a.maxY > b.maxY ? u : o).", word) }
            }
            if let horned = set("ƯT", font, "vi"), let bare = set("UT", font, "vi"), let space = set("n n", font), horned.count == 2, bare.count == 2, space.count == 3,
               let body = set("U", font)?.first?.path.boundingBoxOfPath {
                let extra = (horned[1].path.boundingBoxOfPath.minX - horned[0].x - body.maxX) - (bare[1].path.boundingBoxOfPath.minX - bare[0].x - body.maxX)
                number("díra ƯT / mezera", extra / max(1, space[1].advance))
                if extra > space[1].advance * 0.9 { add("Dlouhý roh", "Roh u Ư odsune další písmeno skoro o celou mezislovní mezeru.", "ƯTU") }
            }
            // 4d. The dot below is the dot of i, never larger than the full stop.
            if let stop = set(".", font)?.first?.path, let dot = letters.first(where: { $0.character == "ạ" })?.lower.first, !stop.isEmpty {
                let ratio = dot.boundingBoxOfPath.width / stop.boundingBoxOfPath.width
                number("tečka dole / tečka", ratio)
                if ratio > 1.15 { add("Velká tečka dole", "Tečka pod písmenem je o \(Int(ratio * 100) - 100) % širší než tečka za větou.", "ạ.") }
            }
        }

        // 4e. Acute and grave mirror each other; neither they nor the circumflex reach past the letter.
        if abs(slant) < 0.02 {
            if let acute = letters.first(where: { $0.character == "é" })?.upper.first?.boundingBoxOfPath, let grave = letters.first(where: { $0.character == "è" })?.upper.first?.boundingBoxOfPath {
                let uneven = max(abs(acute.width - grave.width) / max(acute.width, grave.width), abs(acute.height - grave.height) / max(acute.height, grave.height))
                number("čárky zrcadlo", uneven)
                if uneven > 0.25 { add("Nesouměrné čárky", "Čárka a opačná čárka se liší velikostí o \(Int(uneven * 100)) %.", "éè") }
            }
            let out = letters.filter { $0.marks.count == 1 && ["\u{300}", "\u{301}", "\u{302}"].contains($0.marks[0]) && "aeouAEOU".contains($0.base) && !$0.upper.isEmpty && $0.found == $0.expected }
                .map { ($0.character, max($0.upperBox.maxX - $0.body.maxX, $0.body.minX - $0.upperBox.minX)) }
            if let worst = out.max(by: { $0.1 < $1.1 }) {
                number("přesah do strany", worst.1)
                if worst.1 > 40 { add("Akcent přečnívá", "Akcent u \(worst.0) sahá \(Int(worst.1)) ‰ vedle písmene.", String(out.filter { $0.1 > 40 }.map(\.0).prefix(6))) }
            }
        }

        // 4f. The bar of Đ crosses the middle of the capital.
        if language.letters.contains("Đ"), !onlyCapitals, abs(slant) < 0.02, let barred = set("Đ", font)?.first?.path, let bare = set("D", font)?.first?.path {
            let bar = barred.subtracting(bare, using: .winding).boundingBoxOfPath, box = bare.boundingBoxOfPath
            if bar.width > 20, bar.height > 5, bar.height < box.height * 0.4 {
                let off = (bar.midY - box.midY) / box.height
                number("příčka Đ", abs(off))
                if abs(off) > 0.12 { add("Příčka Đ mimo střed", "Příčka leží \(Int(abs(off) * 100)) % výšky verzálky \(off > 0 ? "nad" : "pod") středem.", "Đ") }
            }
        }

        // 4g. Small text: letters that only a mark tells apart have to differ by enough ink.
        var blurred: [(String, CGFloat)] = []
        for pair in twins[language.code] ?? [] {
            let two = pair.map { set(String($0), font, language.code) }
            guard let a = two[0], let b = two[1], a.count == 1, b.count == 1 else { continue }
            let difference = smallDifference(a, b)
            // Too little ink to see at all, or lost beside the ink of the letter.
            let share = difference / max(1, pixels(a).reduce(0, +))
            number("malé px (záporně)", -difference); number("malé podíl (záporně)", -share)
            if difference < 1.5 || share < 0.035 { blurred.append((pair, difference)) }
        }
        if let worst = blurred.min(by: { $0.1 < $1.1 }) {
            let pair = Array(worst.0)
            add("Splývá v malé velikosti", "Při 10 bodech se \(pair[0]) a \(pair[1]) skoro neliší\(blurred.count > 1 ? ", podobně " + blurred.filter { $0.0 != worst.0 }.map(\.0).joined(separator: ", ") : "").", blurred.prefix(4).map(\.0).joined(separator: " "))
        }

        // 5. Marks below: the dot clear of the letter, the comma not a cedilla.
        let dots = letters.filter { $0.marks.contains("\u{323}") && $0.lower.count == 1 && $0.base != "y" }.map { ($0.character, $0.body.minY - $0.lower[0].boundingBoxOfPath.maxY) }
        if let near = dots.min(by: { $0.1 < $1.1 }) {
            number("tečka dole blízko (záporně)", -near.1)
            if near.1 < 25 { add("Tečka dole nalepená", "Mezi \(near.0) a tečkou zbývá jen \(Int(near.1)) ‰.", String(near.0)) }
        }
        if language.code == "ro" {
            let fake = letters.filter { $0.marks.contains("\u{326}") && $0.found < 1 }.map(\.character)
            if !fake.isEmpty { add("Cedilla místo čárky", "Rumunština potřebuje čárku pod písmenem, ne přirostlou cedillu.", String(fake)) }
        }
        let loose = letters.filter { $0.marks == ["\u{328}"] && $0.found > 0 }.map(\.character)
        if !loose.isEmpty { add("Odtržený ocásek", "Ocásek není spojený s písmenem u: \(String(loose)).", String(loose.prefix(8))) }

        // 6. Weight of the accents against the strokes of the letters.
        if let stem = set("l", font)?.first, let bowl = set("c", font)?.first {
            if let dot = letters.first(where: { $0.character == "i" })?.upper.first {
                let ratio = stroke(dot) * 2 / max(1, stroke(stem.path))
                number("tečka i", ratio)
                if ratio < 0.9 { add("Slabá tečka", "Tečka na i má jen \(Int(ratio * 100)) % tloušťky dříku.", "ini") }
            }
            let thin = max(1, min(stroke(stem.path), stroke(bowl.path)))
            for mark in ["\u{30C}", "\u{302}", "\u{301}", "\u{303}", "\u{306}"] as [Unicode.Scalar] {
                guard let letter = letters.first(where: { $0.marks == [mark] && $0.upper.count == 1 && $0.character.isLowercase && !besideStem.contains($0.character) }) else { continue }
                let ratio = stroke(letter.upper[0]) / thin
                number("síla max", ratio); number("síla min (záporně)", -ratio)
                if ratio < 0.4 { add("Slabý akcent", "\(names[mark]!) má jen \(Int(ratio * 100)) % síly tahu písmene.", String(letter.character) + String(letter.base)) }
                if ratio > 1.35 { add("Těžký akcent", "\(names[mark]!) má \(Int(ratio * 100)) % síly tahu písmene.", String(letter.character) + String(letter.base)) }
            }
        }

        // 7. Collisions inside real words that the same words without accents do not have.
        for word in language.words.split(separator: " ").map(String.init) {
            guard let line = set(word, font, language.code) else { continue }
            if line.count < word.count {
                if language.code == "tr", word.hasPrefix("fi"), let bare = set("fı", font, "tr"), bare.count == 2, let joined = set("fi", font, "tr"), joined.count == 1, parts(joined[0].path).count == 1 { add("Slitek bere tečku", "Slitek fi smaže v turečtině rozdíl mezi i a ı.", "fikir") }
                continue
            }
            let bare = set(undotted(plain(word), font), font, language.code), text = Array(word)
            guard line.count == text.count else { continue }
            for i in 0..<(line.count - 1) where [text[i], text[i + 1]].contains(where: { marks($0) != nil || $0 == "i" || $0 == "j" }) {
                guard line[i].path.intersects(line[i + 1].path, using: .winding) else { continue }
                if let bare, bare.count == line.count, bare[i].path.intersects(bare[i + 1].path, using: .winding) { continue }
                add("Srážka v textu", "V „\(word)“ se dotýká „\(text[i])\(text[i + 1])“.", String(text[i...(i + 1)]))
            }
        }

        // 8. Kerning carried over to the accented letters.
        var kerned = 0, lost: [String] = []
        for pair in language.kerning {
            guard let a = set(plain(pair), font, language.code), let b = set(pair, font, language.code), a.count == 2, b.count == 2, a[1].x - a[0].advance < -20 else { continue }
            kerned += 1
            if abs(b[1].x - b[0].advance) < 1 { lost.append(pair) }
        }
        if kerned >= 2, lost.count * 2 > kerned { add("Chybí kerning", "Dvojice bez akcentu písmo vyrovnává, ale tyhle ne: \(lost.joined(separator: ", ")).", lost.prefix(2).map { plain($0) + " " + $0 }.joined(separator: " "), once: true) }

        // 9. Capitals against the font's own ascent: many apps cut off or overlap what stands above it.
        let tall = letters.filter { $0.character.isUppercase && !$0.upper.isEmpty }.map { ($0.character, $0.upperBox.maxY) }
        if let top = tall.max(by: { $0.1 < $1.1 }) {
            number("nad řádkem \(language.code == "vi" ? "vi" : "ostatní")", top.1 - ascent)
            let over = tall.filter { $0.1 > ascent + 60 }.map(\.0)
            if !over.isEmpty { add("Verzálky přesahují řádek", "Akcent u \(top.0) sahá \(Int(top.1 - ascent)) ‰ nad výšku řádku, kterou písmo hlásí. Může se uříznout nebo narazit do řádku nad ním.", String(over.prefix(6)) + "g", once: language.code != "vi") }
        }
    }
    return result.tested.isEmpty ? nil : result
}

func svg(_ text: String, _ font: CTFont, _ language: String = "cs") -> String {
    guard let glyphs = set(text, font, language), !glyphs.isEmpty else { return "" }
    var d = "", width: CGFloat = 0
    for glyph in glyphs {
        width = max(width, glyph.x + glyph.advance)
        if glyph.path.isEmpty { continue }
        width = max(width, glyph.path.boundingBoxOfPath.maxX)
        glyph.path.applyWithBlock { e in
            let p = e.pointee.points
            func f(_ n: Int) -> String { (0..<n).map { "\(Int(p[$0].x)) \(Int(-p[$0].y))" }.joined(separator: " ") }
            switch e.pointee.type {
            case .moveToPoint: d += "M" + f(1); case .addLineToPoint: d += "L" + f(1)
            case .addQuadCurveToPoint: d += "Q" + f(2); case .addCurveToPoint: d += "C" + f(3)
            default: d += "Z"
            }
        }
    }
    return "<svg viewBox='-40 -1150 \(Int(width) + 80) 1500' height='84'><path d='\(d)'/></svg>"
}
func html(_ s: String) -> String { s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;") }

let arguments = CommandLine.arguments.dropFirst().filter { !$0.hasPrefix("--") }
guard let output = arguments.first else { print("Usage: diacritics report.html [font files]"); exit(1) }
struct Orthography: Decodable { let id: String, orthographies: [[String]] }
let data = try JSONDecoder().decode([Orthography].self, from: Data(contentsOf: URL(fileURLWithPath: "Glyfontix/Resources/LatinLanguages.json")))
for i in languages.indices {
    guard let found = data.first(where: { $0.id == languages[i].iso }), let set = found.orthographies.first else { print("No letters for", languages[i].name); exit(1) }
    languages[i].letters = set.filter { $0.count == 1 }.map { Character($0) }
}
var fonts: [CTFont] = []
if arguments.count > 1 {
    for path in arguments.dropFirst() {
        let found = CTFontManagerCreateFontDescriptorsFromURL(URL(fileURLWithPath: path) as CFURL) as? [CTFontDescriptor] ?? []
        if let first = found.first { fonts.append(CTFontCreateWithFontDescriptor(first, em, nil)) }
    }
} else {
    for family in (CTFontManagerCopyAvailableFontFamilyNames() as! [String]).sorted() where !family.hasPrefix(".") {
        guard let member = (NSFontManager.shared.availableMembers(ofFontFamily: family) ?? []).min(by: { a, b in
            func rank(_ m: [Any]) -> Int { abs((m[2] as! Int) - 5) + ((m[3] as! Int) & 1) * 20 + ((m[3] as! Int) & 64 != 0 ? 10 : 0) }
            return rank(a) < rank(b)
        }) else { continue }
        let font = CTFontCreateWithName(member[0] as! CFString, em, nil)
        if CTFontCopyPostScriptName(font) as String == member[0] as! String { fonts.append(font) }
    }
}
let start = Date()
// Core Text fonts may be read from several threads; each writes only its own place.
nonisolated(unsafe) let all = fonts
let places = UnsafeMutablePointer<Result?>.allocate(capacity: all.count)
places.initialize(repeating: nil, count: all.count)
nonisolated(unsafe) let slots = places
DispatchQueue.concurrentPerform(iterations: all.count) { slots[$0] = measure(all[$0]) }
let results = (0..<all.count).compactMap { places[$0] }.sorted { $0.name < $1.name }
print("Families \(fonts.count), tested \(results.count), seconds", String(format: "%.1f", Date().timeIntervalSince(start)))
if calibrating {
    var values: [String: [Int: [Double]]] = [:]
    for r in results { for (key, value) in r.numbers { let cut = key.lastIndex(of: "|")!; values[String(key[..<cut]), default: [:]][axisNames.firstIndex(of: String(key[key.index(after: cut)...]))!, default: []].append(value) } }
    func middle(_ v: [Double]) -> Double { v.sorted()[v.count / 2] }
    var norms: [String: Norm] = [:], used: [Int: Int] = [:]
    for (key, axes) in values where axes[0]!.count >= 20 {
        let all = axes.map { axis, v in let m = middle(v); return Norm(axis: axis, offset: (m * 10).rounded() / 10, spread: (middle(v.map { abs($0 - m) }) * 10).rounded() / 10, fonts: v.count) }
        // The guess fonts agree on best; among equals the one nearest to zero.
        let best = all.min { ($0.spread + abs($0.offset) / 20) < ($1.spread + abs($1.offset) / 20) }!
        norms[key.precomposedStringWithCanonicalMapping] = best; used[best.axis, default: 0] += 1
    }
    let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
    try encoder.encode(norms).write(to: normsFile)
    print("Norms", norms.count, "by guess", used.sorted { $0.value > $1.value }.map { "\(axisNames[$0.key]) \($0.value)" }, "median spread", middle(norms.values.map(\.spread)), "largest", norms.values.map(\.spread).max()!)
    exit(0)
}
for language in languages {
    let tested = results.filter { $0.tested.contains(language.code) }
    print(language.name.padding(toLength: 14, withPad: " ", startingAt: 0), "tested", tested.count, " clean", tested.filter { r in !r.findings.contains { $0.languages.contains(language.code) } }.count)
}
for (kind, found) in Dictionary(grouping: results.flatMap { r in r.findings.map { ($0.kind, r.name) } }, by: { $0.0 }).sorted(by: { $0.value.count > $1.value.count }) {
    print(kind.padding(toLength: 26, withPad: " ", startingAt: 0), Swift.Set(found.map(\.1)).count, "families")
}
let pairs = Dictionary(grouping: results.flatMap { r in r.findings.filter { $0.kind == "Srážka v textu" }.map(\.sample) }, by: { $0 }).mapValues(\.count)
print("Vietnamese stacking:", Dictionary(grouping: results.filter { !$0.stacking.isEmpty }, by: \.stacking).mapValues(\.count))
print("Pairs:", pairs.sorted { $0.value > $1.value }.prefix(24).map { "\($0.key) \($0.value)" }.joined(separator: ", "))
for key in Swift.Set(results.flatMap { $0.numbers.keys }).sorted() {
    let v = results.compactMap { $0.numbers[key] }.sorted()
    print(key.padding(toLength: 20, withPad: " ", startingAt: 0), "n \(v.count)", [0.02, 0.1, 0.5, 0.9, 0.98].map { String(format: "%.2f", v[Int(Double(v.count - 1) * $0)]) }.joined(separator: "  "))
}
if arguments.count > 1 { for r in results { print(r.name, r.tested.count, "→", r.findings.map { "\($0.kind) [\($0.sample)] \($0.languages.joined(separator: ","))" }) } }

var page = """
<!doctype html><html lang='cs'><meta charset='utf-8'><title>Zkouška diakritiky</title><style>
body{font:15px/1.45 -apple-system,sans-serif;background:#E8EDDF;color:#242423;max-width:1100px;margin:32px auto;padding:0 24px}
section{background:#F4F6EF;border-radius:16px;padding:16px 20px;margin:12px 0}h2{font-size:18px;margin:0 0 8px}
.f{display:inline-block;vertical-align:top;width:310px;margin:8px 16px 8px 0}.f b{color:#C2461F;display:block}.f small{color:#5E615A}svg{max-width:310px;display:block}
section>svg{max-width:100%}.off{display:none!important}select{font:inherit;padding:4px 8px}
</style><h1>Zkouška diakritiky</h1><p>Prototyp. Nálezy jsou místa ke kontrole, ne verdikt: neobvyklý akcent může být záměr.</p>
<p>Jazyk <select id='l'><option value=''>všechny</option>\(languages.map { "<option value='\($0.code)'>\($0.name)</option>" }.joined())</select> <span id='n'></span></p>
"""
for r in results.sorted(by: { $0.findings.count > $1.findings.count }) {
    page += "<section data-t='\(r.tested.joined(separator: " "))'><h2>\(html(r.name))</h2>"
    for language in languages where r.tested.contains(language.code) && (language.code == "cs" || language.code == "vi" || r.findings.contains { $0.languages.contains(language.code) }) {
        page += "<div data-s='\(language.code)'>\(svg(language.sample, r.font, language.code))\(language.code == "vi" && !r.stacking.isEmpty ? "<small>Skládání: \(r.stacking)</small>" : "")</div>"
    }
    for f in r.findings { page += "<div class='f' data-f='\(f.languages.joined(separator: " "))'>\(svg(f.sample, r.font, f.languages[0]))<b>\(f.kind)</b>\(html(f.note))<br><small>\(f.languages.map { c in languages.first { $0.code == c }!.name }.joined(separator: ", "))</small></div>" }
    page += "</section>"
}
page += """
<script>
const pick=document.getElementById('l');
function show(){const l=pick.value;let tested=0,clean=0;
for(const s of document.querySelectorAll('section')){const t=!l||s.dataset.t.split(' ').includes(l);let n=0;
for(const f of s.querySelectorAll('.f')){const on=!l||f.dataset.f.split(' ').includes(l);f.classList.toggle('off',!on);n+=on}
for(const d of s.querySelectorAll('[data-s]'))d.classList.toggle('off',l?d.dataset.s!==l:!['cs','vi'].includes(d.dataset.s));
s.classList.toggle('off',!t||!n);tested+=t;clean+=t&&!n}
document.getElementById('n').textContent=`změřeno ${tested} rodin, bez nálezu ${clean}`}
pick.onchange=show;if(location.hash)pick.value=location.hash.slice(1);show()</script></html>
"""
try page.write(toFile: output, atomically: true, encoding: .utf8)
print("Report", output)
