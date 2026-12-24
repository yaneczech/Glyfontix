import AppKit
import SwiftUI
import UserNotifications

enum LibraryAppearance: String, CaseIterable, Identifiable {
    case light, dark, system

    var id: String { rawValue }
    var title: String {
        switch self {
        case .light: String(localized: "Světlý", comment: "Appearance menu option: always light colour scheme")
        case .dark: String(localized: "Tmavý", comment: "Appearance menu option: always dark colour scheme")
        case .system: String(localized: "Podle macOS", comment: "Appearance menu option: follow the macOS system setting")
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .light: .light
        case .dark: .dark
        case .system: nil
        }
    }
}

/// The app's own language, set through the AppleLanguages default; it applies from the next launch.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, cs, en

    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: String(localized: "Podle macOS", comment: "App language option: follow the macOS language order")
        case .cs: "Čeština"
        case .en: "English"
        }
    }

    static var current: AppLanguage {
        guard let first = (UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?["AppleLanguages"] as? [String])?.first
        else { return .system }
        return first.hasPrefix("cs") ? .cs : first.hasPrefix("en") ? .en : .system
    }

    func apply() {
        if self == .system { UserDefaults.standard.removeObject(forKey: "AppleLanguages") }
        else { UserDefaults.standard.set([rawValue], forKey: "AppleLanguages") }
    }
}

/// Which pangram languages the Samples menu offers first.
enum SampleShelf {
    /// Languages with pangrams that the user reads: the macOS language order, then the interface language.
    static var preferredLanguages: [String] {
        let codes = (Locale.preferredLanguages + Bundle.main.preferredLocalizations)
            .compactMap { Locale(identifier: $0).language.languageCode?.identifier }
        var seen = Set<String>()
        let available = Set(SampleText.languages)
        return codes.filter { available.contains($0) && seen.insert($0).inserted }
    }
}

/// Quits and opens the app again, for changes that only apply at launch.
@MainActor enum Relaunch {
    static func now() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        // Waits for this process to end, then opens a fresh copy.
        process.arguments = ["-c", "while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.2; done; /usr/bin/open \"$0\"", Bundle.main.bundleURL.path]
        try? process.run()
        NSApp.terminate(nil)
    }
}

/// Settings (⌘,): General, Activation, Library, Samples.
/// The tabs are the app's own: Lucide icons, the current one on a Tuscan Sun label with dark text,
/// like the selected source in the sidebar.
struct SettingsView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case general, activation, library, samples
        var id: String { rawValue }
        var title: String {
            switch self {
            case .general: String(localized: "Obecné", comment: "Settings tab: general preferences")
            case .activation: String(localized: "Aktivace", comment: "Settings tab: font activation")
            case .library: String(localized: "Knihovna", comment: "Settings tab: the font library")
            case .samples: String(localized: "Ukázky", comment: "Settings tab: groups of proof strings shown in the Samples menu")
            }
        }
        var icon: String {
            switch self {
            case .general: "sliders-horizontal"
            case .activation: "zap"
            case .library: "library"
            case .samples: "type"
            }
        }
    }

    let model: LibraryModel
    @AppStorage("SettingsTab") private var tab = Tab.general

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                ForEach(Tab.allCases) { value in SettingsTabButton(tab: value, selected: tab == value) { tab = value } }
            }
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity)
            Divider()
            Group {
                switch tab {
                case .general: GeneralSettings()
                case .activation: ActivationSettings(model: model)
                case .library: LibrarySettings(model: model)
                case .samples: SampleSettings()
                }
            }
        }
        .frame(width: 540)
        .tint(LibraryTheme.accent(.light))
        .navigationTitle(tab.title)
    }
}

private struct SettingsTabButton: View {
    let tab: SettingsView.Tab
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                LibraryIcon(name: tab.icon, size: 18)
                Text(tab.title).font(.system(size: 11, weight: selected ? .semibold : .medium))
            }
            // Carbon on Tuscan Sun keeps 10 : 1; the resting tabs use the system's secondary text.
            .foregroundStyle(selected ? LibraryTheme.carbon : Color.secondary)
            .frame(minWidth: 66)
            .padding(.top, 9)
            .padding(.bottom, 7)
            .padding(.horizontal, 6)
            // Square at the top: the label hangs from the title bar, like the tab of a folder.
            .background {
                UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10, style: .continuous)
                    .fill(selected ? LibraryTheme.sun : Color.primary.opacity(hovering ? 0.06 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
    }
}

/// Version, the app's own licence and the licences of what it ships with.
struct AboutView: View {
    private struct Notice: Identifiable {
        let id: String
        let name: String
        let licence: String
        let file: String
    }

    private let repositoryURL = URL(string: "https://github.com/yaneczech/Glyfontix")!
    private let coffeeURL = URL(string: "https://www.buymeacoffee.com/yaneczech")!
    private let notices = [
        Notice(id: "lucide", name: "Lucide", licence: "ISC", file: "Lucide-LICENSE"),
        Notice(id: "hyperglot", name: "Hyperglot", licence: "Apache 2.0", file: "Hyperglot-LICENSE"),
        Notice(id: "cldr", name: "Unicode CLDR", licence: "Unicode License V3", file: "CLDR-LICENSE")
    ]
    @State private var shown: Notice?
    @State private var updates = UpdateChecker.shared
    @AppStorage(UpdateChecker.automaticKey) private var checksUpdates = false
    @Environment(\.colorScheme) private var scheme

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return String(localized: "Verze \(short) (\(build))", comment: "Settings About: app version. First %@ the version, second %@ the build")
    }

    @ViewBuilder private var updateStatus: some View {
        switch updates.state {
        case .idle: EmptyView()
        case .checking: ProgressView().controlSize(.small)
        case .upToDate: Text("Máte nejnovější verzi", comment: "Update check result title: the installed version is the latest").foregroundStyle(.secondary)
        case .available(let release):
            Link(destination: release.page) { Text("Verze \(release.version) ke stažení", comment: "Settings About: link to a newer release. %@ is its version") }
                .foregroundStyle(LibraryTheme.accent(scheme))
        case .failed(let message): Text(message).foregroundStyle(.secondary).lineLimit(1)
        }
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    GlyfontixMark().fill(LibraryTheme.carbon)
                        .frame(width: 38, height: 38 / GlyfontixMark.aspectRatio)
                        .padding(10)
                        .background(LibraryTheme.sun, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "Glyfontix").font(LibraryTheme.heading(size: 20))
                        Text(version).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }
                LabeledContent(String(localized: "Autor", comment: "Settings About: the person who made Glyfontix")) {
                    Text(verbatim: "Jan Janeček").textSelection(.enabled)
                }
                LabeledContent(String(localized: "Licence", comment: "Font info: licence text")) {
                    Link(destination: URL(string: "https://www.gnu.org/licenses/gpl-3.0.html")!) { Text(verbatim: "GNU GPL v3") }
                        .foregroundStyle(LibraryTheme.accent(scheme))
                }
            } footer: {
                Text(verbatim: "© 2026 Jan Janeček. ") + Text(String(localized: "Glyfontix je svobodný software: můžete ho šířit a upravovat podle licence GNU GPL verze 3. Je poskytován bez jakékoli záruky.", comment: "Settings About: short summary of the GPL v3 licence"))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section {
                LabeledContent(String(localized: "Aktualizace", comment: "Settings About: heading of the update check")) {
                    HStack(spacing: 10) {
                        updateStatus
                        Button(String(localized: "Zkontrolovat", comment: "Settings About: button that checks GitHub for a newer version")) {
                            Task { await updates.check() }
                        }
                        .disabled(updates.state == .checking)
                    }
                }
                Toggle(String(localized: "Kontrolovat aktualizace při spuštění", comment: "Settings About toggle: once a day at launch, ask GitHub whether a newer version exists"), isOn: $checksUpdates)
            } footer: {
                Text("Glyfontix se jen zeptá GitHubu na nejnovější vydání. Nic nestahuje ani neinstaluje a bez vašeho svolení se nedotazuje vůbec.", comment: "Settings About footer: what the update check does and when")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section {
                HStack {
                    Link(destination: repositoryURL) {
                        Text("Repozitář na GitHubu", comment: "About window link to the source repository")
                    }
                    Spacer(minLength: 16)
                    Link(destination: repositoryURL.appending(path: "issues/new")) {
                        Text("Nahlásit chybu", comment: "About window link to create a GitHub issue")
                    }
                }
                .foregroundStyle(LibraryTheme.accent(scheme))
            }
            Section {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Pomohl vám Glyfontix?", comment: "About: heading of the invitation to support the author")
                            .font(.headline)
                        Text("Glyfontix je zdarma. Jestli vám šetří čas, můžete mi koupit kafe.", comment: "About: short invitation to support the author with a small donation")
                            .font(.callout).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    // Drawn here rather than the service's image, so opening Settings contacts no server.
                    Link(destination: coffeeURL) {
                        Label { Text(verbatim: "Buy Me a Coffee") } icon: { Image(systemName: "cup.and.saucer.fill") }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(LibraryTheme.carbon)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(LibraryTheme.sun, in: Capsule())
                            .fixedSize()
                    }
                    .buttonStyle(.plain)
                    .help(Text(verbatim: "buymeacoffee.com/yaneczech"))
                }
            }
            Section(String(localized: "Součásti třetích stran", comment: "Settings About: section with licences of bundled third-party components")) {
                ForEach(notices) { notice in
                    LabeledContent(notice.name) {
                        Button { shown = notice } label: { Text(verbatim: notice.licence) }
                            .buttonStyle(.plain)
                            .foregroundStyle(LibraryTheme.accent(scheme))
                    }
                }
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
        .sheet(item: $shown) { notice in
            VStack(alignment: .leading, spacing: 12) {
                Text(notice.name).font(.headline)
                ScrollView {
                    Text(Bundle.main.url(forResource: notice.file, withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")
                        .font(.system(size: 10, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack { Spacer(); Button(String(localized: "Hotovo", comment: "Closes a sheet")) { shown = nil }.keyboardShortcut(.defaultAction) }
            }
            .padding(20)
            // Wide enough for 80-column licence texts, so their own line breaks are not wrapped again.
            .frame(width: 528, height: 440)
        }
    }
}

private struct GeneralSettings: View {
    @AppStorage("LibraryAppearance") private var appearance: LibraryAppearance = .light
    @AppStorage(GoogleFontsCatalog.enabledKey) private var discover = false
    @AppStorage(QualityLanguage.marksKey) private var showsQuality = false
    @State private var language = AppLanguage.current
    private let startLanguage = AppLanguage.current

    var body: some View {
        Form {
            Section {
                Picker(String(localized: "Vzhled", comment: "View menu submenu title for choosing light/dark appearance"), selection: $appearance) {
                    ForEach(LibraryAppearance.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                // One choice instead of a switch: each language by its own name, so it can be found in any language.
                Picker(String(localized: "Jazyk aplikace", comment: "Settings: language of the app's interface"), selection: $language) {
                    ForEach(AppLanguage.allCases) { Text($0.title).tag($0) }
                }
                if language != startLanguage {
                    HStack {
                        Text(String(localized: "Jazyk se změní po novém spuštění Glyfontixu.", comment: "Settings note: the language change applies after relaunch"))
                            .font(.callout).foregroundStyle(.secondary)
                        Spacer()
                        Button(String(localized: "Spustit znovu", comment: "Settings button: quit and reopen Glyfontix so the language change applies")) { Relaunch.now() }
                            .controlSize(.small)
                    }
                }
            }
            .onChange(of: language) { _, value in value.apply() }
            Section {
                Toggle(String(localized: "Ukazovat na kartách kvalitu zpracování", comment: "Settings toggle: show the quality mark on font cards"), isOn: $showsQuality)
                if showsQuality { QualityLanguagePicker(title: String(localized: "Hodnotit pro jazyk", comment: "Settings: language the quality mark is worked out for")) }
            } footer: {
                Text(String(localized: "Značka u názvu písma říká, zda jsou jeho akcenty ve zvoleném jazyce připravené k sazbě. Důvody najdete na kartě v záložce Kontrola. Písaná a ozdobná písma se nehodnotí.", comment: "Settings footer under the quality mark toggle"))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section {
                Toggle(String(localized: "Načítat písma z Google Fonts", comment: "Settings toggle: let the Discover tab load the Google Fonts catalogue and previews"), isOn: $discover)
            } footer: {
                Text(String(localized: "Katalog a náhledy se načítají ze serverů Google, které tak uvidí vaši IP adresu. Pro náhled vlastního textu v záložce Google Fonts dostane Google jeho znaky, seřazené a bez opakování; text náhledu v knihovně se neposílá. Písma z Google Fonts jsou pod licencemi OFL, Apache nebo Ubuntu Font Licence; text licence najdete v Info na kartě písma.", comment: "Settings footer under the Discover toggle"))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Settings → Samples: groups of proof strings, one string per line, each a submenu of the Samples menu.
/// Groups on the left, the selected one's name and text on the right; every command is a visible button.
private struct SampleSettings: View {
    @AppStorage(TestStrings.key) private var stored = ""
    /// Read here so the editor follows changes; the values go through `SampleText`.
    @AppStorage(SampleText.overridesKey) private var languageStored = ""
    @State private var selection: UUID?
    @State private var language: String?
    @State private var restoringLanguage: String?
    @State private var confirmsReset = false
    @State private var removing: TestStrings.Group?
    @State private var problem: String?

    private var groups: [TestStrings.Group] { TestStrings.decode(stored) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                List(selection: item) {
                    Section(String(localized: "Skupiny", comment: "Settings → Samples: heading of the user's sample groups")) {
                        ForEach(groups) { group in
                            Text(group.title.isEmpty ? String(localized: "Bez názvu", comment: "A sample group whose name is empty") : group.title)
                                .lineLimit(1)
                                .tag(Item.group(group.id))
                        }
                        .onMove { from, to in var list = groups; list.move(fromOffsets: from, toOffset: to); save(list) }
                    }
                    Section(String(localized: "Jazyky", comment: "Settings → Samples: heading of the per-language sample sentences")) {
                        ForEach(SampleText.languages, id: \.self) { code in
                            HStack(spacing: 4) {
                                Text(languageName(code)).lineLimit(1)
                                if changed(code) {
                                    Circle().fill(.secondary).frame(width: 5, height: 5)
                                        .accessibilityLabel(String(localized: "Upraveno", comment: "VoiceOver: a language whose sample sentences the user changed"))
                                }
                            }
                            .tag(Item.language(code))
                        }
                    }
                }
                .listStyle(.sidebar)
                .frame(width: 170)
                Divider()
                editor
            }
            .frame(height: 320)
            Divider()
            HStack(spacing: 6) {
                Button { add() } label: { Image(systemName: "plus").frame(width: 14, height: 14) }
                    .help(String(localized: "Přidat skupinu", comment: "Settings button that adds a sample group"))
                    .accessibilityLabel(String(localized: "Přidat skupinu", comment: "Settings button that adds a sample group"))
                Button { askToRemove() } label: { Image(systemName: "minus").frame(width: 14, height: 14) }
                    .disabled(selection == nil || language != nil)
                    .help(String(localized: "Odebrat skupinu", comment: "Settings button that removes the selected sample group"))
                    .accessibilityLabel(String(localized: "Odebrat skupinu", comment: "Settings button that removes the selected sample group"))
                Spacer()
                Button(String(localized: "Importovat…", comment: "Settings button that adds sample groups from a JSON file")) { importGroups() }
                Button(String(localized: "Exportovat…", comment: "Settings button that saves the sample groups to a JSON file")) { exportGroups() }
                Button(String(localized: "Obnovit výchozí", comment: "Settings button that replaces the sample groups with the built-in ones")) { confirmsReset = true }
            }
            .controlSize(.small)
            .padding(10)
        }
        .onAppear {
            // The first visit stores what the menu has shown so far, the older own sentences included.
            // The untouched groups of earlier builds are stored anew as today's defaults.
            if stored.isEmpty || TestStrings.isOutdated(stored) { save(groups) }
            if selection == nil && language == nil { selection = groups.first?.id }
        }
        .confirmationDialog(String(localized: "Obnovit původní věty pro jazyk \(restoringLanguage.map(languageName) ?? "")?", comment: "Title of the dialog before a language's sample sentences are reset. %@ is the language"),
                            isPresented: Binding(get: { restoringLanguage != nil }, set: { if !$0 { restoringLanguage = nil } })) {
            Button(String(localized: "Obnovit", comment: "Confirms resetting the sample groups"), role: .destructive) {
                if let restoringLanguage { SampleText.setOverride(nil, for: restoringLanguage) }
                restoringLanguage = nil
            }
        } message: {
            Text(String(localized: "Vaše úpravy vět pro tento jazyk se nahradí vestavěnými.", comment: "Message of the dialog before a language's sample sentences are reset"))
        }
        .confirmationDialog(String(localized: "Obnovit výchozí ukázky?", comment: "Title of the dialog before the sample groups are reset"), isPresented: $confirmsReset) {
            Button(String(localized: "Obnovit", comment: "Confirms resetting the sample groups"), role: .destructive) {
                save(TestStrings.defaults)
                selection = groups.first?.id
            }
        } message: {
            Text(String(localized: "Vaše skupiny a změny se nahradí vestavěnými. Pokud o ně nechcete přijít, nejdřív je exportujte.", comment: "Message of the dialog before the sample groups are reset"))
        }
        .confirmationDialog(String(localized: "Odebrat skupinu \(removing?.title ?? "")?", comment: "Title of the dialog before a sample group with text is removed. %@ is its name"),
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })) {
            Button(String(localized: "Odebrat", comment: "Confirms removing a sample group"), role: .destructive) {
                if let removing { remove(removing.id) }
                removing = nil
            }
        }
        .alert(problem ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {}
    }

    private enum Item: Hashable { case group(UUID), language(String) }

    /// One selection over both sections: a group or a language.
    private var item: Binding<Item?> {
        Binding(get: { language.map(Item.language) ?? selection.map(Item.group) },
                set: { value in
                    switch value {
                    case .group(let id): selection = id; language = nil
                    case .language(let code): language = code; selection = nil
                    case nil: selection = nil; language = nil
                    }
                })
    }

    private func languageName(_ code: String) -> String {
        Locale.current.localizedString(forIdentifier: code)?.localizedCapitalized ?? code
    }

    private func changed(_ code: String) -> Bool {
        _ = languageStored
        return SampleText.overrides[code] != nil
    }

    private func languageText(_ code: String) -> Binding<String> {
        Binding(get: { _ = languageStored; return SampleText.overrides[code] ?? SampleText.builtInText(for: code) },
                set: { value in SampleText.setOverride(value == SampleText.builtInText(for: code) ? nil : value, for: code) })
    }

    @ViewBuilder private var editor: some View {
        if let language {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(languageName(language)).font(.headline)
                    Spacer()
                    Button(String(localized: "Obnovit původní", comment: "Settings → Samples: reset one language's sentences to the built-in ones")) { restoringLanguage = language }
                        .controlSize(.small)
                        .disabled(!changed(language))
                }
                TextEditor(text: languageText(language))
                    .font(.system(size: 13))
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(0.12)))
                    .environment(\.layoutDirection, TextLanguage.isRightToLeft(language) == true ? .rightToLeft : .leftToRight)
                    .accessibilityLabel(String(localized: "Věty pro jazyk \(languageName(language))", comment: "VoiceOver label of a language's sample sentences. %@ is the language"))
                Text(String(localized: "Jedna věta na řádek. První se ukáže na kartách písem, která jazyk pokrývají, ostatní jsou v nabídce Ukázky → Pangramy.", comment: "Settings hint under a language's sample sentences"))
                    .font(.callout).foregroundStyle(.secondary)
            }
            .padding(14)
        } else if let index = groups.firstIndex(where: { $0.id == selection }) {
            VStack(alignment: .leading, spacing: 8) {
                TextField(String(localized: "Název skupiny", comment: "Settings field: the name of a sample group, shown in the Samples menu"),
                          text: field(index, \.title))
                    .textFieldStyle(.roundedBorder)
                TextEditor(text: field(index, \.text))
                    .font(.system(size: 13))
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(0.12)))
                    .accessibilityLabel(String(localized: "Řetězce skupiny", comment: "VoiceOver label of the text of a sample group"))
                Text(String(localized: "Jeden řetězec na řádek. Každá skupina je v nabídce Ukázky jako podnabídka.", comment: "Settings hint under the text of a sample group"))
                    .font(.callout).foregroundStyle(.secondary)
            }
            .padding(14)
        } else {
            Text(String(localized: "Vyberte skupinu, nebo přidejte novou tlačítkem +.", comment: "Settings: shown when no sample group is selected"))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func field(_ index: Int, _ path: WritableKeyPath<TestStrings.Group, String>) -> Binding<String> {
        Binding(get: { groups.indices.contains(index) ? groups[index][keyPath: path] : "" },
                set: { value in
                    var list = groups
                    guard list.indices.contains(index) else { return }
                    list[index][keyPath: path] = value
                    save(list)
                })
    }

    private func save(_ list: [TestStrings.Group]) { stored = TestStrings.encode(list) }

    private func add() {
        let group = TestStrings.Group(title: String(localized: "Nová skupina", comment: "Name of a newly added sample group"), text: "")
        save(groups + [group])
        selection = group.id
    }

    /// Always asks first: there is no undo.
    private func askToRemove() {
        guard let group = groups.first(where: { $0.id == selection }) else { return }
        removing = group
    }

    private func remove(_ id: UUID) {
        let list = groups
        let index = list.firstIndex { $0.id == id } ?? 0
        let rest = list.filter { $0.id != id }
        save(rest)
        selection = rest.isEmpty ? nil : rest[min(index, rest.count - 1)].id
    }

    private func importGroups() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task {
            do {
                let added = try await Task.detached(priority: .userInitiated) { try TestStrings.readGroups(at: url) }.value
                save(groups + added)
                selection = added.first?.id ?? selection
            } catch {
                problem = error.localizedDescription
            }
        }
    }

    private func exportGroups() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = String(localized: "Ukázky Glyfontix.json", comment: "Default file name of exported sample groups")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try TestStrings.exportData(groups).write(to: url, options: .atomic) }
        catch { problem = String(localized: "Soubor se nepodařilo uložit.", comment: "Alert when the sample groups cannot be exported") }
    }
}

private struct ActivationSettings: View {
    let model: LibraryModel
    @AppStorage(ActivationScope.storageKey) private var scope = ActivationScope.session
    @AppStorage(LibraryModel.restoreKey) private var restore = true
    @AppStorage(LibraryModel.autoActivationKey) private var automatic = false
    @AppStorage("ShowsMenuBarExtra") private var menuBar = false
    @AppStorage(AppDelegate.dockActivatesKey) private var dockActivates = true
    @AppStorage(ActivationNotifications.storageKey) private var notifications = false
    @State private var notificationsUnavailable = false

    var body: some View {
        Form {
            Section {
                Picker(String(localized: "Aktivovaná písma zůstanou", comment: "Settings: how long activated fonts stay active"), selection: $scope) {
                    ForEach(ActivationScope.allCases) { Text($0.title).tag($0) }
                }
                Toggle(String(localized: "Po spuštění znovu aktivovat písma z minula", comment: "Settings toggle: re-activate the fonts that were active last time"), isOn: $restore)
            } footer: {
                Text("Délka platí pro nově aktivovaná písma.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section {
                Toggle("Aktivovat písma přetažená na Dock", isOn: $dockActivates)
                    .help("Přetažením do Docku písma přidáte do knihovny. Po zapnutí této volby se také aktivují.")
                Toggle(String(localized: "Automatická aktivace", comment: "Settings toggle: activate library fonts that other apps ask for"), isOn: $automatic)
                    .onChange(of: automatic) { _, on in model.setAutoActivation(on) }
                    .help("Glyfontix aktivuje písma z knihovny, když si je jiná aplikace vyžádá od macOS.")
                Toggle("Oznámení o aktivaci písem", isOn: $notifications)
                    .onChange(of: notifications) { _, enabled in
                        notificationsUnavailable = false
                        guard enabled else { return }
                        Task {
                            let allowed = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])) ?? false
                            notificationsUnavailable = notifications && !allowed
                        }
                    }
                    .help("Oznámí automatickou aktivaci i výsledek aktivace z Finderu nebo Docku.")
                if notificationsUnavailable {
                    Text("Povolte oznámení pro Glyfontix v Nastavení systému → Oznámení.")
                        .foregroundStyle(.secondary)
                }
                Toggle(String(localized: "Ikona v řádku nabídek", comment: "Settings toggle: show Glyfontix in the menu bar"), isOn: $menuBar)
            } footer: {
                Text("S ikonou nebo automatickou aktivací zůstane Glyfontix spuštěný i po zavření okna.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            if !model.autoActivated.isEmpty {
                Section {
                    DisclosureGroup("Poslední automatické aktivace") {
                        ForEach(model.autoActivated.prefix(5)) { event in
                            LabeledContent(event.font) {
                                Text(event.app.map { "\($0) · \(event.date.formatted(date: .omitted, time: .shortened))" } ?? event.date.formatted(date: .omitted, time: .shortened))
                                    .foregroundStyle(.secondary)
                            }
                            .font(.callout)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct LibrarySettings: View {
    let model: LibraryModel
    @State private var trashed: Int?
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Form {
            Section {
                LabeledContent(String(localized: "Umístění", comment: "Settings: where the library files are stored")) {
                    Text(model.libraryLocation.path(percentEncoded: false).replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                        .lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                }
                Button(String(localized: "Zobrazit ve Finderu", comment: "Settings button that reveals the library folder in Finder")) {
                    NSWorkspace.shared.activateFileViewerSelecting([model.libraryLocation])
                }
                LabeledContent(String(localized: "Obsah", comment: "Settings: what the library holds")) {
                    Text(String(localized: "Rodiny: \(model.families.count) · soubory: \(model.fileCount)", comment: "Settings: library contents. First %lld is the number of families, second the number of font files"))
                        .monospacedDigit()
                }
            }
            Section {
                HStack(spacing: 10) {
                    Button(String(localized: "Exportovat zálohu…", comment: "Settings button that saves the library and its settings as a backup file"), action: model.exportBackup)
                    Button(String(localized: "Obnovit ze zálohy…", comment: "Settings button that adds the contents of a backup file to the library"), action: model.importBackup)
                    if model.backupBusy { ProgressView().controlSize(.small) }
                }
                .disabled(model.backupBusy || model.busy)
                if let note = model.backupNote {
                    Text(note).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                }
            } header: {
                Text(String(localized: "Záloha", comment: "Settings section: backup and restore"))
            } footer: {
                Text(String(localized: "Záloha je jeden soubor ZIP s písmy v knihovně, tagy, skupinami, projekty, uloženými sadami a páry a nastavením zobrazení. Obnovení jen přidává: nic nepřepíše ani neodstraní. Aktivaci písem v macOS nepřenáší.", comment: "Footer of the backup settings section"))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section(String(localized: "Údržba", comment: "Settings section: library maintenance")) {
                LabeledContent(String(localized: "Poškozené soubory", comment: "Settings: library items that cannot be read")) {
                    if model.unreadableItems > 0 {
                        Button(String(localized: "Přesunout do koše (\(model.unreadableItems))", comment: "Settings button. %lld is the number of damaged items")) {
                            Task { trashed = await model.trashUnreadable() }
                        }
                    } else {
                        Text(trashed.map { String(localized: "Přesunuto do koše: \($0)", comment: "Settings: how many damaged items were moved to the Trash") }
                             ?? String(localized: "Žádné", comment: "Settings: there are no damaged items"))
                            .foregroundStyle(.secondary)
                    }
                }
                Button(String(localized: "Zobrazit duplicity a konflikty", comment: "Button opening the sheet of styles with several copies")) { openWindow(id: "conflicts") }
            }
            Section {
                ForEach(model.watchedFolders) { folder in
                    VStack(alignment: .leading, spacing: 5) {
                        LabeledContent(folder.url.lastPathComponent) {
                            Button(String(localized: "Přestat sledovat", comment: "Button removing a watched folder")) { model.removeWatchedFolder(folder.id) }
                        }
                        Text(folder.url.path).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                        Toggle(String(localized: "Automaticky aktivovat", comment: "Watched folder option: switch its fonts on in macOS"),
                               isOn: Binding(get: { folder.activates }, set: { value in Task { await model.setWatchedFolder(folder.id, activates: value) } }))
                        Toggle(String(localized: "Uchovávat předchozí verze", comment: "Watched folder option: keep the old copy when a file is overwritten"),
                               isOn: Binding(get: { folder.keepsVersions }, set: { value in Task { await model.setWatchedFolder(folder.id, keepsVersions: value) } }))
                        if let issues = model.watchIssues[folder.id] {
                            DisclosureGroup(String(localized: "Problémy při čtení: \(issues.count)", comment: "Count of files in a watched folder that could not be read")) {
                                ForEach(Array(issues.enumerated()), id: \.offset) { _, issue in
                                    Text(verbatim: "\(issue.name) · \(issue.reason)").font(.caption)
                                }
                            }.foregroundStyle(.secondary)
                        }
                    }
                }
                HStack {
                    Button(String(localized: "Přidat sledovanou složku…", comment: "Button adding a folder Glyfontix watches for new fonts"), action: model.chooseWatchedFolder)
                    if !model.watchedFolders.isEmpty {
                        Button(String(localized: "Zkontrolovat teď", comment: "Button scanning the watched folders now")) { Task { await model.scanWatchedFolders() } }
                            .disabled(model.busy || model.scanningFolders)
                    }
                }
                if let error = model.watchError { Text(error).font(.caption).foregroundStyle(.secondary) }
            } header: {
                Text(String(localized: "Sledované složky", comment: "Settings section with folders watched for new fonts"))
            } footer: {
                Text(String(localized: "Glyfontix za běhu sleduje písma OTF a TTF i v podsložkách. S automatickou aktivací zapne nová a přepsaná písma a smazaná vypne. Nová verze nahradí v knihovně předchozí, ta přejde do koše. Smazání souboru ze složky ponechá kopii v knihovně.", comment: "Footer of the watched folders settings"))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(height: 560)
    }
}

/// The menu bar icon's menu: activation at a glance.
struct MenuBarContent: View {
    let model: LibraryModel
    @AppStorage(LibraryModel.autoActivationKey) private var automatic = false
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text(String(localized: "Aktivní z knihovny: \(model.activeLibraryFiles.count)", comment: "Menu bar menu: number of active library font files"))
        Toggle(String(localized: "Automatická aktivace", comment: "Settings toggle: activate library fonts that other apps ask for"), isOn: $automatic)
            .onChange(of: automatic) { _, on in model.setAutoActivation(on) }
        Button(String(localized: "Deaktivovat všechna písma z knihovny", comment: "Menu bar command")) {
            // Open documents in other apps lose these fonts at once: ask, with the count.
            let count = model.activeLibraryFiles.count
            guard Confirm.destructive(String(localized: "Deaktivovat všechna písma z knihovny?", comment: "Confirmation title before deactivating every library font"),
                                      message: String(localized: "Ostatní aplikace přijdou o \(Plural.styles(count)). Otevřené dokumenty je začnou nahrazovat jiným písmem.", comment: "Confirmation message before deactivating every library font. %@ is a counted number of styles"),
                                      action: String(localized: "Deaktivovat", comment: "Confirms deactivating every library font")) else { return }
            Task { await model.deactivateAll() }
        }
            .disabled(model.activeLibraryFiles.isEmpty)
        Divider()
        Button(String(localized: "Otevřít Glyfontix", comment: "Menu bar command that opens the main window")) {
            openWindow(id: "library")
            NSApp.activate()
        }
        SettingsLink { Text(String(localized: "Nastavení…", comment: "Menu bar command that opens Settings")) }
        Divider()
        Button(String(localized: "Ukončit Glyfontix", comment: "Menu bar command that quits the app")) { NSApp.terminate(nil) }
    }
}

/// The menu bar symbol: the Glyfontix mark as a template image, so macOS tints it.
enum MenuBarIcon {
    @MainActor static let image: NSImage = {
        let height: CGFloat = 15
        let size = CGSize(width: (height * GlyfontixMark.aspectRatio).rounded(.up), height: height)
        let path = GlyfontixMark().path(in: CGRect(origin: .zero, size: size)).cgPath
        let image = NSImage(size: size, flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.addPath(path)
            context.setFillColor(NSColor.black.cgColor)
            context.fillPath()
            return true
        }
        image.isTemplate = true
        return image
    }()
}

/// Keeps Glyfontix running with its window closed while the menu bar icon or automatic activation needs it.
/// Also takes font files and folders from Finder: Open With adds them, the Dock icon adds and (by the setting)
/// activates them, the Services menu item "Activate with Glyfontix" always adds and activates them.
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    @MainActor static var model: LibraryModel?
    /// Files that arrive before the model exists, as when Finder launches the app to open them.
    @MainActor private static var waiting: [(urls: [URL], activate: Bool)] = []

    @MainActor static func hand(_ urls: [URL], activate: Bool) {
        guard let model else { waiting.append((urls, activate)); return }
        model.open(urls, activate: activate, notifyActivation: activate)
        NSApp.activate()
    }

    @MainActor static func modelReady(_ model: LibraryModel) {
        self.model = model
        for item in waiting { model.open(item.urls, activate: item.activate, notifyActivation: item.activate) }
        waiting = []
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = self
        NSUpdateDynamicServices()
        UNUserNotificationCenter.current().delegate = self
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    static let dockActivatesKey = "DockDropActivates"

    func application(_ application: NSApplication, open urls: [URL]) {
        // The Dock and Finder's Open With send the same open event; only its sender tells them apart.
        let activate = Self.sentByDock() && (UserDefaults.standard.object(forKey: Self.dockActivatesKey) as? Bool ?? true)
        MainActor.assumeIsolated { Self.hand(urls, activate: activate) }
    }

    private static func sentByDock() -> Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              let sender = event.attributeDescriptor(forKeyword: AEKeyword(keySenderPIDAttr)) else { return false }
        return NSRunningApplication(processIdentifier: pid_t(sender.int32Value))?.bundleIdentifier == "com.apple.dock"
    }

    /// The Services entry point named by NSMessage in Info.plist.
    @objc func activateFonts(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        MainActor.assumeIsolated { Self.hand(urls, activate: true) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        let defaults = UserDefaults.standard
        return !defaults.bool(forKey: "ShowsMenuBarExtra") && !defaults.bool(forKey: LibraryModel.autoActivationKey)
    }
}


@MainActor
enum ActivationNotifications {
    static let storageKey = "ActivationNotifications"
    private static var pendingNames: [String] = []
    private static var pendingAutomatic: Task<Void, Never>?
    private static var enabled: Bool { UserDefaults.standard.bool(forKey: storageKey) }

    static func automatic(_ events: [FontAutoActivation.Event]) {
        guard enabled else { return }
        let names = events.filter(\.newlyActivated).map(\.font)
        guard !names.isEmpty else { return }
        pendingNames.append(contentsOf: names)
        guard pendingAutomatic == nil else { return }
        pendingAutomatic = Task {
            try? await Task.sleep(for: .seconds(1))
            let names = Array(Set(pendingNames)).sorted()
            pendingNames.removeAll()
            pendingAutomatic = nil
            let visible = names.prefix(3).formatted(.list(type: .and))
            let body = names.count > 3
                ? String(localized: "\(visible) a další písma (celkem \(names.count)).")
                : visible
            await deliver(String(localized: "Písma byla automaticky aktivována"), body: body)
        }
    }

    static func external(report: ImportReport?, activatedFiles: Int, activationFailed: Bool) async {
        guard enabled, report?.cancelled != true else { return }
        if activationFailed || activatedFiles == 0 {
            await deliver(String(localized: "Písma se nepodařilo aktivovat"),
                          body: String(localized: "Podrobnosti najdete v Glyfontixu."))
        } else {
            let title = report?.issues.isEmpty == false
                ? String(localized: "Některá písma se nepodařilo přidat")
                : String(localized: "Písma jsou aktivní")
            await deliver(title, body: String(localized: "Počet aktivních souborů z výběru: \(activatedFiles)."))
        }
    }

    private static func deliver(_ title: String, body: String) async {
        guard enabled else { return }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard enabled, settings.authorizationStatus == .authorized else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        try? await center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }
}
