// The quality mark: the worst finding decides, scripts are not rated, and the facts beside it read the right things.
import CoreText
import Foundation
import SwiftUI

var failures = 0
@MainActor func check(_ ok: Bool, _ name: String) { if !ok { print("FAIL", name); failures += 1 } }

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Glyfontix/Resources")
guard let test = try DiacriticsTest(norms: Data(contentsOf: root.appendingPathComponent("DiacriticsNorms.json")), languages: Data(contentsOf: root.appendingPathComponent("LatinLanguages.json"))) else {
    print("FAIL the norms or the languages cannot be read"); exit(1)
}

func finding(_ kind: DiacriticsTest.Kind, _ level: DiacriticsTest.Level? = nil) -> DiacriticsTest.Finding {
    .init(kind: kind, note: "", specimen: "ď", marked: [], preview: "ď", level: level ?? kind.level)
}
func verdict(_ findings: [DiacriticsTest.Finding], _ category: FontCategory = .sans, supported: Bool = true) -> QualityVerdict {
    QualityVerdict(.init(supported: supported, findings: findings), category: category)
}
check(verdict([]) == .good, "nothing found is good")
check(verdict([finding(.lostKerning), finding(.caronLevel), finding(.caronUneven)]) == .good, "small things leave it good")
check(verdict([finding(.lostKerning), finding(.caronHole)]) == .check, "a hole after ď asks for a check")
check(verdict([finding(.caronHole), finding(.plainCaron)]) == .fault, "the worst finding decides")
check(verdict([finding(.overlap, .note)]) == .good, "a collision counts by its own level")
check(verdict([finding(.plainCaron)], .script) == .unrated && verdict([], .other) == .unrated, "scripts and decorative faces are not rated")
check(verdict([finding(.plainCaron)], .sans, supported: false) == .unsupported && verdict([], .script, supported: false) == .unsupported, "a missing language is not a fault")
// How much of the mark is filled, so that it reads without colour.
func filled(_ verdict: QualityVerdict) -> Double {
    let path = QualityShape(verdict: verdict).path(in: CGRect(x: 0, y: 0, width: 100, height: 100))
    var inside = 0
    for x in stride(from: 1.0, to: 100, by: 2) { for y in stride(from: 1.0, to: 100, by: 2) where path.contains(CGPoint(x: x, y: y)) { inside += 1 } }
    return Double(inside) / 2500
}
check(filled(.good) + 0.12 < filled(.check) && filled(.check) + 0.12 < filled(.fault), "the mark fills up as trouble grows")
let fills = QualityVerdict.allCases.map(filled).sorted()
check(zip(fills, fills.dropFirst()).allSatisfy { $1 - $0 > 0.04 }, "each state has its own shape: \(fills)")
check(verdict([finding(.smallAccents), finding(.nearAccents), finding(.farAccents), finding(.ogonekOut), finding(.ogonekShort), finding(.dotLevel)]) == .good, "size and place against the literature are notes")
check(QualityLanguage.code("pl") == "pl" && DiacriticsTest.languages.contains { $0.code == QualityLanguage.code("xx") }, "an unknown language falls back")

// Fonts of macOS looked at by eye.
for (name, category, expected) in [("Palatino-Roman", FontCategory.serif, QualityVerdict.fault), ("HelveticaNeue", .sans, .fault), ("TimesNewRomanPSMT", .serif, .check),
                                   ("Didot", .serif, .check), ("ArialMT", .sans, .good), ("Baskerville", .serif, .good), ("Rockwell-Regular", .slab, .good), ("Avenir-Book", .sans, .check)] {
    let font = CTFontCreateWithName(name as CFString, 12, nil)
    guard CTFontCopyPostScriptName(font) as String == name else { continue }
    let got = QualityVerdict(test.measure(font, language: "cs"), category: category)
    check(got == expected, "\(name) is \(expected), not \(got)")
}

func facts(_ name: String) -> QualityFacts { QualityFacts.read(CTFontCreateWithName(name as CFString, 12, nil)) }
let arial = facts("ArialMT"), palatino = facts("Palatino-Roman"), courier = facts("CourierNewPSMT"), italic = facts("TimesNewRomanPS-ItalicMT")
check(arial.kerned == true && arial.stemSpread.map { $0 < 2 } == true && arial.broken.isEmpty, "Arial: kerned, even stems, smooth curves: \(arial)")
check(facts("Georgia").kerned == false, "Georgia has no kerning")
check(courier.kerned == nil, "a fixed-width font has no use for kerning")
check(italic.stemSpread == nil, "the stems of an italic are not compared")
check(arial.lineDifference.map { $0 < 6 } == true && palatino.lineDifference.map { $0 > 10 } == true, "the line height of Palatino differs between systems: \(palatino)")
// Two curves that meet at 6° break, a smooth joint and a corner do not.
func joint(_ degrees: CGFloat) -> CGPath {
    let path = CGMutablePath(), a = degrees * .pi / 180
    path.move(to: .zero)
    path.addCurve(to: CGPoint(x: 200, y: 200), control1: CGPoint(x: 0, y: 100), control2: CGPoint(x: 100, y: 200))
    path.addCurve(to: CGPoint(x: 400, y: 0), control1: CGPoint(x: 200 + 100 * cos(a), y: 200 - 100 * sin(a)), control2: CGPoint(x: 400, y: 100))
    path.addLine(to: .zero); path.closeSubpath()
    return path
}
check(!QualityFacts.breaks(joint(0)) && QualityFacts.breaks(joint(6)) && !QualityFacts.breaks(joint(40)), "only a slight turn is a break")

// How the mark spreads over the fonts of macOS: it says something only while every colour is common enough.
var spread: [QualityVerdict: Int] = [:]
let folder = URL(fileURLWithPath: "/System/Library/Fonts/Supplemental")
for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
    for descriptor in CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor] ?? [] {
        let font = CTFontCreateWithFontDescriptor(descriptor, 100, nil)
        spread[QualityVerdict(test.measure(font, language: "cs"), category: FontClassifier.classify(font, familyName: CTFontCopyFamilyName(font) as String)), default: 0] += 1
    }
}
print("Czech:", QualityVerdict.allCases.map { "\($0) \(spread[$0] ?? 0)" }.joined(separator: ", "))
let rated = [QualityVerdict.good, .check, .fault].map { spread[$0] ?? 0 }
check(rated.allSatisfy { $0 * 20 > rated.reduce(0, +) }, "each colour is at least 5 % of the rated styles")
print(failures == 0 ? "Quality OK" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
