import AppKit
import CryptoKit
import CoreText
import Observation
import UniformTypeIdentifiers

struct LibraryFamily: Identifiable, Sendable {
    struct Entry: Identifiable, Sendable {
        let id: String
        let fileName: String
        let face: FontFace
        let file: URL?
        let systemSource: SystemFont?
        let originalPaths: [String]
        let nameIndex: String

        var searchEntry: FontSearchEntry { FontSearchEntry(id: id, file: file, face: face) }

        init(record: FontRecord, face: FontFace, file: URL) {
            self.face = face
            self.file = file
            id = "\(record.id)|\(face.postScriptName)|\(face.style)"
            fileName = record.originalName
            systemSource = nil
            originalPaths = record.sources
            nameIndex = "\(face.family) \(face.style) \(face.postScriptName) \(fileName)".searchKey
        }

        init(system: SystemFont) {
            face = system.face
            id = "system|\(face.postScriptName)|\(system.file?.path ?? "")"
            fileName = system.file?.lastPathComponent ?? face.postScriptName
            file = nil
            systemSource = system
            originalPaths = []
            nameIndex = "\(face.family) \(face.style) \(face.postScriptName) \(fileName) \(system.origin)".searchKey
        }
    }

    let name: String
    let entries: [Entry]
    var id: String { name }
}

extension String {
    var searchKey: String { folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current) }
}

@MainActor @Observable
final class LibraryModel {
    private let library: FontLibrary
    let fontSearch = FontSearch()
    let languages: [LatinLanguage]
    private var operation: Task<Void, Never>?
    private var importID: UUID?
    private var startedLoading = false
    private(set) var busy = true
    private(set) var importing = false
    private(set) var progress: ImportProgress?
    private(set) var report: ImportReport?
    /// Counts every change of what the filters read, so their results are worked out once per change.
    private var dataRevision = 0
    @ObservationIgnored private var results = FamilyResults()
    /// The activation of every family, ready for drawing.
    private var activationIndex = ActivationIndex() { didSet { dataRevision &+= 1 } }
    private(set) var families: [LibraryFamily] = [] { didSet { dataRevision &+= 1 } }
    /// The whole family by name, for activation: a search may hand over a family narrowed to some styles.
    private var familiesByName: [String: LibraryFamily] = [:]
    private var entriesByID: [String: LibraryFamily.Entry] = [:]
    private var libraryNameIndex = FamilyNameIndex()
    private var systemNameIndex = FamilyNameIndex()
    private var libraryFiles: Set<URL> = []
    private var normalizedLibraryPaths: [URL: URL] = [:]
    private var refreshGeneration = 0
    private var pendingOpens: [(urls: [URL], activate: Bool, notifyActivation: Bool)] = []
    /// Downloads waiting for the library to be free; woken whenever an import or the launch finishes.
    private var idleWaiters: [CheckedContinuation<Void, Never>] = []
    /// Remembered files that could not be activated again at launch (a conflict, a moved file). They stay in the
    /// remembered list, so one bad file does not make Glyfontix forget the rest, until their family is switched by hand.
    private var unrestored: Set<URL> = []
    /// Off while launching, until the fonts of the last run are restored.
    private var remembersActivation = false
    private(set) var systemFamilies: [LibraryFamily] = [] { didSet { dataRevision &+= 1 } }
    private(set) var systemFontCount = 0
    private(set) var systemRevision = 0
    private var systemEntriesByID: [String: LibraryFamily.Entry] = [:]
    private var systemSnapshot: [SystemFont]?
    private var systemFontsByName: [String: SystemFont] = [:]
    private var systemRefreshGeneration = 0
    private(set) var fileCount = 0
    /// A backup is being written or restored.
    private(set) var backupBusy = false
    /// How the last backup or restore ended.
    private(set) var backupNote: String?
    private(set) var unreadableItems = 0
    private(set) var libraryError: String?
    private(set) var tagsByFamily: [String: Set<String>] = [:] { didSet { dataRevision &+= 1 } }
    /// Automatic typeface groups by family name, filled in the background after loading.
    private(set) var automaticCategories: [String: FontCategory] = [:] { didSet { dataRevision &+= 1 } }
    /// Families whose automatic group follows a correction the user made to another family.
    private(set) var learnedFrom: [String: String] = [:]
    private var analyses: [String: FontClassifier.Analysis] = [:]
    /// Foundry by family name; families that name none are missing.
    private(set) var foundries: [String: String] = [:] { didSet { dataRevision &+= 1 } }
    private(set) var categoryOverrides: [String: FontCategory] = [:] { didSet { dataRevision &+= 1 } }
    private var classifying: Set<String> = []
    private(set) var libraryRevision = 0
    var tagError: String?
    private(set) var activeFiles: Set<URL> = []
    @ObservationIgnored private var activationRead: Task<Void, Never>?
    @ObservationIgnored private var waitingRead: Task<Void, Never>?
    @ObservationIgnored private var fontsChange: Task<Void, Never>?
    @ObservationIgnored private var fontsChangedSystem = false
    /// Fonts other apps asked for and Glyfontix activated, newest first.
    private(set) var autoActivated: [FontAutoActivation.Event] = []
    private static let rememberedKey = "ActiveLibraryFiles"
    static let restoreKey = "RestoreActiveFonts"
    static let autoActivationKey = "AutoActivation"
    private(set) var activating: Set<String> = []
    var activationError: String?
    private var recordsByFace: [String: [FontRecord]] = [:]
    private var duplicateNames: Set<String> = []
    private(set) var preferredCopies = UserDefaults.standard.dictionary(forKey: "PreferredFontCopies") as? [String: String] ?? [:]
    private var excludedCopyIDs: Set<String> = []
    private(set) var watchedFolders = UserDefaults.standard.data(forKey: "WatchedFontFolders")
        .flatMap { try? JSONDecoder().decode([WatchedFontFolder].self, from: $0) } ?? []
    private(set) var watchIssues: [UUID: [ImportIssue]] = [:]
    private(set) var watchError: String?
    private(set) var scanningFolders = false
    private var watchEvents: FontFolderEvents?
    private var watchRecovery: Task<Void, Never>?
    private var watchSchedule: Task<Void, Never>?
    private var dirtyWatchIDs: Set<UUID> = []


    init(library: FontLibrary = FontLibrary(root: URL.applicationSupportDirectory.appending(path: "Glyfontix", directoryHint: .isDirectory))) {
        self.library = library
        if let url = Bundle.main.url(forResource: "LatinLanguages", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let catalog = try? JSONDecoder().decode([LatinLanguage].self, from: data) {
            languages = catalog.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
        } else {
            languages = []
        }
    }

    func load() async {
        guard !startedLoading else { return }
        startedLoading = true
        // Until the remembered fonts are restored, the list on disk is what the last run left: nothing may overwrite it.
        remembersActivation = false
        await refresh()
        do { tagsByFamily = try await library.tags() }
        catch { tagError = error.localizedDescription }
        do { categoryOverrides = try await library.categoryOverrides() }
        catch { tagError = error.localizedDescription }
        // Classification may have finished before the corrections arrived; learn from them now.
        decideCategories()
        await restoreActiveFonts()
        remembersActivation = true
        await refreshActivation()
        FontAutoActivation.answered = { [weak self] events in
            guard let self else { return }
            autoActivated = Array((events + autoActivated).prefix(20))
            Task { await self.refreshActivation() }
            ActivationNotifications.automatic(events)
        }
        setAutoActivation(UserDefaults.standard.bool(forKey: Self.autoActivationKey))
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.releaseOnQuit() }
        }
        busy = false
        wakeIdleWaiters()
        openPending()
        startWatchingFolders()
        // A project holding macOS fonts needs their list, or they would show as missing.
        if ProjectFontFolders.shared.all.contains(where: { $0.entries.contains { $0.hasPrefix("system|") } }) {
            Task { await refreshSystem() }
        }
    }

    /// Finds a dragged style in the library or among the active macOS fonts.
    func lookup(entryID: String) -> (family: LibraryFamily, entry: LibraryFamily.Entry)? {
        if let entry = entriesByID[entryID], let family = familiesByName[entry.face.family] { return (family, entry) }
        if let entry = systemEntriesByID[entryID],
           let family = systemFamilies.first(where: { $0.name == entry.face.family }) { return (family, entry) }
        return nil
    }

    func projectFamilies(_ project: ProjectFontFolder) -> [LibraryFamily] {
        kept(FamilyResults.Query(project: project.entries)) {
            Self.group(project.entries.compactMap { entriesByID[$0] ?? systemEntriesByID[$0] })
        }
    }

    /// What the filters let through of a project's own styles, from the library and from macOS.
    func families(in project: ProjectFontFolder, matching name: String, tag: String?, categories: Set<FontCategory>, foundry: String?,
                  glyphMatches: GlyphMatches?, shape: ShapeFilter?, activation: Set<ActivationFilter>) -> [LibraryFamily] {
        // System is what tells this result from the project as a whole when no filter is on.
        let query = FamilyResults.Query(terms: Self.terms(name), tag: tag, categories: categories, foundry: foundry, glyphs: glyphMatches,
                                        shape: shape, activation: activation, system: true, project: project.entries)
        return kept(query) {
            let entries = [false, true].flatMap { system in
                families(matching: name, tag: tag, categories: categories, foundry: foundry, glyphMatches: glyphMatches, shape: shape,
                         activation: activation, system: system)
            }.flatMap(\.entries).filter { project.entries.contains($0.id) }
            return Dictionary(grouping: entries, by: \.face.family).map { LibraryFamily(name: $0.key, entries: $0.value) }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    /// The result kept for a query, or a new one. Reading the revision also redraws the caller when the data change.
    private func kept(_ query: FamilyResults.Query, make: () -> [LibraryFamily]) -> [LibraryFamily] {
        let revision = dataRevision
        if let known = results.value(query, revision: revision) { return known }
        let made = make()
        results.keep(made, for: query)
        return made
    }

    private static func terms(_ name: String) -> [String] { name.searchKey.split(whereSeparator: \.isWhitespace).map(String.init) }

    /// The id a project keeps for a style: the library's own when the style shown under "Active in macOS"
    /// is one of its files, so that it stays in the project after deactivation. Nil for an unknown id.
    func projectEntryID(_ id: String) -> String? {
        guard let entry = lookup(entryID: id)?.entry else { return nil }
        guard let file = entry.systemSource?.file.map(FontActivation.normalized), libraryFiles.contains(file) else { return id }
        return entriesByID.values.first {
            $0.face.postScriptName == entry.face.postScriptName && $0.file.map(normalizedManagedPath) == file
        }?.id ?? id
    }

    /// The family's typeface group: the user's choice, else the automatic guess (nil until it is ready).
    func category(of family: String) -> FontCategory? {
        categoryOverrides[family] ?? automaticCategories[family]
    }

    func isCategorySetByHand(_ family: String) -> Bool { categoryOverrides[family] != nil }

    func setCategory(_ category: FontCategory?, for family: String) async {
        do { categoryOverrides = try await library.setCategory(category, for: family) }
        catch { tagError = error.localizedDescription }
        decideCategories()
    }

    /// Re-judges every analysed family with the user's corrections as examples. Cheap: no font is opened.
    private func decideCategories() {
        let examples = categoryOverrides.compactMap { family, category in
            analyses[family]?.measurements.map { FontClassifier.Example(family: family, measurements: $0, category: category) }
        }
        var categories: [String: FontCategory] = [:]
        var sources: [String: String] = [:]
        for (family, analysis) in analyses {
            let decision = FontClassifier.decide(analysis, familyName: family, examples: examples)
            categories[family] = decision.category
            sources[family] = decision.learnedFrom
        }
        automaticCategories = categories
        learnedFrom = sources
    }

    /// Classifies families not seen yet, off the main thread. About a millisecond per family.
    private func classify(_ families: [LibraryFamily]) {
        let pending = families.compactMap { family -> (String, FontSearchEntry)? in
            guard analyses[family.name] == nil, !classifying.contains(family.name),
                  let entry = family.entries.first else { return nil }
            return (family.name, entry.searchEntry)
        }
        // Fonts from Adobe Fonts often carry no maker name; their distributor is the next best folder.
        let adobeFonts = Set(families.filter { $0.entries.first?.systemSource?.origin == "Adobe Fonts" }.map(\.name))
        guard !pending.isEmpty else { return }
        classifying.formUnion(pending.map(\.0))
        Task {
            let (result, makers) = await Task.detached(priority: .utility) {
                var analyses: [String: FontClassifier.Analysis] = [:]
                var makers: [String: String] = [:]
                for (name, entry) in pending {
                    let font = FontSearch.font(for: entry, size: 100)
                    analyses[name] = font.map { FontClassifier.analyze($0, familyName: name) } ?? FontClassifier.Analysis(settled: .other)
                    if let maker = font.flatMap(Foundry.name(of:)) ?? (adobeFonts.contains(name) ? "Adobe Fonts" : nil) { makers[name] = maker }
                }
                return (analyses, makers)
            }.value
            analyses.merge(result) { $1 }
            foundries.merge(makers) { $1 }
            classifying.subtract(result.keys)
            decideCategories()
        }
    }

    // MARK: Pairing

    /// Pairing profiles by family name, measured when the pairing workspace first opens.
    private(set) var pairProfiles: [String: PairProfile] = [:] { didSet { dataRevision &+= 1 } }
    private(set) var profilingPairs = false
    private(set) var pairing = PairingEngine.stored()

    /// Library and active macOS families; a family in both keeps its library files.
    var pairingFamilies: [LibraryFamily] {
        var seen = Set<String>()
        return (families + systemFamilies).filter { seen.insert($0.name).inserted }
    }

    func pairingFamily(named name: String) -> LibraryFamily? {
        families.first { $0.name == name } ?? systemFamilies.first { $0.name == name }
    }

    /// Measures every family not profiled yet, off the main thread: about a second for 300 families.
    func preparePairing() async {
        if systemRevision == 0 { await refreshSystem() }
        let pending = pairingFamilies.filter { pairProfiles[$0.name] == nil }
        guard !pending.isEmpty, !profilingPairs else { return }
        profilingPairs = true
        let store = profileStore
        let keep = Set(pairingFamilies.map(\.name))
        let jobs = pending.map { family in
            (family.name, family.entries.map { ($0.id, $0.searchEntry, $0.file ?? $0.systemSource?.file) }, analyses[family.name])
        }
        let made = await Task.detached(priority: .userInitiated) {
            // Profiles measured in an earlier run are read back while the family's files are unchanged.
            var stored = ProfileStore.load(store)
            var changed = false
            let profiles = jobs.compactMap { name, entries, known -> PairProfile? in
                let fingerprint = ProfileStore.fingerprint(entries.map { ($0.0, $0.2) })
                if let saved = stored[name], saved.fingerprint == fingerprint { return saved.profile }
                let fonts = entries.compactMap { id, entry, _ in FontSearch.font(for: entry, size: 100).map { (id, $0) } }
                guard !fonts.isEmpty else { return nil }
                let faces = fonts.map { FaceMetrics.read($0.1, id: $0.0) }
                let regular = FaceMetrics.regular(of: faces)?.id ?? faces[0].id
                guard let font = fonts.first(where: { $0.0 == regular })?.1 else { return nil }
                let analysis = known ?? FontClassifier.analyze(font, familyName: name)
                let category = FontClassifier.decide(analysis, familyName: name, examples: []).category
                // A family the rules settled by name or declared class was never measured; its shape still is here.
                let measurements = analysis.measurements ?? FontClassifier.measure(font)
                let profile = PairProfile.make(family: name, category: category, measurements: measurements, font: font, faces: faces)
                stored[name] = ProfileStore.Saved(fingerprint: fingerprint, profile: profile)
                changed = true
                return profile
            }
            // Families gone from the library and from macOS are dropped, so the file does not grow forever.
            let before = stored.count
            stored = stored.filter { keep.contains($0.key) }
            if changed || stored.count != before { ProfileStore.save(stored, to: store) }
            return profiles
        }.value
        pairProfiles.merge(made.lazy.map { ($0.family, $0) }) { _, measured in measured }
        profilingPairs = false
    }

    /// Where measured profiles are kept between runs.
    private var profileStore: URL {
        URL.applicationSupportDirectory.appending(path: "Glyfontix/\(ProfileStore.fileName)", directoryHint: .notDirectory)
    }

    /// Partners for a family, best first. The user's own groups replace the measured ones.
    /// Worked out off the main thread, as every measured family is scored. Nil when the caller was cancelled.
    func pairSuggestions(for family: String, role: PairRole, sample: String) async -> [PairSuggestion]? {
        guard let anchor = pairProfiles[family] else { return [] }
        let profiles = pairProfiles, engine = pairing
        let chosen = categoryOverrides, automatic = automaticCategories
        let work = Task.detached(priority: .userInitiated) {
            func grouped(_ profile: PairProfile) -> PairProfile {
                guard let category = chosen[profile.family] ?? automatic[profile.family] else { return profile }
                var profile = profile
                profile.category = category
                return profile
            }
            return engine.suggestions(for: grouped(anchor), role: role, among: profiles.values.map(grouped), sample: sample)
        }
        let found = await withTaskCancellationHandler { await work.value } onCancel: { work.cancel() }
        return Task.isCancelled ? nil : found
    }

    /// The span of each shape axis over a source's families, for the filter's sliders. Nil until every family is measured.
    func shapeDomains(system: Bool) -> [ShapeFilter.Axis: ClosedRange<Double>]? {
        let key = CacheKey(system: system, profiles: pairProfiles.count, revision: system ? systemRevision : libraryRevision)
        if let cached = domainCache[system], cached.key == key { return cached.domains }
        let pool = system ? systemFamilies : families
        let profiles = pool.compactMap { pairProfiles[$0.name] }
        // Still measuring: the sliders wait rather than jump as profiles arrive.
        if profilingPairs && profiles.count < pool.count { return nil }
        var domains: [ShapeFilter.Axis: ClosedRange<Double>] = [:]
        for axis in ShapeFilter.Axis.allCases {
            let values = profiles.compactMap { axis.value(of: $0) }.filter(\.isFinite).sorted()
            if values.count >= 24 {
                // The 3rd to 97th percentile: a few symbol or display faces would otherwise stretch the
                // slider so far that the whole text range sat in a corner of it.
                let low = values[Int(Double(values.count - 1) * 0.03)]
                let high = values[Int(Double(values.count - 1) * 0.97)]
                domains[axis] = high > low ? low...high : axis.reference
            } else {
                // Too few to measure a spread: where text faces usually fall, widened to take in these ones.
                let reference = axis.reference
                domains[axis] = min(reference.lowerBound, values.first ?? reference.lowerBound)...max(reference.upperBound, values.last ?? reference.upperBound)
            }
        }
        domainCache[system] = (key, domains)
        return domains
    }

    /// What the shape results were computed from; any change measures or sorts again.
    private struct CacheKey: Hashable {
        var system: Bool
        var profiles: Int
        var revision: Int
        var family = ""
        var categories = 0
    }
    @ObservationIgnored private var domainCache: [Bool: (key: CacheKey, domains: [ShapeFilter.Axis: ClosedRange<Double>])] = [:]
    @ObservationIgnored private var similarCache: [CacheKey: [(name: String, distance: Double)]] = [:]

    /// Families that look most like `family`, closest first, from the library or from macOS.
    /// Nil until both are measured: `preparePairing()` fills the profiles.
    func similarFamilies(to family: String, system: Bool, limit: Int = 40) -> [(name: String, distance: Double)]? {
        func profile(_ name: String) -> PairProfile? {
            guard var profile = pairProfiles[name] else { return nil }
            if let category = category(of: name) { profile.category = category }
            return profile
        }
        guard let anchor = profile(family) else { return nil }
        let pool = system ? systemFamilies : families
        let key = CacheKey(system: system, profiles: pairProfiles.count, revision: system ? systemRevision : libraryRevision,
                           family: family, categories: categoryOverrides.hashValue ^ automaticCategories.hashValue)
        if let cached = similarCache[key] { return Array(cached.prefix(limit)) }
        let byHand = isCategorySetByHand(family)
        let found = pool.lazy.filter { $0.name != family }
            .compactMap { candidate in profile(candidate.name).flatMap { other in
                anchor.canStandIn(for: other) ? (name: candidate.name, distance: anchor.shapeDistance(to: other)) : nil
            } }
            // A group the user set by hand is a statement about the face: its own group comes first.
            .sorted { first, second in
                if byHand {
                    let a = category(of: first.name) == anchor.category, b = category(of: second.name) == anchor.category
                    if a != b { return a }
                }
                return first.distance < second.distance
            }
            .prefix(limit)
            .map { $0 }
        // One list kept: the family on show. Opening another replaces it.
        similarCache = [key: found]
        return found
    }

    /// 👍 or 👎 for a pair; nil takes the rating back (the weights keep what they learned).
    /// A pair the user put together, scored like a suggestion. Out of the engine's limits it still shows,
    /// with no score (NaN) and no reasons.
    func pairEvaluation(heading: String, text: String, sample: String) -> PairSuggestion? {
        func profile(_ name: String) -> PairProfile? {
            guard var profile = pairProfiles[name] else { return nil }
            if let category = category(of: name) { profile.category = category }
            return profile
        }
        guard let first = profile(heading), let second = profile(text) else { return nil }
        return pairing.evaluate(heading: first, text: second, among: Array(pairProfiles.values), sample: sample)
            ?? PairSuggestion(heading: heading, text: text, score: .nan, features: [], reasons: [])
    }

    func rate(_ suggestion: PairSuggestion, liked: Bool?) {
        if let liked { pairing.learn(suggestion, liked: liked) } else { pairing.ratings[suggestion.id] = nil }
        pairing.store()
    }

    func forgetPairingRatings() {
        pairing.reset()
        pairing.store()
    }

    var tags: [String] {
        Set(tagsByFamily.values.flatMap { $0 }).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    func setTag(_ input: String, on family: String, assigned: Bool) async -> Bool {
        let label = input.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
        guard !label.isEmpty else { return false }
        let tag = tags.first { $0.compare(label, options: .caseInsensitive) == .orderedSame } ?? label
        do {
            tagsByFamily = try await library.setTag(tag, on: family, assigned: assigned)
            return true
        } catch {
            tagError = error.localizedDescription
            return false
        }
    }

    /// `nil` when the family has no library files (system fonts). Always measured on the whole family,
    /// never on the styles a search happens to show.
    func activation(of family: LibraryFamily) -> ActivationState? {
        activationIndex.state(of: family.name)
    }

    /// Reads from macOS which fonts are active, off the main thread, and returns once the state is up to date.
    /// One read runs at a time and at most one waits. A change made before the call is always seen: a read already
    /// running may have missed it, so the call then waits for the next one.
    func refreshActivation() async {
        if let waitingRead { return await waitingRead.value }
        let before = activationRead
        let read = Task {
            await before?.value
            activationRead = waitingRead
            waitingRead = nil
            let visible = await Task.detached(priority: .userInitiated) { FontActivation.activeFiles() }.value
            apply(visible)
            if waitingRead == nil { activationRead = nil }
        }
        waitingRead = read
        await read.value
    }

    private func apply(_ visible: Set<URL>) {
        if visible != activeFiles {
            activeFiles = visible
            updateActivationIndex()
        }
        rememberActive()
    }

    /// macOS or another app may have changed the fonts. It reports every file on its own, so a burst is read once.
    func fontsChanged(system: Bool) {
        fontsChangedSystem = fontsChangedSystem || system
        guard fontsChange == nil else { return }
        fontsChange = Task {
            try? await Task.sleep(for: .milliseconds(150))
            let system = fontsChangedSystem
            fontsChange = nil
            fontsChangedSystem = false
            await refreshActivation()
            if system { await refreshSystem() }
        }
    }

    /// Remembers which library files are on, to bring them back after a restart or logout.
    private func rememberActive() {
        guard remembersActivation else { return }
        guard !libraryFiles.isEmpty else { return }
        let wanted = activeFiles.intersection(libraryFiles).union(unrestored.intersection(libraryFiles)).map(\.path).sorted()
        let defaults = UserDefaults.standard
        if defaults.stringArray(forKey: Self.rememberedKey) != wanted { defaults.set(wanted, forKey: Self.rememberedKey) }
    }

    private func updateActivationIndex() {
        var index = activationIndex
        index.update(active: activeFiles, excludedCopies: excludedCopyIDs)
        activationIndex = index
    }

    /// Library files that are active in macOS.
    var activeLibraryFiles: [URL] {
        Array(activeFiles.intersection(libraryFiles))
    }

    /// Activates again the library fonts that were on when Glyfontix last ran, if the setting asks for it.
    private func restoreActiveFonts() async {
        let defaults = UserDefaults.standard
        // A crash skips the release on quit, so fonts promised "only while Glyfontix runs" may still be on.
        // Release them now, then forget the list: the restore below brings back what should be on, in today's scope.
        await Task.detached(priority: .utility) {
            FontActivation.serialized {
                let leftovers = FontActivation.whileRunningFiles
                guard !leftovers.isEmpty else { return }
                let active = FontActivation.activeFiles()
                for file in leftovers where active.contains(FontActivation.normalized(file)) { try? FontActivation.unregister(file) }
                UserDefaults.standard.removeObject(forKey: FontActivation.whileRunningKey)
            }
        }.value
        guard defaults.object(forKey: Self.restoreKey) as? Bool ?? true,
              let paths = defaults.stringArray(forKey: Self.rememberedKey), !paths.isEmpty else { return }
        let files = paths.map { URL(fileURLWithPath: $0) }.filter { libraryFiles.contains(FontActivation.normalized($0)) }
        // Family by family: a conflict in one family must not keep all the others off.
        var familyOf: [URL: String] = [:]
        for family in families { for file in family.entries.compactMap(\.file) { familyOf[FontActivation.normalized(file)] = family.name } }
        let groups = Dictionary(grouping: files) { familyOf[FontActivation.normalized($0)] ?? "" }.values.map(Array.init)
        let failures = await Task.detached(priority: .utility) { () -> [RestoreFailure] in
            var failures: [RestoreFailure] = []
            for group in groups {
                do { try FontActivation.setActive(group, active: true) }
                catch { failures.append(RestoreFailure(files: group, message: error.localizedDescription)) }
            }
            return failures
        }.value
        unrestored = Set(failures.flatMap(\.files).map(FontActivation.normalized))
        if let first = failures.first {
            activationError = String(localized: "Po spuštění se nepodařilo znovu aktivovat: \(Plural.families(failures.count)).", comment: "Error after launch when some remembered fonts could not be activated again. %@ is a counted number of families")
                + "\n" + first.message
        }
        await refreshActivation()
    }

    private struct RestoreFailure: Sendable {
        let files: [URL]
        let message: String
    }

    /// Fonts switched on with the "while Glyfontix runs" scope are released on quit, by the scope they were
    /// registered with, not the one set now. The remembered list keeps them, so they can come back next time.
    private func releaseOnQuit() {
        // Read macOS now, not the cached list: another app may have had a font activated a moment ago.
        FontActivation.serialized {
            let active = FontActivation.activeFiles()
            // A change made just before quitting may still wait for its read; the remembered list must hold it.
            if (activationRead != nil || waitingRead != nil), !active.isEmpty { activeFiles = active; rememberActive() }
            for file in FontActivation.whileRunningFiles where active.contains(FontActivation.normalized(file)) {
                try? FontActivation.unregister(file)
            }
            UserDefaults.standard.removeObject(forKey: FontActivation.whileRunningKey)
        }
    }

    func deactivateAll() async {
        let files = activeLibraryFiles
        unrestored = []
        guard !files.isEmpty else { return }
        do { try await Task.detached(priority: .userInitiated) { try FontActivation.setActive(files, active: false) }.value }
        catch { activationError = error.localizedDescription }
        await refreshActivation()
    }

    func setAutoActivation(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: Self.autoActivationKey)
        FontAutoActivation.update(families)
        FontAutoActivation.setEnabled(enabled)
    }

    // MARK: Library maintenance

    var libraryLocation: URL { library.location }

    func registeredExternalCopies() async -> [String: [SystemFont]] {
        let names = Set(recordsByFace.keys)
        guard !names.isEmpty else { return [:] }
        let external = activeFiles.subtracting(libraryFiles)
        return await fontSearch.registeredCopies(in: external, matching: names)
    }

    func fontConflicts(registered: [String: [SystemFont]]) -> [FontConflict] {
        let names = duplicateNames.union(registered.keys).union(systemFontsByName.keys)
        return names.compactMap { name in
            guard let records = recordsByFace[name] else { return nil }
            let resolved = systemFontsByName[name]
            let externalRecords = registered[name] ?? []
            let activePath = resolved?.file.map(FontActivation.normalized)
            if records.count == 1, externalRecords.isEmpty, let path = activePath,
               path == normalizedManagedPath(library.fileURL(for: records[0])) { return nil }
            let managed = records.map { record in
                let file = library.fileURL(for: record)
                return FontConflict.Copy(postScriptName: name, record: record, file: file, system: nil,
                                         isResolved: activePath == normalizedManagedPath(file))
            }
            var external = externalRecords.filter { $0.file.map(FontActivation.normalized) != activePath }
            if let resolved, !managed.contains(where: \.isResolved) { external.insert(resolved, at: 0) }
            let copies = external.map { copy in
                FontConflict.Copy(postScriptName: name, record: nil, file: copy.file, system: copy,
                                  isResolved: copy == resolved)
            } + managed
            return copies.count > 1 ? FontConflict(id: name, copies: copies) : nil
        }.sorted { $0.id.localizedStandardCompare($1.id) == .orderedAscending }
    }

    private func updateCopyPreferences() {
        let chosen = preferredCopies.filter { name, id in recordsByFace[name]?.contains { $0.id == id } == true }
        excludedCopyIDs = Set(chosen.flatMap { name, id in
            (recordsByFace[name] ?? []).filter { $0.id != id }.map(\.id)
        })
        updateActivationIndex()
        FontAutoActivation.update(families.compactMap { family in
            let entries = family.entries.filter { !($0.file.map(isExcludedCopy) ?? false) }
            return entries.isEmpty ? nil : LibraryFamily(name: family.name, entries: entries)
        })
    }

    private func normalizedManagedPath(_ url: URL) -> URL {
        normalizedLibraryPaths[url] ?? FontActivation.normalized(url)
    }

    private func isExcludedCopy(_ url: URL) -> Bool {
        excludedCopyIDs.contains(ActivationIndex.copy(of: url))
    }

    func preferCopy(_ record: FontRecord, activate: Bool) async throws {
        guard !busy, record.faces.contains(where: { recordsByFace[$0.postScriptName]?.contains { $0.id == record.id } == true }) else {
            throw CocoaError(.fileNoSuchFile)
        }
        let alternatives = Set(record.faces.flatMap { recordsByFace[$0.postScriptName] ?? [] }.map(library.fileURL(for:)))
        busy = true
        defer { busy = false; wakeIdleWaiters(); openPending() }
        if activate {
            let file = library.fileURL(for: record)
            do {
                try await Task.detached(priority: .userInitiated) {
                    try FontActivation.replaceCopies(with: file, managedConflicts: Array(alternatives))
                }.value
                unrestored.subtract(alternatives.map(FontActivation.normalized))
            } catch {
                await refreshActivation()
                await refreshSystem()
                throw error
            }
        }
        // Choosing a file backs every face in that file. Drop older preferences attached to files
        // this choice excludes, so an excluded file cannot suppress a third alternative.
        let displaced = Set(record.faces.compactMap { preferredCopies[$0.postScriptName] }).subtracting([record.id])
        preferredCopies = preferredCopies.filter { !displaced.contains($0.value) }
        for face in record.faces { preferredCopies[face.postScriptName] = record.id }
        UserDefaults.standard.set(preferredCopies, forKey: "PreferredFontCopies")
        updateCopyPreferences()
        await refreshActivation()
        if activate { await refreshSystem() }
    }

    func clearCopyPreference(_ record: FontRecord) {
        preferredCopies = preferredCopies.filter { $0.value != record.id }
        UserDefaults.standard.set(preferredCopies, forKey: "PreferredFontCopies")
        updateCopyPreferences()
    }

    func deactivateCopy(_ record: FontRecord) async throws {
        guard !busy else { return }
        busy = true
        defer { busy = false; wakeIdleWaiters(); openPending() }
        let file = library.fileURL(for: record)
        try await Task.detached(priority: .userInitiated) { try FontActivation.setActive([file], active: false) }.value
        unrestored.remove(FontActivation.normalized(file))
        await refreshActivation()
        await refreshSystem()
    }

    func managedRecord(for entry: LibraryFamily.Entry) -> FontRecord? {
        guard let file = entry.file else { return nil }
        return recordsByFace[entry.face.postScriptName]?.first { library.fileURL(for: $0) == file }
    }

    struct RemovedFonts {
        let files: [FontLibrary.RemovedCopy]
        let preferences: [String: String]
        let unrestored: Set<URL>
    }

    func trashCopy(_ record: FontRecord, deactivating: Bool = false) async throws {
        _ = try await trashCopies([record], deactivating: deactivating)
    }

    func trashCopies(_ records: [FontRecord], deactivating: Bool = true) async throws -> RemovedFonts {
        try beginRemovalChange()
        defer { busy = false; wakeIdleWaiters(); openPending() }
        let paths = Set(records.map { normalizedManagedPath(library.fileURL(for: $0)) })
        let ids = Set(records.map(\.id))
        let preferences = preferredCopies.filter { ids.contains($0.value) }
        let previousUnrestored = unrestored.intersection(paths)
        let removed: [FontLibrary.RemovedCopy]
        do { removed = try await library.trashCopies(records, deactivating: deactivating) }
        catch {
            await refresh()
            await refreshSystem()
            throw error
        }
        unrestored.subtract(paths)
        preferredCopies = preferredCopies.filter { !ids.contains($0.value) }
        UserDefaults.standard.set(preferredCopies, forKey: "PreferredFontCopies")
        await refresh()
        await refreshSystem()
        return RemovedFonts(files: removed, preferences: preferences, unrestored: previousUnrestored)
    }

    func restoreCopies(_ removal: RemovedFonts) async throws -> [String] {
        try beginRemovalChange()
        defer { busy = false; wakeIdleWaiters(); openPending() }
        let issues: [String]
        do { issues = try await library.restoreCopies(removal.files) }
        catch {
            await refresh()
            await refreshSystem()
            throw error
        }
        preferredCopies.merge(removal.preferences) { current, _ in current }
        unrestored.formUnion(removal.unrestored)
        UserDefaults.standard.set(preferredCopies, forKey: "PreferredFontCopies")
        await refresh()
        await refreshSystem()
        return issues
    }

    private func beginRemovalChange() throws {
        guard !busy else {
            throw FontActivation.Failure.coreText(String(localized: "Knihovna je právě zaneprázdněná. Zkuste to za chvíli.", comment: "Error when a removal is started while the library is busy importing or changing fonts"))
        }
        busy = true
    }

    private func bulkFiles(_ families: [LibraryFamily], active: Bool, exact: Bool = false) -> Set<URL> {
        let files = Set(families.flatMap { family in
            (exact ? family : (familiesByName[family.name] ?? family)).entries.compactMap(\.file)
        })
        // A still-active alternative stays visible and can always be switched off.
        return active ? Set(files.filter { !isExcludedCopy($0) }) : files
    }

    func chooseWatchedFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.prompt = String(localized: "Sledovat složku", comment: "Button of the open panel choosing a folder to watch for new fonts")
        panel.begin { [weak self, weak panel] result in
            guard result == .OK, let url = panel?.url else { return }
            self?.confirmWatchedFolder(url)
        }
    }

    /// A folder holding many fonts would fill every app's font menu: ask before switching them all on.
    private func confirmWatchedFolder(_ url: URL) {
        Task {
            // A folder on a slow or network disk takes a while to walk through.
            let count = await Task.detached(priority: .userInitiated) { Self.fontFileCount(in: url, upTo: 1000) }.value
            guard count > Self.manyFonts else { addWatchedFolder(url); return }
            askToActivate(count, in: url)
        }
    }

    private func askToActivate(_ count: Int, in url: URL) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Aktivovat všechna písma ze složky?", comment: "Title of the question asked when a watched folder holds many fonts")
        alert.informativeText = String(localized: "Souborů s písmy ve složce: \(count). Aktivovaná písma se objeví v nabídkách všech programů.", comment: "Text of the question asked when a watched folder holds many fonts. %lld is the number of font files")
        alert.addButton(withTitle: String(localized: "Sledovat a aktivovat", comment: "Button: watch the folder and switch its fonts on"))
        alert.addButton(withTitle: String(localized: "Jen sledovat", comment: "Button: watch the folder without switching its fonts on"))
        alert.addButton(withTitle: String(localized: "Zrušit", comment: "Cancel button"))
        switch alert.runModal() {
        case .alertFirstButtonReturn: addWatchedFolder(url)
        case .alertSecondButtonReturn: addWatchedFolder(url, activates: false)
        default: break
        }
    }

    private static let manyFonts = 30

    nonisolated private static func fontFileCount(in folder: URL, upTo limit: Int) -> Int {
        let children = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles, .skipsPackageDescendants])
        var count = 0
        while count < limit, let child = children?.nextObject() as? URL {
            if FontFormat(rawValue: child.pathExtension.lowercased()) != nil { count += 1 }
        }
        return count
    }

    func setWatchedFolder(_ id: UUID, activates: Bool? = nil, keepsVersions: Bool? = nil) async {
        guard let index = watchedFolders.firstIndex(where: { $0.id == id }) else { return }
        let switchedOn = activates == true && !watchedFolders[index].activates
        if let activates { watchedFolders[index].activates = activates }
        if let keepsVersions { watchedFolders[index].keepsVersions = keepsVersions }
        storeWatchedFolders()
        guard switchedOn else { return }
        do { try await library.forgetWatched(id) }
        catch { watchError = error.localizedDescription }
        dirtyWatchIDs.insert(id)
        await runWatchedScan()
    }

    func addWatchedFolder(_ url: URL, activates: Bool = true) {
        let folder = FontActivation.normalized(url)
        let path = folder.path
        let libraryRoot = FontActivation.normalized(libraryLocation.deletingLastPathComponent()).path
        guard path != libraryRoot, !path.hasPrefix(libraryRoot + "/"),
              !libraryRoot.hasPrefix(path == "/" ? "/" : path + "/") else {
            watchError = String(localized: "Vyberte složku mimo spravovanou knihovnu.", comment: "Error when the user picks the library's own folder as a watched folder")
            return
        }
        guard !watchedFolders.contains(where: { $0.url.path == path }) else { return }
        let watched = WatchedFontFolder(url: folder, activates: activates)
        watchedFolders.append(watched)
        storeWatchedFolders()
        startWatchingFolders(initial: [watched.id])
    }

    func removeWatchedFolder(_ id: UUID) {
        watchedFolders.removeAll { $0.id == id }
        watchIssues[id] = nil
        dirtyWatchIDs.remove(id)
        storeWatchedFolders()
        startWatchingFolders(initial: [])
    }

    private func storeWatchedFolders() {
        guard let data = try? JSONEncoder().encode(watchedFolders) else { return }
        UserDefaults.standard.set(data, forKey: "WatchedFontFolders")
    }

    private func startWatchingFolders(initial: Set<UUID>? = nil) {
        // Start the replacement stream before dropping the old one; reconcile during startup too.
        watchEvents = FontFolderEvents(watchedFolders) { [weak self] affected, restart in
            Task { @MainActor in
                guard let self else { return }
                if restart { self.startWatchingFolders(initial: affected) }
                else { self.queueWatchedScan(affected) }
            }
        }
        watchRecovery?.cancel()
        watchRecovery = nil
        guard !watchedFolders.isEmpty else { return }
        let delay: Duration = watchEvents == nil ? .seconds(30) : .seconds(300)
        watchRecovery = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: delay) }
                catch { return }
                guard let self else { return }
                await self.scanWatchedFolders()
            }
        }
        queueWatchedScan(initial ?? Set(watchedFolders.map(\.id)))
    }

    private func queueWatchedScan(_ ids: Set<UUID> = []) {
        dirtyWatchIDs.formUnion(ids)
        guard !busy, !scanningFolders, !dirtyWatchIDs.isEmpty, watchSchedule == nil else { return }
        watchSchedule = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(200)) }
            catch { return }
            guard let self else { return }
            self.watchSchedule = nil
            await self.runWatchedScan()
        }
    }

    func scanWatchedFolders() async {
        dirtyWatchIDs.formUnion(watchedFolders.map(\.id))
        await runWatchedScan()
    }

    private func runWatchedScan() async {
        guard !busy, !scanningFolders else { return }
        let folders = watchedFolders
        let requested = dirtyWatchIDs.intersection(folders.map(\.id))
        dirtyWatchIDs.removeAll(keepingCapacity: true)
        guard !requested.isEmpty else { return }
        scanningFolders = true
        defer { scanningFolders = false; queueWatchedScan() }
        do {
            // A scan already in progress finishes its imports even if monitoring is stopped.
            let result = try await Task.detached(priority: .utility) { [library] in
                try await library.scanWatchedFolders(folders, only: requested)
            }.value
            for folder in watchedFolders where requested.contains(folder.id) {
                watchIssues[folder.id] = result.issues[folder.id]
            }
            watchError = nil
            if result.libraryChanged { await refresh() }
            await applyWatched(result)
        } catch {
            watchError = error.localizedDescription
            await refresh()
        }
    }

    /// Switches on what arrived, lets a new version take the place of the old one and switches off what was deleted.
    private func applyWatched(_ result: FontLibrary.WatchResult) async {
        var replaced: [FontRecord] = []
        var failure: String?
        // Read once for the whole batch and kept up to date with what it switches.
        var active = result.changes.isEmpty ? [] : await Task.detached(priority: .userInitiated) { FontActivation.activeFiles() }.value
        for change in result.changes {
            guard let folder = watchedFolders.first(where: { $0.id == change.folder }) else { continue }
            let file = library.fileURL(for: change.record)
            let old = change.previous.map(library.fileURL(for:))
            let wasActive = old.contains { active.contains(FontActivation.normalized($0)) }
            if folder.activates || (wasActive && !folder.keepsVersions) {
                do { try await Task.detached(priority: .userInitiated) { try FontActivation.replaceCopies(with: file, managedConflicts: old) }.value }
                catch {
                    // The old version stays in use when the new one cannot be switched on.
                    failure = failure ?? error.localizedDescription
                    continue
                }
                unrestored.subtract(old.map(FontActivation.normalized))
                active.subtract(old.map(FontActivation.normalized))
                active.insert(FontActivation.normalized(file))
            }
            guard !folder.keepsVersions else { continue }
            for record in change.previous {
                do {
                    if try await library.release(change.path, from: record) {
                        replaced.append(record)
                        ProjectFontFolders.shared.replace(object: record.id, with: change.record.id)
                    }
                } catch { failure = failure ?? error.localizedDescription }
            }
        }
        for (id, records) in result.vanished where watchedFolders.first(where: { $0.id == id })?.activates == true {
            let files = records.map(library.fileURL(for:))
            do { try await Task.detached(priority: .userInitiated) { try FontActivation.setActive(files, active: false) }.value }
            catch { failure = failure ?? error.localizedDescription }
        }
        if !replaced.isEmpty {
            // To the Trash, not deleted: an overwritten version can still be brought back.
            do { _ = try await library.trashCopies(replaced, deactivating: true) }
            catch { failure = failure ?? error.localizedDescription }
        }
        if !result.changes.isEmpty || !result.vanished.isEmpty { await refresh() }
        await refreshActivation()
        if let failure { activationError = failure }
    }

    // MARK: Backup

    /// Saves the library and its settings as one ZIP the user picks the place for.
    func exportBackup() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.zip]
        panel.nameFieldStringValue = String(localized: "Glyfontix záloha \(Date.now.formatted(.iso8601.year().month().day()))", comment: "Default file name of a backup, without extension. %@ is the date")
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        backupBusy = true
        backupNote = nil
        let parts = library.backupParts
        let logos = FoundryLogos.shared.folder
        let preferences = LibraryBackup.preferencesData()
        let count = fileCount
        Task {
            do {
                _ = try await Task.detached(priority: .utility) {
                    try LibraryBackup.write(parts: parts, logos: logos, preferences: preferences, fontCount: count, to: url)
                }.value
                backupNote = String(localized: "Záloha je uložená.", comment: "Backup: the backup file was written")
                NSWorkspace.shared.activateFileViewerSelecting([url])
            } catch {
                backupNote = error.localizedDescription
            }
            backupBusy = false
        }
    }

    /// Adds what a backup holds: fonts, tags, projects and sets the library lacks. Nothing is replaced.
    func importBackup() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.zip]
        panel.allowsMultipleSelection = false
        panel.message = String(localized: "Vyberte zálohu Glyfontixu. Přidá se jen to, co v knihovně chybí.", comment: "Message of the open panel when restoring a backup")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        backupBusy = true
        backupNote = nil
        Task {
            var unpacked: URL?
            do {
                let (folder, _) = try await Task.detached(priority: .userInitiated) { try LibraryBackup.unpack(url) }.value
                unpacked = folder
                let report = try await library.merge(backup: folder)
                LibraryBackup.mergeLogos(from: folder, into: FoundryLogos.shared.folder)
                FoundryLogos.shared.reload()
                let settings = LibraryBackup.restorePreferences(from: folder)
                // Kept in memory: without this the next change would write the old list over the restored one.
                preferredCopies = UserDefaults.standard.dictionary(forKey: "PreferredFontCopies") as? [String: String] ?? [:]
                await refresh()
                tagsByFamily = try await library.tags()
                categoryOverrides = try await library.categoryOverrides()
                decideCategories()
                var lines = [String(localized: "Přidáno písem: \(report.fontsAdded) · už v knihovně: \(report.fontsPresent)", comment: "Backup restored. First %lld is the number of font files added, second the number already in the library")]
                if report.fontsRejected > 0 {
                    lines.append(String(localized: "Přeskočeno poškozených: \(report.fontsRejected)", comment: "Backup restored: %lld font files were damaged and skipped"))
                }
                if settings > 0 {
                    lines.append(String(localized: "Doplněno nastavení a obsahu: \(settings). Některé změny se projeví po restartu.", comment: "Backup restored: %lld settings, projects or sets were added. Some need a restart"))
                }
                backupNote = lines.joined(separator: "\n")
            } catch {
                backupNote = error.localizedDescription
            }
            if let unpacked { try? FileManager.default.removeItem(at: unpacked.deletingLastPathComponent()) }
            backupBusy = false
        }
    }

    func trashUnreadable() async -> Int {
        do {
            let moved = try await library.trashUnreadable()
            await refresh()
            return moved
        } catch {
            libraryError = error.localizedDescription
            return 0
        }
    }

    /// The state of several families together, as one project: nil when none has library files.
    func activation(of families: [LibraryFamily], exact: Bool = false) -> ActivationState? {
        exact ? activationIndex.state(ofExactly: families) : activationIndex.state(of: families)
    }

    /// Projects (a smart set or a tag) being switched, by the key the caller gives.
    private(set) var activatingProjects: Set<String> = []

    /// Switches every family of a project on or off in one step: if one file fails, none changes.
    func setActive(_ families: [LibraryFamily], _ active: Bool, project: String, exact: Bool = false) async {
        let files = Array(bulkFiles(families, active: active && !exact, exact: exact))
        guard !files.isEmpty, !activatingProjects.contains(project) else { return }
        unrestored.subtract(files.map(FontActivation.normalized))
        activatingProjects.insert(project)
        defer { activatingProjects.remove(project) }
        do {
            try await Task.detached(priority: .userInitiated) { try FontActivation.setActive(files, active: active) }.value
        } catch {
            activationError = error.localizedDescription
        }
        await refreshActivation()
    }

    func setActive(_ family: LibraryFamily, _ active: Bool) async {
        let whole = familiesByName[family.name] ?? family
        await switchFiles(on: active ? Array(bulkFiles([whole], active: true)) : [],
                          off: active ? [] : whole.entries.compactMap(\.file), family: family.name)
    }

    /// One style of a library family: whether its file is on, and how many other styles of the family live in
    /// the same file (a variable font or a collection), which macOS can only switch together with it.
    func styleActivation(of entry: LibraryFamily.Entry) -> StyleActivationState? {
        guard let file = entry.file, let family = lookup(entryID: entry.id)?.family else { return nil }
        let key = normalizedManagedPath(file)
        let whole = familiesByName[family.name] ?? family
        let shared = whole.entries.filter { $0.id != entry.id && $0.file.map(normalizedManagedPath) == key }.count
        return StyleActivationState(isOn: activeFiles.contains(key), sharedFile: shared, busy: activating.contains(family.name))
    }

    /// Whether filters show fewer styles of a library family than it has.
    func showsPart(of family: LibraryFamily) -> Bool {
        guard let whole = familiesByName[family.name] else { return false }
        return family.entries.count < whole.entries.count && family.entries.contains { $0.file != nil }
    }

    /// Switches only the given styles of one family, never the rest of it.
    func setActive(styles entries: [LibraryFamily.Entry], _ active: Bool) async {
        guard let family = entries.first.flatMap({ lookup(entryID: $0.id)?.family }) else { return }
        let files = entries.compactMap(\.file)
        await switchFiles(on: active ? files : [], off: active ? [] : files, family: family.name)
    }

    /// Switches this style on and every other style of its family off.
    func activateOnly(_ entry: LibraryFamily.Entry) async {
        guard let file = entry.file, let family = lookup(entryID: entry.id)?.family else { return }
        let key = FontActivation.normalized(file)
        let others = (familiesByName[family.name] ?? family).entries.compactMap(\.file)
            .filter { FontActivation.normalized($0) != key && activeFiles.contains(FontActivation.normalized($0)) }
        await switchFiles(on: [file], off: others, family: family.name)
    }

    /// Files are switched on first: if that fails, nothing is switched off, so a family is never left with less
    /// than it had because of a failed change.
    private func switchFiles(on: [URL], off: [URL], family: String) async {
        let on = Array(Set(on)), off = Array(Set(off))
        guard !(on.isEmpty && off.isEmpty), !activating.contains(family) else { return }
        unrestored.subtract((on + off).map(FontActivation.normalized))
        activating.insert(family)
        defer { activating.remove(family) }
        do {
            try await Task.detached(priority: .userInitiated) {
                if !on.isEmpty { try FontActivation.setActive(on, active: true) }
                if !off.isEmpty { try FontActivation.setActive(off, active: false) }
            }.value
        } catch {
            activationError = error.localizedDescription
        }
        await refreshActivation()
    }

    func refreshSystem() async {
        systemRefreshGeneration &+= 1
        let generation = systemRefreshGeneration
        let snapshot = await fontSearch.systemFonts()
        guard !Task.isCancelled, generation == systemRefreshGeneration, snapshot != systemSnapshot else { return }
        let (grouped, index, byName) = await Task.detached(priority: .userInitiated) {
            let grouped = Self.group(snapshot.map(LibraryFamily.Entry.init(system:)))
            let byName = Dictionary(snapshot.map { ($0.face.postScriptName, $0) }, uniquingKeysWith: { first, _ in first })
            return (grouped, FamilyNameIndex(grouped), byName)
        }.value
        guard !Task.isCancelled, generation == systemRefreshGeneration else { return }
        systemSnapshot = snapshot
        systemEntriesByID = Dictionary(grouped.flatMap(\.entries).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        systemFamilies = grouped
        systemNameIndex = index
        systemFontsByName = byName
        classify(systemFamilies)
        systemFontCount = snapshot.count
        systemRevision += 1
    }

    /// `categories`: a family must be in one of them; empty means any group.
    func families(matching name: String, tag: String?, categories: Set<FontCategory> = [], foundry: String? = nil,
                  glyphMatches: GlyphMatches? = nil, shape: ShapeFilter? = nil, activation: Set<ActivationFilter> = [],
                  system: Bool = false) -> [LibraryFamily] {
        let terms = Self.terms(name)
        let families = system ? systemFamilies : self.families
        let shape = shape?.isEmpty == false ? shape : nil
        // Everything in the macOS source is active; the filter only sorts library families.
        let activation = system || activation.count == ActivationFilter.allCases.count ? [] : activation
        if terms.isEmpty, tag == nil, categories.isEmpty, foundry == nil, glyphMatches == nil, shape == nil, activation.isEmpty { return families }
        let query = FamilyResults.Query(terms: terms, tag: tag, categories: categories, foundry: foundry, glyphs: glyphMatches,
                                        shape: shape, activation: activation, system: system)
        return kept(query) {
            // Read once: every access of an observed property costs more than the comparison it serves.
            let states = activationIndex, profiles = pairProfiles, tags = tagsByFamily, foundries = foundries
            let chosen = categoryOverrides, automatic = automaticCategories
            func match(_ family: LibraryFamily) -> LibraryFamily? {
                if !activation.isEmpty, !activation.contains(ActivationFilter(states.state(of: family.name))) { return nil }
                // A family not measured yet stays out until it is: the list fills in as profiles arrive.
                if let shape, profiles[family.name].map(shape.matches) != true { return nil }
                if let tag, tags[family.name]?.contains(tag) != true { return nil }
                if !categories.isEmpty, !((chosen[family.name] ?? automatic[family.name]).map(categories.contains) ?? false) { return nil }
                // "" stands for families that name no foundry.
                if let foundry, (foundries[family.name] ?? "") != foundry { return nil }
                if terms.isEmpty, glyphMatches == nil { return family }
                let entries = family.entries.filter { entry in
                    (glyphMatches?.ids.contains(entry.id) ?? true) && terms.allSatisfy { entry.nameIndex.contains($0) }
                }
                return entries.isEmpty ? nil : LibraryFamily(name: family.name, entries: entries)
            }
            let index = system ? systemNameIndex : libraryNameIndex
            if let candidates = index.candidates(for: terms.map { $0[...] }) { return candidates.compactMap { match(families[$0]) } }
            return families.compactMap(match)
        }
    }

    /// The families a smart set holds now, with every one of its rules. Nil when that is not known without
    /// reading the fonts (a set searching glyphs) or before the macOS source has loaded.
    func families(of set: SmartSet) -> [LibraryFamily]? {
        guard !set.searchesGlyphs, !(set.system && systemRevision == 0) else { return nil }
        return families(matching: set.query, tag: set.system ? nil : set.tag, categories: set.groups, foundry: set.foundry,
                        shape: set.shape, activation: set.activationStates, system: set.system)
    }

    func chooseFiles() {
        guard !busy else { return }
        let panel = NSOpenPanel()
        panel.message = String(localized: "Vyberte soubory OTF, TTF nebo složky s písmy.", comment: "Message at the top of the Open panel used to import fonts")
        panel.prompt = String(localized: "Přidat", comment: "Confirm button of the Open panel used to import fonts")
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.treatsFilePackagesAsDirectories = false
        panel.allowedContentTypes = [.folder] + ["otf", "ttf"].compactMap { UTType(filenameExtension: $0) }
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window) { response in
                if response == .OK { self.add(panel.urls) }
            }
        } else {
            panel.begin { response in
                if response == .OK { self.add(panel.urls) }
            }
        }
    }

    func receiveDrop(_ providers: [NSItemProvider]) -> Bool {
        guard !busy, !providers.isEmpty else { return false }
        beginImport()
        // Start loading each Finder item while the drop callback still owns its provider.
        let items = providers.map(Self.droppedURL)
        operation = Task {
            var urls: [URL] = []
            var failures = 0
            for item in items where !Task.isCancelled {
                var iterator = item.makeAsyncIterator()
                if let url = await iterator.next() {
                    urls.append(url)
                } else {
                    failures += 1
                }
            }
            await finishImport(urls, unreadableDrops: failures)
            openPending()
        }
        return true
    }

    /// Files handed over by Finder: the Services menu activates them, Open With and the Dock only add them.
    /// While the library loads or another import runs they wait in line instead of being dropped.
    func open(_ urls: [URL], activate: Bool, notifyActivation: Bool = false) {
        guard !urls.isEmpty else { return }
        guard !busy else { pendingOpens.append((urls, activate, notifyActivation)); return }
        beginImport()
        operation = Task {
            await importAndActivate(urls, activate: activate, notifyActivation: notifyActivation)
            openPending()
        }
    }

    private func openPending() {
        guard !busy, !pendingOpens.isEmpty else { return }
        let next = pendingOpens.removeFirst()
        open(next.urls, activate: next.activate, notifyActivation: next.notifyActivation)
    }

    /// Files Discover downloaded: waits for the import, so the caller can remove them afterwards.
    /// While another import runs, it waits its turn instead of dropping the files.
    func importDownloaded(_ urls: [URL], activate: Bool) async {
        guard !urls.isEmpty else { return }
        while busy { await withCheckedContinuation { idleWaiters.append($0) } }
        beginImport()
        let task = Task { await importAndActivate(urls, activate: activate) }
        operation = task
        await task.value
        openPending()
    }

    private func importAndActivate(_ urls: [URL], activate: Bool, notifyActivation: Bool = false) async {
        let result = await finishImport(urls, unreadableDrops: 0)
        // A stopped import switches nothing on, and only the files this import ended in are activated:
        // new ones and their duplicates already in the library, never an older version found by name.
        guard activate, result?.cancelled != true, !Task.isCancelled else { return }
        guard let result, !result.objectIDs.isEmpty else {
            if notifyActivation { await ActivationNotifications.external(report: result, activatedFiles: 0, activationFailed: true) }
            return
        }
        let files = Array(Set(families.flatMap(\.entries).compactMap(\.file)
            .filter { result.objectIDs.contains($0.deletingLastPathComponent().lastPathComponent) }))
        var activationFailed = files.isEmpty
        if !files.isEmpty {
            do {
                try await Task.detached(priority: .userInitiated) { try FontActivation.setActive(files, active: true) }.value
            } catch {
                activationFailed = true
                activationError = error.localizedDescription
            }
            await refreshActivation()
        }
        if notifyActivation {
            await ActivationNotifications.external(report: result, activatedFiles: activationFailed ? 0 : files.count,
                                                   activationFailed: activationFailed)
        }
    }

    func add(_ urls: [URL]) {
        guard !busy, !urls.isEmpty else { return }
        beginImport()
        operation = Task {
            await finishImport(urls, unreadableDrops: 0)
            openPending()
        }
    }

    func cancelImport() {
        operation?.cancel()
    }

    func clearReport() {
        report = nil
    }

    /// Waiters run after the caller, so a queued Finder open that starts right away keeps its place.
    private func wakeIdleWaiters() {
        let waiters = idleWaiters
        idleWaiters = []
        for waiter in waiters { waiter.resume() }
        queueWatchedScan()
    }

    private func beginImport() {
        busy = true
        importing = true
        importID = UUID()
        progress = nil
        report = nil
    }

    @discardableResult private func finishImport(_ urls: [URL], unreadableDrops: Int) async -> ImportReport? {
        let id = importID
        defer {
            importing = false
            busy = false
            progress = nil
            importID = nil
            operation = nil
            wakeIdleWaiters()
        }
        do {
            var result = try await library.importItems(urls) { [weak self] value in
                Task { @MainActor in
                    guard let self, self.importID == id, value.completed >= (self.progress?.completed ?? 0) else { return }
                    self.progress = value
                }
            }
            if unreadableDrops > 0 {
                result.issues.append(ImportIssue(name: "Finder", reason: String(localized: "Počet položek s nedostupnou cestou: \(unreadableDrops).", comment: "Import issue for items dropped from Finder whose path could not be read. %lld is the number of items")))
            }
            await refresh()
            report = result
            return result
        } catch {
            var result = ImportReport()
            result.issues.append(ImportIssue(name: String(localized: "Knihovna", comment: "Name shown for an import problem that concerns the whole font library"), reason: error.localizedDescription))
            report = result
            return nil
        }
    }

    private struct ManagedSnapshot: Sendable {
        let families: [LibraryFamily]
        let byName: [String: LibraryFamily]
        let entries: [String: LibraryFamily.Entry]
        let recordsByFace: [String: [FontRecord]]
        let duplicateNames: Set<String>
        let names: FamilyNameIndex
        let paths: [URL: URL]
        let normalizedFiles: Set<URL>
        let activation: ActivationIndex

        init(_ snapshot: LibrarySnapshot, library: FontLibrary) {
            var recordsByFace: [String: [FontRecord]] = [:]
            var paths: [URL: URL] = [:]
            var entries: [LibraryFamily.Entry] = []
            for record in snapshot.records.sorted(by: { $0.id < $1.id }) {
                let file = library.fileURL(for: record)
                paths[file] = FontActivation.normalized(file)
                for name in Set(record.faces.map(\.postScriptName)) { recordsByFace[name, default: []].append(record) }
                entries.append(contentsOf: record.faces.map { LibraryFamily.Entry(record: record, face: $0, file: file) })
            }
            families = LibraryModel.group(entries)
            byName = Dictionary(uniqueKeysWithValues: families.map { ($0.name, $0) })
            self.entries = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            self.recordsByFace = recordsByFace
            duplicateNames = Set(recordsByFace.compactMap { $0.value.count > 1 ? $0.key : nil })
            names = FamilyNameIndex(families)
            self.paths = paths
            normalizedFiles = Set(paths.values)
            activation = ActivationIndex(families, paths: paths)
        }
    }

    private func refresh() async {
        refreshGeneration &+= 1
        let generation = refreshGeneration
        do {
            let snapshot = try await library.load()
            let indexed = await Task.detached(priority: .userInitiated) { [library] in
                ManagedSnapshot(snapshot, library: library)
            }.value
            guard generation == refreshGeneration else { return }
            families = indexed.families
            entriesByID = indexed.entries
            familiesByName = indexed.byName
            recordsByFace = indexed.recordsByFace
            duplicateNames = indexed.duplicateNames
            libraryNameIndex = indexed.names
            normalizedLibraryPaths = indexed.paths
            libraryFiles = indexed.normalizedFiles
            activationIndex = indexed.activation
            updateCopyPreferences()
            let files = Set(indexed.paths.keys)
            Task { await fontSearch.keepCoverage(of: files) }
            classify(families)
            fileCount = snapshot.records.count
            unreadableItems = snapshot.unreadableItems
            libraryError = nil
            libraryRevision += 1
            await refreshActivation()
        } catch {
            if generation == refreshGeneration { libraryError = error.localizedDescription }
        }
    }

    nonisolated private static func group(_ entries: [LibraryFamily.Entry]) -> [LibraryFamily] {
        let preferred = ["regular", "roman", "normal", "book"]
        return Dictionary(grouping: entries, by: { $0.face.family }).map { name, entries in
                LibraryFamily(name: name, entries: entries.sorted {
                    let firstRegular = preferred.contains($0.face.style.searchKey)
                    let secondRegular = preferred.contains($1.face.style.searchKey)
                    if firstRegular != secondRegular { return firstRegular }
                    if $0.face.style != $1.face.style { return $0.face.style.localizedStandardCompare($1.face.style) == .orderedAscending }
                    return $0.id < $1.id
                })
        }.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.name < $1.name : order == .orderedAscending
        }
    }

    private static func droppedURL(from provider: NSItemProvider) -> AsyncStream<URL> {
        AsyncStream { continuation in
            if provider.canLoadObject(ofClass: NSURL.self) {
                provider.loadObject(ofClass: NSURL.self) { item, _ in
                    if let url = item as? URL, url.isFileURL { continuation.yield(url) }
                    continuation.finish()
                }
            } else {
                provider.loadDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier) { data, _ in
                    if let data, let url = URL(dataRepresentation: data, relativeTo: nil), url.isFileURL {
                        continuation.yield(url)
                    }
                    continuation.finish()
                }
            }
        }
    }
}
