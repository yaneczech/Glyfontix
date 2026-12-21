# Glyfontix: feature and layout plan

Project roadmap. See [FEATURES.md](FEATURES.md) for the current app and the [December audit](AUDIT-2026-12.md) for historical findings.

**Main rule:** the window shows fonts, settings show options. Every feature has one place and does not add another row to the header.

## Layout

```
┌──────────────┬──────────────────────────────────────────────┐
│ Symbol       │  Fonts | Foundries | Pairing | Discover  ⌘1–4 │
│ Glyfontix    │  Title · counts                               │
│              │  Search   Preview text · language   Filters    │
│ Library      │                  Size       Compare            │
│ Active       ├──────────────────────────────────────────────┤
│              │  Font card                                    │
│ Groups       │   ├ preview                                   │
│ Smart sets   │   ├ bar: ⚡ family · style · ⌄ · group · Aa    │
│ Tags         │   └ expanded family:  Styles | Glyphs | Info   │
│              ├──────────────────────────────────────────────┤
│ + Add        │  Compare (shelf) · Palette and contrast        │
└──────────────┴──────────────────────────────────────────────┘
     Settings (⌘,): General · Activation · Library · About
         Menu bar: icon with the number of active fonts
```

### Workspace tabs (done)
- **Fonts (⌘1):** a list of cards from the library or from the fonts active in macOS.
- **Foundries (⌘2):** foundry tiles with a sample, folders with breadcrumb navigation (back ⌘[), custom logos by drag and drop.
- **Pairing (⌘3):** Pairing Studio, see below.
- **Discover (⌘4):** the public Google Fonts catalogue, see below.

Compare stays a shelf below the workspace, because fonts are dragged onto it straight from the list. The Palette and contrast panel has 20 colour presets in five groups (popover), a colour swap and AA/AAA ratings.

### Font card (done)
In Rows, the detail expands below the family. In Cards, it opens in a side panel. Both show three tabs:
- **Styles:** all styles one under another, sorted by width, then weight, with the italic after the upright. A click sets the style on the card. Named instances of variable fonts are not shown separately yet.
- **Glyphs:** a grid of characters by group. A click opens the character detail with metrics (horizontal in coral, vertical in blue), name, Unicode, glyph, HTML and UTF-8. Copying is in the detail and in the context menu; dragging inserts the character into another app.
- **Info:** foundry, designer, licence, version, glyph counts, features, axes, and the file with reveal in Finder.

**Activation:** the bolt before the family name. Filled yellow = active in macOS, grey outline = inactive, a click toggles it. The same bolt is on the cards in Discover.

**The "Aa" typography menu:** alignment, letter case, small caps, the OpenType features the font has, variable font axes, negative. A dot on "Aa" shows a change from the default.

### Sidebar (done)
- **Source:** Library, or Active in macOS.
- **Groups:** nine automatic groups that learn from corrections. A family can be dragged into a group.
- **Smart sets:** saved searches (source, name, tag, group, foundry, characters, OpenType, language), rename, delete, save changes back.
- **Tags:** assigned by dragging onto a label.
- **Projects:** named folders of specific styles and copies, with drag and drop and group activation.

### Discover (done, phases 1–3)
The public Google Fonts catalogue (fonts.google.com/metadata/fonts, no API key). It is switched on with consent and nothing is downloaded in advance. The catalogue is stored in Application Support and refreshed on opening if it is older than a day. Previews are small subsets through the CSS API `text=` in the Caches cache. The bolt before a name adds and activates; Add only downloads into the library. Filters: group, latin-ext, variable; sorting: popularity, trending, newest, name.

Still to do: an expanded catalogue card with styles, notices about new versions and Fontshare. Discover discloses that it sends the distinct characters of its preview text to Google.

### Settings (⌘,) (done)
- **General:** appearance, app language (system / Czech / English), default preview text and size, Discover.
- **Activation:** scope (while Glyfontix runs / until logout / permanent), restoring active fonts at launch, automatic activation with recent events, menu bar icon.
- **Library:** location with reveal in Finder, damaged items to the Trash, watched folders and the Duplicates and Conflicts window.
- **About:** version, GPL licence, notes on Lucide, Hyperglot and CLDR.

Still to do: changing the library location.

## Font pairing (Pairing Studio)

**Status:** done (December 2026): the workspace (⌘3), profiles, scores, explanations, learning from 👍/👎, custom pairs (any partner, swapping heading and text), saved pairs (the Saved tab in the right column) and custom sample text. The sample language is still taken from the system language; choosing a language in the sample editor is missing.

### Workspace
- **Left:** the starting font (the selected card or a dragged font) and the role I am looking for: a text font for a heading, or a heading for a text.
- **Middle:** a live sample: heading, lead, paragraph, caption. Custom text and typesetting language.
- **Right:** suggestions sorted by score, each with a short reason ("Contrast: serif × grotesque", "Matching x-height ±2 %", "Same designer").
- **Suggestion controls:** 👍 and 👎 on a suggestion, saving the pair to the library and dragging it into Compare.

### Algorithm
Every family gets a profile. Most values are already computed by the classifier and read once in the background:

| Value | Source |
|---|---|
| Group, serifs, contrast, slant, continuity | `FontClassifier` |
| x-height / cap height, cap height / em | `CTFontGetXHeight`, `CTFontGetCapHeight` |
| Width (average width of a–z against x-height) | glyphs |
| Darkness (share of ink in "nadh") | glyphs, as in the serif measurement |
| Range of styles (weights, italics, variable axes) | `usWeightClass`, family |
| Language coverage and OpenType features | `FontCoverage` |
| Foundry, designer, year | the `name` table |

**The score of a pair (heading H, text T)** is a weighted sum:

1. **Fitness for text (T):**
   - a medium x-height (0.48–0.56 em);
   - low to medium contrast, normal width;
   - has Regular, Italic and Bold;
   - covers the sample language.

   Scripts, blackletter, emoji and decorative fonts are excluded.
2. **Fitness for a heading (H):** distinctiveness (deviation from the library average in contrast, width and darkness). A heading may be anything except emoji.
3. **Harmony of proportions:** similar x-height and cap height, so that they do not drift apart in one line, and related width.
4. **Contrast or match, but not conflict:** this is the core. A shape distance *d* (the same metric as for group learning):
   - a small *d* means a match: the same family or superfamily, good;
   - a large *d* with a different group means contrast: serif × grotesque, good;
   - a medium *d* (two almost identical grotesques) means conflict and is penalised.

   The score curve is U-shaped.
5. **Relationship:** a bonus for the same foundry, designer or superfamily (Sans + Serif with the same name stem). (A bonus for a similar year of origin does not exist yet.)
6. **Coverage:** both fonts must cover the sample text. Otherwise the pair is not offered at all, not just ranked lower.
7. **Learning:** 👍 and 👎 shift the weights of criteria 1–5 for this user (a simple online logistic regression with a small step and a cap). They also remember specific pairs.

Only the library and active fonts are searched, one family against all precomputed profiles. The result is at most 30 suggestions, at most 2 from one design stem. There is no candidate pre-selection for thousands of families yet; once a library is that large, the time needs to be measured.

## The road to version 1.0

Revised 19 Dec 2026. The original points 1–6 are done (icon and logo, family expansion and "Aa", settings and activation scopes, glyphs and info, pairing, smart sets, foundries, automatic activation, Discover). What remains is reliability and consistency.

1. ✅ **Activation without surprises** (done 19 Dec 2026).
   - The bolt works with the whole family, even when a search shows only some styles.
   - Three states: on, partial (the lower half of the bolt), off. A click on the partial state switches the whole family on.
   - Switching on is all or nothing: when one file fails, those already switched on are released again.
   - After launch, the remembered fonts are read before anything overwrites them.
   - Fonts switched on with the scope "While Glyfontix runs" (including automatic activation) are tracked separately and exactly those are released on quit, whatever the setting is in the meantime.
   - Files from Finder wait in a queue while the app is starting or importing.
   - The bolt has a 28 pt hit area, VoiceOver reads it by action (Activate, Deactivate, Add and activate, In progress…) and the tooltip states the chosen scope.
2. **The whole life of a font in the library.**
   - Library cards offer removal of the displayed style’s file, including deactivation and cleanup in Compare.
   - Import into an occupied but unreadable place; a clear "nothing to import" message.
3. **Consistent browsing.**
   - Type scale, radii and spacing as tokens in `LibraryTheme`.
   - The list stays during an advanced search, visible focus, focus returns from the inspector.
   - An overflow mark on samples, one name "Detail", the right tab selected for a single-style family.
   - Accent text with a 4.5 : 1 contrast on a light surface and in the sidebar too.
4. **Discover and Compare.**
   - A preview tied to the text, a visible refresh error, "In library" vs. "In macOS", a more precise consent text.
   - Compare: the same duplicate rules for the button and for dragging, axes tied to the card even after reordering.
5. **Verification before release.** Czech and English, light and dark mode, the smallest window, Discover offline, restart and logout, the Finder service, the menu bar, VoiceOver.

**Done out of order:** Similar fonts (a button on the card and the S key, the 40 nearest families by shape). A shape filter (weight, width, x-height, contrast; in smart sets too). A compact card row in a narrow window.

**Done (0.6.0): testing fonts straight from a font editor.** A watched folder replaces an overwritten font and activates the new version. Measured with a test font: a running process sees the new version through Core Text, while AppKit name lookups keep the old one until the app restarts. Still to check: InDesign, Illustrator, Figma and Affinity.

**After 1.0:** indexing watched fonts in place, Fontshare, notices about new versions in Discover, an expanded catalogue card, a table view, glyph export, sync and teams. Document checking is deferred.
