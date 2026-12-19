import AppKit
import SwiftUI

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

/// Settings (⌘,): General, Activation, Library, About.
/// The tabs are the app's own: Lucide icons, the current one on a Tuscan Sun label with dark text,
/// like the selected source in the sidebar.
struct SettingsView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case general, activation, library, about
        var id: String { rawValue }
        var title: String {
            switch self {
            case .general: String(localized: "Obecné", comment: "Settings tab: general preferences")
            case .activation: String(localized: "Aktivace", comment: "Settings tab: font activation")
            case .library: String(localized: "Knihovna", comment: "Settings tab: the font library")
            case .about: String(localized: "O aplikaci", comment: "Settings tab: version and licences")
            }
        }
        var icon: String {
            switch self {
            case .general: "sliders-horizontal"
            case .activation: "zap"
            case .library: "library"
            case .about: "info"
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
            .padding(.top, 2)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity)
            Divider()
            Group {
                switch tab {
                case .general: GeneralSettings()
                case .activation: ActivationSettings(model: model)
                case .library: LibrarySettings(model: model)
                case .about: AboutSettings()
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
            .padding(.vertical, 7)
            .padding(.horizontal, 6)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(selected ? LibraryTheme.sun : Color.primary.opacity(hovering ? 0.06 : 0))
            }
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
    }
}

/// Version, the app's own licence and the licences of what it ships with.
private struct AboutSettings: View {
    private struct Notice: Identifiable {
        let id: String
        let name: String
        let licence: String
        let file: String
    }

    private let notices = [
        Notice(id: "lucide", name: "Lucide", licence: "ISC", file: "Lucide-LICENSE"),
        Notice(id: "hyperglot", name: "Hyperglot", licence: "Apache 2.0", file: "Hyperglot-LICENSE"),
        Notice(id: "cldr", name: "Unicode CLDR", licence: "Unicode License V3", file: "CLDR-LICENSE")
    ]
    @State private var shown: Notice?
    @Environment(\.colorScheme) private var scheme

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return String(localized: "Verze \(short) (\(build))", comment: "Settings About: app version. First %@ the version, second %@ the build")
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
                LabeledContent(String(localized: "Licence", comment: "Font info: licence text")) {
                    Link(destination: URL(string: "https://www.gnu.org/licenses/gpl-3.0.html")!) { Text(verbatim: "GNU GPL v3") }
                        .foregroundStyle(LibraryTheme.accent(scheme))
                }
            } footer: {
                Text(String(localized: "Glyfontix je svobodný software: můžete ho šířit a upravovat podle licence GNU GPL verze 3. Je poskytován bez jakékoli záruky.", comment: "Settings About: short summary of the GPL v3 licence"))
                    .font(.callout).foregroundStyle(.secondary)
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
    @AppStorage("PreviewText") private var previewText = ""
    @AppStorage("PreviewSize") private var previewSize = 72.0
    @AppStorage(GoogleFontsCatalog.enabledKey) private var discover = false
    @State private var language = AppLanguage.current
    private let startLanguage = AppLanguage.current

    var body: some View {
        Form {
            Section {
                Picker(String(localized: "Vzhled", comment: "View menu submenu title for choosing light/dark appearance"), selection: $appearance) {
                    ForEach(LibraryAppearance.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                // English is the development fallback, so turning localisation off means English.
                Toggle(String(localized: "Vypnout lokalizaci", comment: "Settings toggle: ignore translations and show the app in English, its default language"),
                       isOn: Binding(get: { language == .en }, set: { language = $0 ? .en : .system }))
                if language != .en {
                    Picker(String(localized: "Jazyk aplikace", comment: "Settings: language of the app's interface"), selection: $language) {
                        ForEach(AppLanguage.allCases.filter { $0 != .en }) { Text($0.title).tag($0) }
                    }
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
                TextField(String(localized: "Text náhledu", comment: "Settings: the preview text shown on font cards"), text: $previewText,
                          prompt: Text(String(localized: "Ukázka podle jazyka písma", comment: "Settings placeholder: when empty, a sample in a language the font covers is used")))
                HStack {
                    Slider(value: Binding(get: { previewSize }, set: { previewSize = $0.rounded() }), in: 24...160) {
                        Text(String(localized: "Velikost náhledu", comment: "VoiceOver label of the preview size slider"))
                    }
                    Text(verbatim: "\(Int(previewSize)) pt").monospacedDigit().frame(width: 52, alignment: .trailing)
                }
            } footer: {
                Text(String(localized: "Prázdný text znamená ukázku v jazyce, který písmo celé pokrývá.", comment: "Settings footer under the preview text field"))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section {
                Toggle(String(localized: "Objevit: načítat písma z Google Fonts", comment: "Settings toggle: let the Discover tab load the Google Fonts catalogue and previews"), isOn: $discover)
            } footer: {
                Text(String(localized: "Katalog a náhledy se načítají ze serverů Google, které tak uvidí vaši IP adresu. Písma z Google Fonts jsou pod licencemi OFL, Apache nebo Ubuntu Font Licence; text licence najdete v Info na kartě písma.", comment: "Settings footer under the Discover toggle"))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct ActivationSettings: View {
    let model: LibraryModel
    @AppStorage(ActivationScope.storageKey) private var scope = ActivationScope.session
    @AppStorage(LibraryModel.restoreKey) private var restore = true
    @AppStorage(LibraryModel.autoActivationKey) private var automatic = false
    @AppStorage("ShowsMenuBarExtra") private var menuBar = false

    var body: some View {
        Form {
            Section {
                Picker(String(localized: "Aktivovaná písma zůstanou", comment: "Settings: how long activated fonts stay active"), selection: $scope) {
                    ForEach(ActivationScope.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.radioGroup)
                Toggle(String(localized: "Po spuštění znovu aktivovat písma z minula", comment: "Settings toggle: re-activate the fonts that were active last time"), isOn: $restore)
            } footer: {
                Text(String(localized: "Změna platí pro písma, která aktivujete od teď. Trvale aktivní písma vidí i aplikace spuštěné po restartu, i když Glyfontix neběží.", comment: "Settings footer under the activation scope"))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section {
                Toggle(String(localized: "Automatická aktivace", comment: "Settings toggle: activate library fonts that other apps ask for"), isOn: $automatic)
                    .onChange(of: automatic) { _, on in model.setAutoActivation(on) }
                if !model.autoActivated.isEmpty {
                    ForEach(model.autoActivated.prefix(5)) { event in
                        LabeledContent(event.font) {
                            Text(event.app.map { "\($0) · \(event.date.formatted(date: .omitted, time: .shortened))" } ?? event.date.formatted(date: .omitted, time: .shortened))
                                .foregroundStyle(.secondary)
                        }
                        .font(.callout)
                    }
                }
            } footer: {
                Text(String(localized: "Když aplikace otevře dokument s písmem, které chybí v macOS, ale je v knihovně, Glyfontix ho aktivuje do odhlášení. Funguje, jen když Glyfontix běží. Aplikace z App Store o písma nežádají.", comment: "Settings footer explaining automatic activation"))
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section {
                Toggle(String(localized: "Ikona v řádku nabídek", comment: "Settings toggle: show Glyfontix in the menu bar"), isOn: $menuBar)
            } footer: {
                Text(String(localized: "S ikonou nebo automatickou aktivací zůstane Glyfontix spuštěný i po zavření okna.", comment: "Settings footer under the menu bar toggle"))
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct LibrarySettings: View {
    let model: LibraryModel
    @State private var trashed: Int?

    var body: some View {
        let duplicates = model.duplicateFaces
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
            Section(String(localized: "Údržba", comment: "Settings section: library maintenance")) {
                LabeledContent(String(localized: "Poškozené položky", comment: "Settings: library items that cannot be read")) {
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
                LabeledContent(String(localized: "Duplicitní řezy", comment: "Settings: styles that exist in more than one library file")) {
                    Text(duplicates.isEmpty ? String(localized: "Žádné", comment: "Settings: there are no damaged items") : "\(duplicates.count)")
                        .foregroundStyle(.secondary).monospacedDigit()
                }
                ForEach(duplicates.prefix(8), id: \.name) { item in
                    LabeledContent(item.name) {
                        Text(item.files.joined(separator: ", ")).lineLimit(1).truncationMode(.middle).foregroundStyle(.secondary)
                    }
                    .font(.callout)
                }
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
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
        Button(String(localized: "Deaktivovat všechna písma z knihovny", comment: "Menu bar command")) { Task { await model.deactivateAll() } }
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
/// Also takes font files from Finder: Open With and the Dock icon add them, the Services menu item
/// "Activate with Glyfontix" adds and activates them.
final class AppDelegate: NSObject, NSApplicationDelegate {
    @MainActor static var model: LibraryModel?
    /// Files that arrive before the model exists, as when Finder launches the app to open them.
    @MainActor private static var waiting: [(urls: [URL], activate: Bool)] = []

    @MainActor static func hand(_ urls: [URL], activate: Bool) {
        guard let model else { waiting.append((urls, activate)); return }
        model.open(urls, activate: activate)
        NSApp.activate()
    }

    @MainActor static func modelReady(_ model: LibraryModel) {
        self.model = model
        for item in waiting { model.open(item.urls, activate: item.activate) }
        waiting = []
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.servicesProvider = self
        NSUpdateDynamicServices()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        MainActor.assumeIsolated { Self.hand(urls, activate: false) }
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
