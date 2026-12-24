# Glyfontix features

A native macOS font manager (macOS 14 or later, SwiftUI). See the [roadmap](PLAN.md) for known gaps.

## Library and import

- Managed library: Glyfontix keeps its own copy of every imported font.
- Import OTF and TTF files and whole folders (recursively) with Add Fonts, ⌘O, or by dropping them onto the window.
- Byte-identical files are skipped on import, and the report shows how many were added and how many were duplicates.
- Import progress with cancel, and per-file problems listed after the import. A cancelled import activates nothing, and "import and activate" switches on only the files that import brought in.
- Two sources in the sidebar: **Library** and **Active in macOS** (every font macOS currently provides, with its origin: macOS, Adobe Fonts, an app bundle, user or system install).
- Reveal any font file in Finder from the Info tab.
- **Watched folders** (Settings → Library): while Glyfontix runs, macOS file events trigger imports of new and changed OTF and TTF files, including subfolders. Glyfontix also checks on startup and periodically for missed changes. New folders activate their fonts: an overwritten file replaces the previous version (which goes to the Trash, and the new one stays active) and a deleted file is deactivated; both can be turned off per folder, and folders added before 0.6.0 keep their earlier behaviour. This makes a watched folder usable for testing exports from a font editor; apps that cache fonts may need a restart to show the new version. Unchanged files are not read again, a file removed from the folder keeps its library copy, and files that cannot be read are listed per folder. The library's own folder cannot be watched. The importer opens files within the watched directory without following symbolic links.
- **Duplicates and conflicts** (its own window, from Settings → Library or from the alert when an activation fails): every style with more than one copy, in the library or registered in macOS from elsewhere. Each copy shows its origin, version, original location, path and whether macOS uses it. Prefer a copy (used by batch and automatic activation), activate a specific copy in place of the active one, deactivate it, reveal it in Finder, or move an inactive library copy to the Trash after a confirmation. If switching copies fails, the previous copy comes back in its original scope.
- Remove from Library is available in the context menu of a library card or row. It deactivates the displayed style’s managed file if needed and moves it to the Trash after confirmation. The file may contain several styles. Import of TTC/OTC collections is still planned.

## Activation

- **Activation bolt** before every family name: filled sun yellow when the family is active in macOS, half-filled when only some of its styles are, a grey outline when it is not. Click to switch the whole family, even while a search shows only some of its styles; a half-filled bolt completes the family.
- **Single styles:** in the Styles tab of an open card or the family detail, each style has its own bolt (an inactive one appears on hover or on the current style) and a context menu: Activate This Style, Deactivate This Style, Activate Only This Style (switches the family's other styles off). Styles that share one file, as in a variable font or a collection, switch together, and the tooltip says so. When filters show only some styles, the card's context menu offers Activate Shown Styles as an explicit choice.
- Activation is all or nothing: if one file fails, the files switched on before it are released again.
- Three activation scopes: while Glyfontix runs, until logout, or permanently.
- Restore the fonts that were active when Glyfontix last ran (also after a logout or restart). The restore goes family by family: a family that fails stays remembered for the next launch and does not keep the others off.
- Fonts switched on under the "while Glyfontix runs" scope are released when Glyfontix quits, and after a crash at the next launch.
- **Automatic activation:** when another app asks for a missing font that is in the library, Glyfontix activates it. Settings show the latest automatic events.
- **Menu bar extra:** the number of active library fonts, the automatic-activation toggle, Deactivate All (asks first, with the number of styles), Open Glyfontix, Settings and Quit.

## Search and organization

- Search by family, style, PostScript name and file name. Case, diacritics and character width are ignored.
- Advanced filters:
  - by language coverage (Latin orthographies from Hyperglot and CLDR);
  - by specific characters or `U+` codes;
  - by OpenType features: choose several at once as chips, and whether a font needs all of them or any one. The field suggests tags by code or name ("figures" finds onum, lnum, tnum…); quick choices switch on and off. An optional test text keeps only fonts where the feature really changes the setting, glyphs or positions alike (kern, mark).
- Active filters appear as removable chips.
- **Groups:** nine automatic typeface groups (sans, serif, slab, script, handwriting, blackletter, monospace, emoji, other).
  - Correct a group from the card. The classifier learns from corrections to related families.
  - Drag families onto a group.
  - Show several groups at once: ⌘-click adds or removes a group, ⇧-click selects a range. Smart sets keep every chosen group.
- **Tags:** create, assign and remove tags; filter by tag; drag a family or a selection onto a tag.
- **Activation filter** (Filters, library only): active, partly active or inactive families, several at once.
- **Smart sets:** save the current search (source, name, tag, group, foundry, characters, OpenType, language, shape, activation) as a set. Rename it, delete it, and save changed filters back into it. Live counts where they are cheap to compute.
  - Deleting a set asks first. A stored set that cannot be read is kept aside instead of being widened or lost.
  - **Project activation:** the bolt before a library set switches all its families on or off at once (half-filled when only some styles are on); the context menu of a set or a tag offers Activate All Fonts and Deactivate All Fonts. If one file fails, nothing changes.
- **Shape filter:** range sliders for weight, width, x-height and contrast in Filters, measured on each family's regular style. The sliders span the fonts of the current source (3rd to 97th percentile; a thumb at an end leaves that side open); a source of fewer than 24 families uses a reference range of text faces instead. Width is measured per em, not against the x-height. Families without Latin letters are left out only while an axis they cannot be measured on narrows. With any filter on, the header shows how many families passed ("16 of 329 families"). Each narrowed axis shows as a chip and can be saved in a smart set.
- **Similar fonts:** the scan button on a card (or S) lists up to 40 families that look most like it, closest first, from the same source (library or active in macOS). The measure combines letter construction (serifs, contrast, spacing, slant), x-height, width per em, darkness and group; families without Latin letters are compared only by group and script. The weights were tuned on 67 known look-alike pairs (Helvetica–Arial, Verdana–Tahoma, Bodoni–Didot, Garamond–Sabon, Charter–PT Serif…), keeping only changes that helped on every half of five random splits. Profiles also read letter shapes from the outlines (x-height, cap height, ascenders, descenders, roundness of o, aperture of c and e, single- or double-storey a and g); the storeys of a and g and the descender depth take part in the distance, the rest is stored for later use. Each family is measured in its upright, normal-width book style, including families the classifier grouped by name alone. Measured profiles are kept on disk (`shape-profiles-v4.plist` in Application Support) and measured again only when a family's files change. Only faces of the same script are offered: Latin for Latin, Arabic for Arabic, emoji for emoji; symbol fonts are never offered. When the user set a family's group by hand, families of that group come first. A breadcrumb (⌘[) leads back.
- **Projects** (in the sidebar): a saved selection of specific styles, including the chosen copy, for a job. Create an empty project, save the selected cards or the styles on the comparison shelf, drag styles onto a project or onto the Projects heading to start a new one, or use Add to Project on a card. Opening a folder shows only its styles; the bolt there switches just those styles. Rename a folder, remove styles no longer in the library, or delete the folder (asks first; fonts stay in the library).
- **Multiple selection:** ⌘-click and ⇧-click, then drag the selection to tags, groups or comparison.
- **Double-click** a card to open or close it: a row unrolls its blind, a grid card opens its family detail. The family detail is a flat column beside the grid, a third of the workspace or half once it holds four columns of cards, and follows the selected card.

## Foundries

- Foundries workspace (⌘2): a tile per foundry with an "Aa" specimen, family count and example families.
- Open a foundry as a folder; breadcrumbs lead back (⌘[).
- Search foundries and families. Families with no foundry are collected in an unknown-foundry tile; Adobe Fonts is used as a fallback name.
- Add your own foundry logos by dropping or choosing SVG, PDF or PNG files; they are shown in one colour.

## Font cards and preview

- Every card shows a live specimen in the font itself.
  - The sample text is chosen automatically in a language the font covers.
  - Emoji fonts get emoji stories; fonts covering none of the samples show the characters they do support.
- Custom preview text for all cards, with an automatic or hand-picked typesetting language (localized forms and right-to-left shaping).
- **Samples menu** beside the preview text: pangrams in the languages you use (others under More Languages) and your own sample groups.
- Preview size by slider, number field, A buttons or ⌘− / ⌘=.
- **Never a fallback font:** missing glyphs are drawn as crossed boxes, and the card lists the missing characters.
- Style picker on multi-style families.
- Click a family name or press Return on a selected card to open its type specimen, with a headline, running text, Czech diacritics, figures and adjustable variable axes.
- **Typography menu "Aa"** per card:
  - alignment and case (including small caps when the font has them);
  - the discretionary OpenType features the font really has, with human-readable names;
  - variable axes;
  - a dot on "Aa" marks a changed card.
- Negative preview (light on dark) per card.
- Expanded card (Space or the disclosure button) with four tabs:
  - **Styles:** every style stacked, ordered by width and weight, italic after its upright. Click a style to show it on the card.
  - **Glyphs:** every encoded character grouped into letters, digits, punctuation, symbols and other.
    - Click a glyph to open its detail: a large outline with horizontal metric lines (ascender, cap height, x-height, baseline, descender) and vertical advance lines, advance width and side bearings, Unicode name and code point, category, glyph name and ID, HTML entity and UTF-8 bytes.
    - Step to the previous or next glyph, copy the character or its code point, or drag the character into another app.
  - **Check:** measures the accents of the chosen style in 14 languages (Czech, Slovak, Polish, Hungarian, Romanian, Turkish, German, French, Spanish, Swedish, Latvian, Lithuanian, Croatian and Vietnamese).
    - Checks the place of each accent against the optical centre, size and weight, collisions in real words, and the caron of ď, ť and ľ with the space after it.
    - Every finding shows its words and an explanation; a click puts the words into the preview text.
    - A verdict sums it up: ready for setting text, check before use, or faulty. The worst finding decides. Script, blackletter, decorative and symbol fonts are not rated.
    - Facts without effect on the verdict: kerning, stem thickness, breaks in curves, line height on Mac and Windows.
    - Optional mark with the verdict next to every font name (Settings → General, off by default), for a language of your choice. A click opens the Check tab.
  - **Info:** maker, vendor, designer, version, PostScript name, glyph and character counts, OpenType features, variable axes, description, licence, copyright, links and file.

## Comparison

- A comparison shelf under every workspace.
  - Add styles with a button, the P key, drag and drop, or from Pairing.
  - Reorder by grip or arrows; remove single cards.
- Shared comparison text; the shelf height can be dragged, double-clicked to reset, or adjusted with VoiceOver.
- Variable axes per comparison card.
- Drag cards, a multiple selection or specimen styles onto the shelf, onto a comparison card (to insert before it) or onto the Comparison button; drag a card's grip to reorder. A style already on the shelf with the same axes is not added twice.
- **Palette and contrast panel:**
  - 20 ink/paper presets in five groups:
    - Paper & Print: Paper, Newsprint, Kraft, Ruby;
    - Dark Surfaces: Ink, Slate, Charcoal, Terminal;
    - Color & Brand: Linen, Plum, Moss, Sun;
    - High Contrast: Soot, Spotlight, Enamel, Lagoon;
    - Stress Tests: Coral, Dust, Fog, Clay.
  - Custom hex colours and a swap-colours button.
  - The WCAG contrast ratio, with AAA body text, AA body text and AA large text results.

## Pairing studio

- Pairing workspace (⌘3): pick an anchor font (the selected card is used on entry) and look for a body-text partner for a heading, or a heading for a body text.
- Suggestions are ranked by a score with short reasons (contrast between groups, shared superfamily, matching x-height, calm text face, italic and bold available…).
- Live specimen with heading, lead, paragraph and caption; the four texts can be edited or reset.
- Choose any partner by hand, swap heading and text, send both faces to comparison.
- When nothing fits, the empty state offers **Choose Your Own Pair…**; while fonts are measured a progress note shows instead of a blank area.
- Save pairs (Saved tab) and reopen or remove them. A saved pair that cannot be read does not empty the list.
- 👍 / 👎 ratings personalise the scoring weights. Ratings can be taken back, and learned weights can be reset (asks first).

## Typography

- Typography workspace (⌘5): short practical articles on terms, typesetting principles and Czech and English punctuation, with right and wrong examples.
- Search through the full text; choose the article language.
- Article buttons set sample text or filters in the library.

## Google Fonts

- Google Fonts workspace (⌘4), off until you agree; nothing is downloaded beforehand.
- Browse the public Google Fonts catalog (nearly 2,000 families). The catalog is cached and refreshed when it is older than a day; it can also be refreshed by hand.
- Live previews in each family, using small font subsets for the text shown. Missing characters are reported (for example Czech letters a font lacks).
- Google Fonts has its own preview text, separate from the library's. For a custom text Google receives only its characters, sorted and without repeats, never the text itself.
- Search by family or designer. Filter by group, Central European Latin coverage and variable fonts. Sort by popularity, trending, newest or name.
- The bolt before the name adds and activates a family; Add only downloads it into the library. Families you already have show "In library", and their bolt toggles activation.
- Context menu: add, add and activate, open on fonts.google.com.

## Settings

- **General:** appearance (light, dark, follow macOS), interface language (follow macOS, Czech, English) with relaunch, default preview text and size, and the Google Fonts switch.
- **Samples:** your own groups of sample strings for the Samples menu, editable and reorderable. Removing a group asks first.
- **Activation:** scope, restore on launch, activation of fonts dropped on the Dock icon, automatic activation with recent events, menu bar icon.
- **Library:** backup and restore in one ZIP (restoring only adds what is missing and checks every font), location and counts with Reveal in Finder, move unreadable items to the Trash, manage watched folders and open Duplicates and Conflicts.
- **About:** version and build, licence (GPL), notices for Lucide, Hyperglot and CLDR. Check for updates (menu and About): asks GitHub for the latest release and opens its page; an optional daily check at launch is off by default. Nothing is downloaded or installed.

## macOS integration

- Fonts and folders dropped on the **Dock icon** are imported and, by default, activated (a setting in Activation).
- **Open With** from Finder imports fonts without activating them.
- Finder service **Activate with Glyfontix** always imports and activates the selected fonts and folders.
- The menu bar extra keeps Glyfontix running after its last window closes, when the menu bar icon or automatic activation is on.
- Fonts handed over from Finder while Glyfontix is starting or importing wait in line.

## Keyboard

- The **View** menu lists the workspaces, preview size, Negative and Comparison with their shortcuts.
- ⌘1–⌘5: Fonts, Foundries, Pairing, Google Fonts, Typography.
- ⌘O: add fonts. ⌘F: find a font (jumps to the search field). ⌘,: Settings. ⌘[: back from a foundry.
- ⌘− / ⌘=: preview size in 8 pt steps.
- ⇧⌘N: negative for all cards. ⇧⌘P: show or hide the comparison shelf.
- In the font list:
  - once the keyboard moves through the cards, a dashed coral ring marks its place apart from the solid selection; a click shows no focus ring;
  - ↑ / ↓ select a card; ⇧↑ / ⇧↓ extend the selection; ⌘A selects every card shown;
  - ← / → change its style;
  - Space expands or collapses the selected cards;
  - N switches negative;
  - P adds to comparison;
  - Esc closes the inspector or clears the selection.
- In the size field: ↑ / ↓ change the size by 1 pt. Esc closes the glyph detail.

## Localization and accessibility

- Czech and English interface, with plural rules and localized language and group names.
- Automatic sample texts in 28 languages.
- VoiceOver:
  - headings, toggle and selected traits, labels and help on icon buttons;
  - described specimens;
  - glyph actions (open, copy);
  - adjustable sliders.
- Respects Reduce Motion and Reduce Transparency.
- Minimum hit targets on small icon buttons.
- *Partial:* keyboard navigation in the glyph grid and focus handoff from the inspector.
