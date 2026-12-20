import Foundation

/// Sample strings for choosing a typeface, in groups the user can edit: one string per line.
/// They start from the groups below (headlines, running text, figures, punctuation, accents) and are kept as JSON in the defaults,
/// so the Samples menu and Settings → Samples watch the same value.
/// Sample content, not interface text: the strings are not translated; the default group titles are.
enum TestStrings {
    struct Group: Codable, Identifiable, Hashable {
        var id: UUID = UUID()
        var title: String
        var text: String

        /// The group's strings: one per line, blank lines left out.
        var strings: [String] {
            text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        }
    }

    static let key = "SampleGroups"
    /// The single list of the user's own sentences kept before groups existed.
    private static let legacyKey = "OwnSamples"

    /// Built for someone choosing a face for a job, not for drawing one: does it hold a headline, read in a
    /// paragraph, set prices and dates, quote properly and carry the accents of Central Europe?
    static var defaults: [Group] {
        [
            Group(title: String(localized: "Titulky", comment: "Samples menu: short headlines for judging a display face"),
                  text: ["Nová kolekce na jaře", "Zítra otevíráme", "VELKÝ VÝPRODEJ", "Příliš žluťoučký kůň úpěl ďábelské ódy",
                         "The Quick Brown Fox"].joined(separator: "\n")),
            Group(title: String(localized: "Odstavec", comment: "Samples menu: longer running text for judging a text face"),
                  text: ["Dobré písmo do textu si čtenář nevšimne. Vede oko po řádku, drží rytmus a nechá vyniknout to, co se píše, ne jak.",
                         "Typography exists to honour content: a good text face disappears behind the words and lets the reader stay in the story."].joined(separator: "\n")),
            Group(title: String(localized: "Čísla a ceny", comment: "Samples menu: prices, dates, times and phone numbers"),
                  text: ["Cena 1 290 Kč, nyní o 15 % levněji", "Otevřeno po–pá 8:30–17:00", "Tel. +420 601 234 567",
                         "20. 12. 2026 · č. 47 · s. 112", "€ 49,90 · $ 1,299.00 · £ 7.50", "0123456789 ½ ¾ %"].joined(separator: "\n")),
            Group(title: String(localized: "Interpunkce", comment: "Samples menu: quotes, dashes, brackets and other punctuation"),
                  text: ["„Uvozovky“ a ‚jednoduché‘, »francouzské« i “English”", "Pomlčka – dlouhá — a spojovník-uvnitř",
                         "(závorky) [hranaté] {složené} … ? ! @ & § # *", "info@example.cz · www.example.cz/stránka"].joined(separator: "\n")),
            Group(title: String(localized: "Diakritika", comment: "Samples menu: accented letters of Central European languages"),
                  text: ["ÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ áčďéěíňóřšťúůýž", "Ĺĺ Ľľ Ŕŕ Ôô Ää (slovenština)", "Ąą Ćć Ęę Łł Ńń Śś Źź Żż (polština)",
                         "Őő Űű · Ğğ İı Şş · Ăă Șș Țț · ß"].joined(separator: "\n"))
        ]
    }

    /// The defaults of earlier builds: proof strings from type design tools. Stored unchanged, they give way to the new ones.
    private static let designerDefaults: [String] = [
        ["HHOHOOHH HOHOH", "nnonoonn nonon", "HHAHHBHHCHHDHHEHH", "nnannbnncnndnnenn", "minimum illumination"],
        ["AV AT AY AW Av Ay LT LY P. F, To Ty Va We Yo", "„Ať“ ‚ťuk‘ „Ďas“ (ý) [j] {f}", "ťa ďo ľa Ťa Ďo Ľo", "VAVATAWAYALTALY", "fi fl ff ffi ffl fj"],
        ["0123456789", "1/2 3/4 5/8 ½ ¾", "+ − × ÷ = ± ≠ ≈ %‰", "11:11 (1) [2] {3} 1–2 1. 2.", "€ 1 234,50 $ 99.90 £ ¥ Kč"],
        ["ABCDEFGHIJKLMNOPQRSTUVWXYZ", "abcdefghijklmnopqrstuvwxyz", "ÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ áčďéěíňóřšťúůýž", "Hamburgefonstiv HAMBURGEFONSTIV"]
    ].map { $0.joined(separator: "\n") }

    /// The stored groups; the defaults until the user changes them. Sentences from the older single list
    /// become a group of their own the first time, so nothing the user typed is lost.
    static func decode(_ stored: String) -> [Group] {
        if let groups = try? JSONDecoder().decode([Group].self, from: Data(stored.utf8)) {
            // Never edited: the old designer strings, untouched, are replaced by the current defaults.
            return groups.map(\.text) == designerDefaults ? defaults : groups
        }
        var groups = defaults
        if let old = UserDefaults.standard.string(forKey: legacyKey),
           let lines = try? JSONDecoder().decode([String].self, from: Data(old.utf8)), !lines.isEmpty {
            groups.insert(Group(title: String(localized: "Vlastní", comment: "Title of the group made from the user's earlier own sample sentences"),
                                text: lines.joined(separator: "\n")), at: 0)
        }
        return groups
    }

    /// True while the store still holds the untouched designer strings of earlier builds.
    static func isOutdated(_ stored: String) -> Bool {
        (try? JSONDecoder().decode([Group].self, from: Data(stored.utf8)))?.map(\.text) == designerDefaults
    }

    static func encode(_ groups: [Group]) -> String {
        (try? JSONEncoder().encode(groups)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }

    /// Export: titles and text only, readable and easy to share.
    struct Exported: Codable { let title: String; let text: String }

    static func exportData(_ groups: [Group]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
        return try encoder.encode(groups.map { Exported(title: $0.title, text: $0.text) })
    }

    static func importGroups(from data: Data) throws -> [Group] {
        try JSONDecoder().decode([Exported].self, from: data).map { Group(title: $0.title, text: $0.text) }
    }
}
