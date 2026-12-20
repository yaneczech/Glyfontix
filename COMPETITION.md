# Competition: practical features and what to adopt

December 2026. Compared apps:
- **Typeface 4**: Mac.
- **RightFont 9**: Mac and Windows.
- **FontBase**: Mac, Windows and Linux, free with a paid Awesome plan.
- **Monotype Connect**: formerly Extensis Connect and Suitcase Fusion, for teams and companies.
- **Font Book**: part of macOS.

Sources are listed at the end of the document.

## Where Glyfontix stands today

**Where we are ahead or on par:**
- **An honest preview.** Missing characters are drawn as a crossed-out rectangle, never in a fallback font. None of the competitors explicitly does this.
- **Correct typesetting by language.** Localized forms (locl), right-to-left setting and automatic detection of the text's language. Typeface added a language switch only in version 4.4.
- **Automatic font groups that learn from your corrections.** RightFont has AI classification, the others only manual tags.
- **Side-by-side comparison with variable font axes**, a palette and positive/negative.
- **Search by characters, language and OpenType feature**, including a check that the feature really changes glyphs.

**Where we lag:** automatic activation, duplicate management, font detail, saved searches, working with fonts without copying them, and data from the font (metadata).

## Feature overview

| Feature | Typeface | RightFont | FontBase | Connect | Glyfontix |
|---|---|---|---|---|---|
| Automatic activation (Adobe, native apps) | yes | yes, about 23 apps | Awesome | yes, Adobe plug-ins | verified, not yet |
| Temporary activation (until quit or restart) | yes | – | – | – | only until logout, no choice |
| Restore active fonts at launch | yes | – | – | – | no |
| Saved searches (smart sets) | – | Smart Sets | – | Smart Search | no |
| Shape filter (weight, width, x-height, contrast) | x-height | yes | Awesome | – | groups only |
| Duplicate detection with rules | yes | yes | – | – | no |
| Notes on a font | yes | – | – | – | no |
| Font detail (styles, glyphs, waterfall, metadata) | yes | yes | yes | yes | code exists, not reachable |
| Glyph browser, copying and dragging a glyph | yes, also as a vector | yes | yes | yes | no |
| Watched folders without copying | yes | yes | yes | – | no, import copies |
| Sets for a project or client | tags | Sets | Collections | Sets | tags |
| A list with tabular data and sorting | yes | – | – | tables | no |
| Chart of a family's weight range | yes | – | – | – | no |
| A studio for pairing fonts | Pairing Studio | – | Playground | pair suggestions | compare |
| Licence, copyright, foundry, date | yes | – | team licences | yes | no |
| Google Fonts and Adobe Fonts | yes | yes | Google | Monotype | only as the "Active in macOS" source |
| Sync and teams | – | Dropbox and others | Awesome | yes | no |
| Document font check (missing, matching, different version) | – | yes | – | risk check | no |
| MCP server for AI assistants | – | yes | – | – | no |

## Recommendations

Ordered by the ratio of benefit to effort. Each has a proposed implementation.

### 1. Activation: scope, restore and automation (high benefit)

- **A scope choice on the switch:** "while Glyfontix runs", "until restart" (today, `.session`) and "permanent" (`.persistent`). "While Glyfontix runs" unregisters the fonts in `applicationWillTerminate`.
- **Restore at launch** (like Typeface): remember the active families in `activation.json` and offer "Restore active fonts", because activation until restart disappears after a restart.
- **Automatic activation:** I verified a prototype on macOS 27. Glyfontix listens for requests through `CTFontManagerCreateFontRequestRunLoopSource` and returns the URL of a file from the library. To work with the window closed, a menu bar icon is useful. Limitation: sandboxed apps (App Store) do not send requests on macOS 27, and the interface has been marked deprecated since macOS 11.
- **Three switch states and activation one after another** (findings F1–F3 of the audit) belong to the same step.

### 2. Font detail (high benefit, little work)

`FamilySpecimen` already exists in the code. It only needs to be made reachable and extended:
- **Opening:** a double-click on the card, the space bar (like Quick Look) or ⌘I (like Typeface).
- **Tabs:**
  - Styles: waterfall and paragraph.
  - Glyphs: a grid with a Unicode tooltip, a click copies the character, dragging inserts it, ⌥ while dragging inserts an SVG outline from `CTFontCreatePathForGlyph`.
  - OpenType features: by font and language.
  - Variable font axes.
  - Information: foundry, designer, licence, copyright, version, glyph count, date, file path.

  The data is read from the `name` table through `CTFontCopyName`.
- **Foundries in the sidebar** (already agreed): from the same data (the foundry and the vendor code in the OS/2 table) with unified names. 326 of 329 families have the value.

### 3. Saved searches and a shape filter (high benefit)

- **Smart sets:** save the current combination of search, group, tag, language, characters and OpenType feature under a name in the "Smart sets" sidebar section (`smartsets.json`). The value is a `Codable` structure with the same fields as `SearchRequest`.
- **Shape filter:** range sliders for weight, width, x-height and contrast. Most of these are measured during classification already (`FontClassifier.Measurements`), so only weight (the share of dark area), width (the average lowercase width against height) and x-height (`CTFontGetXHeight` / `CTFontGetCapHeight`) need adding. No further opening of fonts.

### 4. Duplicates and conflicts (medium benefit, little work)

The library already knows the file hash (SHA-256) and the PostScript names. I propose a "Duplicates" panel:
- **The same hash:** only once on disk, already today.
- **The same PostScript name from different files:** typically an old and a new version. Show the version, date and glyph count, preselect the newer or more complete one (a rule like Typeface's) and move the older one to the Trash.

The same check prevents a conflict at activation (finding F2 of the audit).

### 5. Watched folders instead of copying (high benefit for professionals)

Typeface, RightFont and FontBase can all index existing folders in place. Professionals keep fonts in Dropbox or on a NAS and a copy into the library does not suit them.
- Add a "Folder" source that is indexed (`FSEventStream` for changes) and activated straight from its place.
- Import with copying stays the default for individual files.

### 6. A list with tabular data (medium benefit)

A second view next to the cards: a `Table` with the columns family, group, style count, weight range (a small chart like Typeface), foundry, tags, active and date added. Columns can be sorted. Switch with ⌘1 / ⌘2. Useful for large libraries where cards take too much space.

### 7. Notes and sets for projects (little work)

- **A note on a family:** one text field in the detail (`notes.json`), searchable from the main search.
- **Sets:** tags exist already. Tags only need "Activate all in tag" and "Deactivate all", which is exactly the "fonts for client X" workflow.

### 8. Document check (medium benefit, more work)

Drag a PDF or IDML onto Glyfontix and get a list of fonts: active / in the library (activate with one click) / missing.
- **PDF:** `PDFDocument` and the `/Font` dictionary on the pages.
- **IDML:** a ZIP with XML in `Resources/Fonts.xml`.

It works without Adobe plug-ins and complements automatic activation where sandboxed apps do not send requests.

### 9. Later

- **Google Fonts:** downloading into a watched folder (like Typeface). The OFL licence allows it.
- **Library sync through iCloud Drive or Dropbox:** the library folder is already content-addressed (hash), so it syncs well. Only `tags.json` and `categories.json` have conflicts.
- **An MCP server** (like RightFont): "find me a grotesque with Czech diacritics and ss01". We already have the interface for it in `FontSearch`.
- **Team licences** (FontBase, Connect) are outside the focus of a personal manager. I do not recommend them.

## Proposed order

1. Font detail with glyphs, information and foundries (points 2 and 3, medium work, highly visible).
2. Activation: scopes, restore, three states, then automation (point 1).
3. Smart sets and the shape filter (point 3).
4. Duplicates (point 4), notes and "activate tag" (point 7).
5. Watched folders (point 5), a table list (point 6), a document check (point 8).

## Sources

- [Typeface: release notes](https://typefaceapp.com/changelog)
- [Typeface: automatic activation](https://typefaceapp.com/help/articles/auto-activation)
- [Typeface 4 in the Mac App Store](https://apps.apple.com/app/id1062679359)
- [RightFont](https://www.rightfontapp.com)
- [RightFont 9.0 on Product Hunt](https://www.producthunt.com/posts/rightfont-9-0)
- [FontBase](https://fontba.se/) and [FontBase Awesome](https://fontba.se/awesome)
- [Monotype/Extensis Connect Fonts: release notes](https://extensis.com/support/connect-fonts/release-notes)
- [Extensis: automatic activation](https://help.extensis.com/hc/en-us/articles/12133795454619)
- [Apple Developer Forums: font request on macOS 27](https://developer.apple.com/forums/thread/845853)
