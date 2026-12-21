import AppKit
import Observation
import SwiftUI

/// The articles shipped in the app bundle, read once.
@MainActor
enum GuideStore {
    static let loaded: (articles: [GuideArticle], problems: [String]) = {
        guard let folder = Bundle.main.resourceURL?.appendingPathComponent("Typography", isDirectory: true) else { return ([], []) }
        return GuideLibrary.load(from: folder)
    }()

    /// The base language code used by the app interface.
    static var interfaceLanguage: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return String(code.split(separator: "-").first ?? "en")
    }

    static var languages: [String] {
        Set(loaded.articles.map(\.language)).sorted {
            languageName($0).localizedStandardCompare(languageName($1)) == .orderedAscending
        }
    }

    static func languageName(_ code: String) -> String {
        Locale(identifier: interfaceLanguage).localizedString(forIdentifier: code) ?? code
    }

    static var defaultLanguage: String {
        let available = languages
        return ([interfaceLanguage] + Locale.preferredLanguages.map {
            String($0.split(separator: "-").first ?? "")
        } + ["en"]).first(where: available.contains) ?? available.first ?? "en"
    }

}

/// Shown above the list while the filters an article set are still in place.
struct GuideBanner: View {
    let title: String
    let clear: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 10) {
            LibraryIcon(name: "list-filter", size: 13).foregroundStyle(LibraryTheme.accent(scheme))
            Text("Filtry z článku „\(title)“", comment: "Banner above the font list. %@ is the title of the typography article that set the filters")
                .font(.system(size: 12, weight: .medium)).lineLimit(1)
            Button(action: clear) {
                Text("Zrušit filtry", comment: "Button on the banner that clears the filters an article set")
            }
            .buttonStyle(WorkspaceButtonStyle(compact: true))
        }
        .padding(.leading, 12).padding(.trailing, 4)
        .frame(minHeight: 34)
        .background(Capsule().fill(LibraryTheme.accent(scheme).opacity(0.1)))
        .overlay { Capsule().strokeBorder(LibraryTheme.accent(scheme).opacity(0.45)).allowsHitTesting(false) }
        .accessibilityElement(children: .combine)
    }
}

/// The Typography workspace: an index of article cards by category, and a reading view for the one opened.
struct TypographyWorkspace: View {
    @Binding var workspace: Workspace
    /// Carries out a button of an article, with the article's title for the banner it leaves behind.
    let apply: (GuideAction, String) -> Void
    @State private var query = ""
    @State private var open: String?
    @State private var language = GuideStore.defaultLanguage
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var secondary: Color { LibraryTheme.secondary(scheme) }

    private var articles: [GuideArticle] {
        let words = query.split(whereSeparator: \.isWhitespace)
        return GuideLibrary.articles(GuideStore.loaded.articles, in: language).filter { article in
            let text = article.title + " " + article.summary + " " + article.category + " " + GuideParser.plainText(of: article.blocks)
            return words.allSatisfy { text.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
    }

    private var categories: [(name: String, items: [GuideArticle])] {
        var order: [String] = []
        for article in articles where !order.contains(article.category) { order.append(article.category) }
        return order.map { name in (name, articles.filter { $0.category == name }) }
    }

    private static func key(_ article: GuideArticle) -> String { article.language + "/" + article.id }

    private var opened: GuideArticle? {
        guard let open else { return nil }
        return GuideStore.loaded.articles.first { Self.key($0) == open }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Hairline()
            Group {
                if let opened {
                    reading(opened)
                } else {
                    index
                }
            }
            .transition(.opacity)
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: open)
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            WorkspaceTabs(selection: $workspace)
            if opened != nil {
                Button { open = nil } label: {
                    HStack(spacing: 6) {
                        Text(verbatim: "‹").font(.system(size: 15, weight: .medium))
                        Text("Typografie", comment: "Title of the typography workspace").font(.system(size: 12.5, weight: .medium))
                    }
                    .foregroundStyle(secondary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel(String(localized: "Zpět na přehled článků", comment: "VoiceOver label of the back button in a typography article"))
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    Text("Typografie", comment: "Title of the typography workspace").font(LibraryTheme.heading(size: 32)).accessibilityAddTraits(.isHeader)
                    Text(verbatim: Plural.articles(articles.count)).font(LibraryTheme.heading(size: 22)).foregroundStyle(secondary).monospacedDigit()
                }
                .lineLimit(1)
                toolbar
            }
        }
        .padding(.horizontal, 32).padding(.top, 40).padding(.bottom, 16)
    }

    private var toolbar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 8) {
                LibraryIcon(name: "search", size: 14).foregroundStyle(secondary)
                TextField(text: $query) { Text("Hledat v článcích", comment: "Placeholder of the search field in the typography workspace") }
                    .textFieldStyle(.plain)
                    .accessibilityLabel(String(localized: "Hledat v článcích", comment: "Placeholder of the search field in the typography workspace"))
                if !query.isEmpty {
                    Button { query = "" } label: { LibraryIcon(name: "x", size: 12).modifier(MinimumTarget()) }
                        .buttonStyle(.plain).accessibilityLabel(String(localized: "Vymazat hledání", comment: "VoiceOver label of the clear search button"))
                }
            }
            .padding(.horizontal, 14).frame(width: 300, height: 34)
            .overlay { Capsule().strokeBorder(LibraryTheme.control(scheme)) }
            Picker("Jazyk článků", selection: $language) {
                ForEach(GuideStore.languages, id: \.self) { code in
                    Text(GuideStore.languageName(code)).tag(code)
                }
            }
            .pickerStyle(.menu)
            .fixedSize()
            Spacer(minLength: 0)
        }
    }

    // MARK: Index

    private var index: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                ForEach(categories, id: \.name) { category in
                    VStack(alignment: .leading, spacing: 14) {
                        SectionLabel(category.name, color: LibraryTheme.accent(scheme))
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 280, maximum: 420), spacing: 12, alignment: .top)], spacing: 12) {
                            ForEach(category.items) { article in
                                ArticleCard(article: article) { open = Self.key(article) }
                            }
                        }
                    }
                }
                if articles.isEmpty {
                    Text("Žádný článek", comment: "Shown in the typography workspace when no article matches").font(.system(size: 13)).foregroundStyle(secondary)
                }
            }
            .padding(.horizontal, 32).padding(.vertical, 24)
        }
    }

    // MARK: Reading

    private func reading(_ article: GuideArticle) -> some View {
        let all = articles
        let position = all.firstIndex { Self.key($0) == Self.key(article) }
        let previous = position.flatMap { $0 > 0 ? all[$0 - 1] : nil }
        let next = position.flatMap { $0 + 1 < all.count ? all[$0 + 1] : nil }
        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                TypographyArticleView(article: article, apply: apply)
                    .padding(.horizontal, 48).padding(.vertical, 40)
                    .background(LibraryTheme.card(scheme), in: RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous))
                HStack(alignment: .top, spacing: 12) {
                    if let previous { neighbour(previous, label: String(localized: "Předchozí", comment: "Typography: the article before this one")) }
                    if let next { neighbour(next, label: String(localized: "Další", comment: "Typography: the article after this one"), trailing: true) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 32).padding(.vertical, 24)
        }
        .id(Self.key(article))
    }

    /// The next article reads from the right edge, towards where it leads.
    private func neighbour(_ article: GuideArticle, label: String, trailing: Bool = false) -> some View {
        Button { open = Self.key(article) } label: {
            VStack(alignment: trailing ? .trailing : .leading, spacing: 4) {
                SectionLabel(label)
                Text(GuideParser.typeset(article.title, language: article.language)).font(LibraryTheme.heading(size: 17)).lineLimit(2).multilineTextAlignment(trailing ? .trailing : .leading)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: trailing ? .topTrailing : .topLeading)
            .overlay { RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous).strokeBorder(LibraryTheme.rule(scheme)) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private extension GuideArticle {
    var readingMinutes: Int {
        max(1, Int((Double(GuideParser.plainText(of: blocks).split(separator: " ").count) / 180).rounded()))
    }
}

/// One article in the index: its category, title, first line and how long it takes to read.
private struct ArticleCard: View {
    let article: GuideArticle
    let open: () -> Void
    @State private var hovering = false
    @Environment(\.colorScheme) private var scheme

    private var hasButtons: Bool {
        GuideParser.linkTargets(in: article.blocks).contains { $0.hasPrefix("glyfontix:filter") }
    }

    var body: some View {
        let secondary = LibraryTheme.secondary(scheme)
        Button(action: open) {
            VStack(alignment: .leading, spacing: 10) {
                Text(GuideParser.typeset(article.title, language: article.language)).font(LibraryTheme.heading(size: 21)).lineLimit(3).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(GuideParser.typeset(article.summary, language: article.language)).font(.system(size: 12.5)).foregroundStyle(secondary).lineLimit(3).multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                HStack(spacing: 10) {
                    Text(String(localized: "\(article.readingMinutes) min čtení", comment: "Typography card: reading time. %lld is minutes"))
                    if hasButtons {
                        HStack(spacing: 4) {
                            LibraryIcon(name: "list-filter", size: 11)
                            Text("Ukáže písma v knihovně", comment: "Typography card: the article has buttons that set filters")
                        }
                    }
                }
                .font(.system(size: 11)).foregroundStyle(secondary)
            }
            .padding(22)
            .frame(maxWidth: .infinity, minHeight: 150, maxHeight: .infinity, alignment: .topLeading)
            .background(LibraryTheme.card(scheme), in: RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: LibraryTheme.cardRadius, style: .continuous)
                    .strokeBorder(LibraryTheme.accent(scheme).opacity(hovering ? 0.7 : 0), lineWidth: 1.5)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .accessibilityHint(article.summary)
    }
}

struct TypographyArticleView: View {
    let article: GuideArticle?
    let apply: (GuideAction, String) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let article {
            content(article)
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.openURL, OpenURLAction { url in open(url, article: article) })
        }
    }

    private func open(_ url: URL, article: GuideArticle) -> OpenURLAction.Result {
        if url.scheme == "https" {
            NSWorkspace.shared.open(url)
        } else if let action = GuideAction.parse(url) {
            apply(action, article.title)
        }
        return .handled
    }
    @ViewBuilder
    private func content(_ article: GuideArticle) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel("\(article.category) · " + String(localized: "\(article.readingMinutes) min čtení", comment: "Typography card: reading time. %lld is minutes"),
                             color: LibraryTheme.accent(scheme))
                Text(GuideParser.typeset(article.title, language: article.language)).font(LibraryTheme.heading(size: 30))
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                if !article.summary.isEmpty {
                    Text(GuideParser.typeset(article.summary, language: article.language)).font(.system(size: 17)).lineSpacing(4)
                        .foregroundStyle(LibraryTheme.secondary(scheme)).fixedSize(horizontal: false, vertical: true)
                }
            }
            Hairline()
            ForEach(Array(article.blocks.enumerated()), id: \.offset) { _, block in blockView(block, article: article) }
            if !article.links.isEmpty {
                Hairline()
                SectionLabel(String(localized: "Číst dál", comment: "Heading above the books and websites at the end of a typography article"))
                ForEach(article.links, id: \.url) { link in
                    VStack(alignment: .leading, spacing: 2) {
                        Link(destination: link.url) {
                            HStack(spacing: 4) {
                                Text(link.title).font(.system(size: 13.5, weight: .semibold))
                                Image(systemName: "arrow.up.right").font(.system(size: 9, weight: .semibold)).accessibilityHidden(true)
                            }
                        }
                        if !link.note.isEmpty { Text(link.note).font(.system(size: 12.5)).foregroundStyle(LibraryTheme.secondary(scheme)) }
                    }
                }
            }
        }
        .tint(LibraryTheme.accent(scheme))
    }

    /// Inline Markdown. A ~~struck~~ fragment is a spelling to avoid: set in muted red with a fine line, never a heavy one over the letters.
    private func inline(_ source: String) -> Text {
        let text = GuideParser.typeset(source, language: article?.language ?? "")
        var value = (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
        for run in value.runs where run.inlinePresentationIntent?.contains(.strikethrough) == true {
            value[run.range].foregroundColor = ExampleStyle.bad(scheme)
            value[run.range].strikethroughStyle = .single
        }
        return Text(value)
    }

    /// A paragraph that is only one in-app link stands as a button.
    private func button(in text: String) -> (title: String, url: URL)? {
        guard text.hasPrefix("["), text.hasSuffix(")"), let split = text.range(of: "](glyfontix:") else { return nil }
        let title = String(text[text.index(after: text.startIndex)..<split.lowerBound])
        let address = String(text[text.index(split.lowerBound, offsetBy: 2)..<text.index(before: text.endIndex)])
        guard !title.contains("]"), !address.contains(")"), let url = URL(string: address) else { return nil }
        return (title, url)
    }

    @ViewBuilder
    private func blockView(_ block: GuideBlock, article: GuideArticle) -> some View {
        switch block {
        case .heading(let text):
            inline(text).font(.system(size: 18, weight: .semibold)).padding(.top, 12).accessibilityAddTraits(.isHeader)
        case .paragraph(let text):
            if let (title, url) = button(in: text) {
                Button { _ = open(url, article: article) } label: { Text(title) }
                    .buttonStyle(WorkspaceButtonStyle())
            } else {
                inline(text).font(.system(size: 15)).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
            }
        case .bullets(let items):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: "•").foregroundStyle(LibraryTheme.accent(scheme))
                        inline(item).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .font(.system(size: 15))
        case .numbered(let items):
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(verbatim: "\(index + 1).").monospacedDigit().foregroundStyle(LibraryTheme.accent(scheme))
                        inline(item).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .font(.system(size: 15))
        case .examples(let rows):
            ExampleTable(rows: rows, inline: inline)
        case .table(let header, let rows):
            GuideTable(header: header, rows: rows, inline: inline)
        case .figure(let figure, let caption, let labels):
            TypographyFigure(figure: figure, caption: GuideParser.typeset(caption, language: article.language),
                             labels: labels, language: article.language)
        case .quote(let text):
            inline(text).font(.system(size: 15).italic()).lineSpacing(4).foregroundStyle(LibraryTheme.secondary(scheme))
                .padding(.leading, 14)
                .overlay(alignment: .leading) { Rectangle().fill(LibraryTheme.accent(scheme)).frame(width: 2) }
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Colours for right and wrong spellings. Both pass 4.5 : 1 as text on the card.
private enum ExampleStyle {
    static func good(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.55, green: 0.82, blue: 0.62) : Color(red: 0.12, green: 0.45, blue: 0.27)
    }
    static func bad(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.96, green: 0.58, blue: 0.54) : Color(red: 0.70, green: 0.22, blue: 0.20)
    }
}

/// Right and wrong spellings side by side: what to write on the left, what not to on its line below, the reason on the right.
private struct ExampleTable: View {
    let rows: [GuideExample]
    let inline: (String) -> Text
    @Environment(\.colorScheme) private var scheme

    /// Spaces inside a sample stay together, so a value never breaks away from its unit.
    private func sample(_ text: String) -> String {
        text.replacingOccurrences(of: " ", with: "\u{00A0}")
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 { Rectangle().fill(LibraryTheme.rule(scheme)).frame(height: 1) }
                HStack(alignment: .top, spacing: 18) {
                    VStack(alignment: .leading, spacing: 7) {
                        ForEach(Array(row.good.enumerated()), id: \.offset) { _, text in
                            mark("checkmark", color: ExampleStyle.good(scheme)) {
                                Text(verbatim: sample(text)).font(.system(size: 15, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.85)
                            }
                        }
                        ForEach(Array(row.bad.enumerated()), id: \.offset) { _, text in
                            mark("xmark", color: ExampleStyle.bad(scheme)) {
                                Text(verbatim: sample(text)).font(.system(size: 14))
                                    .strikethrough(true, color: ExampleStyle.bad(scheme).opacity(0.55))
                                    .foregroundStyle(ExampleStyle.bad(scheme))
                            }
                        }
                    }
                    .frame(width: 220, alignment: .leading)
                    if !row.note.isEmpty {
                        inline(row.note).font(.system(size: 13)).lineSpacing(3)
                            .foregroundStyle(LibraryTheme.secondary(scheme))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Spacer(minLength: 0)
                    }
                }
                .padding(.vertical, 11).padding(.horizontal, 14)
            }
        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(LibraryTheme.surface(scheme).opacity(scheme == .dark ? 0.55 : 0.7)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(LibraryTheme.rule(scheme), lineWidth: 1))
        .accessibilityElement(children: .contain)
    }

    private func mark<Content: View>(_ symbol: String, color: Color, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Image(systemName: symbol).font(.system(size: 9.5, weight: .heavy)).foregroundStyle(color)
                .frame(width: 18, height: 18).background(Circle().fill(color.opacity(0.14)))
                .accessibilityLabel(symbol == "checkmark" ? String(localized: "Správně", comment: "Typography example: the recommended spelling")
                                                           : String(localized: "Špatně", comment: "Typography example: the spelling to avoid"))
            content()
        }
    }
}

/// A reference table: column names on top, a hairline between rows. A lone sign is set large enough to compare.
private struct GuideTable: View {
    let header: [String]
    let rows: [[String]]
    let inline: (String) -> Text
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 18, verticalSpacing: 9) {
            GridRow {
                // The last column takes the rest of the width.
                ForEach(Array(header.enumerated()), id: \.offset) { index, cell in
                    SectionLabel(cell).frame(maxWidth: index == header.count - 1 ? .infinity : nil, alignment: .leading)
                }
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                Hairline().gridCellUnsizedAxes(.horizontal)
                GridRow {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                        Group {
                            // A sign by itself is shown as written: "-" alone would read as Markdown.
                            if cell.count == 1 { Text(verbatim: cell).font(.system(size: 20, weight: .semibold)) }
                            else { inline(cell).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true) }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12).padding(.horizontal, 14)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(LibraryTheme.surface(scheme).opacity(scheme == .dark ? 0.55 : 0.7)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(LibraryTheme.rule(scheme), lineWidth: 1))
        .accessibilityElement(children: .contain)
    }
}
