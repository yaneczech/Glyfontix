import CryptoKit
import CoreGraphics
import CoreText
import Foundation

/// One style's place in its family: OS/2 weight and width class, and whether it is italic.
struct FaceMetrics: Sendable, Hashable, Codable {
    let id: String
    let weight: Int
    let width: Int
    let italic: Bool

    /// The family's book style: upright, normal width (OS/2 5) first, then the weight nearest 400.
    /// Width comes first, so Futura is measured in its Book, not in Condensed Medium.
    static func regular(of faces: [FaceMetrics]) -> FaceMetrics? {
        let upright = faces.filter { !$0.italic }
        return (upright.isEmpty ? faces : upright).min {
            (abs($0.width - 5), abs($0.weight - 400)) < (abs($1.width - 5), abs($1.weight - 400))
        }
    }

    /// Reads the OS/2 table; without one, Core Text's weight trait (-1…1) is mapped onto 100…900.
    static func read(_ font: CTFont, id: String) -> FaceMetrics {
        let italic = CTFontGetSymbolicTraits(font).contains(.traitItalic)
        if let table = CTFontCopyTable(font, CTFontTableTag(kCTFontTableOS2), []) as Data?, table.count >= 8 {
            let bytes = [UInt8](table.prefix(8))
            return FaceMetrics(id: id, weight: Int(bytes[4]) << 8 | Int(bytes[5]), width: Int(bytes[6]) << 8 | Int(bytes[7]), italic: italic)
        }
        let traits = CTFontCopyTraits(font) as? [String: Any]
        let weight = (traits?[kCTFontWeightTrait as String] as? Double).map { Int(500 + $0 * 400) } ?? 400
        return FaceMetrics(id: id, weight: weight, width: 5, italic: italic)
    }
}

/// What the pairing needs to know about a family, measured once on its regular style.
struct PairProfile: Sendable, Codable {
    let family: String
    var category: FontCategory
    let measurements: FontClassifier.Measurements?
    /// x-height and cap height as a share of the em.
    let xHeight: Double
    let capHeight: Double
    /// Average advance of lowercase letters against the x-height: about 1.0 is normal, under 0.85 condensed.
    let width: Double
    /// Share of the x-height band covered by ink in "nohe": about 0.3 for a book weight.
    let darkness: Double
    let faces: [FaceMetrics]
    let vendor: String?
    let designer: String?
    let stem: String?
    let coverage: CharacterSet
    /// Proportions read from the outlines; nil in a profile made without them.
    var outline: OutlineShape? = nil

    /// Whether the Latin letters the measures read ("n o h e") exist and a real x-height is set.
    /// Without them x-height, width, darkness and contrast describe fallback glyphs, not the design.
    var latin: Bool { xHeight > 0.2 && "nohe".unicodeScalars.allSatisfy { coverage.contains($0) } }
    /// Average lowercase advance per em: how wide the letters set at one size, whatever the x-height.
    var widthPerEm: Double { width * xHeight }

    var regular: FaceMetrics? { FaceMetrics.regular(of: faces) }
    var hasItalic: Bool { faces.contains { $0.italic } }
    var heaviest: Int { faces.map(\.weight).max() ?? 400 }
    var hasBold: Bool { faces.contains { !$0.italic && $0.weight >= 600 } }
    /// Whether there is an upright style light or heavy enough to set running text. A family installed
    /// only in Bold or UltraBlack is a heading face, however calm its letters are.
    var hasTextWeight: Bool { faces.contains { !$0.italic && (300...500).contains($0.weight) } }

    /// The style for a role: headings a step heavier when the family offers one, text at its regular.
    func face(for role: PairRole, italic: Bool = false) -> String? {
        let pool = faces.filter { $0.italic == italic && abs($0.width - 5) <= 1 }
        let candidates = pool.isEmpty ? faces.filter { $0.italic == italic } : pool
        let target = role == .heading && (category == .sans || category == .serif || category == .slab) ? 700 : 400
        return candidates.min { abs($0.weight - target) < abs($1.weight - target) }?.id
    }

    func covers(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy { CharacterSet.whitespacesAndNewlines.contains($0) || coverage.contains($0) }
    }

    static func make(family: String, category: FontCategory, measurements: FontClassifier.Measurements?,
                     font source: CTFont, faces: [FaceMetrics]) -> PairProfile {
        let font = CTFontCreateCopyWithAttributes(source, 1000, nil, nil)
        let em = 1000.0
        // The outlines of x, z, v and w say how tall the small letters are; some fonts state it wrongly.
        let outline = OutlineShape.measure(font)
        let xHeight = max(1, outline.xHeight.map { $0 * em } ?? Double(CTFontGetXHeight(font)))
        let capHeight = Double(CTFontGetCapHeight(font))
        func advances(_ text: String) -> [CGFloat] {
            var units = Array(text.utf16)
            var glyphs = [CGGlyph](repeating: 0, count: units.count)
            CTFontGetGlyphsForCharacters(font, &units, &glyphs, units.count)
            var sizes = [CGSize](repeating: .zero, count: glyphs.count)
            CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, &sizes, glyphs.count)
            return zip(glyphs, sizes).filter { $0.0 != 0 }.map { $0.1.width }
        }
        let letters = advances("nohadesvcu")
        let width = letters.isEmpty ? 1 : Double(letters.reduce(0, +)) / Double(letters.count) / xHeight
        var vendor: String?
        if let table = CTFontCopyTable(font, CTFontTableTag(kCTFontTableOS2), []) as Data?, table.count >= 62 {
            let bytes = [UInt8](table[table.startIndex + 58 ..< table.startIndex + 62])
            let code = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
            if !code.isEmpty, code.unicodeScalars.allSatisfy({ $0.isASCII && $0.properties.isAlphabetic || ("0"..."9").contains($0) }) { vendor = code.uppercased() }
        }
        let designer = (CTFontCopyName(font, kCTFontDesignerNameKey) as String?)?.trimmingCharacters(in: .whitespaces)
        return PairProfile(family: family, category: category, measurements: measurements,
                           xHeight: xHeight / em, capHeight: capHeight / em, width: width,
                           darkness: inkShare(font, text: "nohe", xHeight: CGFloat(xHeight)),
                           faces: faces, vendor: vendor, designer: designer?.isEmpty == false ? designer : nil,
                           stem: superfamily(of: family),
                           coverage: CTFontCopyCharacterSet(font) as CharacterSet,
                           outline: outline)
    }

    /// The design a family belongs to: its first name word, with "FreightSansUPro" split as "Freight Sans U Pro".
    static func superfamily(of family: String) -> String? {
        var spaced = ""
        var previous: Character?
        for character in family {
            if character.isUppercase, previous?.isLowercase == true { spaced.append(" ") }
            spaced.append(character)
            previous = character
        }
        return FontClassifier.stem(of: spaced)
    }

    /// Rasterises the word small and counts covered pixels in the band from baseline to x-height.
    private static func inkShare(_ font: CTFont, text: String, xHeight: CGFloat) -> Double {
        let scale: CGFloat = 40 / xHeight // 40 px x-height
        var units = Array(text.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        guard CTFontGetGlyphsForCharacters(font, &units, &glyphs, units.count) else { return 0.3 }
        var sizes = [CGSize](repeating: .zero, count: glyphs.count)
        CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, &sizes, glyphs.count)
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        for size in sizes { positions.append(CGPoint(x: x, y: 0)); x += size.width }
        let pixelsWide = (x * scale).rounded(.up)
        guard pixelsWide.isFinite, (0...4094).contains(pixelsWide) else { return 0.3 }
        let width = Int(pixelsWide) + 2, height = 40
        guard width > 2, let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return 0.3 }
        context.setFillColor(gray: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(gray: 1, alpha: 1)
        context.scaleBy(x: scale, y: scale)
        CTFontDrawGlyphs(font, glyphs, positions, glyphs.count, context)
        guard let data = context.data else { return 0.3 }
        let pixels = data.bindMemory(to: UInt8.self, capacity: width * height)
        var total = 0
        for index in 0 ..< width * height { total += Int(pixels[index]) }
        return Double(total) / 255 / Double(width * height)
    }
}

enum PairRole: String, Sendable, Codable { case heading, text }

/// A proposed combination with its score (0–100) and the reasons that carried it.
struct PairSuggestion: Identifiable, Sendable {
    let heading: String
    let text: String
    let score: Double
    let features: [Double]
    let reasons: [PairReason]
    var id: String { "\(heading)|\(text)" }
}

/// One short, human reason, from the criterion that contributed most.
enum PairReason: Sendable, Hashable {
    case contrast(FontCategory, FontCategory)
    case superfamily
    case sameFoundry(String)
    case sameDesigner(String)
    case xHeight(Int)
    case width
    case bookText
    case fullFamily
    case liked
    case distinctHeading

    var title: String {
        switch self {
        case let .contrast(heading, text):
            String(localized: "Kontrast: \(heading.title.lowercased()) × \(text.title.lowercased())", comment: "Pairing reason: the heading and text belong to different typeface groups. Both %@ are group names in lower case")
        case .superfamily: String(localized: "Jedna superrodina", comment: "Pairing reason: both fonts come from the same type system (e.g. a Sans and Serif version)")
        case let .sameFoundry(name): String(localized: "Stejná písmolijna \(name)", comment: "Pairing reason. %@ is the foundry or vendor code")
        case let .sameDesigner(name): String(localized: "Stejný autor: \(name)", comment: "Pairing reason. %@ is the type designer's name")
        case let .xHeight(percent):
            percent == 0 ? String(localized: "Stejná střední výška", comment: "Pairing reason: both fonts have the same x-height")
                : String(localized: "Střední výška ±\(percent) %", comment: "Pairing reason: the x-heights differ by at most %lld percent")
        case .width: String(localized: "Příbuzná šířka", comment: "Pairing reason: the letters are similarly wide")
        case .bookText: String(localized: "Klidné písmo pro text", comment: "Pairing reason: the text font is calm and readable at small sizes")
        case .fullFamily: String(localized: "Text má kurzívu i tučný řez", comment: "Pairing reason: the text family includes italic and bold styles")
        case .liked: String(localized: "Tuto dvojici máte rádi", comment: "Pairing reason: the user gave this pair a thumbs up")
        case .distinctHeading: String(localized: "Výrazný nadpis", comment: "Pairing reason: the heading font has a strong, distinctive character")
        }
    }
}

/// Scores heading–text pairs. Each pair gets five criteria in 0…1; the score is their weighted mean.
/// The weights start from typographic rules of thumb and move with the user's 👍 and 👎
/// (online logistic regression with a small step, kept within bounds).
struct PairingEngine: Sendable {
    static let criteria = 5
    static let defaultWeights: [Double] = [1.2, 0.8, 1.0, 1.6, 0.6]

    var weights = PairingEngine.defaultWeights
    var bias = 0.0
    /// Pairs the user rated, by "heading|text": true liked, false disliked.
    var ratings: [String: Bool] = [:]

    /// Library averages for judging how distinctive a heading is.
    private struct Norms { var contrast = 1.5, width = 1.0, darkness = 0.3, spreadContrast = 0.6, spreadWidth = 0.12, spreadDarkness = 0.08 }

    func suggestions(for anchor: PairProfile, role: PairRole, among profiles: [PairProfile], sample: String, limit: Int = 30) -> [PairSuggestion] {
        let norms = Self.norms(profiles)
        let letters = sample.filter { !$0.isWhitespace && !$0.isPunctuation }
        let ranked = profiles.compactMap { other -> PairSuggestion? in
            guard !Task.isCancelled, other.family != anchor.family else { return nil }
            let (heading, text) = role == .text ? (anchor, other) : (other, anchor)
            guard let suggestion = evaluate(heading: heading, text: text, norms: norms, letters: String(letters)) else { return nil }
            // Reasons about the starting font alone say nothing about the choice.
            let aboutAnchor: Set<PairReason> = role == .text ? [.distinctHeading] : [.bookText, .fullFamily]
            return PairSuggestion(heading: suggestion.heading, text: suggestion.text, score: suggestion.score, features: suggestion.features,
                                  reasons: suggestion.reasons.filter { !aboutAnchor.contains($0) })
        }
        .sorted { $0.score > $1.score }
        // Variety: at most two cuts of one design (FreightSans, FreightSans Condensed…).
        var kept: [PairSuggestion] = []
        var siblings: [String: Int] = [:]
        for suggestion in ranked {
            if kept.count == limit { break }
            if let stem = PairProfile.superfamily(of: role == .text ? suggestion.text : suggestion.heading) {
                guard siblings[stem, default: 0] < 2 else { continue }
                siblings[stem, default: 0] += 1
            }
            kept.append(suggestion)
        }
        return kept
    }

    /// Scores one pair the user put together; nil when it breaks a hard limit (a text face that is not
    /// a book face, or a font that cannot set the sample).
    func evaluate(heading: PairProfile, text: PairProfile, among profiles: [PairProfile], sample: String) -> PairSuggestion? {
        evaluate(heading: heading, text: text, norms: Self.norms(profiles), letters: String(sample.filter { !$0.isWhitespace && !$0.isPunctuation }))
    }

    private func evaluate(heading: PairProfile, text: PairProfile, norms: Norms, letters: String) -> PairSuggestion? {
        // Hard limits: a text face must be readable at book sizes, and both must set the sample.
        let readable: Set<FontCategory> = [.sans, .serif, .slab, .mono]
        guard readable.contains(text.category), text.hasTextWeight, heading.category != .emoji,
              text.covers(letters), heading.covers(letters) else { return nil }

        var reasons: [(PairReason, Double)] = []

        // 1. Text fit: x-height near half an em, calm contrast, normal width and darkness, a full family.
        let xFit = gauss(text.xHeight, 0.52, 0.07)
        let contrastFit = text.measurements.map { 1 - smoothstep(2.2, 4.0, $0.contrast) } ?? 0.8
        let widthFit = gauss(text.width, 1.0, 0.18)
        let darkFit = gauss(text.darkness, 0.3, 0.1)
        let familyFit = (text.hasItalic ? 0.5 : 0) + (text.hasBold ? 0.5 : 0)
        var textFit = 0.25 * xFit + 0.25 * contrastFit + 0.15 * widthFit + 0.15 * darkFit + 0.2 * familyFit
        if text.category == .mono { textFit *= 0.55 }
        if xFit * contrastFit > 0.6 { reasons.append((.bookText, textFit * 0.4)) }
        if familyFit == 1 { reasons.append((.fullFamily, 0.25)) }

        // 2. Heading fit: character. Distance from the library's average shape, plus a bold to set it in.
        let contrastZ = heading.measurements.map { abs($0.contrast - norms.contrast) / norms.spreadContrast } ?? 0.5
        let widthZ = abs(heading.width - norms.width) / norms.spreadWidth
        let darkZ = abs(heading.darkness - norms.darkness) / norms.spreadDarkness
        let display: Set<FontCategory> = [.script, .handwritten, .blackletter, .other]
        let character = min(1, (contrastZ + widthZ + darkZ) / 4 + (display.contains(heading.category) ? 0.15 : 0))
        let headingFit = 0.65 * character + 0.35 * (heading.hasBold || display.contains(heading.category) ? 1 : 0.4)
        if character > 0.7 { reasons.append((.distinctHeading, headingFit * 0.3)) }

        // 3. Harmony of proportions: x-heights that sit together on one line, related widths.
        let xDifference = abs(heading.xHeight - text.xHeight) / max(0.01, text.xHeight)
        let xHarmony = gauss(xDifference, 0, 0.12)
        let widthHarmony = gauss(heading.width / max(0.1, text.width), 1, 0.25)
        let harmony = 0.6 * xHarmony + 0.4 * widthHarmony
        if xDifference < 0.06 { reasons.append((.xHeight(Int((xDifference * 100).rounded())), xHarmony * 0.5)) }
        else if widthHarmony > 0.85 { reasons.append((.width, 0.2)) }

        // 4. Contrast or concord, never conflict. One system (Sans + Serif of one superfamily) concords;
        // different groups contrast; two different faces of one group conflict unless their shapes are far apart.
        let sameSuper = heading.stem != nil && heading.stem == text.stem
        let distance = both(heading.measurements, text.measurements).map { FontClassifier.distance($0.0, $0.1) }
        let relation: Double
        let widthStep = abs(heading.width / max(0.1, text.width) - 1)
        if sameSuper && heading.category != text.category {
            // A true superfamily: Sans and Serif drawn as one system.
            relation = 1
            reasons.append((.superfamily, 0.9))
        } else if sameSuper {
            // Two cuts of one design (Helvetica and Helvetica Neue) are twins, unless one is clearly
            // narrower or wider, as a condensed heading over a regular text is.
            relation = 0.45 + 0.5 * smoothstep(0.06, 0.18, widthStep)
            if relation > 0.8 { reasons.append((.superfamily, 0.7)) }
        } else if heading.category != text.category && !(Set([heading.category, text.category]) == [.serif, .slab]) {
            // Contrast of groups. Book faces against each other is the classic; script, hand, mono and
            // decorative headings are a stronger, narrower choice.
            let classic: Set<FontCategory> = [.sans, .serif, .slab]
            let base = classic.contains(heading.category) ? 0.85 : heading.category == .mono ? 0.7 : 0.6
            relation = base + 0.15 * min(1, (distance ?? 0.8) / 1.2)
            reasons.append((.contrast(heading.category, text.category), 0.8))
        } else {
            // The U: near twins are worse than clearly different cousins.
            relation = 0.12 + 0.6 * smoothstep(0.6, 1.4, distance ?? 0.3)
        }

        // 5. Kinship: the same designer or foundry tends to share proportions and detailing.
        var kinship = 0.0
        if sameSuper { kinship = 1 }
        if let designer = heading.designer, designer == text.designer {
            kinship = max(kinship, 0.8)
            if !sameSuper { reasons.append((.sameDesigner(designer), 0.6)) }
        }
        if let vendor = heading.vendor, vendor == text.vendor, !Self.genericVendors.contains(vendor) {
            kinship = max(kinship, 0.5)
            if !sameSuper { reasons.append((.sameFoundry(vendor), 0.4)) }
        }

        let features = [textFit, headingFit, harmony, relation, kinship]
        var score = zip(weights, features).map(*).reduce(0, +) / weights.reduce(0, +)
        score = min(1, max(0, score + bias * 0.05))
        let key = "\(heading.family)|\(text.family)"
        if let liked = ratings[key] {
            score = liked ? min(1, score + 0.15) : score * 0.4
            if liked { reasons.append((.liked, 2)) }
        }
        let ordered = reasons.sorted { $0.1 > $1.1 }.map(\.0)
        return PairSuggestion(heading: heading.family, text: text.family, score: score * 100, features: features, reasons: Array(ordered.prefix(4)))
    }

    /// Vendor codes shared by unrelated designs (Apple's own and placeholder codes).
    /// Large distributors are left out too: a shared Linotype or Microsoft code says nothing about the design.
    private static let genericVendors: Set<String> = ["APPL", "NONE", "UKWN", "PFED", "ALTS", "XXXX", "LINO", "MONO", "MS", "GOOG", "ITC"]

    /// 👍 pulls the weights toward the features of this pair, 👎 away from them.
    mutating func learn(_ suggestion: PairSuggestion, liked: Bool) {
        ratings[suggestion.id] = liked
        let rate = 0.15
        let z = zip(weights, suggestion.features).map(*).reduce(0, +) / weights.reduce(0, +) * 6 - 3 + bias
        let p = 1 / (1 + exp(-z))
        let error = (liked ? 1 : 0) - p
        for index in weights.indices {
            weights[index] = min(3, max(0.2, weights[index] + rate * error * (suggestion.features[index] - 0.5) * 2))
        }
        bias = min(1, max(-1, bias + rate * error * 0.5))
    }

    mutating func reset() { self = PairingEngine() }

    private static func norms(_ profiles: [PairProfile]) -> Norms {
        let text = profiles.filter { [.sans, .serif, .slab].contains($0.category) }
        guard text.count > 4 else { return Norms() }
        let defaults = Norms()
        // Too few usable values (families never measured, broken metrics) keep the defaults instead of NaN.
        func meanAndSpread(_ all: [Double], _ fallback: (Double, Double)) -> (Double, Double) {
            let values = all.filter(\.isFinite)
            guard values.count > 4 else { return fallback }
            let mean = values.reduce(0, +) / Double(values.count)
            let variance = values.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(values.count)
            return (mean, max(0.05, sqrt(variance)))
        }
        let contrast = meanAndSpread(text.compactMap { $0.measurements?.contrast }, (defaults.contrast, defaults.spreadContrast))
        let width = meanAndSpread(text.map(\.width), (defaults.width, defaults.spreadWidth))
        let darkness = meanAndSpread(text.map(\.darkness), (defaults.darkness, defaults.spreadDarkness))
        return Norms(contrast: contrast.0, width: width.0, darkness: darkness.0,
                     spreadContrast: contrast.1, spreadWidth: max(0.08, width.1), spreadDarkness: max(0.04, darkness.1))
    }

    private func gauss(_ value: Double, _ center: Double, _ spread: Double) -> Double { exp(-pow((value - center) / spread, 2) / 2) }
    private func smoothstep(_ a: Double, _ b: Double, _ value: Double) -> Double {
        let t = min(1, max(0, (value - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }
}

extension PairingEngine {
    private static let storageKey = "PairingEngine"

    static func stored() -> PairingEngine {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let engine = try? JSONDecoder().decode(PairingEngine.self, from: data) else { return PairingEngine() }
        return engine
    }

    func store() {
        if let data = try? JSONEncoder().encode(self) { UserDefaults.standard.set(data, forKey: Self.storageKey) }
    }

    /// Whether the user has rated anything or the weights moved from their start.
    var hasLearned: Bool { !ratings.isEmpty || weights != Self.defaultWeights || bias != 0 }
}

extension PairingEngine: Codable {
    enum CodingKeys: String, CodingKey { case weights, bias, ratings }
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let stored = try container.decode([Double].self, forKey: .weights)
        weights = stored.count == Self.criteria ? stored : Self.defaultWeights
        bias = try container.decode(Double.self, forKey: .bias)
        ratings = try container.decode([String: Bool].self, forKey: .ratings)
    }
}

private func both<A, B>(_ a: A?, _ b: B?) -> (A, B)? {
    guard let a, let b else { return nil }
    return (a, b)
}

// MARK: Similar families

extension PairProfile {
    /// How far apart two families look, 0 for twins. Each term is scaled by the step a reader notices:
    /// letter construction (serifs, contrast, spacing, slant), then x-height, width and darkness,
    /// and a fixed step across groups so a sans never ranks above a close serif by accident.
    ///
    /// Whether a family can be offered as a look-alike at all: a Latin face only for a Latin one, a face of
    /// another script only for one of another script, and emoji only for emoji. Measured distance cannot tell
    /// these apart, because a family whose letters could not be measured gets a fixed, middling distance.
    func canStandIn(for other: PairProfile) -> Bool {
        if category == .emoji || other.category == .emoji {
            return category == .emoji && other.category == .emoji
        }
        guard latin == other.latin else { return false }
        // Faces without Latin letters stand in only for faces of the same script: Arabic for Arabic, not Hebrew.
        return latin || (script != nil && script == other.script)
    }

    /// Letters that show a script is really drawn, not just present in a few symbols. A font covering at
    /// least 80 % of them writes that script. Kana before Han, so a Japanese face is Japanese, not Chinese.
    private static let scriptProbes: [(name: String, letters: String)] = [
        ("Arabic", "ابتثجحخدذرزسشصضطظعغفقكلمنهوي"), ("Hebrew", "אבגדהוזחטיכלמנסעפצקרשת"),
        ("Devanagari", "अआइउएकखगघचजटडतथदधनपबमयरलवसह"), ("Bengali", "অআইউএকখগঘচজটডতদধনপবমযরলসহ"),
        ("Gurmukhi", "ਅਆਇਉਏਕਖਗਘਚਜਟਡਤਦਨਪਬਮਯਰਲਵਸਹ"), ("Gujarati", "અઆઇઉએકખગઘચજટડતદનપબમયરલવસહ"),
        ("Oriya", "ଅଆଇଉଏକଖଗଘଚଜଟଡତଦନପବମଯରଲସହ"), ("Tamil", "அஆஇஉஎகஙசஞடணதநபமயரலவழளறன"),
        ("Telugu", "అఆఇఉఎకఖగఘచజటడతదనపబమయరలవసహ"), ("Kannada", "ಅಆಇಉಎಕಖಗಘಚಜಟಡತದನಪಬಮಯರಲವಸಹ"),
        ("Malayalam", "അആഇഉഎകഖഗഘചജടഡതദനപബമയരലവസഹ"), ("Sinhala", "අආඉඋඑකඛගඝචජටඩතදනපබමයරලවසහ"),
        ("Thai", "กขคงจฉชซญดตถทนบปผพฟมยรลวสหอฮ"), ("Lao", "ກຂຄງຈຊຍດຕຖທນບປຜພຟມຢຣລວສຫອຮ"),
        ("Khmer", "កខគឃងចឆជឈញដឋឌឍណតថទធនបផពភមយរលវសហឡអ"), ("Myanmar", "ကခဂဃငစဆဇဈညဋဌဍဎဏတထဒဓနပဖဗဘမယရလဝသဟဠအ"),
        ("Georgian", "აბგდევზთიკლმნოპჟრსტუფქღყშჩცძწჭხჯჰ"), ("Armenian", "աբգդեզէըթժիլխծկհձղճմյնշոչպջռսվտրցւփքօֆ"),
        ("Ethiopic", "ሀለሐመሠረሰሸቀበተቸኀነኘአከኸወዐዘዠየደጀገጠጨጰጸፀፈፐ"), ("Hangul", "가나다라마바사아자차카타파하각난닫람"),
        ("Kana", "あいうえおかきくけこさしすせそアイウエオカキクケコ"), ("Han", "一二三人大中国日本月水火木金土山川上下"),
        ("Cyrillic", "абвгдежзийклмнопрстуфхцчшщыэюя"), ("Greek", "αβγδεζηθικλμνξοπρστυφχψω"),
        ("Braille", "⠁⠃⠉⠙⠑⠋⠛⠓⠊⠚⠅⠇⠍⠝⠕⠏⠟⠗⠎⠞"),
    ]

    /// The first script of the probes this face writes, for faces without Latin letters; nil when none.
    var script: String? {
        Self.scriptProbes.first { probe in
            let scalars = probe.letters.unicodeScalars
            return Double(scalars.filter(coverage.contains).count) >= 0.8 * Double(scalars.count)
        }?.name
    }

    /// The weights were checked on 67 known look-alike pairs among 329 families (Helvetica–Arial,
    /// Verdana–Tahoma, Bodoni–Didot, Garamond–Sabon, Charter–PT Serif, Menlo–Monaco…), changing one
    /// at a time and keeping only changes that helped on every half of five random splits of the pairs:
    /// spacing and slant count less, a change of group more, and a family whose letters could not be
    /// measured is not taken for a close match. Of the outline measures, only the storeys of a and g
    /// and the descender depth helped on 43 strong pairs and on all 67 alike. Changes that helped only the pairs they were tried on
    /// (heavier serifs and contrast, lighter x-height) were dropped.
    func shapeDistance(to other: PairProfile) -> Double {
        var sum = 0.0
        // Measures of a family without Latin letters describe fallback glyphs, so they are left out
        // and the unknown shape counts as one clear step on each of the four.
        let measured = latin && other.latin
        if measured, let a = measurements, let b = other.measurements {
            let construction = Self.constructionDistance(a, b) / 0.35
            sum += construction * construction
        } else {
            // Unknown construction is two clear steps: below that, an unmeasured face would outrank measured near-twins.
            sum += 4
        }
        if measured {
            let x = (xHeight - other.xHeight) / 0.04
            let w = (widthPerEm - other.widthPerEm) / 0.04
            let d = (darkness - other.darkness) / 0.05
            sum += x * x + w * w + d * d
            // From the outlines: the build of a and g, and the depth of descenders. Other outline
            // measures (cap height, ascenders, roundness, aperture) did not help on the test pairs.
            if let mine = outline, let theirs = other.outline {
                for (a, b, step) in [(mine.aStorey, theirs.aStorey, 2.0), (mine.gStorey, theirs.gStorey, 2.0),
                                     (mine.descender, theirs.descender, 0.12)] {
                    if let a, let b { sum += pow((a - b) / step, 2) }
                }
            }
        } else {
            sum += 3
        }
        if latin != other.latin { sum += 4 }
        if category != other.category { sum += 6 }
        // Members of one family system (Futura and Futura PT, PT Sans and PT Sans Caption) are what a
        // designer looks for first, even where a cut's proportions or the one installed weight set them apart.
        let related = stem != nil && stem == other.stem && category == other.category
        return sqrt(sum) * (related ? 0.6 : 1)
    }

    /// The classifier's letter measures, weighted for likeness rather than for sorting into groups.
    private static func constructionDistance(_ a: FontClassifier.Measurements, _ b: FontClassifier.Measurements) -> Double {
        func features(_ m: FontClassifier.Measurements) -> [Double] {
            [log(max(0.2, m.serif)), log(max(0.2, m.serifL)), m.serifWeight, log(max(0.2, m.contrast)),
             m.leftBearing * 4, m.rightBearing * 4, m.slant / 15]
        }
        let weights = [1, 1, 1, 1, 0.6, 0.6, 0.6]
        return sqrt(zip(weights, zip(features(a), features(b))).map { $0 * pow($1.0 - $1.1, 2) }.reduce(0, +))
    }
}

// MARK: Stored profiles

/// Measured profiles kept on disk, each with a fingerprint of the files it was measured from.
/// Bump `fileName`'s version whenever `PairProfile.make` or the classifier measures differently.
enum ProfileStore {
    static let fileName = "shape-profiles-v4.plist"

    struct Saved: Codable, Sendable {
        let fingerprint: String
        let profile: PairProfile
    }

    /// The styles' ids and, for files outside the library, their modification dates: a macOS update that
    /// replaces a font in place keeps its path but not its date. Library ids already hold the file's SHA-256.
    static func fingerprint(_ entries: [(id: String, file: URL?)]) -> String {
        let parts = entries.map { entry -> String in
            guard entry.id.hasPrefix("system|"), let file = entry.file,
                  let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate else { return entry.id }
            return "\(entry.id)@\(date.timeIntervalSince1970)"
        }.sorted()
        let digest = SHA256.hash(data: Data(parts.joined(separator: "\n").utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func load(_ url: URL) -> [String: Saved] {
        guard let data = try? Data(contentsOf: url) else { return [:] }
        // A file from another version, or a damaged one, is measured again from scratch.
        return (try? PropertyListDecoder().decode([String: Saved].self, from: data)) ?? [:]
    }

    static func save(_ profiles: [String: Saved], to url: URL) {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        guard let data = try? encoder.encode(profiles) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
        // Files of earlier versions are never read again.
        let folder = url.deletingLastPathComponent()
        for old in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        where old.hasPrefix("shape-profiles-") && old != fileName {
            try? FileManager.default.removeItem(at: folder.appending(path: old))
        }
    }
}
