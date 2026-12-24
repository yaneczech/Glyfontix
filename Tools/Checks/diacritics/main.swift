// The Diacritics tab measures fonts that come with macOS and copies of them with one accent moved, resized or spaced badly.
import CoreText
import Foundation

var failures = 0
@MainActor func check(_ ok: Bool, _ name: String) { if !ok { print("FAIL", name); failures += 1 } }

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Glyfontix/Resources")
guard let test = try DiacriticsTest(norms: Data(contentsOf: root.appendingPathComponent("DiacriticsNorms.json")), languages: Data(contentsOf: root.appendingPathComponent("LatinLanguages.json"))) else {
    print("FAIL the norms or the languages cannot be read"); exit(1)
}
let folder = URL(fileURLWithPath: "/System/Library/Fonts/Supplemental")

/// A copy of a TrueType font with the points of one accented letter moved, or its accent swapped for another character (`part`). Nil when the font is built otherwise.
func damaged(_ data: Data, _ letter: Character, font: CTFont, advance: Int = 0, part: Character? = nil, move: (_ x: Int, _ y: Int) -> (Int, Int)?) -> CTFont? {
    var bytes = [UInt8](data)
    func u16(_ i: Int) -> Int { Int(bytes[i]) << 8 | Int(bytes[i + 1]) }
    func s16(_ i: Int) -> Int { Int(Int16(truncatingIfNeeded: u16(i))) }
    func u32(_ i: Int) -> Int { u16(i) << 16 | u16(i + 2) }
    func put(_ value: Int, _ i: Int) { bytes[i] = UInt8(truncatingIfNeeded: value >> 8); bytes[i + 1] = UInt8(truncatingIfNeeded: value) }
    var tables: [String: Int] = [:]
    for i in 0..<u16(4) { let at = 12 + i * 16; tables[String(decoding: bytes[at..<at + 4], as: UTF8.self)] = u32(at + 8) }
    guard let head = tables["head"], let loca = tables["loca"], let glyf = tables["glyf"], let hhea = tables["hhea"], let hmtx = tables["hmtx"] else { return nil }
    var unit = Array(String(letter).utf16), glyph: [CGGlyph] = [0]
    guard CTFontGetGlyphsForCharacters(font, &unit, &glyph, 1) else { return nil }
    let id = Int(glyph[0]), long = u16(head + 50) == 1
    let at = glyf + (long ? u32(loca + id * 4) : u16(loca + id * 2) * 2)
    if advance != 0, id < u16(hhea + 34) { put(u16(hmtx + id * 4) + advance, hmtx + id * 4) }
    // Accented letters of these fonts are composites: the last part is the accent, placed by an offset.
    if s16(at) < 0 {
        var place = at + 10
        while true {
            let flags = u16(place), words = flags & 1 != 0, last = flags & 0x20 == 0
            if last, let part {
                var unit = Array(String(part).utf16), other: [CGGlyph] = [0]
                guard CTFontGetGlyphsForCharacters(font, &unit, &other, 1) else { return nil }
                put(Int(other[0]), place + 2)
            }
            if last, flags & 2 != 0 {
                let x = words ? s16(place + 4) : Int(Int8(bitPattern: bytes[place + 4])), y = words ? s16(place + 6) : Int(Int8(bitPattern: bytes[place + 5]))
                if let (nx, ny) = move(x, y) {
                    if words { put(nx, place + 4); put(ny, place + 6) }
                    else { guard abs(nx) < 128, abs(ny) < 128 else { return nil }; bytes[place + 4] = UInt8(bitPattern: Int8(nx)); bytes[place + 5] = UInt8(bitPattern: Int8(ny)) }
                }
            }
            if last { break }
            place += 4 + (words ? 4 : 2) + (flags & 8 != 0 ? 2 : flags & 0x40 != 0 ? 4 : flags & 0x80 != 0 ? 8 : 0)
        }
    } else if move(0, 0) != nil { return nil }
    guard let descriptor = CTFontManagerCreateFontDescriptorFromData(Data(bytes) as CFData) else { return nil }
    return CTFontCreateWithFontDescriptor(descriptor, 12, nil)
}

var tried = 0, ogoneks = 0, kreskas = 0, blocked = 0
var proportions: Set<DiacriticsTest.Kind> = []
func glyph(_ character: Character, _ font: CTFont) -> CGGlyph {
    var unit = Array(String(character).utf16), glyph: [CGGlyph] = [0]
    CTFontGetGlyphsForCharacters(font, &unit, &glyph, 1)
    return glyph[0]
}
for name in ["Arial", "Verdana", "Tahoma", "Georgia", "Times New Roman", "Trebuchet MS"] {
    let url = folder.appendingPathComponent(name + ".ttf")
    guard let data = try? Data(contentsOf: url), let descriptor = CTFontManagerCreateFontDescriptorFromData(data as CFData) else { continue }
    let font = CTFontCreateWithFontDescriptor(descriptor, 12, nil), unit = Int(CTFontGetUnitsPerEm(font))
    for language in ["cs", "sk", "pl", "de", "vi"] {
        let report = test.measure(font, language: language)
        guard report.supported else { continue }
        check(!report.findings.contains { $0.kind == .joined || $0.kind == .plainCaron }, "\(name) has no fault in \(language)")
        check(report.findings.map(\.kind).count == Set(report.findings.map(\.kind)).count, "\(name): each kind once in \(language)")
        check(report.findings.map(\.level.rawValue) == report.findings.map(\.level.rawValue).sorted(), "\(name): faults come first in \(language)")
        for finding in report.findings {
            check(!finding.preview.isEmpty && !finding.specimen.isEmpty, "\(name): \(finding.kind) has words to show")
            check(finding.marked.allSatisfy(finding.specimen.contains), "\(name): \(finding.kind) marks what it shows: \(finding.marked) in \(finding.specimen)")
        }
    }
    let clean = Set(test.measure(font, language: "cs").findings.map(\.kind))
    func expect(_ kind: DiacriticsTest.Kind, _ what: String, _ copy: CTFont?, _ language: String = "cs") {
        guard let copy, !(language == "cs" ? clean : Set(test.measure(font, language: language).findings.map(\.kind))).contains(kind) else { return }
        tried += 1
        if [.ogonekOut, .ogonekShort, .dotLevel].contains(kind) { proportions.insert(kind) }
        check(test.measure(copy, language: language).findings.contains { $0.kind == kind }, "\(name): \(what) is found")
    }
    func em(_ thousandths: Int) -> Int { thousandths * unit / 1000 }
    expect(.offCentre, "č with its caron moved right", damaged(data, "č", font: font) { ($0 + em(90), $1) })
    expect(.unevenHeight, "š with a high caron", damaged(data, "š", font: font) { ($0, $1 + em(100)) })
    expect(.joined, "ě with its caron in the letter", damaged(data, "ě", font: font) { ($0, $1 - em(170)) })
    expect(.caronLevel, "ď with a low caron", damaged(data, "ď", font: font) { ($0, $1 - em(70)) })
    expect(.caronLevel, "ď with a high caron", damaged(data, "ď", font: font) { ($0, $1 + em(80)) })
    // An apostrophe beside Ť: from the middle of the letter to its right edge, and up to the capital height.
    let wide = Int(CTFontGetBoundingRectsForGlyphs(CTFontCreateCopyWithAttributes(font, CGFloat(unit), nil, nil), .horizontal, [glyph("T", font)], nil, 1).maxX)
    expect(.capitalCaron, "Ť with an apostrophe", damaged(data, "Ť", font: font, part: "’") { _, _ in (wide, em(60)) })
    // A caron of ť above that of ď is right, one below by as much is not.
    if let high = damaged(data, "ť", font: font, move: { ($0, $1 + em(150)) }) {
        check(!test.measure(high, language: "cs").findings.contains { $0.note.contains("Háček u ť končí") }, "\(name): a high caron on ť is allowed")
    }
    // Lowered bit by bit, the ogonek first meets the letter edge to edge and only then comes off.
    let drops = (0...60).map { $0 * 5 }
    func loose(_ drop: Int) -> Bool? { damaged(data, "ą", font: font) { ($0, $1 - em(drop)) }.map { test.measure($0, language: "pl").findings.contains { $0.kind == .looseOgonek } } }
    if let first = loose(0), !first, let last = loose(300) {
        ogoneks += 1
        check(last, "\(name): an ogonek off its letter is found")
        if let apart = drops.first(where: { loose($0) == true }), let copy = damaged(data, "ą", font: font, move: { ($0, $1 - em(apart)) }) {
            let shapes = DiacriticsTest.glyphs("ą", DiacriticsTest.measuring(copy), "pl").map { DiacriticsTest.parts($0[0].path).count } ?? 0
            check(shapes == 2, "\(name): an ogonek called loose stands apart")
        }
    }
    expect(.ogonekOut, "an ogonek past the letter", damaged(data, "ą", font: font) { ($0 + em(90), $1) }, "pl")
    expect(.ogonekShort, "a short ogonek", damaged(data, "ą", font: font) { ($0, $1 + em(90)) }, "pl")
    expect(.dotLevel, "ä with high dots", damaged(data, "ä", font: font) { ($0, $1 + em(110)) }, "de")
    // An acute a little to the right is a fault of Czech ó and the proper kreska of Polish ó.
    if let right = damaged(data, "ó", font: font, move: { ($0 + em(95), $1) }), !clean.contains(.offCentre), test.measure(right, language: "cs").findings.contains(where: { $0.kind == .offCentre && $0.specimen.contains("ó") }) {
        kreskas += 1
        check(!test.measure(right, language: "pl").findings.contains { $0.kind == .offCentre && $0.specimen.contains("ó") }, "\(name): a kreska may stand further right")
    }
    // Tě without kerning is a finding only while the caron has room beside T.
    func unkerned(_ font: CTFont) -> Bool { test.measure(font, language: "cs").findings.contains { $0.kind == .lostKerning && $0.note.contains("Tě") } }
    if unkerned(font), let wide = damaged(data, "ě", font: font, move: { ($0 - em(230), $1) }) {
        blocked += 1
        check(!unkerned(wide), "\(name): an accent in the way excuses missing kerning")
    }
    expect(.caronHole, "a gap after ď", damaged(data, "ď", font: font, advance: em(260)) { _, _ in nil })
}
check(tried >= 12, "enough damaged copies were tried (\(tried))")
check(ogoneks >= 1, "an ogonek was taken off its letter")
check(proportions.count == 3, "each rule of place was tried: \(proportions)")
check(kreskas >= 1 && blocked >= 1, "the kreska (\(kreskas)) and the blocked kerning (\(blocked)) were tried")
// Flat, close and distant accents, and a face that has none of it.
func kinds(_ name: String) -> Set<DiacriticsTest.Kind> { Set(test.measure(CTFontCreateWithName(name as CFString, 12, nil), language: "cs").findings.map(\.kind)) }
check(kinds("Impact").isSuperset(of: [.smallAccents, .nearAccents]), "Impact: flat accents close to the letters")
check(kinds("Didot").contains(.farAccents), "Didot: accents far above the letters")
check(kinds("Georgia").isDisjoint(with: [.smallAccents, .nearAccents, .farAccents, .dotLevel]), "Georgia: accents of common size and place")
// Two halves of a letter that meet edge to edge are joined.
do {
    let bowl = CGPath(rect: CGRect(x: 0, y: 0, width: 400, height: 500), transform: nil)
    func letter(_ gap: CGFloat) -> DiacriticsTest.Letter {
        let hook = CGPath(rect: CGRect(x: 250, y: -200 - gap, width: 120, height: 200), transform: nil)
        return .init(character: "ą", base: "a", marks: ["\u{328}"], body: bowl.boundingBoxOfPath, upper: [], lower: [hook], shape: bowl, found: 1, expected: 0)
    }
    check(!letter(0).looseOgonek && letter(10).looseOgonek, "an ogonek that meets its letter edge to edge is joined")
}
// Slanted scripts carry the ordinary caron of Ď and Ť far to the right.
for name in ["BrushScriptMT", "SnellRoundhand", "SnellRoundhand-Bold", "SnellRoundhand-Black"] {
    check(!test.measure(CTFontCreateWithName(name as CFString, 12, nil), language: "cs").findings.contains { $0.kind == .capitalCaron }, "\(name): the caron of its capitals is an ordinary one")
}
// The barred l is wider than l: its pairs are looked at too.
func collides(_ name: String, _ language: String, _ pair: String) -> Bool {
    test.measure(CTFontCreateWithName(name as CFString, 12, nil), language: language).findings.contains { [.touch, .collision, .overlap].contains($0.kind) && $0.note.contains(pair) }
}
check(collides("GillSans-Bold", "pl", "łt") || collides("AmericanTypewriter", "pl", "łt") || collides("DINCondensed-Bold", "pl", "łt"), "ł running into t is found")
print("\(tried) damaged copies measured")

let arial = CTFontCreateWithName("Arial" as CFString, 12, nil)
let start = ContinuousClock.now
for language in DiacriticsTest.languages { _ = test.measure(arial, language: language.code) }
let time = start.duration(to: .now)
print("14 languages in one font: \(time)")
check(time < .seconds(3), "measuring is quick")
check(!test.measure(CTFontCreateWithName("Zapfino" as CFString, 12, nil), language: "xx").supported, "an unknown language is not measured")
if let symbols = Optional(CTFontCreateWithName("Symbol" as CFString, 12, nil)) { check(!test.measure(symbols, language: "cs").supported, "a font without the letters is not measured") }
print(failures == 0 ? "Diacritics OK" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
