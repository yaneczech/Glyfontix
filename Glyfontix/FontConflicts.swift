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
            system?.origin ?? String(localized: "Knihovna Glyfontixu")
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
    @State private var selected: String?
    @State private var query = ""
    @State private var error: String?
    @State private var working = false
    @State private var loading = true
    @State private var externalCopies: [String: [SystemFont]] = [:]
    @State private var revision = 0

    private var conflicts: [FontConflict] { model.fontConflicts(registered: externalCopies) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(String(localized: "Duplicity a konflikty")).font(LibraryTheme.heading(size: 23))
                Spacer()
                Button(String(localized: "Hotovo")) { dismiss() }.keyboardShortcut(.defaultAction)
            }
            if conflicts.isEmpty && loading {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if conflicts.isEmpty {
                ContentUnavailableView(String(localized: "Žádné konflikty"), systemImage: "checkmark.circle")
            } else {
                HStack(spacing: 0) {
                    VStack(spacing: 6) {
                        TextField(String(localized: "Hledat PostScript název"), text: $query)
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
                                Text(String(localized: "Glyfontix používá upřednostněnou kopii při hromadné a automatické aktivaci. Aktivací konkrétní kopie nahradíte případný aktivní protějšek z knihovny."))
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
        .padding(20)
        .frame(width: 805, height: 525)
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
        .alert(String(localized: "Změnu kopie se nepodařilo provést"), isPresented: Binding(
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
                Text(copy.isResolved ? String(localized: "Aktivní kopie")
                     : active ? String(localized: "Registrovaná v macOS") : String(localized: "Neaktivní kopie"))
                    .font(.caption).foregroundStyle(copy.isResolved ? Color.primary : Color.secondary)
            }
            LabeledContent(String(localized: "Zdroj"), value: copy.origin)
            if let version = copy.version() {
                LabeledContent(String(localized: "Verze"), value: version)
            }
            if let record = copy.record {
                LabeledContent(String(localized: "Původní umístění")) {
                    if record.sources.isEmpty {
                        Text(String(localized: "Při importu nezaznamenáno"))
                    } else {
                        Text(record.sources.joined(separator: "\n")).textSelection(.enabled)
                    }
                }
                if preferred {
                    Label(String(localized: "Upřednostněná v Glyfontixu"), systemImage: "checkmark")
                        .foregroundStyle(.secondary)
                }
            }
            if let file = copy.file {
                LabeledContent(String(localized: "Cesta")) {
                    Text(file.path).font(.caption).textSelection(.enabled)
                }
            }
            HStack {
                if let record = copy.record {
                    if preferred {
                        Button(String(localized: "Zrušit upřednostnění")) { model.clearCopyPreference(record) }
                    } else {
                        Button(String(localized: "Upřednostnit")) {
                            perform { try await model.preferCopy(record, activate: false) }
                        }
                    }
                    if active {
                        Button(String(localized: "Deaktivovat kopii")) { perform { try await model.deactivateCopy(record) } }
                    } else {
                        Button(String(localized: "Aktivovat tuto kopii")) {
                            perform { try await model.preferCopy(record, activate: true) }
                        }
                        Button(String(localized: "Přesunout do koše"), role: .destructive) {
                            let styles = record.faces.map(\.postScriptName).joined(separator: ", ")
                            guard Confirm.destructive(String(localized: "Přesunout \(record.originalName) do koše?"),
                                                      message: String(localized: "Z knihovny se odebere celý soubor včetně těchto řezů: \(styles)."),
                                                      action: String(localized: "Přesunout do koše")) else { return }
                            perform { try await model.trashCopy(record) }
                        }
                    }
                }
                if let file = copy.file {
                    Spacer()
                    Button(String(localized: "Ukázat ve Finderu")) {
                        NSWorkspace.shared.activateFileViewerSelecting([file])
                    }
                }
            }
            .disabled(working || model.busy)
        }
        .font(.callout)
        .padding(12)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 9))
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
