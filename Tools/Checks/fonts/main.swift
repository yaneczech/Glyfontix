import CoreText
import Foundation

// Classification by name, and the limits of pairing. Uses fonts that ship with macOS.
nonisolated(unsafe) var failures = 0
func check(_ condition: Bool, _ message: String) {
    if !condition { failures += 1; print("FAIL: \(message)") }
}

let names: [(String, FontCategory?)] = [
    ("Monotype Corsiva", .script), ("Source Code Pro", .mono), ("JetBrains Mono", .mono), ("PT Mono", .mono),
    ("Times New Roman", .serif), ("Romana", nil), ("Monofur", nil), ("Codex", nil), ("Pendulum", nil),
    ("Permanent Marker", .handwritten), ("Alexander Quill", .handwritten), ("Papyrus", .other), ("Herculanum", .other),
    ("Snell Roundhand", .script), ("FreightSans Pro", .sans), ("Museo Slab", .slab), ("Apple Color Emoji", .emoji)
]
for (family, expected) in names {
    let found = FontClassifier.byName(family)
    check(found == expected, "\(family) by name: \(found?.rawValue ?? "none"), expected \(expected?.rawValue ?? "none")")
}

func profile(_ name: String, _ category: FontCategory, weights: [Int], as family: String? = nil) -> PairProfile {
    let font = CTFontCreateWithName(name as CFString, 100, nil)
    let faces = weights.map { FaceMetrics(id: "\(name)-\($0)", weight: $0, width: 5, italic: false) }
    return PairProfile.make(family: family ?? name, category: category, measurements: FontClassifier.measure(font), font: font, faces: faces)
}

let georgia = profile("Georgia", .serif, weights: [400, 700])
let helvetica = profile("Helvetica", .sans, weights: [300, 400, 700])
let black = profile("Verdana", .sans, weights: [900], as: "Verdana Black only")
let sample = "Hamburgefonts 123"
let engine = PairingEngine()
let texts = engine.suggestions(for: georgia, role: .text, among: [georgia, helvetica, black], sample: sample).map(\.text)
check(texts == ["Helvetica"], "text faces for a Georgia heading: \(texts); a family with only a heavy style must not set text")
check(engine.evaluate(heading: black, text: georgia, among: [georgia, black], sample: sample) != nil, "a heavy family may set a heading")

// The x-height comes from the drawn letters, so a font that states it wrongly is measured right.
let din = CTFontCreateWithName("DINAlternate-Bold" as CFString, 1000, nil)
if CTFontCopyPostScriptName(din) as String == "DINAlternate-Bold" {
    let x = profile("DINAlternate-Bold", .sans, weights: [700]).xHeight
    check(x > 0.45 && x < 0.56, "x-height of DIN Alternate: \(x)")
}

print(failures == 0 ? "fonts: PASS" : "fonts: \(failures) failures")
exit(failures == 0 ? 0 : 1)
