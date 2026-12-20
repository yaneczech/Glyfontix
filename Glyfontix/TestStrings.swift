import Foundation
import Darwin

/// Sample strings for choosing a typeface, in groups the user can edit: one string per line.
/// They start from the groups below (headlines, running text, interface, figures, punctuation, accents) and are kept as JSON in the defaults,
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

    /// Built for someone choosing a face for a job, not for drawing one: does it hold a headline in capitals
    /// and lower case, read in a paragraph, label an interface, set prices and dates, quote properly and carry
    /// the accents of Europe? Lines are real copy, not alphabets, so the face is judged on words it will set.
    /// A Czech or Slovak interface gets Czech lines followed by English ones; any other gets English lines.
    static var defaults: [Group] { defaults(czech: interfaceIsCzech) }

    private static var interfaceIsCzech: Bool {
        let code = Bundle.main.preferredLocalizations.first.map { Locale(identifier: $0).language.languageCode?.identifier ?? $0 }
        return code == "cs" || code == "sk"
    }

    static func defaults(czech: Bool) -> [Group] {
        func lines(_ cs: [String], _ en: [String], _ shared: [String] = []) -> String {
            ((czech ? cs + en : en) + shared).joined(separator: "\n")
        }
        return [
            Group(title: String(localized: "Titulky", comment: "Samples menu: short headlines for judging a display face"),
                  text: lines(["Nová kolekce jaro/léto 2027", "Otevíráme v sobotu 14. března", "VÝPRODEJ AŽ −70 %",
                               "Tváří v tvář: rozhovor s architektkou", "Kde se vaří nejlepší káva ve městě?",
                               "Příliš žluťoučký kůň úpěl ďábelské ódy"],
                              ["Spring/Summer Collection 2027", "Grand Opening This Saturday", "FINAL SALE: UP TO 70% OFF",
                               "Face to Face: An Interview with the Architect", "Where to Find the Best Coffee in Town?",
                               "The Quick Brown Fox Jumps Over the Lazy Dog"])),
            Group(title: String(localized: "Odstavec", comment: "Samples menu: longer running text for judging a text face"),
                  text: lines(["Dobré písmo do textu si čtenář nevšimne. Vede oko po řádku, drží rytmus a nechá vyniknout to, co se píše, ne jak. Proto ho zkoušejte na skutečném textu – s čísly, uvozovkami i delšími slovy.",
                               "Výstava potrvá od 3. května do 28. června 2027. Vstupné je 180 Kč, studenti a senioři zaplatí 90 Kč. Ve čtvrtek máme otevřeno do 20:00 a ve 3. patře najdete kavárnu s výhledem na řeku."],
                              ["Typography exists to honour content. A good text face disappears behind the words and lets the reader stay in the story—until a figure, a quotation or an unusually long word puts it to the test.",
                               "The exhibition runs from May 3 to June 28, 2027. Admission is $18; students and seniors pay $9. On Thursdays we’re open until 8 p.m., and the café on the third floor overlooks the river."])),
            Group(title: String(localized: "Rozhraní", comment: "Samples menu: interface labels and characters that are easy to confuse"),
                  text: lines(["Přihlásit se · Zapomenuté heslo? · Pokračovat →", "Košík (3) · Doprava zdarma od 1 500 Kč",
                               "Nastavení › Účet › Oznámení"],
                              ["Sign in · Forgot password? · Continue →", "Cart (3) · Free shipping over $50",
                               "Settings › Account › Notifications"],
                              ["Il1| O0o rn m cl d 5S 8B 2Z", "ID 0O8-Il1 · AB12 CDE · #3F7A1C"])),
            Group(title: String(localized: "Čísla a ceny", comment: "Samples menu: prices, dates, times and phone numbers"),
                  text: lines(["Cena 1 290 Kč, nyní o 15 % levněji", "Otevřeno po–pá 8:30–17:00", "Tel. +420 601 234 567",
                               "20. 12. 2026 · č. j. 47/2026 · s. 112", "Faktura 2027-0143 · splatnost 14 dní · DPH 21 %"],
                              ["Price $1,299.00, now 15% off", "Open Mon–Fri, 8:30 a.m.–5 p.m.", "Tel. +44 20 7946 0958",
                               "December 20, 2026 · No. 47 · p. 112"],
                              ["€ 49,90 · £ 7.50 · ¥ 1 200 · CHF 12.–", "0123456789 · ½ ¾ ⅓ · % ‰ · 24 °C · 3 × 4 − 2 = 10"])),
            Group(title: String(localized: "Interpunkce", comment: "Samples menu: quotes, dashes, brackets and other punctuation"),
                  text: lines(["„Uvozovky“ a ‚jednoduché‘, »francouzské« i “anglické”", "Roky 1918–1938 – a pak? Česko-slovenský",
                               "(závorky) [hranaté] {složené} … ? ! @ & § # * / \\", "info@example.cz · www.example.cz/kontakt · #písmo"],
                              ["“Double” and ‘single’ quotes, don’t, rock ’n’ roll, the ’90s", "Pages 10–15—and then nothing. State-of-the-art",
                               "hello@example.com · example.com/contact · @studio #type"],
                              ["© 2027 · Brand® · Name™ · 5′ 9″ · 1st 2nd · ¿Qué? ¡Sí!"])),
            Group(title: String(localized: "Diakritika", comment: "Samples menu: accented letters of Central European languages"),
                  text: czech
                    ? ["ÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ áčďéěíňóřšťúůýž", "PŘÍLIŠ ŽLUŤOUČKÝ KŮŇ ÚPĚL ĎÁBELSKÉ ÓDY",
                       "Ľudovít, ôsmy, ďaleko, kŕdeľ (slovenština)", "Łódź, Gdańsk, źródło, część (polština)",
                       "Größe, Straße, Äpfel, Übung (němčina)", "Café, naïve, façade, résumé · Œuvre, Ça (francouzština)",
                       "Győr, Ősz · İstanbul, Iğdır · Țară, Școală · Đakovo", "Tiếng Việt: Hà Nội, phở, Đà Nẵng (vietnamština)"]
                        .joined(separator: "\n")
                    : ["Café, naïve, façade, résumé · Œuvre, Ça", "ÁÉÍÓÚ ÀÈÌÒÙ ÂÊÎÔÛ ÄËÏÖÜ ÇÑ ÅØÆŒ áéíóú çñ åøæœ ß",
                       "Größe, Straße, Äpfel, Übung (German)", "Łódź, Gdańsk, źródło, część (Polish)",
                       "Příliš žluťoučký kůň · Ľudovít, ôsmy (Czech, Slovak)",
                       "Győr, Ősz · İstanbul, Iğdır · Țară, Școală · Đakovo", "Tiếng Việt: Hà Nội, phở, Đà Nẵng (Vietnamese)"]
                        .joined(separator: "\n"))
        ]
    }

    /// Defaults of earlier builds, as their texts. A store that still holds one of them unchanged was never
    /// edited, so it gives way to the current defaults.
    private static let retiredDefaults: [[String]] = [
        // Proof strings from type design tools.
        [["HHOHOOHH HOHOH", "nnonoonn nonon", "HHAHHBHHCHHDHHEHH", "nnannbnncnndnnenn", "minimum illumination"],
         ["AV AT AY AW Av Ay LT LY P. F, To Ty Va We Yo", "„Ať“ ‚ťuk‘ „Ďas“ (ý) [j] {f}", "ťa ďo ľa Ťa Ďo Ľo", "VAVATAWAYALTALY", "fi fl ff ffi ffl fj"],
         ["0123456789", "1/2 3/4 5/8 ½ ¾", "+ − × ÷ = ± ≠ ≈ %‰", "11:11 (1) [2] {3} 1–2 1. 2.", "€ 1 234,50 $ 99.90 £ ¥ Kč"],
         ["ABCDEFGHIJKLMNOPQRSTUVWXYZ", "abcdefghijklmnopqrstuvwxyz", "ÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ áčďéěíňóřšťúůýž", "Hamburgefonstiv HAMBURGEFONSTIV"]],
        // The first groups for choosing a face, before the interface group and the English lines.
        [["Nová kolekce na jaře", "Zítra otevíráme", "VELKÝ VÝPRODEJ", "Příliš žluťoučký kůň úpěl ďábelské ódy", "The Quick Brown Fox"],
         ["Dobré písmo do textu si čtenář nevšimne. Vede oko po řádku, drží rytmus a nechá vyniknout to, co se píše, ne jak.",
          "Typography exists to honour content: a good text face disappears behind the words and lets the reader stay in the story."],
         ["Cena 1 290 Kč, nyní o 15 % levněji", "Otevřeno po–pá 8:30–17:00", "Tel. +420 601 234 567",
          "20. 12. 2026 · č. 47 · s. 112", "€ 49,90 · $ 1,299.00 · £ 7.50", "0123456789 ½ ¾ %"],
         ["„Uvozovky“ a ‚jednoduché‘, »francouzské« i “English”", "Pomlčka – dlouhá — a spojovník-uvnitř",
          "(závorky) [hranaté] {složené} … ? ! @ & § # *", "info@example.cz · www.example.cz/stránka"],
         ["ÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ áčďéěíňóřšťúůýž", "Ĺĺ Ľľ Ŕŕ Ôô Ää (slovenština)", "Ąą Ćć Ęę Łł Ńń Śś Źź Żż (polština)",
          "Őő Űű · Ğğ İı Şş · Ăă Șș Țț · ß"]]
    ].map { $0.map { $0.joined(separator: "\n") } }

    /// The stored groups; the defaults until the user changes them. Sentences from the older single list
    /// become a group of their own the first time, so nothing the user typed is lost.
    static func decode(_ stored: String) -> [Group] {
        if let groups = try? JSONDecoder().decode([Group].self, from: Data(stored.utf8)) {
            // Never edited: earlier defaults, untouched, are replaced by the current ones.
            return retiredDefaults.contains(groups.map(\.text)) ? defaults : groups
        }
        var groups = defaults
        if let old = UserDefaults.standard.string(forKey: legacyKey),
           let lines = try? JSONDecoder().decode([String].self, from: Data(old.utf8)), !lines.isEmpty {
            groups.insert(Group(title: String(localized: "Vlastní", comment: "Title of the group made from the user's earlier own sample sentences"),
                                text: lines.joined(separator: "\n")), at: 0)
        }
        return groups
    }

    /// True while the store still holds the untouched defaults of an earlier build.
    static func isOutdated(_ stored: String) -> Bool {
        guard let groups = try? JSONDecoder().decode([Group].self, from: Data(stored.utf8)) else { return false }
        return retiredDefaults.contains(groups.map(\.text))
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

    static let importByteLimit = 2 * 1024 * 1024

    static func readGroups(at url: URL) throws -> [Group] {
        let fd = open(url.path, O_RDONLY | O_CLOEXEC | O_NONBLOCK)
        guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? file.close() }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { throw CocoaError(.fileReadUnsupportedScheme) }
        guard info.st_size <= importByteLimit else { throw CocoaError(.fileReadTooLarge) }
        var data = Data()
        while let chunk = try file.read(upToCount: min(64 * 1024, importByteLimit - data.count + 1)), !chunk.isEmpty {
            guard chunk.count <= importByteLimit - data.count else { throw CocoaError(.fileReadTooLarge) }
            data.append(chunk)
        }
        return try importGroups(from: data)
    }

    static func importGroups(from data: Data) throws -> [Group] {
        guard data.count <= importByteLimit else { throw CocoaError(.fileReadTooLarge) }
        let groups = try JSONDecoder().decode([Exported].self, from: data)
        guard groups.count <= 512,
              groups.allSatisfy({ $0.title.utf8.count <= 1024 && $0.text.utf8.count <= 65_536 }) else {
            throw CocoaError(.fileReadTooLarge)
        }
        return groups.map { Group(title: $0.title, text: $0.text) }
    }
}
