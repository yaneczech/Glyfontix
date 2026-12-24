# Glyfontix: feature and layout plan

Project roadmap. See [FEATURES.md](FEATURES.md) for the current app and the [December audit](AUDIT-2026-12.md) for historical findings.

**Main rule:** the window shows fonts, settings show options. Every feature has one place and does not add another row to the header.

## Layout

```
┌──────────────┬──────────────────────────────────────────────┐
│ Symbol       │  Fonts Foundries Pairing Google Typography    │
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
     Settings (⌘,): General · Activation · Library · Samples
         Menu bar: icon with the number of active fonts
```

### Workspace tabs (done)
- **Fonts (⌘1):** a list of cards from the library or from the fonts active in macOS.
- **Foundries (⌘2):** foundry tiles with a sample, folders with breadcrumb navigation (back ⌘[), custom logos by drag and drop.
- **Pairing (⌘3):** Pairing Studio, see below.
- **Google Fonts (⌘4, called Discover below):** the public Google Fonts catalogue, see below.
- **Typography (⌘5):** short illustrated articles that link to library filters.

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
- **Samples:** groups of preview texts, import and export.

Version, licences and the update check are in the separate About window.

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

Only the library and active fonts are searched, one family against all precomputed profiles. The result is at most 30 suggestions, at most 2 from one design stem. There is no candidate pre-selection: with 1,250 families scoring takes about 7 ms, in the background.

## The road to version 1.0

Revised 22 Dec 2026 after 0.6.1. The order is: wrong results first, then speed, then verification. New features wait until after 1.0.

### Done since the last revision
- Activation without surprises: whole-family bolt, three states, all or nothing, restore after launch, fonts released on quit.
- Removing fonts from the library with Undo; visible focus in the list.
- Google Fonts: precise consent text and a preview tied to its text.
- Backup and restore, update check, Typography articles, watched folders for font editors.

### 0.6.2: wrong results and texts
1. ✅ The smart set bolt works with exactly the families the set shows, with a check.
2. The support link works once the Buy Me a Coffee account is activated.
3. ✅ The first-run tour pulses a few times and rests. Still to measure in the running app.
4. ✅ Help and both manuals follow the app, with one name for tags, variable fonts, damaged files and About.
5. ✅ Restore from a backup adds missing pairs, sample groups, language samples and preferred copies.

### 0.7: a large library without stalls
1. ✅ One prepared state of activation; set counts and filter results are worked out once per change and shared. The Inactive filter with 5,000 files: p95 0.25 ms (it was 35 ms, the target 4 ms).
2. ✅ Active files are read off the main thread, with bursts of events merged. A watched-folder batch reads them once to decide; each switch still checks macOS itself.
3. ✅ Pairing suggestions off the main thread, with selection that stops at the limit. Counting a chosen folder too.
4. ✅ `LibraryView` split into sidebar, header and list. They are files of one view; separate views with their own state would come only if a measurement asks for it.
5. ✅ Google previews: 100 MB on the disk, 32 MB in memory. Coverage keeps only fonts in the library, with no fixed limit: a lower one would read thousands of files again with every search.
6. Still to measure: scrolling in Instruments (hitches and memory).
7. ✅ Added out of order: the Check tab (14 languages, three levels of findings) and an optional quality mark on cards. Later: more reference fonts and samples judged by eye, a library filter, Compare and export.

### 0.8: reliability
1. Checks run on GitHub for every push. (✅ One shared build makes `run-checks.sh` faster.)
2. A second running copy hands over to the first.
3. Rollback errors are reported, with a message that fits the operation.
4. A replaced font gets a new group, shape and pairing profile without a restart.
5. Damaged tag and group files are backed up and do not block changes. A failed catalogue refresh and a failed migration are reported; unpacking a backup has a size limit.

### 0.9: finish and verification
1. Accent text at 4.5 : 1 on the light window and in the sidebar (now 4.2 and 3.5).
2. A Font menu with the actions for the selection. Appearance follows macOS by default.
3. Decide on one-click updates (for example Sparkle).
4. Still open from the earlier plan, to be confirmed or closed: spacing and type tokens, focus returning from the inspector, the same duplicate rules in Compare for the button and for dragging.
5. Verification: Czech and English, light and dark, the smallest window, Google Fonts offline, restart and logout, the Finder service, the menu bar, VoiceOver, macOS 14, an Intel Mac, and replaced fonts in InDesign, Illustrator, Figma and Affinity.

### 1.0
No open high or medium finding, and one version in daily use for at least two weeks without a fix release.

**Done out of order:** Similar fonts (a button on the card and the S key, the 40 nearest families by shape). A shape filter (weight, width, x-height, contrast; in smart sets too). A compact card row in a narrow window.

**Done (0.6.0): testing fonts straight from a font editor.** A watched folder replaces an overwritten font and activates the new version. Measured with a test font: a running process sees the new version through Core Text, while AppKit name lookups keep the old one until the app restarts. Still to check: InDesign, Illustrator, Figma and Affinity.

**After 1.0:** importing font collections (TTC, OTC), indexing watched fonts in place, Fontshare, notices about new versions in Discover, an expanded catalogue card, a table view, glyph export, sync and teams. Document checking is deferred.
