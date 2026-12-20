import Foundation

/// Proof strings a type designer reaches for, in groups the user can edit: one string per line.
/// They start from the groups below (spacing, kerning, figures, case) and are kept as JSON in the defaults,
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

    static var defaults: [Group] {
        [
            Group(title: String(localized: "Proklad", comment: "Samples menu: strings for judging letter spacing, such as HHOHOOHH"),
                  text: ["HHOHOOHH HOHOH", "nnonoonn nonon", "HHAHHBHHCHHDHHEHH", "nnannbnncnndnnenn", "minimum illumination"].joined(separator: "\n")),
            Group(title: String(localized: "Kerning", comment: "Samples menu: strings with letter pairs that need kerning"),
                  text: ["AV AT AY AW Av Ay LT LY P. F, To Ty Va We Yo", "„Ať“ ‚ťuk‘ „Ďas“ (ý) [j] {f}",
                         "ťa ďo ľa Ťa Ďo Ľo", "VAVATAWAYALTALY", "fi fl ff ffi ffl fj"].joined(separator: "\n")),
            Group(title: String(localized: "Číslice", comment: "Samples menu: strings with digits, fractions and maths"),
                  text: ["0123456789", "1/2 3/4 5/8 ½ ¾", "+ − × ÷ = ± ≠ ≈ %‰", "11:11 (1) [2] {3} 1–2 1. 2.",
                         "€ 1 234,50 $ 99.90 £ ¥ Kč"].joined(separator: "\n")),
            Group(title: String(localized: "Velká a malá písmena", comment: "Samples menu: full alphabets in capitals and lowercase"),
                  text: ["ABCDEFGHIJKLMNOPQRSTUVWXYZ", "abcdefghijklmnopqrstuvwxyz",
                         "ÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ áčďéěíňóřšťúůýž", "Hamburgefonstiv HAMBURGEFONSTIV"].joined(separator: "\n"))
        ]
    }

    /// The stored groups; the defaults until the user changes them. Sentences from the older single list
    /// become a group of their own the first time, so nothing the user typed is lost.
    static func decode(_ stored: String) -> [Group] {
        if let groups = try? JSONDecoder().decode([Group].self, from: Data(stored.utf8)) { return groups }
        var groups = defaults
        if let old = UserDefaults.standard.string(forKey: legacyKey),
           let lines = try? JSONDecoder().decode([String].self, from: Data(old.utf8)), !lines.isEmpty {
            groups.insert(Group(title: String(localized: "Vlastní", comment: "Title of the group made from the user's earlier own sample sentences"),
                                text: lines.joined(separator: "\n")), at: 0)
        }
        return groups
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
