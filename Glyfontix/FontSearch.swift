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
        let bytes = [UInt8](data)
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

struct GlyphQuery: Equatable, Sendable {
    let characters: [String]
    let feature: String?
    let sample: String
    let language: LatinLanguage?

    init?(characters: String, feature: String, sample: String, language: LatinLanguage?) {
        var requested = Set<String>()
        for token in characters.split(whereSeparator: \.isWhitespace) {
            if token.uppercased().hasPrefix("U+") {
                guard let value = UInt32(token.dropFirst(2), radix: 16), let scalar = Unicode.Scalar(value) else { return nil }
                requested.insert(String(scalar))
            } else {
                token.forEach { requested.insert(String($0)) }
            }
        }
        let tag = feature.trimmingCharacters(in: .whitespacesAndNewlines)
        guard tag.isEmpty || (tag.utf8.count == 4 && tag.utf8.allSatisfy({ (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) })) else { return nil }
        self.characters = requested.sorted()
        self.feature = tag.isEmpty ? nil : tag
        self.sample = self.feature == nil ? "" : sample.trimmingCharacters(in: .whitespacesAndNewlines)
        self.language = language
    }

    var isEmpty: Bool { characters.isEmpty && feature == nil && language == nil }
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

    func matches(_ query: GlyphQuery, in entries: [FontSearchEntry]) async -> Set<String> {
        var matches = Set<String>()
        for (index, entry) in entries.enumerated() {
            if Task.isCancelled { break }
            if index.isMultiple(of: 64) { await Task.yield() }
            guard let coverage = coverage(for: entry) else { continue }
            if Self.matches(query, entry: entry, coverage: coverage) { matches.insert(entry.id) }
        }
        return matches
    }

    private static func matches(_ query: GlyphQuery, entry: FontSearchEntry, coverage: FontCoverage) -> Bool {
        if let feature = query.feature, !coverage.features.contains(feature) { return false }

        var font: CTFont?
        func supports(_ text: String) -> Bool {
            let composed = text.precomposedStringWithCanonicalMapping.unicodeScalars
            if composed.allSatisfy(coverage.characters.contains), composed.allSatisfy({ !$0.properties.isJoinControl && !$0.properties.isVariationSelector }),
               text.count == composed.count { return true }
            let decomposed = text.decomposedStringWithCanonicalMapping.unicodeScalars
            if composed.count == 1 && (decomposed.count == 1 || !decomposed.allSatisfy(coverage.characters.contains)) { return false }
            if font == nil { font = Self.font(for: entry, size: 24) }
            return font.flatMap { Self.glyphs(in: text, using: $0) } != nil
        }

        guard query.characters.allSatisfy(supports) else { return false }
        if let language = query.language,
           !language.orthographies.contains(where: { $0.allSatisfy(supports) }) { return false }
        if let feature = query.feature, !query.sample.isEmpty {
            if font == nil { font = Self.font(for: entry, size: 24) }
            guard let font,
                  let inactive = Self.glyphs(in: query.sample, using: Self.setting(feature, enabled: false, on: font)),
                  let active = Self.glyphs(in: query.sample, using: Self.setting(feature, enabled: true, on: font)),
                  inactive != active else { return false }
        }
        return true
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
        let descriptors = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor] ?? []
        guard let descriptor = descriptors.first(where: {
            CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String == entry.face.postScriptName &&
            CTFontDescriptorCopyAttribute($0, kCTFontStyleNameAttribute) as? String == entry.face.style
        }) else { return nil }
        let font = CTFontCreateWithFontDescriptor(descriptor, size, nil)
        guard let url = CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL,
              url.resolvingSymlinksInPath() == file.resolvingSymlinksInPath() else { return nil }
        return font
    }

    static func setting(_ tag: String, enabled: Bool, on font: CTFont) -> CTFont {
        let feature: [String: Any] = [
            kCTFontOpenTypeFeatureTag as String: tag,
            kCTFontOpenTypeFeatureValue as String: enabled ? 1 : 0
        ]
        let descriptor = CTFontDescriptorCreateWithAttributes([
            kCTFontFeatureSettingsAttribute as String: [feature]
        ] as CFDictionary)
        return CTFontCreateCopyWithAttributes(font, 0, nil, descriptor)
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
    static func missingCharacters(in text: String, using font: CTFont) -> [String] {
        let string = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
        let line = CTLineCreateWithAttributedString(string)
        let source = text as NSString
        var missing: [String] = []
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let runFont = attributes[kCTFontAttributeName].map { $0 as! CTFont }
            var ranges: [NSRange] = []
            if runFont.map({ isSameFont($0, as: font) }) ?? false {
                // The font's own run can still hold .notdef glyphs; those characters are missing too.
                let count = CTRunGetGlyphCount(run)
                var glyphs = [CGGlyph](repeating: 0, count: count)
                var indices = [CFIndex](repeating: 0, count: count)
                CTRunGetGlyphs(run, CFRange(), &glyphs)
                CTRunGetStringIndices(run, CFRange(), &indices)
                for index in 0..<count where glyphs[index] == 0 {
                    ranges.append(source.rangeOfComposedCharacterSequence(at: indices[index]))
                }
            } else {
                let range = CTRunGetStringRange(run)
                ranges.append(NSRange(location: range.location, length: range.length))
            }
            for range in ranges {
                source.substring(with: range).forEach { character in
                    let value = String(character)
                    if !character.isWhitespace, !missing.contains(value) { missing.append(value) }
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
