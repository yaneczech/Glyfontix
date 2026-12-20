import CoreText
import Foundation
import NaturalLanguage

/// Preview sentences per language. When the user has not typed a preview text, every card picks the first
/// sentence its font covers completely, so a sample never needs a fallback font or a missing-glyph box.
/// Order: the languages the user prefers in macOS, then the rest of this list.
/// These are sample content, not interface text: they are not translated, only added to.
enum SampleText {
    struct Sample: Sendable {
        let language: String
        let text: String
    }

    /// The built-in sentences; `samples` adds what the user changed in Settings → Samples.
    private static let builtIn: [Sample] = [
        // A full pangram: every letter of the Czech alphabet, all diacritics, and q, w, x.
        Sample(language: "cs", text: "Fňukající úhoř z pěkné loďky ťuká gólmanovi na xylofon; squash, whisky a šedivý tón přebíjí žár bůhvíčeho."),
        Sample(language: "en", text: "How vexingly quick daft zebras jump!"),
        Sample(language: "sk", text: "Kŕdeľ ďatľov učí koňa žrať kôru"),
        Sample(language: "pl", text: "Pchnąć w tę łódź jeża lub ośm skrzyń fig"),
        Sample(language: "de", text: "Zwölf Boxkämpfer jagen Viktor quer über den Sylter Deich"),
        Sample(language: "fr", text: "Portez ce vieux whisky au juge blond qui fume"),
        Sample(language: "es", text: "El veloz murciélago hindú comía feliz cardillo y kiwi"),
        Sample(language: "hu", text: "Árvíztűrő tükörfúrógép"),
        Sample(language: "it", text: "Quel vituperabile xenofobo zelante assaggia il whisky ed esclama: alleluja!"),
        Sample(language: "pt", text: "Luís argüia à Júlia que «brações, fé, chá, óxido, pôr, zângão» eram palavras do português."),
        Sample(language: "nl", text: "Pa’s wijze lynx bezag vroom het fikse aquaduct."),
        Sample(language: "sv", text: "Flygande bäckasiner söka hwila på mjuka tuvor."),
        Sample(language: "ro", text: "Muzicologă în bej vând whisky și tequila, preț fix."),
        Sample(language: "hr", text: "Gojazni đačić s biciklom drži hmelj i finu vatu u džepu nošnje."),
        Sample(language: "sl", text: "Besni dirkač iz formule žuga cehu poštarjev."),
        Sample(language: "tr", text: "Pijamalı hasta yağız şoföre çabucak güvendi."),
        Sample(language: "vi", text: "Trăm năm trong cõi người ta, chữ tài chữ mệnh khéo là ghét nhau."),
        Sample(language: "el", text: "Ξεσκεπάζω την ψυχοφθόρα βδελυγμία"),
        Sample(language: "ru", text: "Съешь же ещё этих мягких французских булок"),
        Sample(language: "uk", text: "Чуєш їх, доцю, га? Кумедна ж ти, прощайся без ґольфів!"),
        Sample(language: "bg", text: "Жълтата дюля беше щастлива, че пухът, който цъфна, замръзна като гьон."),
        Sample(language: "ja", text: "いろはにほへと ちりぬるを"),
        Sample(language: "zh", text: "天地玄黄 宇宙洪荒"),
        Sample(language: "ko", text: "다람쥐 헌 쳇바퀴에 타고파"),
        Sample(language: "ar", text: "نص حكيم له سر قاطع وذو شأن عظيم"),
        Sample(language: "he", text: "דג סקרן שט בים מאוכזב ולפתע מצא חברה"),
        Sample(language: "th", text: "เป็นมนุษย์สุดประเสริฐเลิศคุณค่า"),
        Sample(language: "hi", text: "नमस्ते दुनिया"),
    ]

    /// Last resorts for fonts that cover no sentence above. Not shown in Settings: they are not a language's text.
    private static let fallbacks: [Sample] = [
        Sample(language: "en", text: "Hamburgefonstiv"),
        Sample(language: "en", text: "ABCDEFGHIJKLM abcdefghijklm 0123456789")
    ]

    /// The user's own sentences per language, one per line; the first is the one cards use. JSON in the defaults.
    static let overridesKey = "LanguageSamples"

    static var overrides: [String: String] {
        guard let stored = UserDefaults.standard.string(forKey: overridesKey),
              let value = try? JSONDecoder().decode([String: String].self, from: Data(stored.utf8)) else { return [:] }
        return value
    }

    static func setOverride(_ text: String?, for language: String) {
        var all = overrides
        all[language] = text
        let data = (try? JSONEncoder().encode(all)).map { String(decoding: $0, as: UTF8.self) }
        UserDefaults.standard.set(data, forKey: overridesKey)
    }

    /// The built-in sentences of a language as editable text: one per line, the card sentence first.
    static func builtInText(for language: String) -> String {
        (builtIn + alternativePreviews).filter { $0.language == language }.map(\.text).joined(separator: "\n")
    }

    /// A language's sentences, the user's if they changed them: the card sentence first, then the alternatives.
    static func sentences(for language: String) -> [String] {
        sentences(for: language, overrides: overrides)
    }

    private static func sentences(for language: String, overrides: [String: String]) -> [String] {
        let text = overrides[language] ?? builtInText(for: language)
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return lines.isEmpty ? builtInText(for: language).split(separator: "\n").map(String.init) : lines
    }

    /// One sentence per language (each language's first), then the last resorts.
    static var samples: [Sample] {
        let overrides = overrides
        return languages.compactMap { code in
            sentences(for: code, overrides: overrides).first.map { Sample(language: code, text: $0) }
        } + fallbacks
    }

    /// Further sentences per language: shorter pangrams, then ordinary copy with figures and punctuation.
    private static let alternativePreviews: [Sample] = [
        Sample(language: "cs", text: "Vlaďka s taťkou míří z Kóbe domů a čtou rýmovanou báseň"),
        Sample(language: "cs", text: "Příliš žluťoučký kůň úpěl ďábelské ódy"),
        Sample(language: "cs", text: "Ve čtvrtek 14. 3. v 18:30 začíná přednáška „Písmo ve městě“; vstupné 120 Kč."),
        Sample(language: "en", text: "Sphinx of black quartz, judge my vow."),
        Sample(language: "en", text: "Pack my box with five dozen liquor jugs."),
        Sample(language: "en", text: "The quick brown fox jumps over the lazy dog"),
        Sample(language: "en", text: "On Thursday, March 14, at 6:30 p.m., we’ll host a talk on “Type in the City”; tickets are $12."),
        Sample(language: "sk", text: "Vo štvrtok 14. 3. o 18:30 sa začína prednáška „Písmo v meste“; vstupné 6 €."),
        Sample(language: "de", text: "Am Donnerstag, 14. 3., um 18:30 Uhr beginnt der Vortrag „Schrift in der Stadt“; Eintritt 8 €.")
    ]

    static func previewChoices(for language: String) -> [Sample] {
        sentences(for: language).map { Sample(language: language, text: $0) }
    }

    /// A sentence this app offers, built in or the user's, which a language switch may replace.
    static func isBuiltInPreview(_ text: String) -> Bool {
        (builtIn + alternativePreviews + fallbacks).contains { $0.text == text }
            || languages.contains { sentences(for: $0).contains(text) }
    }

    /// Languages with a sample sentence, once each, in list order.
    static let languages: [String] = {
        var seen = Set<String>()
        return builtIn.map(\.language).filter { seen.insert($0).inserted }
    }()

    static func sample(for language: String) -> Sample? { samples.first { $0.language == language } }

    /// Samples in preference order: the macOS preferred languages first.
    static var ordered: [Sample] {
        let preferred = Locale.preferredLanguages.compactMap { Locale(identifier: $0).language.languageCode?.identifier }
        let available = samples
        let first = preferred.flatMap { code in available.filter { $0.language == code } }
        let preferredTexts = Set(first.map(\.text))
        return first + available.filter { !preferredTexts.contains($0.text) }
    }

    /// The sample for the language the interface is shown in (used by the language shortcut button).
    static var forInterfaceLanguage: Sample {
        let code = Bundle.main.preferredLocalizations.first.map { Locale(identifier: $0).language.languageCode?.identifier ?? $0 }
        return samples.first { $0.language == code } ?? samples[0]
    }

    /// Little stories told in emoji, for emoji fonts. Only characters that show as emoji on their own
    /// (Emoji_Presentation) and no joined (ZWJ) sequences, so simpler emoji fonts can cover them too.
    static let emojiStories: [String] = [
        "🌅⏰😴☕😃🚲🌳🐶🎾🍦🌙",   // a day out
        "🚀🌍🌕👽👋🛸🍕🌌✨",      // first contact
        "⛵🌊🦈😱🏊🦀💎🎉",        // treasure dive
        "🥚🧈🍳🔥😵🚒🍕😋",        // cooking goes wrong
        "😊💌🌹🍝💃🎶💖",          // a date
        "🐛🍃🍎🥱💤🦋🌸🌞",        // the caterpillar
        "🎂🎈🎁😮🐶🎉🥳"           // surprise party
    ]

    /// An emoji font: colour glyphs, or emoji pictographs without Latin letters.
    static func isEmojiFont(_ font: CTFont) -> Bool {
        let covered = CTFontCopyCharacterSet(font) as CharacterSet
        let pictographs = [0x1F600, 0x1F355, 0x1F308].compactMap(Unicode.Scalar.init)
        guard pictographs.filter({ covered.contains($0) }).count >= 2 else { return false }
        return CTFontGetSymbolicTraits(font).contains(.traitColorGlyphs) || !covered.contains("a")
    }

    /// First sample `font` covers in full; failing that, a run of characters the font actually contains
    /// (with no language, as it is not text in any language). Emoji fonts tell a story instead; which one
    /// depends on the font, so different emoji fonts side by side show different stories.
    static func best(for font: CTFont) -> (text: String, language: String?) {
        if isEmojiFont(font) {
            let name = CTFontCopyPostScriptName(font) as String
            let start = name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } % emojiStories.count
            let rotated = emojiStories[start...] + emojiStories[..<start]
            if let story = rotated.first(where: { FontSearch.missingCharacters(in: $0, using: font).isEmpty }) {
                return (story, nil)
            }
        }
        if let sample = ordered.first(where: { FontSearch.missingCharacters(in: $0.text, using: font).isEmpty }) {
            return (sample.text, sample.language)
        }
        let covered = CTFontCopyCharacterSet(font) as CharacterSet
        return (coveredCharacters(covered), nil)
    }

    /// The fallback only displays the first 24 printable scalars, up to Unicode plane 2.
    /// Enumerate set bits so a sparse font does not require hundreds of thousands of membership calls.
    static func coveredCharacters(_ coverage: CharacterSet) -> String {
        coverage.bitmapRepresentation.withUnsafeBytes { bytes in
            let planeSize = 8_192
            guard bytes.count >= planeSize else { return "" }
            var offsets: [Int?] = [0, nil, nil]
            for index in stride(from: planeSize, to: bytes.count - planeSize, by: planeSize + 1) {
                let plane = Int(bytes[index])
                if plane == 1 || plane == 2 { offsets[plane] = index + 1 }
            }
            var result = String.UnicodeScalarView()
            for (plane, offset) in offsets.enumerated() {
                guard let offset else { continue }
                for index in 0..<planeSize {
                    var bits = bytes[offset + index]
                    while bits != 0 {
                        let value = plane * 65_536 + index * 8 + bits.trailingZeroBitCount
                        bits &= bits &- 1
                        guard value >= 0x21, let scalar = Unicode.Scalar(value),
                              !scalar.properties.isWhitespace, scalar.properties.generalCategory != .control else { continue }
                        result.append(scalar)
                        if result.count == 24 { return String(result) }
                    }
                }
            }
            return String(result)
        }
    }
}

/// The language a preview text is set in. Core Text shapes every script on its own (Arabic joining,
/// Indic conjuncts, Thai marks, bidi), but language-specific forms – the OpenType `locl` feature, such as
/// Serbian and Bulgarian Cyrillic, Romanian comma accents, Turkish dotted i, Dutch IJ, Catalan l·l,
/// or Japanese versus Chinese Han forms – only appear when the text carries its language.
enum TextLanguage {
    /// BCP 47 code of the language `text` is most likely written in, or nil when the guess is unsure
    /// (then no language-specific forms are applied, which is the safe default).
    /// No preference for the user's languages is given: even a slight one turns Polish, German or
    /// Romanian into Czech, and the wrong language is worse than none.
    static func detect(_ text: String) -> String? {
        let letters = text.unicodeScalars.filter { $0.properties.isAlphabetic }.count
        guard letters >= 3 else { return nil }
        // Letters only Macedonian or Serbian Cyrillic use; the recognizer takes Serbian for Kazakh.
        if text.contains(where: { "ѓќѕЃЌЅ".contains($0) }) { return "mk" }
        if text.contains(where: { "ђћџЂЋЏ".contains($0) }) { return "sr" }
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        guard let (language, confidence) = recognizer.languageHypotheses(withMaximum: 1).first,
              language != .undetermined, confidence >= 0.5 else { return nil }
        return language.rawValue
    }

    /// Whether lines in `language` run right to left.
    static func isRightToLeft(_ language: String?) -> Bool? {
        guard let language else { return nil }
        return Locale.Language(identifier: language).characterDirection == .rightToLeft
    }
}
