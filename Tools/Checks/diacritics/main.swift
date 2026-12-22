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

/// A copy of a TrueType font with the points of one accented letter moved. Nil when the font is built otherwise.
func damaged(_ data: Data, _ letter: Character, font: CTFont, advance: Int = 0, move: (_ x: Int, _ y: Int) -> (Int, Int)?) -> CTFont? {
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

var tried = 0
for name in ["Arial", "Verdana", "Tahoma", "Georgia", "Times New Roman", "Trebuchet MS"] {
    let url = folder.appendingPathComponent(name + ".ttf")
    guard let data = try? Data(contentsOf: url), let descriptor = CTFontManagerCreateFontDescriptorFromData(data as CFData) else { continue }
    let font = CTFontCreateWithFontDescriptor(descriptor, 12, nil), unit = Int(CTFontGetUnitsPerEm(font))
    for language in ["cs", "sk", "pl", "de", "vi"] {
        let report = test.measure(font, language: language)
        guard report.supported else { continue }
        check(!report.findings.contains { $0.kind == .joined || $0.kind == .plainCaron }, "\(name) has no fault in \(language)")
        check(report.findings.map(\.kind).count == Set(report.findings.map(\.kind)).count, "\(name): each kind once in \(language)")
        check(report.findings.map(\.kind.level.rawValue) == report.findings.map(\.kind.level.rawValue).sorted(), "\(name): faults come first in \(language)")
        for finding in report.findings {
            check(!finding.preview.isEmpty && !finding.specimen.isEmpty, "\(name): \(finding.kind) has words to show")
            check(finding.marked.allSatisfy(finding.specimen.contains), "\(name): \(finding.kind) marks what it shows: \(finding.marked) in \(finding.specimen)")
        }
    }
    let clean = Set(test.measure(font, language: "cs").findings.map(\.kind))
    func expect(_ kind: DiacriticsTest.Kind, _ what: String, _ copy: CTFont?) {
        guard let copy, !clean.contains(kind) else { return }
        tried += 1
        check(test.measure(copy, language: "cs").findings.contains { $0.kind == kind }, "\(name): \(what) is found")
    }
    func em(_ thousandths: Int) -> Int { thousandths * unit / 1000 }
    expect(.offCentre, "č with its caron moved right", damaged(data, "č", font: font) { ($0 + em(90), $1) })
    expect(.unevenHeight, "š with a high caron", damaged(data, "š", font: font) { ($0, $1 + em(100)) })
    expect(.joined, "ě with its caron in the letter", damaged(data, "ě", font: font) { ($0, $1 - em(170)) })
    expect(.caronLevel, "ď with a low caron", damaged(data, "ď", font: font) { ($0, $1 - em(70)) })
    expect(.caronLevel, "ď with a high caron", damaged(data, "ď", font: font) { ($0, $1 + em(80)) })
    expect(.caronHole, "a gap after ď", damaged(data, "ď", font: font, advance: em(260)) { _, _ in nil })
}
check(tried >= 12, "enough damaged copies were tried (\(tried))")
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
