import SwiftUI

/// Carries data and preferences over from builds released under the former name Glyfontic.
private enum LegacyMigration {
    static func run() {
        let files = FileManager.default
        let support = URL.applicationSupportDirectory
        let old = support.appending(path: "Glyfontic", directoryHint: .isDirectory)
        let new = support.appending(path: "Glyfontix", directoryHint: .isDirectory)
        if files.fileExists(atPath: old.path), !files.fileExists(atPath: new.path) {
            try? files.moveItem(at: old, to: new)
        }

        let defaults = UserDefaults.standard
        guard let legacy = UserDefaults(suiteName: "org.glyfontic.Glyfontic") else { return }
        for key in ["LibraryAppearance", "PreviewText"] where defaults.object(forKey: key) == nil {
            if let value = legacy.object(forKey: key) { defaults.set(value, forKey: key) }
        }
    }
}

@main
struct GlyfontixApp: App {
    @State private var model: LibraryModel
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @Environment(\.openWindow) private var openWindow
    @AppStorage("LibraryAppearance") private var appearance: LibraryAppearance = .light
    @AppStorage("ShowsMenuBarExtra") private var showsMenuBar = false

    @AppStorage("HasSeenGlyfontixSpotlightTour") private var hasSeenTour = false
    @State private var showsTour = false

    private var aboutTitle: String {
        String(localized: "O aplikaci", comment: "Title of the About window and its command in the application menu")
    }

    init() {
        LegacyMigration.run()
        let model = LibraryModel()
        _model = State(initialValue: model)
        AppDelegate.modelReady(model)
    }

    var body: some Scene {
        Window("Glyfontix", id: "library") {
            LibraryView(model: model, showsTour: $showsTour, didFinishTour: { hasSeenTour = true })
                .frame(minWidth: 920, minHeight: 560)
                .preferredColorScheme(appearance.colorScheme)
                .task { await UpdateChecker.shared.checkAutomatically() }
                .onAppear { if !hasSeenTour { showsTour = true } }

        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1200, height: 760)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button(aboutTitle) { openWindow(id: "about") }
                Button(String(localized: "Zkontrolovat aktualizace…", comment: "Application menu command: asks GitHub whether a newer version of Glyfontix exists")) {
                    Task { await UpdateChecker.shared.checkAndAnswer() }
                }
            }
            CommandGroup(after: .newItem) {
                Button(String(localized: "Přidat písma…", comment: "File menu command that opens a dialog to import font files (⌘O)"), action: model.chooseFiles)
                    .keyboardShortcut("o")
                    .disabled(model.busy)
                Divider()
                Button(String(localized: "Exportovat zálohu…", comment: "Settings button that saves the library and its settings as a backup file"), action: model.exportBackup)
                    .disabled(model.busy || model.backupBusy)
                Button(String(localized: "Obnovit ze zálohy…", comment: "Settings button that adds the contents of a backup file to the library"), action: model.importBackup)
                    .disabled(model.busy || model.backupBusy)
            }
            LibraryMenuCommands()
            CommandGroup(replacing: .help) {
                Button("Nápověda Glyfontixu") { openWindow(id: "help") }
                Button("Klávesové zkratky") { openWindow(id: "shortcuts") }
                Divider()
                Button("První kroky") {
                    openWindow(id: "library")
                    showsTour = true
                }
            }
        }

        Settings {
            SettingsView(model: model)
                .preferredColorScheme(appearance.colorScheme)
        }

        // Its own window: as a sheet it was wider than the Settings window it hung from, and was cut off.
        Window(String(localized: "Duplicity a konflikty", comment: "Title of the sheet listing styles with several copies (duplicates and version conflicts)"), id: "conflicts") {
            FontConflictSheet(model: model)
                .preferredColorScheme(appearance.colorScheme)
        }
        .defaultSize(width: 805, height: 525)
        .commandsRemoved()

        Window(aboutTitle, id: "about") {
            AboutView()
                .frame(width: 540)
                .preferredColorScheme(appearance.colorScheme)
        }
        .windowResizability(.contentSize)
        .commandsRemoved()

        Window("Nápověda Glyfontixu", id: "help") {
            GlyfontixHelp(startTour: {
                openWindow(id: "library")
                showsTour = true
            })
            .preferredColorScheme(appearance.colorScheme)
        }
        .defaultSize(width: 900, height: 620)
        .commandsRemoved()

        Window("Klávesové zkratky", id: "shortcuts") {
            GlyfontixHelp(shortcutsOnly: true).preferredColorScheme(appearance.colorScheme)
        }
        .defaultSize(width: 620, height: 480)
        .commandsRemoved()

        MenuBarExtra(isInserted: $showsMenuBar) {
            MenuBarContent(model: model)
        } label: {
            Image(nsImage: MenuBarIcon.image)
                .accessibilityLabel(Text(verbatim: "Glyfontix"))
        }
    }
}

/// The View menu and Find: every shortcut of the main window, where it can be found.
struct LibraryMenuCommands: Commands {
    @FocusedValue(\.libraryCommands) private var library

    var body: some Commands {
        CommandGroup(after: .textEditing) {
            Button(String(localized: "Hledat písmo", comment: "Edit menu command that moves the focus to the font search field (⌘F)")) { library?.find() }
                .keyboardShortcut("f")
                .disabled(library == nil)
        }
        CommandGroup(before: .toolbar) {
            workspace(.fonts, String(localized: "Písma", comment: "Workspace tab: the list of font cards"), key: "1")
            workspace(.foundries, String(localized: "Písmolijny", comment: "Workspace tab: fonts organised in folders by foundry"), key: "2")
            workspace(.pairing, String(localized: "Párování", comment: "Workspace tab: Pairing Studio, which suggests font combinations"), key: "3")
            workspace(.discover, "Google Fonts", key: "4")
            workspace(.typography, String(localized: "Typografie", comment: "Workspace tab: short articles about typography, with buttons that set filters in the library"), key: "5")
            Divider()
            Button(String(localized: "Zvětšit náhled", comment: "Button and shortcut that makes the preview text larger")) {
                library?.previewSize.wrappedValue = min(160, (library?.previewSize.wrappedValue ?? 72) + 8)
            }
            .keyboardShortcut("=")
            .disabled(library == nil)
            Button(String(localized: "Zmenšit náhled", comment: "Button and shortcut that makes the preview text smaller")) {
                library?.previewSize.wrappedValue = max(24, (library?.previewSize.wrappedValue ?? 72) - 8)
            }
            .keyboardShortcut("-")
            .disabled(library == nil)
            Toggle(String(localized: "Negativ", comment: "Preview mode toggle: light text on dark background"),
                   isOn: Binding(get: { library?.negative ?? false }, set: { _ in library?.toggleNegative() }))
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(library == nil)
            Toggle(String(localized: "Porovnání", comment: "Title of the comparison shelf where pinned font styles are shown side by side"),
                   isOn: Binding(get: { library?.comparison.wrappedValue ?? false }, set: { library?.comparison.wrappedValue = $0 }))
                .keyboardShortcut("p", modifiers: [.command, .shift])
                .disabled(library == nil)
            Divider()
        }
    }

    private func workspace(_ value: Workspace, _ title: String, key: KeyEquivalent) -> some View {
        Toggle(title, isOn: Binding(get: { library?.workspace.wrappedValue == value }, set: { if $0 { library?.workspace.wrappedValue = value } }))
            .keyboardShortcut(key)
            .disabled(library == nil)
    }
}
