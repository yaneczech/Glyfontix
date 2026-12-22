import CoreText
import Foundation

struct FontCoverage: Codable, Sendable {
    let characters: CharacterSet
    let features: Set<String>

    init(font: CTFont) {
        characters = CTFontCopyCharacterSet(font) as CharacterSet
        features = [UInt32(0x47535542), UInt32(0x47504F53)].reduce(into: Set<String>()) { tags, table in
            if let data = CTFontCopyTable(font, table, []) as Data? {
                tags.formUnion(Self.featureTags(in: data))
            }
        }
    }

    private static func featureTags(in data: Data) -> Set<String> {
        data.withUnsafeBytes { bytes in
            func word(_ index: Int) -> Int { Int(bytes[index]) << 8 | Int(bytes[index + 1]) }
            guard bytes.count >= 10, word(0) == 1 else { return [] }
            let start = word(6)
            guard start >= 10, start + 2 <= bytes.count else { return [] }
            let count = word(start)
            guard count <= (bytes.count - start - 2) / 6 else { return [] }
            return Set((0..<count).compactMap { index in
                let record = start + 2 + index * 6
                let offset = start + word(record + 4)
                guard offset + 4 <= bytes.count else { return nil }
                let tag = bytes[record..<(record + 4)]
                guard tag.allSatisfy({ (32...126).contains($0) }) else { return nil }
                return String(decoding: tag, as: UTF8.self)
            })
        }
    }
}

struct LatinLanguage: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let autonym: String?
    let orthographies: [[String]]

    var displayName: String {
        let localized = Locale.current.localizedString(forLanguageCode: id)
        return localized.flatMap { $0 == id ? nil : $0 } ?? autonym ?? name
    }
}

/// A selective substring prefilter. Postings are in display order; the caller checks each remaining
/// face against the complete query. Short or non-ASCII terms still use the same Unicode matching as before.
struct FamilyNameIndex: Sendable {
    private let postings: [UInt32: [Int]]

    init(_ families: [LibraryFamily] = []) {
        var index: [UInt32: [Int]] = [:]
        for (position, family) in families.enumerated() {
            var grams: Set<UInt32> = []
            for entry in family.entries {
                Self.forEachTrigram(in: entry.nameIndex.precomposedStringWithCanonicalMapping.utf8) { gram in
                    grams.insert(gram)
                }
            }
            for gram in grams { index[gram, default: []].append(position) }
        }
        postings = index
    }

    /// The rarest required trigram suffices: checking more postings costs more than verifying short names.
    /// `nil` asks the caller to scan the entire list.
    func candidates(for terms: [Substring]) -> [Int]? {
        var shortest: [Int]?
        for term in terms {
            let bytes = term.utf8
            guard bytes.allSatisfy({ $0 < 128 }) else { continue }
            Self.forEachTrigram(in: bytes) { gram in
                let matches = postings[gram] ?? []
                if matches.count < (shortest?.count ?? Int.max) { shortest = matches }
            }
            if shortest?.isEmpty == true { break }
        }
        return shortest
    }

    private static func forEachTrigram(in bytes: some Sequence<UInt8>, _ visit: (UInt32) -> Void) {
        var window: UInt32 = 0
        var count = 0
        for byte in bytes {
            guard byte < 128 else { count = 0; continue }
            window = (window << 8 | UInt32(byte)) & 0x00ff_ffff
            count += 1
            if count >= 3 { visit(window) }
        }
    }
}

/// OpenType feature tags as the filter keeps them: one string, tags separated by spaces.
enum FeatureTags {
    /// A tag as OpenType writes it: four letters or digits.
    static func isValid(_ tag: String) -> Bool {
        tag.utf8.count == 4 && tag.utf8.allSatisfy { (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) }
    }

    /// Every word of `text`, split at spaces, commas and plus signs, once each and in order.
    static func words(in text: String) -> [String] {
        var seen = Set<String>()
        return text.split(whereSeparator: { $0.isWhitespace || $0 == "," || $0 == "+" || $0 == ";" })
            .map(String.init).filter { seen.insert($0).inserted }
    }

    /// The valid tags of `text`.
    static func parse(_ text: String) -> [String] { words(in: text).filter(isValid) }

    static func join(_ tags: [String]) -> String { tags.joined(separator: " ") }

    /// "ss01 + onum" when every tag is required, "ss01 / onum" when any will do.
    static func summary(_ tags: [String], any: Bool) -> String { tags.joined(separator: any ? " / " : " + ") }
}

struct GlyphQuery: Equatable, Sendable {
    let characters: [String]
    /// Requested OpenType features; `anyFeature` asks for at least one of them instead of all.
    let features: [String]
    let anyFeature: Bool
    let sample: String
    let language: LatinLanguage?

    /// The requested features as one string for display, nil when there are none.
    var feature: String? { features.isEmpty ? nil : FeatureTags.join(features) }

    init?(characters: String, feature: String, anyFeature: Bool = false, sample: String, language: LatinLanguage?) {
        var requested = Set<String>()
        for token in characters.split(whereSeparator: \.isWhitespace) {
            if token.uppercased().hasPrefix("U+") {
                guard let value = UInt32(token.dropFirst(2), radix: 16), let scalar = Unicode.Scalar(value) else { return nil }
                requested.insert(String(scalar))
            } else {
                token.forEach { requested.insert(String($0)) }
            }
        }
        let words = FeatureTags.words(in: feature)
        guard words.allSatisfy(FeatureTags.isValid) else { return nil }
        self.characters = requested.sorted()
        self.features = words
        self.anyFeature = anyFeature && words.count > 1
        self.sample = words.isEmpty ? "" : sample.trimmingCharacters(in: .whitespacesAndNewlines)
        self.language = language
    }

    var isEmpty: Bool { characters.isEmpty && features.isEmpty && language == nil }
}

struct FontSearchEntry: Sendable {
    let id: String
    let file: URL?
    let face: FontFace
}

// Core Text font objects may be shared across work queues.
struct PreviewFont: @unchecked Sendable {
    let value: CTFont
}

struct SystemFont: Equatable, Sendable {
    let face: FontFace
    let file: URL?

    var origin: String {
        guard let file else { return String(localized: "Neznámý zdroj", comment: "Origin of an active system font when macOS gives no file path") }
        let components = file.standardizedFileURL.pathComponents
        let lower = components.map { $0.lowercased() }
        if lower.contains("coresync") && lower.contains("livetype") { return "Adobe Fonts" }
        if let bundle = components.last(where: { $0.hasSuffix(".app") }) { return String(bundle.dropLast(4)) }
        let path = file.standardizedFileURL.path
        if path.hasPrefix("/System/Library/") { return "macOS" }
        if path.hasPrefix("/Library/Fonts/") { return String(localized: "Instalace pro všechny uživatele", comment: "Origin of a font installed in /Library/Fonts for all users") }
        if path.hasPrefix(URL.homeDirectory.appending(path: "Library/Fonts").path + "/") { return String(localized: "Uživatelská instalace", comment: "Origin of a font installed in the user’s own Library/Fonts folder") }
        return String(localized: "Jiný zdroj", comment: "Origin of an active font from any other location")
    }
}

actor FontSearch {
    private var coverageByFile: [URL: FontCoverage] = [:]
    private var systemCoverage: [String: FontCoverage] = [:]

    private struct CharacterRequirement {
        let text: String
        let composed: [Unicode.Scalar]
        let decomposed: [Unicode.Scalar]
        let simple: Bool

        init(_ text: String) {
            self.text = text
            composed = Array(text.precomposedStringWithCanonicalMapping.unicodeScalars)
            decomposed = Array(text.decomposedStringWithCanonicalMapping.unicodeScalars)
            simple = composed.count == text.count &&
                composed.allSatisfy { !$0.properties.isJoinControl && !$0.properties.isVariationSelector }
        }
    }

    private struct PreparedQuery {
        let characters: [CharacterRequirement]
        let orthographies: [[CharacterRequirement]]?
        let features: [String]
        let anyFeature: Bool
        let sample: String

        init(_ query: GlyphQuery) {
            characters = query.characters.map(CharacterRequirement.init)
            orthographies = query.language?.orthographies.map { $0.map(CharacterRequirement.init) }
            features = query.features
            anyFeature = query.anyFeature
            sample = query.sample
        }

        func matches(_ entry: FontSearchEntry, coverage: FontCoverage) -> Bool {
            let present = features.filter(coverage.features.contains)
            if !features.isEmpty && (anyFeature ? present.isEmpty : present.count < features.count) { return false }

            var font: CTFont?
            func supports(_ requirement: CharacterRequirement) -> Bool {
                if requirement.simple, requirement.composed.allSatisfy(coverage.characters.contains) { return true }
                let alternative = requirement.decomposed
                if requirement.composed.count == 1 && (alternative.count == 1 || !alternative.allSatisfy(coverage.characters.contains)) {
                    return false
                }
                if font == nil { font = FontSearch.font(for: entry, size: 24) }
                return font.flatMap { FontSearch.glyphs(in: requirement.text, using: $0) } != nil
            }

            guard characters.allSatisfy(supports) else { return false }
            if let orthographies, !orthographies.contains(where: { $0.allSatisfy(supports) }) { return false }
            if !present.isEmpty, !sample.isEmpty {
                if font == nil { font = FontSearch.font(for: entry, size: 24) }
                guard let font else { return false }
                let working = present.filter { FontSearch.changesLayout($0, of: sample, in: font) }
                if anyFeature ? working.isEmpty : working.count < features.count { return false }
            }
            return true
        }
    }

    func matches(_ query: GlyphQuery, in entries: [FontSearchEntry]) async -> Set<String> {
        let prepared = PreparedQuery(query)
        var matches = Set<String>()
        for (index, entry) in entries.enumerated() {
            if Task.isCancelled { break }
            if index.isMultiple(of: 64) { await Task.yield() }
            guard let coverage = coverage(for: entry) else { continue }
            if prepared.matches(entry, coverage: coverage) { matches.insert(entry.id) }
        }
        return matches
    }

    func systemFonts() -> [SystemFont] {
        systemCoverage.removeAll(keepingCapacity: true)
        let names = CTFontManagerCopyAvailablePostScriptNames() as? [String] ?? []
        return names.sorted().compactMap { name in
            let font = CTFontCreateWithName(name as CFString, 24, nil)
            guard CTFontCopyPostScriptName(font) as String == name else { return nil }
            let face = FontFace(family: CTFontCopyFamilyName(font) as String,
                                style: CTFontCopyName(font, kCTFontStyleNameKey) as String? ?? name,
                                postScriptName: name)
            return SystemFont(face: face, file: CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL)
        }
    }

    /// Core Text resolves one file per PostScript name. Inspect registered URLs separately to find
    /// simultaneous external registrations of the same name.
    func registeredCopies(in urls: Set<URL>, matching names: Set<String>) async -> [String: [SystemFont]] {
        var result: [String: [SystemFont]] = [:]
        for (index, file) in urls.sorted(by: { $0.path < $1.path }).enumerated() {
            if Task.isCancelled { break }
            if index.isMultiple(of: 32) { await Task.yield() }
            let descriptors = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor] ?? []
            var seen: Set<String> = []
            for descriptor in descriptors {
                guard let name = CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String,
                      names.contains(name), seen.insert(name).inserted else { continue }
                let family = CTFontDescriptorCopyAttribute(descriptor, kCTFontFamilyNameAttribute) as? String ?? name
                let style = CTFontDescriptorCopyAttribute(descriptor, kCTFontStyleNameAttribute) as? String ?? name
                let face = FontFace(family: family, style: style, postScriptName: name)
                result[name, default: []].append(SystemFont(face: face, file: file))
            }
        }
        return result
    }

    /// Forgets the characters of fonts no longer in the library.
    func keepCoverage(of files: Set<URL>) {
        coverageByFile = coverageByFile.filter { files.contains($0.key) }
    }

    private func coverage(for entry: FontSearchEntry) -> FontCoverage? {
        guard let file = entry.file else {
            if let cached = systemCoverage[entry.face.postScriptName] { return cached }
            guard let font = Self.font(for: entry, size: 24) else { return nil }
            let coverage = FontCoverage(font: font)
            systemCoverage[entry.face.postScriptName] = coverage
            return coverage
        }
        if let result = coverageByFile[file] { return result }
        let url = file.deletingLastPathComponent().appending(path: "coverage-v1.json")
        let result: FontCoverage
        if let bytes = try? Data(contentsOf: url), let cached = try? JSONDecoder().decode(FontCoverage.self, from: bytes) {
            result = cached
        } else {
            guard let font = Self.font(for: entry, size: 24) else { return nil }
            result = FontCoverage(font: font)
            if let bytes = try? JSONEncoder().encode(result) { try? bytes.write(to: url, options: .atomic) }
        }
        coverageByFile[file] = result
        return result
    }

    static func font(for entry: FontSearchEntry, size: CGFloat) -> CTFont? {
        guard let file = entry.file else {
            let font = CTFontCreateWithName(entry.face.postScriptName as CFString, size, nil)
            return CTFontCopyPostScriptName(font) as String == entry.face.postScriptName ? font : nil
        }
        let key = [file, entry.face.postScriptName, entry.face.style] as NSArray
        let cache = managedDescriptors.values
        let cached = cache.object(forKey: key)
        let descriptor: CTFontDescriptor
        if let cached {
            descriptor = cached.value
        } else {
            let descriptors = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor] ?? []
            guard let match = descriptors.first(where: {
                CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String == entry.face.postScriptName &&
                CTFontDescriptorCopyAttribute($0, kCTFontStyleNameAttribute) as? String == entry.face.style
            }) else { return nil }
            descriptor = match
        }
        let font = CTFontCreateWithFontDescriptor(descriptor, size, nil)
        guard let url = CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL,
              url.resolvingSymlinksInPath() == file.resolvingSymlinksInPath() else {
            cache.removeObject(forKey: key)
            return nil
        }
        if cached == nil { cache.setObject(ManagedDescriptor(descriptor), forKey: key) }
        return font
    }

    private final class ManagedDescriptor {
        let value: CTFontDescriptor

        init(_ value: CTFontDescriptor) {
            self.value = value
        }
    }

    // Managed files are content-addressed. The descriptor is independent of preview size.
    private final class ManagedDescriptors: @unchecked Sendable {
        let values = NSCache<NSArray, ManagedDescriptor>()

        init() {
            values.countLimit = 192
        }
    }

    private static let managedDescriptors = ManagedDescriptors()

    static func setting(_ tag: String, enabled: Bool, on font: CTFont) -> CTFont {
        setting([tag], enabled: enabled, on: font)
    }

    static func setting(_ tags: [String], enabled: Bool, on font: CTFont) -> CTFont {
        let features: [[String: Any]] = tags.map {
            [kCTFontOpenTypeFeatureTag as String: $0, kCTFontOpenTypeFeatureValue as String: enabled ? 1 : 0]
        }
        let descriptor = CTFontDescriptorCreateWithAttributes([
            kCTFontFeatureSettingsAttribute as String: features
        ] as CFDictionary)
        return CTFontCreateCopyWithAttributes(font, 0, nil, descriptor)
    }

    /// Whether switching `tag` on sets `text` differently: other glyphs, or glyphs at other positions.
    static func changesLayout(_ tag: String, of text: String, in font: CTFont) -> Bool {
        // Core Text ignores kern in the feature settings: kerning goes off with a zero kern attribute instead.
        if tag == "kern" {
            guard let off = layout(of: text, using: font, kerning: false), let on = layout(of: text, using: font) else { return false }
            return off != on
        }
        guard let off = layout(of: text, using: setting(tag, enabled: false, on: font)),
              let on = layout(of: text, using: setting(tag, enabled: true, on: font)) else { return false }
        return off != on
    }

    /// Glyphs and their positions in hundredths of a point, or nil when the font cannot set the text on its own.
    private static func layout(of text: String, using font: CTFont, kerning: Bool = true) -> [Int]? {
        var attributes: [NSAttributedString.Key: Any] = [NSAttributedString.Key(kCTFontAttributeName as String): font]
        if !kerning { attributes[NSAttributedString.Key(kCTKernAttributeName as String)] = 0 }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        let source = CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL
        let fontName = CTFontCopyPostScriptName(font) as String
        var result: [Int] = []
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            guard let value = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] else { return nil }
            let runFont = value as! CTFont
            guard CTFontCopyAttribute(runFont, kCTFontURLAttribute) as? URL == source,
                  CTFontCopyPostScriptName(runFont) as String == fontName else { return nil }
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &positions)
            guard !glyphs.contains(0) else { return nil }
            for (glyph, position) in zip(glyphs, positions) {
                result += [Int(glyph), Int((position.x * 100).rounded()), Int((position.y * 100).rounded())]
            }
        }
        // The line's width too: a feature may change only the last glyph's advance.
        result.append(Int((CTLineGetTypographicBounds(line, nil, nil, nil) * 100).rounded()))
        return result.count > 1 ? result : nil
    }

    static func canRender(_ text: String, using font: CTFont) -> Bool {
        glyphs(in: text, using: font) != nil
    }

    /// True when a run was set in `font` itself rather than in a Core Text fallback font.
    static func isSameFont(_ candidate: CTFont, as font: CTFont) -> Bool {
        CTFontCopyPostScriptName(candidate) as String == CTFontCopyPostScriptName(font) as String &&
            CTFontCopyAttribute(candidate, kCTFontURLAttribute) as? URL == CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL
    }

    /// Characters of `text` that `font` cannot draw on its own, in order of appearance.
    static func missingCharacters(in text: String, using font: CTFont, line shaped: CTLine? = nil) -> [String] {
        let line = shaped ?? CTLineCreateWithAttributedString(NSAttributedString(
            string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]
        ))
        let source = text as NSString
        var missing: [String] = []
        var seen: Set<String> = []
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let runFont = attributes[kCTFontAttributeName].map { $0 as! CTFont }
            var ranges: [NSRange] = []
            if runFont.map({ isSameFont($0, as: font) }) ?? false {
                // The font's own run can still hold .notdef glyphs; those characters are missing too.
                let count = CTRunGetGlyphCount(run)
                let absent: [Int]
                if let glyphs = CTRunGetGlyphsPtr(run) {
                    let buffer = UnsafeBufferPointer(start: glyphs, count: count)
                    if !buffer.contains(0) { continue }
                    absent = buffer.indices.filter { buffer[$0] == 0 }
                } else {
                    var glyphs = [CGGlyph](repeating: 0, count: count)
                    CTRunGetGlyphs(run, CFRange(), &glyphs)
                    absent = glyphs.indices.filter { glyphs[$0] == 0 }
                    if absent.isEmpty { continue }
                }
                var indices = [CFIndex](repeating: 0, count: count)
                CTRunGetStringIndices(run, CFRange(), &indices)
                for index in absent where indices[index] >= 0 && indices[index] < source.length {
                    ranges.append(source.rangeOfComposedCharacterSequence(at: indices[index]))
                }
            } else {
                let range = CTRunGetStringRange(run)
                ranges.append(NSRange(location: range.location, length: range.length))
            }
            for range in ranges {
                source.substring(with: range).forEach { character in
                    let value = String(character)
                    if !character.isWhitespace, seen.insert(value).inserted { missing.append(value) }
                }
            }
        }
        return missing
    }

    private static func glyphs(in text: String, using font: CTFont) -> [CGGlyph]? {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font
        ]))
        let source = CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL
        let fontName = CTFontCopyPostScriptName(font) as String
        var result: [CGGlyph] = []
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            guard let value = attributes[kCTFontAttributeName] else { return nil }
            let runFont = value as! CTFont
            let resolvedSource = CTFontCopyAttribute(runFont, kCTFontURLAttribute) as? URL
            guard resolvedSource == source, CTFontCopyPostScriptName(runFont) as String == fontName else { return nil }
            var glyphs = [CGGlyph](repeating: 0, count: CTRunGetGlyphCount(run))
            guard !glyphs.isEmpty else { continue }
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            guard !glyphs.contains(0) else { return nil }
            result.append(contentsOf: glyphs)
        }
        return result.isEmpty ? nil : result
    }
}
