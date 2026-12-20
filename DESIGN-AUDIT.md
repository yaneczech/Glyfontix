# Visual and graphic audit of Glyfontix

December 2026. The audit was done by Codex (GPT-6.2, high reasoning effort) in two rounds: first from nine screenshots of the app only (light and dark mode), then over the whole source code. I went through the findings. Those that decide the order of work I verified directly in the code.

Finding status:
- **Verified:** I saw it in the code or in the running app.
- **Codex:** Codex backed it with a code reference; I did not check it again.

Severity: **H** high, **M** medium, **L** low. Functional bugs already in [AUDIT.md](AUDIT.md) are not described again here, only referenced.

## Summary

The brand holds: linen paper, a sunny selection in the sidebar, coral only as an accent and in the logo. The best-looking screens are those where one font sample rules (the list of active fonts, foundries, pairing). The general impression comes from the controls below the sample. System pickers, custom pills, text menus and the icons themselves feel like four different systems.

The three most important things:

1. **The bolt shows and changes only the filtered styles (H, Verified).** When you search for "Bold", the list receives the family narrowed to the bold styles ([LibraryModel.swift](Glyfontix/LibraryModel.swift) `families(matching:)`). The bolt then shows the state for those only and activates only them. This is finding F2 of AUDIT.md; the new bolt inherited it.
2. **Restoring active fonts after logout does not work (H, Verified).** At start `load()` first calls `refresh()`, which through `refreshActivation()` saves the list of currently active files. After a logout that list is empty, so it overwrites the remembered fonts before `restoreActiveFonts()` reads them.
3. **The interface typography has 17 font sizes (M, Codex).** The small range is crowded with 10, 10.5, 11, 11.5, 12 and 12.5 pt. Controls and passive labels are therefore hard to tell apart.

## A. Visual audit (what the user sees)

| # | Sev. | Status | Screen | Finding | Fix |
|---|---|---|---|---|---|
| A1 | H | Verified | Card, Discover | The bolt has only an 18 × 18 pt click area. VoiceOver always reads it as "Activate in macOS", even when a click switches the font off. In Discover a click adds and activates, but VoiceOver does not say so. | A 28 pt area. A label by action: Activate / Deactivate / Add and activate. A tooltip by the chosen activation scope, not always "until logout". `LibraryTheme.swift › ActivationBolt` |
| A2 | M | Codex | Card | The sample cuts a word and a glyph in the middle. Line height can also shrink the type below 55 %, so two samples of the same size look different. | A short fade on the right edge as an overflow mark. Wrapped text in the expanded card. `FontPreview.swift › FontLine` |
| A3 | M | Verified | Card | For a one-style family the card opens on Glyphs, but no tab is marked as selected. The expand button is once called "31 styles" and once "Detail", though it opens the same thing. | Bind the selected tab to the one actually shown. One name "Detail ⌄", the style count as an ordinary value next to it. `LibraryFilters.swift › LibraryFamilyRow.body, metadata` |
| A4 | M | Codex | Glyphs | Hover and selection of a character have the same 10 % fill, selection adds a coral border. You cannot move between glyphs with the keyboard. | Hover only a light fill, selection a fill with a border, a separate ring for keyboard focus, arrow keys to move. `CardDetails.swift › GlyphCell` |
| A5 | M | Codex | Glyph detail | After the colours were calmed, the metric guides have only 1.9–2.7 : 1 against the background. In light mode they almost vanish (verified on a screenshot). | Strengthen the horizontal guides to about 3 : 1, keep the baseline the strongest. `CardDetails.swift › GlyphDetail.horizontalColor, verticalColor` |
| A6 | M | Codex | Fonts header | The font size and Compare are only 10 pt apart and read as one group. Compare looks equally open when closed and open. | 16 pt between groups. Highlight an open Compare like a selected state elsewhere. `LibraryView.swift › sizeControl, compareToggle` |
| A7 | M | Codex | Foundries | A foundry name has one line and gets truncated ("SCREEN Graphic Solutio…"). The tooltip does not show the full name. | Two lines for the name, the full name in the tooltip. `FoundryBrowser.swift › FoundryTile` |
| A8 | M | Codex | Pairing | The bar "Text Arial Narrow ⌄ · Looking for · Text · Heading" is hard to read: the word "Text" appears twice with different meanings. At the minimum window width only about 214 pt is left for the sample. | Labels "Starting font" and "Looking for a font for: Text / Heading". For a narrow window, narrow the suggestions column or move it below the sample. `PairingStudio.swift › anchorButton, rolePicker` |
| A9 | M | Codex | Discover | After the preview text changes, the old preview stays and a load error is not shown. A failed catalogue refresh (when one exists already) reports nothing. "In library" is shown even for a font that is only in the system. | Bind the preview to the specific text. Show the refresh error next to the update date. Distinguish "In library" from "In macOS". `DiscoverView.swift › DiscoverCard`, `GoogleFonts.swift › load` |
| A10 | M | Codex | List | Keyboard focus is not visible (`focusEffectDisabled`). A selected card has the same 2 pt border whether the list has focus or not. The inspector does not return focus when closed. | Distinguish focus from selection. After the inspector closes, return focus to the button that opened it. `LibraryView.swift › results, inspector` |
| A11 | L | Codex | Sidebar | The dash next to "Active in macOS" means "not loaded yet" but reads as zero. The hint under Smart sets refers to a button that appears only after the selection is narrowed. | A small loading indicator instead of the dash. Show the hint only when the set can be saved. `LibraryView.swift › SourceBlock, smartSetList` |
| A12 | L | Codex | Negative, preview | The note about missing characters on a negative card in a dark window has only about 4.2 : 1. The preview error text has a fixed 55 % (3.5 : 1 on a light card). | Use the card's text colour (ink and the opacity of secondary text) for these states too. `FontPreview.swift › FontLine, FontPreview` |
| A13 | L | Codex | Long names | The heading, the counts and a long tag in the sidebar are not truncated and can overflow the column. | Truncate, with the full words in the tooltip. Limit the width of items in `FlowLayout`. `LibraryView.swift › titleText, TagPill`, `LibraryTheme.swift › FlowLayout` |

## B. Graphic system

### Interface typography

Codex counted 118 fixed font sizes in the code, plus 7× `.caption`, 13× `.callout` and 1× `.headline`.

| Size (pt) | Occurrences | Mostly where |
|---:|---:|---|
| 10 | 4 | section labels, licence |
| 10.5 | 3 | sidebar, OpenType codes |
| 11 | 8 | filters, language menu |
| **11.5** | **31** | card metadata, metrics, counts, tags |
| **12** | **22** | commands, fields, Pairing |
| 12.5 | 9 | Info, empty states |
| **13** | **12** | family names, fields |
| 14 / 15 | 1 / 6 | small headings |
| 17 / 19 / 20 | 5 / 1 / 3 | panel headings |
| 22 / 24 | 4 / 3 | counts in headers, brand mark |
| 32 / 34 | 4 / 1 | workspace headings |
| 44 | 1 | the question mark for an unknown foundry |

A proposed scale: **11** (section labels, tags), **12** (metadata, metrics, commands), **13** (names, fields), **15** (small headings), **20** (panel headings), **22** (counts), **24** (brand mark), **32** (workspace headings). Exceptions: 10 pt monospaced type for the licence and the 44 pt question mark. Font samples have their own scale and do not belong in this one.

### Radii, strokes, spacing, icons

| Property | Today | Proposal |
|---|---|---|
| Corner radius | 5, 6, 7, 9, 10, 11, 12, 18, 24, 26, 100 | **6** cells and swatches, **10** controls and inner panels, **18** cards, **24** overlays, a capsule instead of 100 |
| Stroke | 1; 1.25; 1.5; 2; 3 pt | **1** borders, **2** focus and active state, a dashed stroke only for a drop target |
| Spacing | up to 24 different values in one file (−14 to 40) | **2 / 4 / 8 / 12 / 16 / 24 / 32**, content margin 24 pt, sample inset 32 pt, 40 pt header |
| Icons | 10–18 pt in nine sizes, empty states 22–30 | **12** small, **14** ordinary actions, **18** navigation, **24/28** empty states; a 28 pt click area regardless of the drawing |

Headers and foundry tiles start at 32 pt, cards in Fonts and Discover at 24 pt, the Compare shelf at 22 pt. That is why the margins between screens drift slightly. The search field in Foundries has its inner padding twice (14 + 14 pt).

### Colours and contrast (WCAG, computed from the values in `LibraryTheme.swift`)

| Foreground | Light surface E8EDDF | Light card F4F6EF | Light panel CFDBD5 | Dark surface 242423 | Dark card 333533 | Dark panel 2C2E2D |
|---|---:|---:|---:|---:|---:|---:|
| Text (carbon / linen) | 13.0 | 14.3 | 10.9 | 13.0 | 10.4 | 11.5 |
| Secondary text (68 % / 60 %) | 5.0 | 5.2 | 4.6 | 5.6 | 4.8 | 5.2 |
| Control borders (55 % / 42 %) | 3.4 | 3.5 | 3.2 | 3.5 | 3.2 | 3.3 |
| Accent (C2461F / FF7247) | **4.2** | 4.6 | **3.5** | 5.7 | 4.6 | 5.0 |
| Sun F5CB5C | 1.3 | 1.4 | 1.1 | 10.0 | 8.0 | 8.8 |

- Coral text on a light surface (4.2) and in the sidebar (3.5) does not meet 4.5 : 1 for small text. Proposal: a separate "accent text" role with a darker coral for small labels on light surfaces.
- The yellow bolt has a dark outline in light mode, so the low contrast of the sun (1.3) does not matter to it.
- Secondary text and control borders meet WCAG on all surfaces.

### Compare colour presets (done)

The four presets (Paper, Ink, Moss, Plum) had a contrast of 10–14 : 1, but mostly covered muted dark-on-light. Newsprint, kraft board, the app's surfaces, vivid colours, signage and deliberately weak contrast were missing. Codex proposed 20 pairs in five groups. I recomputed the contrast of all of them and it holds. All 16 ordinary pairs meet AAA (≥ 7 : 1). The Stress tests group is deliberately below it and shows where thin strokes get lost.

| Group | Presets |
|---|---|
| Paper and print | Paper 10.32 · Newsprint 8.08 · Kraft 7.92 · Ruby 8.32 |
| Dark surfaces | Ink 14.17 · Slate 8.58 · Charcoal 13.03 · Terminal 10.34 |
| Colours and brand | Linen 13.03 · Plum 10.73 · Moss 11.15 · Sun 10.05 |
| High contrast | Soot 21.00 · Spotlight 19.46 · Enamel 10.16 · Lagoon 10.93 |
| Stress tests | Coral 5.73 · Dust 3.85 · Mist 2.47 · Clay 1.62 |

Instead of a grid, the panel has one row with the current pair. Presets open in a popover by group, and the name and contrast appear on hover. A Swap colours button and an "AAA body text" row were added.

## 10 fixes with the best ratio of effect to effort

1. **The bolt works with the whole family** and has a "partially active" state. `LibraryView.swift › results`, `LibraryModel.swift › isActive, setActive`
2. **Read the remembered active fonts before `refresh()` overwrites them.** `LibraryModel.swift › load, refreshActivation, restoreActiveFonts`
3. **The bolt: a 28 pt area and labels by action** (Activate, Deactivate, Add and activate, in progress). `LibraryTheme.swift › ActivationBolt`
4. **During an advanced search, keep the list in place** and show progress at Filters. `LibraryView.swift › results`
5. **Fix the selected tab for a one-style family, one label "Detail", a visible Compare state.** `LibraryFilters.swift`, `LibraryView.swift › compareToggle`
6. **Discover: a preview tied to the text and a visible catalogue refresh error.** `DiscoverView.swift`, `GoogleFonts.swift`
7. **Visible keyboard focus and focus returning from the inspector.** `LibraryView.swift`
8. **An overflow mark on a sample and the card colour for preview error states too.** `FontPreview.swift`
9. **Truncating long names and two lines for a foundry name.** `LibraryView.swift`, `FoundryBrowser.swift`
10. **A type scale and spacing as tokens in `LibraryTheme`**, converted screen by screen.
