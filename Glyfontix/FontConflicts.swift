import AppKit
import CoreText
import SwiftUI

struct FontConflict: Identifiable {
    struct Copy: Identifiable {
        let postScriptName: String
        let record: FontRecord?
        let file: URL?
        let system: SystemFont?
        let isResolved: Bool
        var id: String { record?.id ?? "system|\(file?.path ?? "")" }
        var name: String { record?.originalName ?? file?.lastPathComponent ?? postScriptName }
        var origin: String {
            system?.origin ?? String(localized: "Knihovna Glyfontixu", comment: "Origin of a font copy stored in the Glyfontix library (conflict sheet)")
        }

        func version() -> String? {
            let font: CTFont
            if system != nil {
                if let file {
                    let descriptors = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor] ?? []
                    guard let descriptor = descriptors.first(where: { CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String == postScriptName }) else { return nil }
                    font = CTFontCreateWithFontDescriptor(descriptor, 12, nil)
                    guard (CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL).map(FontActivation.normalized) == FontActivation.normalized(file) else { return nil }
                } else {
                    font = CTFontCreateWithName(postScriptName as CFString, 12, nil)
                    guard CTFontCopyPostScriptName(font) as String == postScriptName else { return nil }
                }
            } else {
                guard let file, let source = CGDataProvider(url: file as CFURL), let graphics = CGFont(source) else { return nil }
                font = CTFontCreateWithGraphicsFont(graphics, 12, nil, nil)
            }
            return CTFontCopyName(font, kCTFontVersionNameKey) as String?
        }
    }

    let id: String
    let copies: [Copy]
}

struct FontConflictSheet: View {
    let model: LibraryModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var selected: String?
    @State private var query = ""
    @State private var error: String?
    @State private var working = false
    @State private var loading = true
    @State private var externalCopies: [String: [SystemFont]] = [:]
    @State private var revision = 0
    /// The copy waiting for the Trash confirmation, asked inside this window: an app-modal alert could open
    /// on another Space and leave the app looking frozen.
    @State private var trashing: FontRecord?

    private var conflicts: [FontConflict] { model.fontConflicts(registered: externalCopies) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(String(localized: "Duplicity a konflikty", comment: "Title of the sheet listing styles with several copies (duplicates and version conflicts)")).font(LibraryTheme.heading(size: 23))
                Spacer()
                if working {
                    // Changing a copy reloads the library and the fonts of macOS, which takes a moment with many fonts.
                    ProgressView().controlSize(.small)
                        .accessibilityLabel(String(localized: "Probíhá…", comment: "VoiceOver value of the activation bolt while the change runs"))
                }
                Button(String(localized: "Hotovo", comment: "Button that closes a sheet")) { dismiss() }.keyboardShortcut(.defaultAction)
            }
            if conflicts.isEmpty && loading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if conflicts.isEmpty {
                // The same quiet empty state as the library's, centred in the room the window leaves.
                VStack(spacing: 10) {
                    LibraryIcon(name: "check", size: 30).foregroundStyle(LibraryTheme.accent(scheme))
                    Text(String(localized: "Žádné konflikty", comment: "Empty state of the duplicates and conflicts sheet")).font(LibraryTheme.heading(size: 22))
                    Text(String(localized: "Každý řez má v knihovně i v macOS jedinou kopii. Až se objeví další, najdete je tady.", comment: "Explanation under the empty state of the duplicates and conflicts window"))
                        .font(.callout).foregroundStyle(LibraryTheme.secondary(scheme)).frame(maxWidth: 360)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.bottom, 40)
            } else {
                HStack(spacing: 0) {
                    VStack(spacing: 6) {
                        TextField(String(localized: "Hledat PostScript název", comment: "Search field placeholder in the conflicts sheet; filters by PostScript name"), text: $query)
                            .textFieldStyle(.roundedBorder).padding(.horizontal, 6)
                        List(selection: $selected) {
                            ForEach(conflicts.filter { query.isEmpty || $0.id.searchKey.contains(query.searchKey) }) { conflict in
                                Text(conflict.id).lineLimit(1).truncationMode(.middle).tag(conflict.id)
                            }
                        }
                    }
                    .frame(width: 230)
                    Divider()
                    ScrollView {
                        if let conflict = conflicts.first(where: { $0.id == selected }) {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(conflict.id).font(LibraryTheme.heading(size: 18)).textSelection(.enabled)
                                Text(String(localized: "Glyfontix používá upřednostněnou kopii při hromadné a automatické aktivaci. Aktivací konkrétní kopie nahradíte případný aktivní protějšek z knihovny.", comment: "Explanation above the copies of one style in the conflicts sheet"))
                                    .font(.callout).foregroundStyle(.secondary)
                                ForEach(conflict.copies) { copy in
                                    copyCard(copy)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(20)
        .frame(minWidth: 680, idealWidth: 805, minHeight: 420, idealHeight: 525)
        .background(LibraryTheme.surface(scheme))
        .foregroundStyle(LibraryTheme.ink(scheme))
        .task(id: ScanRequest(revision: revision, libraryRevision: model.libraryRevision)) {
            model.refreshActivation()
            await model.refreshSystem()
            let copies = await model.registeredExternalCopies()
            guard !Task.isCancelled else { return }
            externalCopies = copies
            loading = false
        }
        .onReceive(DistributedNotificationCenter.default().publisher(for: Notification.Name(kCTFontManagerRegisteredFontsChangedNotification as String))) { _ in
            revision &+= 1
        }
        .onChange(of: conflicts.map(\.id), initial: true) {
            if !conflicts.contains(where: { $0.id == selected }) { selected = conflicts.first?.id }
        }
        .confirmationDialog(trashing.map { String(localized: "Přesunout \($0.originalName) do koše?", comment: "Confirmation title before trashing a font copy. %@ is the file name") } ?? "",
                            isPresented: Binding(get: { trashing != nil }, set: { if !$0 { trashing = nil } }),
                            presenting: trashing) { record in
            Button(String(localized: "Přesunout do koše", comment: "Button and confirmation action moving a font copy from the library to the Trash"), role: .destructive) {
                trashing = nil
                perform { try await model.trashCopy(record) }
            }
            Button(String(localized: "Zrušit", comment: "Cancel button of a confirmation"), role: .cancel) { trashing = nil }
        } message: { record in
            Text(String(localized: "Z knihovny se odebere celý soubor včetně těchto řezů: \(record.faces.map(\.postScriptName).joined(separator: ", ")).", comment: "Confirmation message before trashing a font copy. %@ lists PostScript names of the styles in the file"))
        }
        .alert(String(localized: "Změnu kopie se nepodařilo provést", comment: "Alert title when activating, deactivating or trashing a font copy failed"), isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button(String(localized: "OK", comment: "Button that dismisses an alert")) { error = nil }
        } message: { Text(error ?? "") }
    }

    private struct ScanRequest: Hashable {
        let revision: Int
        let libraryRevision: Int
    }

    private func copyCard(_ copy: FontConflict.Copy) -> some View {
        let active = copy.system != nil || copy.file.map { model.activeFiles.contains(FontActivation.normalized($0)) } == true
        let preferred = copy.record.map { model.preferredCopies[copy.postScriptName] == $0.id } == true

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(copy.name).fontWeight(.semibold).textSelection(.enabled)
                Spacer()
                Text(copy.isResolved ? String(localized: "Aktivní kopie", comment: "Status of the font copy macOS uses for a style")
                     : active ? String(localized: "Registrovaná v macOS", comment: "Status of a font copy registered in macOS but not the one in use") : String(localized: "Neaktivní kopie", comment: "Status of a font copy that is not active"))
                    .font(.caption).foregroundStyle(copy.isResolved ? Color.primary : Color.secondary)
            }
            LabeledContent(String(localized: "Zdroj", comment: "Label in a font copy card: where the copy comes from"), value: copy.origin)
            if let version = copy.version() {
                LabeledContent(String(localized: "Verze", comment: "Label in a font copy card: the font's version string"), value: version)
            }
            if let record = copy.record {
                LabeledContent(String(localized: "Původní umístění", comment: "Label in a font copy card: where the file was imported from")) {
                    if record.sources.isEmpty {
                        Text(String(localized: "Při importu nezaznamenáno", comment: "Value when the original location of an imported font copy was not recorded"))
                    } else {
                        Text(record.sources.joined(separator: "\n")).textSelection(.enabled)
                    }
                }
                if preferred {
                    Label(String(localized: "Upřednostněná v Glyfontixu", comment: "Badge on the font copy Glyfontix prefers for this style"), systemImage: "checkmark")
                        .foregroundStyle(.secondary)
                }
            }
            if let file = copy.file {
                LabeledContent(String(localized: "Cesta", comment: "Label in a font copy card: file path")) {
                    Text(file.path).font(.caption).textSelection(.enabled)
                }
            }
            HStack {
                if let record = copy.record {
                    if preferred {
                        Button(String(localized: "Zrušit upřednostnění", comment: "Button that drops the preference for a font copy")) { model.clearCopyPreference(record) }
                    } else {
                        Button(String(localized: "Upřednostnit", comment: "Button that makes this font copy the preferred one for its styles")) {
                            perform { try await model.preferCopy(record, activate: false) }
                        }
                    }
                    if active {
                        Button(String(localized: "Deaktivovat kopii", comment: "Button that deactivates one font copy")) { perform { try await model.deactivateCopy(record) } }
                    } else {
                        Button(String(localized: "Aktivovat tuto kopii", comment: "Button that activates this font copy instead of other copies of the same style")) {
                            perform { try await model.preferCopy(record, activate: true) }
                        }
                        Button(String(localized: "Přesunout do koše", comment: "Button and confirmation action moving a font copy from the library to the Trash"), role: .destructive) {
                            trashing = record
                        }
                    }
                }
                if let file = copy.file {
                    Spacer()
                    Button(String(localized: "Ukázat ve Finderu", comment: "Button that reveals a font file in Finder")) {
                        NSWorkspace.shared.activateFileViewerSelecting([file])
                    }
                }
            }
            .disabled(working || model.busy)
        }
        .font(.callout)
        .padding(12)
        .background(LibraryTheme.card(scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func perform(_ action: @escaping () async throws -> Void) {
        working = true
        Task {
            defer { working = false }
            do { try await action(); revision &+= 1 }
            catch { self.error = error.localizedDescription; revision &+= 1 }
        }
    }
}
