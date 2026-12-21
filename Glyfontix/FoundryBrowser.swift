import AppKit
import CoreText
import SwiftUI
import UniformTypeIdentifiers

/// One foundry of the current source, as a folder.
struct FoundryFolder: Identifiable, Hashable {
    /// "" stands for families whose files name no foundry.
    let name: String
    let families: [String]
    var id: String { name }
}

/// Logos the user dropped onto foundry folders, kept in Application Support. Glyfontix ships none:
/// foundry logos are their owners' marks, so each user brings the ones they are entitled to use.
@MainActor @Observable final class FoundryLogos {
    static let shared = FoundryLogos()
    private(set) var revision = 0
    private var cache: [String: NSImage] = [:]

    /// Where the logos are kept; a restored backup copies its own here.
    var folder: URL {
        URL.applicationSupportDirectory.appending(path: "Glyfontix/FoundryLogos", directoryHint: .isDirectory)
    }

    /// Forgets what was read, after logos were added from a backup.
    func reload() { cache.removeAll(); revision += 1 }

    private static let kinds = ["svg", "pdf", "png"]

    private func candidates(for foundry: String) -> [URL] {
        let stem = foundry.replacingOccurrences(of: "/", with: "-")
        return Self.kinds.map { folder.appending(path: "\(stem).\($0)") }
    }

    private func file(for foundry: String) -> URL? {
        candidates(for: foundry).first { FileManager.default.fileExists(atPath: $0.path) }
    }

    func logo(for foundry: String) -> NSImage? {
        _ = revision
        if let image = cache[foundry] { return image }
        guard let url = file(for: foundry), let image = NSImage(contentsOf: url) else { return nil }
        // Drawn as a template: every logo takes the card's ink, one colour like the rest of the app.
        image.isTemplate = true
        cache[foundry] = image
        return image
    }

    func hasLogo(_ foundry: String) -> Bool { file(for: foundry) != nil }

    @discardableResult func setLogo(_ source: URL, for foundry: String) -> Bool {
        let ext = source.pathExtension.lowercased()
        guard Self.kinds.contains(ext), NSImage(contentsOf: source) != nil else { return false }
        let files = FileManager.default
        // The new logo is copied first, so a failed copy never costs the old one.
        let staging = folder.appending(path: ".\(UUID().uuidString).\(ext)")
        do {
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            try files.copyItem(at: source, to: staging)
        } catch {
            try? files.removeItem(at: staging)
            return false
        }
        guard removeLogo(for: foundry) else {
            try? files.removeItem(at: staging)
            return false
        }
        defer { cache[foundry] = nil; revision += 1 }
        guard let target = candidates(for: foundry).first(where: { $0.pathExtension == ext }),
              (try? files.moveItem(at: staging, to: target)) != nil else {
            try? files.removeItem(at: staging)
            return false
        }
        return true
    }

    /// Removes every logo file of the foundry; false if one of them could not be removed.
    @discardableResult func removeLogo(for foundry: String) -> Bool {
        var removed = true
        for url in candidates(for: foundry) where FileManager.default.fileExists(atPath: url.path) {
            do { try FileManager.default.removeItem(at: url) } catch { removed = false }
        }
        cache[foundry] = nil
        revision += 1
        return removed
    }
}

/// The Foundries workspace before a folder is opened: every foundry as a tile, largest first.
struct FoundryBrowser: View {
    let folders: [FoundryFolder]
    let familyCount: Int
    let entry: (String) -> LibraryFamily.Entry?
    @Binding var workspace: Workspace
    let open: (String) -> Void
    @State private var query = ""
    @Environment(\.colorScheme) private var scheme

    private var secondary: Color { LibraryTheme.secondary(scheme) }

    /// A search for a family finds its foundry too: "Helvetica" opens the way to Linotype.
    private var shown: [FoundryFolder] {
        let terms = query.searchKey.split(whereSeparator: \.isWhitespace)
        guard !terms.isEmpty else { return folders }
        return folders.filter { folder in
            let text = ([FoundryBrowser.title(folder.name)] + folder.families).joined(separator: " ").searchKey
            return terms.allSatisfy { text.contains($0) }
        }
    }

    static func title(_ name: String) -> String {
        name.isEmpty ? String(localized: "Neuvedená", comment: "Foundry folder for families whose files name no foundry") : name
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Hairline()
            if shown.isEmpty {
                VStack(spacing: 10) {
                    LibraryIcon(name: "search", size: 22).foregroundStyle(secondary)
                    Text(String(localized: "Žádná písmolijna", comment: "Foundries workspace: nothing matches the search")).font(.system(size: 15, weight: .semibold))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 210, maximum: 320), spacing: 14)], spacing: 14) {
                        ForEach(shown) { folder in
                            FoundryTile(folder: folder, sample: folder.families.first.flatMap(entry)) { open(folder.name) }
                        }
                    }
                    .padding(.horizontal, 32)
                    .padding(.vertical, 24)
                }
            }
        }
    }

    /// "2 foundries · 7 families", plus the families whose fonts name no foundry, which have a tile of their own.
    private var summary: String {
        var parts = [Plural.foundries(folders.filter { !$0.name.isEmpty }.count), Plural.families(familyCount)]
        let unlisted = folders.filter { $0.name.isEmpty }.reduce(0) { $0 + $1.families.count }
        if unlisted > 0 {
            parts.append(String(localized: "\(unlisted) bez uvedení", comment: "Foundries header: number of families whose fonts name no foundry"))
        }
        return parts.joined(separator: " · ")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            WorkspaceTabs(selection: $workspace)
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text(String(localized: "Písmolijny", comment: "Foundries workspace page title")).font(LibraryTheme.heading(size: 32)).accessibilityAddTraits(.isHeader)
                Text(verbatim: summary)
                    .font(LibraryTheme.heading(size: 22)).foregroundStyle(secondary).monospacedDigit()
            }
            .lineLimit(1)
            HStack(spacing: 8) {
                LibraryIcon(name: "search", size: 14).foregroundStyle(secondary)
                TextField(text: $query) { Text(String(localized: "Hledat písmolijnu nebo rodinu", comment: "Placeholder of the search field in the Foundries workspace")) }
                    .textFieldStyle(.plain)
                    .accessibilityLabel(String(localized: "Hledat písmolijnu nebo rodinu", comment: "Placeholder of the search field in the Foundries workspace"))
            }
            .padding(.horizontal, 14)
            .frame(width: 300, height: 34)
            .modifier(WorkspaceField())
        }
        .padding(.horizontal, 32)
        .padding(.top, 40)
        .padding(.bottom, 16)
    }
}

/// A foundry folder: its logo if the user gave one, otherwise "Aa" set in one of its families,
/// then the name and how many families it holds. A logo file dropped on the tile becomes its logo.
private struct FoundryTile: View {
    let folder: FoundryFolder
    let sample: LibraryFamily.Entry?
    let open: () -> Void
    @State private var hovering = false
    @State private var targeted = false
    @State private var font: CTFontBox?
    @Environment(\.colorScheme) private var scheme
    private let logos = FoundryLogos.shared

    private struct CTFontBox: @unchecked Sendable { let font: CTFont }

    var body: some View {
        let ink = LibraryTheme.ink(scheme)
        let secondary = LibraryTheme.secondary(scheme)
        Button(action: open) {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .bottomLeading) {
                    Color.clear
                    if let logo = logos.logo(for: folder.name) {
                        Image(nsImage: logo).resizable().aspectRatio(contentMode: .fit)
                            .frame(maxWidth: 150, maxHeight: 54, alignment: .bottomLeading)
                    } else if let font {
                        Text(verbatim: "Aa").font(Font(font.font)).lineLimit(1).fixedSize()
                    } else if folder.name.isEmpty {
                        Text(verbatim: "?").font(LibraryTheme.heading(size: 44)).foregroundStyle(secondary)
                    }
                }
                .frame(height: 70, alignment: .bottomLeading)
                .clipped()
                Spacer(minLength: 14)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(FoundryBrowser.title(folder.name)).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(folder.families.count, format: .number).font(.system(size: 11.5).monospacedDigit()).foregroundStyle(secondary)
                }
                Text(folder.families.prefix(3).joined(separator: ", "))
                    .font(.system(size: 11.5)).foregroundStyle(secondary).lineLimit(1).padding(.top, 3)
            }
            .foregroundStyle(ink)
            .padding(18)
            .frame(height: 168)
            .background(LibraryTheme.card(scheme), in: RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous)
                    .strokeBorder(LibraryTheme.accent(scheme), lineWidth: targeted ? 2 : 0)
            }
            .shadow(color: .black.opacity(hovering ? 0.08 : 0), radius: 14, y: 6)
            .offset(y: hovering ? -2 : 0)
            .contentShape(RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.18), value: hovering)
        .help(String(localized: "Otevřít písmolijnu. Logo ve formátu SVG, PDF nebo PNG sem můžete přetáhnout.", comment: "Tooltip of a foundry folder"))
        .accessibilityLabel(Text(verbatim: "\(FoundryBrowser.title(folder.name)), \(Plural.families(folder.families.count))"))
        .contextMenu {
            if !folder.name.isEmpty {
                Button(String(localized: "Vybrat logo…", comment: "Context menu of a foundry folder: choose a logo file")) { chooseLogo() }
                if logos.hasLogo(folder.name) {
                    Button(String(localized: "Odebrat logo", comment: "Context menu of a foundry folder: remove its logo")) { logos.removeLogo(for: folder.name) }
                }
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard !folder.name.isEmpty, let url = urls.first else { return false }
            return logos.setLogo(url, for: folder.name)
        } isTargeted: { targeted = $0 && !folder.name.isEmpty }
        .task(id: sample?.id) {
            guard let sample else { return }
            let source = sample.searchEntry
            let result = await Task.detached(priority: .utility) { FontSearch.font(for: source, size: 46).map(CTFontBox.init) }.value
            guard !Task.isCancelled else { return }
            font = result
        }
    }

    private func chooseLogo() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.svg, .pdf, .png]
        panel.message = String(localized: "Vyberte jednobarevné logo písmolijny \(folder.name).", comment: "Open panel message when choosing a foundry logo. %@ is the foundry")
        if panel.runModal() == .OK, let url = panel.url { logos.setLogo(url, for: folder.name) }
    }
}

/// "Písmolijny › Monotype" above an opened folder; the first step goes back to all foundries.
struct FoundryBreadcrumbs: View {
    let foundry: String
    let back: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 6) {
            Button(action: back) {
                Text(String(localized: "Písmolijny", comment: "Foundries workspace page title"))
                    .underline(false)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(LibraryTheme.secondary(scheme))
            .keyboardShortcut("[", modifiers: .command)
            .help(String(localized: "Zpět na všechny písmolijny (⌘[)", comment: "Tooltip of the first breadcrumb in an opened foundry"))
            Text(verbatim: "›").foregroundStyle(LibraryTheme.secondary(scheme)).accessibilityHidden(true)
            // The current step on a Saffron label: dark text on the yellow keeps 10 : 1, where yellow text
            // on the light surface would fall to about 1.6 : 1 (WCAG 1.4.3).
            Text(FoundryBrowser.title(foundry))
                .foregroundStyle(LibraryTheme.carbon)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(LibraryTheme.sun, in: Capsule())
        }
        .font(.system(size: 12, weight: .medium))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Umístění", comment: "VoiceOver label of the breadcrumbs"))
    }
}

/// Back from the look-alikes to the list they were found from; the chosen family on the Saffron label.
struct SimilarBreadcrumbs: View {
    let source: String
    let family: String
    let back: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 6) {
            Button(action: back) { Text(source).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .foregroundStyle(LibraryTheme.secondary(scheme))
                .keyboardShortcut("[", modifiers: .command)
                .help(String(localized: "Zpět na „\(source)“ (⌘[)", comment: "Tooltip of the first breadcrumb above look-alike families. %@ is the list it returns to"))
            Text(verbatim: "›").foregroundStyle(LibraryTheme.secondary(scheme)).accessibilityHidden(true)
            Text(String(localized: "Podobné jako \(family)", comment: "Breadcrumb above look-alike families. %@ is the family they look like"))
                .foregroundStyle(LibraryTheme.carbon)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(LibraryTheme.sun, in: Capsule())
        }
        .font(.system(size: 12, weight: .medium))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Umístění", comment: "VoiceOver label of the breadcrumbs"))
    }
}
