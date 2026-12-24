# Changelog

Glyfontix follows [semantic versioning](https://semver.org). Before 1.0, a minor version (0.x.0) marks new features or changed behaviour, a patch version (0.x.y) only fixes. The build number (`CURRENT_PROJECT_VERSION`) goes up by one with every version.

## 0.8.0 (build 11), 24 December 2026

### Added

- Quality mark on font cards, a small circle that fills up as trouble grows: an empty green ring is ready for setting text, a half-filled orange one asks for a check, a full red one means a fault. The worst finding decides. It is off by default; turn it on in Settings → General, where you also choose the language. Script, blackletter, decorative and symbol fonts are not rated, and a font without the chosen language has a mark of its own.
- The Check tab opens with that verdict and adds facts that do not affect it: kerning, how even the stems are, breaks in curves, and how much the line height differs between Mac and Windows.
- Check notes accents that are unusually low, close to the letter or far from it, an ogonek that reaches past its letter or stays short, and the dots of ä, ö and ü at another height than the dot of i. The limits come from the literature on diacritics and from measuring some 40 Google Fonts families, 11 of them by designers whose languages use these accents. They are notes and do not change the mark.

### Fixed

- Accents no longer reports an ogonek as loose when it meets its letter edge to edge, as in Google Sans Italic.
- Accents no longer objects to a caron of ť that stands higher than the caron of ď. Many well-drawn fonts do that, above all in heavy styles.

### Changed

- Missing kerning is reported only where the accent leaves room for it, and the Polish kreska may stand further right than an ordinary acute.
- Accents looks at more pairs that tend to collide: the Polish ł before t and w, and the Slovak capital Ľ before T and V.
- Accents reports an upright caron on the capitals Ď and Ť, which need the ordinary caron on top.
- The Accents tab is now called Check.
- Collisions are judged by how much ink the letters share, so a light touch is only a note.
- The language chosen for the check is part of the backup.

## 0.7.1 (build 10), 23 December 2026

### Fixed

- A font from a watched folder that you switched off stays off when only the attributes of its file change, as happens when a cloud service syncs it. Glyfontix took such a file for a new version and switched the font on again.

### Changed

- The manual describes how a team shares fonts through a synced folder.

## 0.7.0 (build 9), 22 December 2026

### Added

- Accents, a new tab in the family details. It measures the accents of the chosen style in 14 languages: their place over the optical centre, their size and weight, and collisions in real words. For Czech and Slovak it also checks the caron of ď, ť and ľ and the space after it. A click on a finding puts its words into the preview text.

### Changed

- Large libraries respond faster. The activation of every family is worked out once per change instead of while drawing: in a test library of 5,000 files the Inactive filter takes 0.25 ms instead of 32 ms. The list, its counts and the smart sets share one result.
- Glyfontix no longer pauses when it reads the active fonts from macOS (about 60 ms with 1,130 active files): it reads them in the background, and a burst of changes is read once.
- Pairing suggestions are worked out in the background and the search stops once the list is full. Counting the fonts of a folder about to be watched no longer blocks the window.
- The preview fonts of Google Fonts keep to 100 MB on the disk and 32 MB in memory; the ones unused the longest go first. The characters of fonts removed from the library are forgotten.
- Tooling: `Tools/run-checks.sh` builds the app’s sources once for all checks, with a new check of the results prepared in advance. `LibraryView` is split into the sidebar, the header and the list.

## 0.6.2 (build 8), 22 December 2026

### Fixed

- The bolt and the menu of a smart set switch exactly the families the set shows. A set filtered by activation used to switch every family that matched its other rules, up to the whole library.
- Restoring a backup adds saved pairs, sample groups, language samples and preferred copies this Mac lacks, instead of skipping them when it already has some.
- The ring in the first-run tour pulses a few times and then rests, instead of keeping the processor busy until the tour is closed.
- Help and the manual say how long automatic activation lasts, what Settings hold and where About is.

### Changed

- One name for one thing in the Czech interface, Help and manual: tags, variable fonts, damaged files, Show in Finder. The Finder service is now “Aktivovat pomocí Glyfontixu” in Czech; the English name is the same.

## 0.6.1 (build 7), 22 December 2026

### Added

- Cards in an open project have a cross in the corner that takes them out of the project; the fonts stay in the library.

### Fixed

- Cards in the grid show the whole preview text at every size, and a Czech one-letter word no longer ends a line there.
- A card’s menu opens with a right click anywhere on it, the preview included; in a project it can remove the shown style or the whole family.
- The article on type foundries no longer calls David Březina a co-founder of Rosetta.

## 0.6.0 (build 6), 22 December 2026

### Added

- Testing fonts from a font editor: an overwritten file in a watched folder replaces the previous version and is activated. The replaced copy goes to the Trash. Apps that cache fonts may need a restart to show the new version.
- Watched folder options: activate automatically, keep previous versions.
- More Czech and Slovak foundries in the article on type foundries, with corrected details about Briefcase and Displaay.

### Fixed

- Fonts listed under “Active in macOS” can be added to projects, by dragging or from the menu, and removed from them again.

### Changed

- New watched folders activate their fonts and switch off deleted ones; a folder with more than 30 font files asks first. Folders added earlier behave as before until you change their options.

## 0.5.0 (build 5), 21 December 2026

### Fixed

- The Czech interface calls the Script typeface group “Kaligrafická” instead of “Skript”.
- Numbers stay with their units, currencies, dates and titles at line ends, in the articles and in the interface, as the typography articles themselves advise.
- Styles in the Google Fonts detail no longer leave a large gap under a short preview.
- Article cards say "shows fonts in the library" only when the article really filters the library.
- Pairing no longer offers a family as body text when it has no style of normal weight (only Bold, UltraBlack or ExtraLight installed).
- The x-height used for similar fonts and pairing is measured from the letters themselves; some font files state it wrongly.
- Fonts such as Papyrus, Herculanum, Alexander Quill or Monotype Corsiva land in a fitting typeface group.
- Similar fonts puts members of one family system (Futura and Futura PT, PT Sans and PT Sans Caption) much closer.
- The Google Fonts “Central European Latin” filter says that the mark is Google’s and does not guarantee every Czech letter.
- The legibility illustration names each of the look-alike characters.

### Added

- Two typography articles: paragraphs and alignment, and checking a layout before it goes out.
- Illustrations in the typography articles (letter anatomy, kerning, ligatures, italics, numerals, dashes, leading, alignment, contrast, legibility, typeface groups, pairing, margins), drawn with macOS fonts.
- Consistent article formatting in both languages, with automatic checks that keep it that way.
- An article on type foundries worth knowing, Czech and Slovak ones included.
- Articles on hyphenation, and rules for the last lines of paragraphs.

### Changed

- Articles no longer end with a button that only opens the font list.

## 0.4.0 (build 4), 21 December 2026

### Added

- User manual in English and Czech with screenshots and an animated tour: [docs/MANUAL.md](docs/MANUAL.md), [docs/MANUAL.cs.md](docs/MANUAL.cs.md).
- Typography tab (⌘5): short practical articles (white space, legibility, contrast, display and text faces, licences, tabular figures, ligatures, pairing, Czech and English punctuation rules) with buttons that set filters in the library. Articles are plain Markdown files per language, so they can be added without code: [docs/TYPOGRAPHY.md](docs/TYPOGRAPHY.md). Right and wrong spellings appear as clear ✓/✗ example tables. Google Fonts is browsed like the library (rows or cards, preview size, filter panel, styles and details opening under the row).
- Backup and restore (Settings → Library, File menu): one ZIP with the library's font files, tags, hand-set groups, projects, saved sets and pairs, sample texts and display settings. Restoring only adds what is missing and checks every font against its fingerprint.

### Changed

- Typography articles read better: the title sits with the text, the column is narrower, type is larger, and Czech one-letter words no longer end a line. Search looks through the whole article.
- Two new English articles: choosing fonts for other languages, and numbers, units and symbols.
- Fixed: tables in typography articles showed as raw text. Corrected several mistakes in the articles.
- Comparison and Pairing follow the dark appearance until you choose your own colours.
- Specimen cards no longer break words: the sample shrinks until its longest word fits. A long one-line sample fades out at the edge instead of being cut through a letter.
- The result of a clean import leaves by itself after a few seconds (it stays with VoiceOver on, or when there are problems).
- Activation filters show checkboxes; the Typography and Foundries headers say what they count.
- Fixed: long article titles were cut off in the Typography overview.
- Help rewritten as twelve chapters with search; the first-steps tour has a new look and animation.
- The Discover tab is now called Google Fonts.
- Google Fonts cards have a detail with every style in its own letters, the variable axes, writing systems, size and dates (info button or context menu).

## 0.3.0 (build 3), 20 December 2026

### Added

- Check for updates: Glyfontix menu → Check for Updates…, and Settings → About. It asks GitHub for the latest release and opens its page; nothing is downloaded or installed. An optional once-a-day check at launch is off by default.
- Remove from library: a card's context menu deactivates the style if it is active, moves Glyfontix's managed copy to the Trash and leaves your original file where it is. It asks first and lists the styles in the file.

### Performance

- Index name searches and prepare Unicode requirements once per character or language query.
- Reuse recent library previews and share the shaped line between drawing and missing-character checks.
- Use macOS file events to scan affected watched folders, with periodic reconciliation.

### Security

- Read watched font files through the selected directory without following symbolic links. Enforce the font size limit throughout the copy.
- Bound bitmap dimensions before rasterizing font measurements used by Pairing and the shape filter.
- Read sample-group JSON off the main thread. Limit each import to 2 MiB and 512 groups, with limits on titles and sample text.

## 0.2.0 (build 2), 20 December 2026

### Added
- Project sets: activate or deactivate every family of a smart set or tag at once.
- Family specimen, card rail, axis tester and sample groups with a Samples menu.
- View menu with workspaces, preview size, Negative and Comparison; Find (⌘F).
- Keyboard focus ring in the font list, ⇧↑/⇧↓ and ⌘A.
- Double-click a card to open or close it: the blind of a row, the family detail of a grid card.
- Fonts and folders dropped on the Dock icon are imported and, by a setting, activated.
- Sample groups for choosing type (headlines, paragraph, interface, numbers, punctuation, accents), with real Czech and English copy; editable sentences per language, now in 28 languages.
- Author in Settings → About, with a Buy Me a Coffee link drawn by the app (no image from their server).
- Activation filter: show library families that are active, partly active or inactive in macOS, one or several states; saved in smart sets.
- OpenType filter with several features at once, all or any, suggestions by tag or name; saved in smart sets.
- Projects: saved selections of specific styles for a job, in the sidebar, with drag and drop and card menu. Cards dropped on the Projects heading start a new project.
- Watched folders: new and changed fonts in chosen folders are imported while Glyfontix runs.
- Duplicates and conflicts in their own window: see each copy's origin, version and status; prefer, switch, deactivate or trash copies.
- Activation of single styles: a bolt and a context menu per style, Activate Only This Style, and Activate Shown Styles when filters show part of a family.

### Changed
- Discover keeps its own preview text and sends Google only sorted characters.
- Destructive actions ask first: Deactivate All, deleting a set, forgetting ratings, removing a sample group.
- Stricter similar-font candidates; Pairing shows loading and offers your own pair when nothing fits.
- The family detail is a flat column of the layout, a third of the workspace or half when it holds four columns of cards; the open detail follows the selected card.
- The focus ring shows only when moving by keyboard, in the app's accent colour.

### Fixed
- A cancelled import no longer activates fonts.
- Launch restore goes family by family and keeps failed families remembered.
- Fonts left on "while Glyfontix runs" after a crash are released at launch.
- Safe batch deactivation with rollback; serialized font registration.
- Unreadable smart sets and saved pairs are kept aside instead of being widened or lost.
- Stale results of cancelled loaders no longer replace newer ones.
- The OpenType test text also detects features that only move glyphs, such as kerning.
- Dragging a style that is already in Comparison no longer adds it twice.
- Security: Google Fonts requests accept only HTTPS and Google's own hosts (exact names, so `evilgstatic.com` is refused), follow redirects only to such hosts, and stop reading at 64 MB. Downloaded file names are reduced to a plain name.
- Security: a font's own web link opens only as http or https, never another URL scheme.
- Security: a font file over 256 MB is refused at import.
- Security: Release builds use the hardened runtime.
- Documentation: all guides, plans and audits are in English.
- README: Lucide icons instead of emoji, and English screenshots of the library, similar fonts, pairing, comparison and glyph details.
- Tooling: `Tools/Release/release.sh` builds, signs with Developer ID, notarizes and zips a release; `Tools/run-checks.sh` runs the automated checks (feature filter, activation filter, Google hosts).
- The drag badge is a small window beside the pointer instead of a view added to the window's content, which SwiftUI warned about.
- The "variable" mark is a tag hanging from the card's top edge.
- The Duplicates and Conflicts window uses the app's colours and a centred empty state. The Czech sample sentence about Vlaďka now carries an ň.
- Dragged cards land where the pointer is: small drop targets such as the Compare button no longer claim drops anywhere in the window, so cards can be dropped on projects, tags and groups.
- The "variable" mark has its own room above the preview, so it no longer runs into small text.
- Styles of a variable font show and sort by their own weight and width, not the default's 400.
- The Glyphs tab of the family detail uses the panel's full height instead of a short scrolling box.
- Moving a font copy to the Trash no longer seems to freeze the app: the confirmation opens inside the Duplicates and Conflicts window, which shows progress while the library reloads.

## 0.1.0 (build 1)

First version of the font manager.
