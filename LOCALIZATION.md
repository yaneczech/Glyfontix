# Translating Glyfontix

All interface strings live in one file: [`Glyfontix/Resources/Localizable.xcstrings`](Glyfontix/Resources/Localizable.xcstrings) (a String Catalog). The source language is Czech. The key of every string is its Czech wording, and every string carries a comment for translators that says where it appears in the app and what the placeholders mean.

Finished languages: **Czech** and **English**.

## For translators

### Adding a language in Xcode

1. Open `Glyfontix.xcodeproj` and select `Localizable.xcstrings` in the navigator.
2. Click **+** at the bottom and choose a language.
3. Go through the strings. The **Comment** column describes the context. Xcode shows each string's state (new, translated, needs review).
4. Check how it looks: **Product → Scheme → Edit Scheme… → Run → Options → App Language**.

### Adding a language without Xcode (XLIFF)

A translation tool (Crowdin, Lokalise, Poedit, memoQ…) takes a standard XLIFF file:

```sh
xcodebuild -exportLocalizations -project Glyfontix.xcodeproj -localizationPath Localizations -exportLanguage de
```

Bring the finished translation back with:

```sh
xcodebuild -importLocalizations -project Glyfontix.xcodeproj -localizationPath Localizations/de.xcloc
```

Then add the new language to `knownRegions` in the project. In Xcode the **+** button in step 2 does that for you.

### Things to watch

- **Placeholders** `%@` (text) and `%lld` (number) must stay in the translation. You may reorder them if your language needs it (`%1$@`, `%2$lld`).
- **Counts** ("%lld families", "%lld styles", "%lld files") have forms that depend on the number. In Xcode choose **Vary by Plural** and fill in the forms your language has. Czech needs three forms (1 rodina · 2 rodiny · 5 rodin) plus "many" for decimals (1,5 rodiny).
- **Technical terms** such as OpenType, Unicode, Core Text, OTF, TTF and feature codes like `liga` or `ss01` stay as they are. The string's comment says so.
- **Examples in fields** (for instance "ď ť ů €") should be replaced with characters typical for your language.
- **The app name** Glyfontix is not translated.

## For developers

There is one rule: **every string a user can see is written as**

```swift
String(localized: "Czech wording", comment: "Where the text appears and what %@ / %lld mean")
```

- Comments are written in English so that any translator can read them.
- Text that is not translated (numbers, font names, technical values) goes in `Text(verbatim:)`.
- Never build counts from a number and a fixed word. Add a function to `Plural` in [`LibraryTheme.swift`](Glyfontix/LibraryTheme.swift) and give it plural forms in the catalog.
- A new string reaches the catalog by itself when you build in Xcode. From the command line, refresh the catalog with:

  ```sh
  Tools/Localization/sync.sh
  ```

  The script keeps existing translations and marks strings that disappeared from the code as stale.

## Sample sentences in previews

When the user has not typed a preview text, each card picks the first sentence from [`SampleText.swift`](Glyfontix/SampleText.swift) that the font covers **completely**. Languages set in macOS come first, then the rest of the list. If the font covers no sentence, a run of characters the font really contains is shown. A preview therefore never needs a fallback font.

### Typesetting language

Every sample sentence carries a language code, and the preview passes it to Core Text (`kCTLanguageAttributeName`). That selects localized glyph forms (OpenType `locl`), for example Serbian and Bulgarian Cyrillic, Romanian ș ț with a comma, the Turkish i, the Dutch IJ, the Catalan l·l and Japanese or Chinese forms of Han characters. Complex scripts (Arabic joining, Indic ligatures, Thai marks) and bidirectional text are handled by Core Text itself. Right-to-left languages are aligned to the right.

For custom text the language is detected automatically (`TextLanguage.detect`). When detection is unsure, no language is set and the default forms are used, because a wrong language would be worse than none. The language can also be set by hand in the menu at the end of the preview text field.

Sample sentences are content, not interface text, so they are not translated. To add a language, add its sentence with a language code to the list. Choosing a language in the preview field's menu also inserts its sample sentence, provided the field holds no custom text.
