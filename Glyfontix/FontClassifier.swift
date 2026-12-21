import CoreText
import Foundation

/// Broad typeface groups shown in the sidebar.
enum FontCategory: String, CaseIterable, Codable, Sendable {
    case sans, serif, slab, script, handwritten, blackletter, mono, emoji, other

    var title: String {
        switch self {
        case .sans: String(localized: "Bezpatková", comment: "Typeface group: sans serif")
        case .serif: String(localized: "Patková", comment: "Typeface group: serif")
        case .slab: String(localized: "Slab serif", comment: "Typeface group: slab serif (heavy, low-contrast serifs). Keep the English term if it is the usual one in your language")
        case .script: String(localized: "Kaligrafická", comment: "Typeface group: formal script, joined calligraphic letters")
        case .handwritten: String(localized: "Ručně psaná", comment: "Typeface group: handwriting, casual brush or marker letters")
        case .blackletter: String(localized: "Lomená", comment: "Typeface group: blackletter (Fraktur, Textura, Schwabacher)")
        case .emoji: String(localized: "Emoji", comment: "Typeface group: emoji fonts")
        case .mono: String(localized: "Neproporcionální", comment: "Typeface group: monospaced, every character has the same width")
        case .other: String(localized: "Ostatní", comment: "Typeface group: decorative, symbol and non-Latin fonts that fit no other group")
        }
    }
}

/// Sorts a font into a `FontCategory` from three kinds of evidence, strongest first:
/// 1. explicit words in its name ("Script", "Hand", "Slab", "Mono", "Fraktur"…). Blackletter is known
///    by name only: the broken o differs too much between styles of one family to be measured reliably.
/// 2. the class it declares itself (OS/2 IBM family class, PANOSE "hand written"),
/// 3. the shape of its letters: serifs at the foot of I, stroke contrast of o, slant and joining of n.
/// Declared PANOSE serif styles are not trusted for serif/sans: they are often wrong (DIN claims square serifs).
/// The result is a guess; the user can correct it, and the correction wins.
enum FontClassifier {
    struct Measurements: Sendable, Codable, CustomStringConvertible {
        var serif: Double = 1     // ink extent at the foot of I / stem width; > 1.4 means serifs
        var serifL: Double = 1    // the same for l
        var serifWeight: Double = 0  // thickness of the serif of I near its tip / stem width; slabs ≥ 0.7
        var contrast: Double = 1  // vertical / horizontal stroke weight in o
        var leftBearing: Double = 0, rightBearing: Double = 0  // of n, in x-heights; negative means joined
        var slant: Double = 0
        var description: String {
            String(format: "serif %.2f/%.2f weight %.2f contrast %.2f lsb %.2f rsb %.2f slant %.0f", serif, serifL, serifWeight, contrast, leftBearing, rightBearing, slant)
        }
    }

    /// What the font itself tells: a group settled by rules (name, emoji, script coverage, fixed width,
    /// declared class), or else its measured letter shapes, which are judged later.
    struct Analysis: Sendable {
        var settled: FontCategory?
        var measurements: Measurements?
    }

    /// A family the user put in a group by hand. Fonts shaped much like it follow its group.
    struct Example: Sendable {
        let family: String
        let measurements: Measurements
        let category: FontCategory
    }

    static func analyze(_ font: CTFont, familyName: String) -> Analysis {
        if let category = byName(familyName) { return Analysis(settled: category) }
        if SampleText.isEmojiFont(font) { return Analysis(settled: .emoji) }
        let covered = CTFontCopyCharacterSet(font) as CharacterSet
        guard covered.contains("a"), covered.contains("n"), covered.contains("o"), covered.contains("I") else { return Analysis(settled: .other) }
        if isMonospaced(font) { return Analysis(settled: .mono) }
        if let category = declared(font) { return Analysis(settled: category) }
        guard let measured = measure(font) else { return Analysis(settled: .other) }
        return Analysis(measurements: measured)
    }

    /// The group for an analysed font. Learning from the user's corrections, for fonts the rules
    /// did not settle: a family that shares its first name word with a corrected one ("Liza Text Pro"
    /// after "Liza Display Pro") follows it, and so does a font of nearly identical shape. A looser shape
    /// match would spread one correction too far: Phosphate set to "Other" would drag plain sans
    /// faces such as Politica with it, as letter measurements do not capture decoration.
    /// `learnedFrom` names the corrected family the group came from.
    static func decide(_ analysis: Analysis, familyName: String, examples: [Example]) -> (category: FontCategory, learnedFrom: String?) {
        if let settled = analysis.settled { return (settled, nil) }
        guard let measured = analysis.measurements else { return (.other, nil) }
        let ranked = examples.filter { $0.family != familyName }
            .map { ($0, distance(measured, $0.measurements)) }
            .sorted { $0.1 < $1.1 }
        if let stem = stem(of: familyName), let sibling = ranked.first(where: { self.stem(of: $0.0.family) == stem }) {
            return (sibling.0.category, sibling.0.family)
        }
        if let nearest = ranked.first, nearest.1 < learningRadius {
            return (nearest.0.category, nearest.0.family)
        }
        return (byShape(measured), nil)
    }

    static func classify(_ font: CTFont, familyName: String) -> FontCategory {
        decide(analyze(font, familyName: familyName), familyName: familyName, examples: []).category
    }

    /// The first word of a family name, which usually names the superfamily; nil for short or generic words.
    static func stem(of family: String) -> String? {
        let generic: Set<String> = ["the", "new", "old", "pro", "std", "itc", "adobe", "apple", "noto", "pt", "ms", "lt", "bc", "hwt", "pd", "ivy"]
        guard let first = family.lowercased().split(whereSeparator: { !$0.isLetter }).first.map(String.init),
              first.count >= 3, !generic.contains(first) else { return nil }
        return first
    }

    /// Nearly identical shapes only; see `decide`.
    static let learningRadius = 0.15

    /// Distance in a space where each measurement counts about equally; ratios on a log scale.
    static func distance(_ a: Measurements, _ b: Measurements) -> Double {
        func features(_ m: Measurements) -> [Double] {
            [log(max(0.2, m.serif)), log(max(0.2, m.serifL)), m.serifWeight, log(max(0.2, m.contrast)),
             m.leftBearing * 4, m.rightBearing * 4, m.slant / 15]
        }
        return sqrt(zip(features(a), features(b)).map { ($0 - $1) * ($0 - $1) }.reduce(0, +))
    }

    // MARK: Names

    /// Matched against the start of each word of the family name, so "code" does not fire on
    /// "Unicode", "pen" not on "Open" and "hand" not on "Roundhand". A trailing $ asks for the whole
    /// word ("math" but not "InaiMathi"). The first rule that matches wins.
    private static let nameRules: [(words: [String], category: FontCategory)] = [
        (["emoji"], .emoji),
        // Named before the rules below would catch part of their names.
        (["monotype corsiva"], .script),
        (["papyrus", "herculanum", "luminari"], .other),
        (["symbol", "dingbat", "ornament", "icon", "webdings", "wingdings", "braille", "math$", "uncial"], .other),
        (["blackletter", "fraktur", "textura", "rotunda", "schwabacher", "gotisch", "old english", "cloister black",
          "goudy text", "linotext", "san marco", "duc de berry", "wilhelm klingspor", "fette", "fakir", "germania"], .blackletter),
        (["mono$", "monospace", "monospaced", "code$", "courier", "console", "terminal"], .mono),
        (["slab", "egyptian", "clarendon", "rockwell", "serifa", "memphis", "typewriter"], .slab),
        (["script", "roundhand", "chancery", "calligraph", "swash", "spencerian", "zapfino", "savoye", "snell", "signature"], .script),
        (["handwrit", "hand", "brush", "marker", "felt", "chalk", "crayon", "sketch", "scribble", "noteworthy", "pen$", "quill", "doodle", "comic"], .handwritten),
        (["sans", "grotesk", "grotesque", "gothic"], .sans),
        (["serif", "antiqua", "roman$", "garamond", "caslon", "bodoni", "didot", "baskerville", "mincho", "song"], .serif)
    ]

    static func byName(_ family: String) -> FontCategory? {
        // Split "FreightSansPro" into words too, then compare in lower case.
        var spaced = ""
        var previous: Character?
        for character in family {
            if character.isUppercase, previous?.isLowercase == true { spaced.append(" ") }
            spaced.append(character)
            previous = character
        }
        let words = spaced.lowercased().split { !$0.isLetter }.map(String.init)
        let phrase = " " + words.joined(separator: " ") + " "
        func matches(_ key: String) -> Bool {
            if key.contains(" ") { return phrase.contains(" " + key) }
            return key.hasSuffix("$") ? words.contains(String(key.dropLast())) : words.contains { $0.hasPrefix(key) }
        }
        for rule in nameRules where rule.words.contains(where: matches) {
            return rule.category
        }
        return nil
    }

    // MARK: Declared class

    private static func declared(_ font: CTFont) -> FontCategory? {
        guard let data = CTFontCopyTable(font, CTFontTableTag(kCTFontTableOS2), []) as Data?, data.count >= 42 else { return nil }
        let familyClass = Int(data[data.startIndex + 30]), subclass = Int(data[data.startIndex + 31])
        let panoseKind = Int(data[data.startIndex + 32])
        switch familyClass {
        case 10:
            // IBM script subclasses: 2 brush joined, 6 brush unjoined, 4/8 monotone → handwriting;
            // 1 uncial, 3 formal joined, 5 calligraphic, 7 formal unjoined → script.
            return [2, 4, 6, 8].contains(subclass) ? .handwritten : .script
        case 9, 12: return .other
        default: break
        }
        // PANOSE 3 hand written, 5 pictorial. 4 (decorative) is left to the shape: it covers fat faces and wood type too.
        return panoseKind == 3 ? .script : panoseKind == 5 ? .other : nil
    }

    private static func isMonospaced(_ font: CTFont) -> Bool {
        if CTFontGetSymbolicTraits(font).contains(.traitMonoSpace) { return true }
        var characters = Array("iWm.".utf16)
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        guard CTFontGetGlyphsForCharacters(font, &characters, &glyphs, characters.count) else { return false }
        var advances = [CGSize](repeating: .zero, count: glyphs.count)
        CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, &advances, glyphs.count)
        let widths = advances.map(\.width)
        return widths.allSatisfy { abs($0 - widths[0]) < 0.5 } && widths[0] > 0
    }

    // MARK: Shape

    static func byShape(_ m: Measurements) -> FontCategory {
        let joined = min(m.leftBearing, m.rightBearing) < -0.1 || max(m.leftBearing, m.rightBearing) < -0.02
        let penSlanted = abs(m.slant) > 8 && m.contrast > 2.5 && m.serif < 1.4   // pointed-pen italic hand
        if joined || abs(m.slant) > 20 || penSlanted {
            return m.contrast > 2 || abs(m.slant) > 20 && joined ? .script : .handwritten
        }
        // Serifs on I alone are not enough (Verdana, Tahoma mark I to tell it from l); l must have them too,
        // unless the stroke contrast already says "serif" (Maiola, Scrivano have a plain l).
        // Slab serifs are about as heavy as the stem; bracketed and hairline serifs are well under half.
        // Contrast does not tell them apart: Skolar is low-contrast with tapered serifs, Krete the reverse.
        if m.serif > 1.4, m.serifL > 1.15 || m.contrast > 1.8 { return m.serifWeight >= 0.7 ? .slab : .serif }
        return .sans
    }

    static func measure(_ source: CTFont) -> Measurements? {
        let font = CTFontCreateCopyWithAttributes(source, 1000, nil, nil)
        guard let pathI = path(font, "I"), let pathN = path(font, "n"), let pathO = path(font, "o"),
              let glyphN = glyph(font, "n") else { return nil }
        let capHeight = max(CTFontGetCapHeight(font), pathI.boundingBox.maxY * 0.9)
        let xHeight = max(1, CTFontGetXHeight(font) > 0 ? CTFontGetXHeight(font) : pathN.boundingBox.height)
        var result = Measurements()

        // Serifs: the widest ink extent in the lowest few percent of a stem against the stem at half height.
        // Several heights, so hairline serifs (Didot) are caught as well as heavy ones. Both I and l must
        // show them: Verdana and Tahoma put serifs on I only, to tell it from l.
        func footRatio(_ path: CGPath, height: CGFloat) -> CGFloat? {
            let box = path.boundingBox
            let stem = extent(path, y: box.minY + height * 0.5, from: box.minX - 20, to: box.maxX + 20)
            guard stem > 0 else { return nil }
            let foot = [0.006, 0.015, 0.03].map { extent(path, y: box.minY + height * $0, from: box.minX - 20, to: box.maxX + 20) }.max() ?? 0
            return foot / stem
        }
        guard let serifI = footRatio(pathI, height: capHeight) else { return nil }
        result.serifWeight = serifWeight(pathI, height: capHeight)
        let serifL = path(font, "l").flatMap { footRatio($0, height: $0.boundingBox.height) } ?? serifI
        result.serif = serifI
        result.serifL = serifL

        // Contrast: weight of the side strokes of o against its top and bottom strokes.
        let o = pathO.boundingBox
        let vertical = ink(pathO, horizontalAt: o.midY, from: o.minX - 10, to: o.maxX + 10) / 2
        let horizontal = ink(pathO, verticalAt: o.midX, from: o.minY - 10, to: o.maxY + 10) / 2
        result.contrast = vertical / max(1, horizontal)

        // Joining: connecting scripts reach past their advance on both sides of n.
        var glyphValue = glyphN
        var advance = CGSize.zero
        CTFontGetAdvancesForGlyphs(font, .horizontal, &glyphValue, &advance, 1)
        let n = pathN.boundingBox
        result.leftBearing = n.minX / xHeight
        result.rightBearing = (advance.width - n.maxX) / xHeight
        result.slant = CTFontGetSlantAngle(font)
        return result
    }

    /// Vertical thickness of the right foot serif of `path` three quarters of the way out, against the stem width.
    private static func serifWeight(_ path: CGPath, height: CGFloat) -> Double {
        let box = path.boundingBox
        guard let stem = span(path, y: box.minY + height * 0.5, from: box.minX - 20, to: box.maxX + 20) else { return 0 }
        let feet = [0.006, 0.015, 0.03].compactMap { span(path, y: box.minY + height * $0, from: box.minX - 20, to: box.maxX + 20) }
        guard let foot = feet.max(by: { $0.upperBound < $1.upperBound }), foot.upperBound > stem.upperBound else { return 0 }
        let x = stem.upperBound + (foot.upperBound - stem.upperBound) * 0.75
        let thickness = ink(path, verticalAt: x, from: box.minY - 5, to: box.minY + height * 0.35)
        return thickness / max(1, stem.upperBound - stem.lowerBound)
    }

    private static func glyph(_ font: CTFont, _ character: Character) -> CGGlyph? {
        var units = Array(String(character).utf16)
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        return CTFontGetGlyphsForCharacters(font, &units, &glyphs, units.count) && glyphs[0] != 0 ? glyphs[0] : nil
    }

    private static func path(_ font: CTFont, _ character: Character) -> CGPath? {
        guard let glyph = glyph(font, character), let path = CTFontCreatePathForGlyph(font, glyph, nil), !path.isEmpty else { return nil }
        return path
    }

    private static let samples = 360

    /// First to last inked point on a horizontal line.
    private static func span(_ path: CGPath, y: CGFloat, from: CGFloat, to: CGFloat) -> ClosedRange<CGFloat>? {
        var first: CGFloat?, last: CGFloat?
        for index in 0...samples {
            let x = from + (to - from) * CGFloat(index) / CGFloat(samples)
            if path.contains(CGPoint(x: x, y: y), using: .winding) { first = first ?? x; last = x }
        }
        guard let first, let last else { return nil }
        return first...last
    }

    private static func extent(_ path: CGPath, y: CGFloat, from: CGFloat, to: CGFloat) -> CGFloat {
        span(path, y: y, from: from, to: to).map { $0.upperBound - $0.lowerBound } ?? 0
    }

    private static func ink(_ path: CGPath, horizontalAt y: CGFloat, from: CGFloat, to: CGFloat) -> CGFloat {
        let hits = (0..<samples).filter { path.contains(CGPoint(x: from + (to - from) * CGFloat($0) / CGFloat(samples), y: y), using: .winding) }.count
        return (to - from) * CGFloat(hits) / CGFloat(samples)
    }

    private static func ink(_ path: CGPath, verticalAt x: CGFloat, from: CGFloat, to: CGFloat) -> CGFloat {
        let hits = (0..<samples).filter { path.contains(CGPoint(x: x, y: from + (to - from) * CGFloat($0) / CGFloat(samples)), using: .winding) }.count
        return (to - from) * CGFloat(hits) / CGFloat(samples)
    }
}

/// The foundry a font names, with spelling variants merged: "Linotype GmbH" and "Linotype" are one,
/// "The Monotype Corporation" and "Monotype Imaging Inc." too. Without a name, a known OS/2 vendor code stands in.
enum Foundry {
    static func name(of font: CTFont) -> String? {
        if let maker = (CTFontCopyName(font, kCTFontManufacturerNameKey) as String?).flatMap(clean) { return maker }
        guard let table = CTFontCopyTable(font, CTFontTableTag(kCTFontTableOS2), []) as Data?, table.count >= 62 else { return nil }
        let code = String(decoding: table[table.startIndex + 58 ..< table.startIndex + 62], as: UTF8.self)
            .trimmingCharacters(in: .whitespaces.union(.controlCharacters))
        return vendorCodes[code.uppercased()]
    }

    /// Merges spelling variants of one name; nil when nothing meaningful is left.
    static func clean(_ raw: String) -> String? {
        var name = raw.split(separator: ";").first.map(String.init) ?? raw
        name = name.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ",.()")))
        let lowered = name.lowercased()
        for (prefix, canonical) in aliases where lowered.hasPrefix(prefix) { return canonical }
        for (part, canonical) in contained where lowered.contains(part) { return canonical }
        if lowered.hasPrefix("the ") { name = String(name.dropFirst(4)) }
        // Legal forms at the end ("Ltd", "Inc.", "GmbH", "Sdn. Bhd."), repeatedly: "Foo Co., Ltd."
        let suffixes = ["incorporated", "inc", "ltd", "limited", "llc", "gmbh", "corporation", "corp", "co", "ag", "s.a", "sdn. bhd", "bhd", "oy", "ab", "s.r.o", "b.v"]
        var changed = true
        while changed {
            changed = false
            let trimmed = name.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ",.")))
            for suffix in suffixes where trimmed.lowercased().hasSuffix(" " + suffix) || trimmed.lowercased().hasSuffix("," + suffix) {
                name = String(trimmed.dropLast(suffix.count))
                changed = true
                break
            }
            if !changed { name = trimmed }
        }
        name = name.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ",.")))
        return name.count >= 2 && !["unknown", "none", "-"].contains(name.lowercased()) ? name : nil
    }

    /// Lowercased prefixes that name one foundry, whatever follows.
    private static let aliases: [(String, String)] = [
        ("adobe", "Adobe"), ("apple", "Apple"), ("microsoft", "Microsoft"), ("the monotype", "Monotype"), ("monotype", "Monotype"),
        ("linotype", "Linotype"), ("international typeface", "ITC"), ("itc ", "ITC"), ("(urw)", "URW"), ("urw", "URW"),
        ("paratype", "ParaType"), ("the indian type foundry", "Indian Type Foundry"), ("indian type foundry", "Indian Type Foundry"),
        ("tiro typeworks", "Tiro Typeworks"), ("murasu", "Murasu Systems"), ("dynacomware", "DynaComware"),
        ("phil's fonts", "Phil’s Fonts"), ("phils fonts", "Phil’s Fonts"), ("p22", "P22"), ("bitstream", "Bitstream"),
        ("dalton maag", "Dalton Maag"), ("agfa", "Monotype"), ("muthu nedumaran", "Murasu Systems"), ("google", "Google"), ("house industries", "House Industries"),
        ("kostic type foundry", "Kostic Type Foundry"), ("sudtipos", "Sudtipos"), ("font bureau", "Font Bureau"),
        ("ascender", "Ascender"), ("hoefler", "Hoefler&Co."), ("commercial type", "Commercial Type"), ("typotheque", "Typotheque")
    ]

    /// Names that stand inside a longer credit ("Sign Painter House Script - House Industries/…").
    private static let contained: [(String, String)] = [("house industries", "House Industries"), ("agfa monotype", "Monotype")]

    /// OS/2 vendor codes of foundries, for fonts that carry no manufacturer name. Placeholder codes are left out.
    private static let vendorCodes: [String: String] = [
        "APPL": "Apple", "ADBE": "Adobe", "MS": "Microsoft", "MONO": "Monotype", "TMC": "Monotype", "MT": "Monotype",
        "LINO": "Linotype", "ITC": "ITC", "GOOG": "Google", "URW": "URW", "PARA": "ParaType", "BITS": "Bitstream",
        "DAMA": "Dalton Maag", "TT": "TypeTogether", "RST": "Rosetta", "REAL": "Underware", "CANT": "Canada Type",
        "OHNO": "OH no Type", "FBI": "Font Bureau", "P22": "P22", "HOUS": "House Industries", "SUDT": "Sudtipos",
        "TIRO": "Tiro Typeworks", "ITFO": "Indian Type Foundry", "DYNA": "DynaComware", "SAND": "Sandoll",
        "H&FJ": "Hoefler&Co.", "TYPO": "Typotheque", "STC": "Storm Type Foundry", "STRM": "Storm Type Foundry",
        "SUIT": "Suitcase Type Foundry", "DTF": "Dutch Type Library", "EMIG": "Emigre", "FWKS": "Fontsmith",
        "KLIM": "Klim Type Foundry", "CTYP": "Commercial Type", "GRLT": "Grilli Type", "DSGN": "Dinamo"
    ]
}
