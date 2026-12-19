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
    @AppStorage("LibraryAppearance") private var appearance: LibraryAppearance = .light
    @AppStorage("ShowsMenuBarExtra") private var showsMenuBar = false

    init() {
        LegacyMigration.run()
        let model = LibraryModel()
        _model = State(initialValue: model)
        AppDelegate.modelReady(model)
    }

    var body: some Scene {
        Window("Glyfontix", id: "library") {
            LibraryView(model: model)
                .frame(minWidth: 920, minHeight: 560)
                .preferredColorScheme(appearance.colorScheme)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1200, height: 760)
        .commands {
            CommandGroup(after: .newItem) {
                Button(String(localized: "Přidat písma…", comment: "File menu command that opens a dialog to import font files (⌘O)"), action: model.chooseFiles)
                    .keyboardShortcut("o")
                    .disabled(model.busy)
            }
        }

        Settings {
            SettingsView(model: model)
                .preferredColorScheme(appearance.colorScheme)
        }

        MenuBarExtra(isInserted: $showsMenuBar) {
            MenuBarContent(model: model)
        } label: {
            Image(nsImage: MenuBarIcon.image)
                .accessibilityLabel(Text(verbatim: "Glyfontix"))
        }
    }
}
