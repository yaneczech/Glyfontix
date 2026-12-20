# Glyfontix audit: design, performance and features

December 2026. Three separate audits were done by Codex (GPT-6.2, high reasoning effort) over the whole source code and the design brief. I then went through the findings in the code and added my own measurements.

Each finding has a status (**Fixed** means the fix is already in the code):
- **Verified**: I can see the bug directly in the code.
- **To verify**: it depends on macOS behaviour or the running app; it cannot be decided from the source code.
- **Mitigated**: the problem exists but is smaller than Codex rated it. The reason is given.

Severity: **H** high, **M** medium, **L** low.

## Summary

The app is in good shape and the measured operations are fast. The four most serious problems:

1. **Compare breaks the rule "never a fallback font".** The paragraph in a compare card is drawn through `CTFrameDraw`, which also renders characters from a fallback font.
2. **The Active switch works only with the filtered styles.** When you search for "Bold", the switch activates only the bold styles and shows the state only for them.
3. **Partial activation looks like off.** When the second file of a family fails, the first stays active, but the switch shows "off".
4. **The list disappears when searching by characters.** For the duration of the search (up to 0.5 s) the whole list is replaced by a progress indicator. The scroll position, the selection and the loaded previews are lost.

## Measurements (1,478 styles, 329 families, macOS 27.3)

| Operation | Time |
|---|---|
| The list of fonts active in macOS | 16 ms |
| Character search, first / second time | 445 ms / 6 ms |
| Preview of one card (loading, sample, missing characters) | about 0.8 ms |
| Sorting 329 families into groups (in the background) | 0.3 s |
| Detecting the language of a text | 1.25 ms per call |
| Memory | about 170 MB |

The measurement excludes SwiftUI rendering. That could only be measured in Instruments during real use.

---

## 1. Functionality and correctness

### Font activation

| # | Sev. | Status | Finding | Fix |
|---|---|---|---|---|
| F1 | H | Verified | **The Active switch receives a filtered family** (`LibraryView.results`, `model.setActive(family, …)`, `model.isActive(family)`). During a search or a character filter, only the visible styles are activated and shown. | Compute both state and action from the whole family in the library (by name from `model.families`), not from the filter result. |
| F2 | H | Verified | **On an error the family stays partly active and the switch shows off** (`FontActivation.setActive`, `isActive` returns `isSubset`). The conflict check also does not see two files of the same batch with the same PostScript name. | Three states: none, part, all. For "part" offer "Activate the rest" and "Deactivate all". On an error roll back the registrations already made. Check conflicts inside the batch as well. |
| F3 | M | Verified | **Activating two different families can run concurrently.** Both pass the conflict check before anything is registered. | Queue activations one after another in a single actor. |
| F4 | M | To verify | Every URL from `CTFontManagerCopyAvailableFontURLs` counts as "active from Glyfontix". That holds today because the library files live in our folder, but we do not know which file Core Text really uses for a given name. | After a change, verify that the name leads to our file. |

### Previews and character coverage

| # | Sev. | Status | Finding | Fix |
|---|---|---|---|---|
| F5 | H | Fixed | **Compare draws characters from a fallback font** (`TypeSpecimen.swift:146`, `CTFrameDraw`). The warning appears only afterwards. | Draw the paragraph by lines and runs like `FontLine`: replace runs of another font with a crossed-out rectangle. One shared drawing code for the list and Compare. |
| F6 | M | Partly fixed (the .notdef glyph and zero-width characters; the "Missing" text is still without a language) | A run in the requested font is drawn without checking glyph 0 (`.notdef`). Rectangles are drawn only for glyphs with a non-zero width, so combining characters can slip through. The text "Missing …" is computed separately and without a language, so it may differ from the rectangles. | One typesetting pass with the language, derive both the rectangles and the "Missing" text from it. Check glyph 0. |
| F7 | L | Mitigated | Coverage is stored per file, by the first style. Codex rated it M, but the library takes only standalone OTF/TTF. Only named instances of a variable font have several styles in one file, and they share the same character table. | When TTC/OTC collections arrive (F13), store coverage per style and raise the cache version. |
| F8 | M | Verified | The OpenType feature check compares only glyph numbers. Features that change only position (kerning, mark placement) do not pass. The check also runs without a typesetting language. | Compare positions and widths too, and use the same language as the preview. |
| F9 | M | Verified | The axis slider rounds to 0.01, so a narrow axis range rounds to zero. The text field stores the rounded value even without an edit. | Keep full precision and display it by the axis range. Store only edited text. |
| F10 | L | Verified | The language filter covers only Latin script, yet the heading says generally "Language". | Rename to "Language (Latin)", or add more scripts. |

### Import and library integrity

| # | Sev. | Status | Finding | Fix |
|---|---|---|---|---|
| F11 | H | Verified | **A damaged folder in the library blocks re-import** (`FontLibrary.store`). An invalid entry does not pass the duplicate check, but the folder still occupies the target and the move fails. | Distinguish a valid duplicate from an occupied invalid target. Atomically replace an invalid target with the new one. |
| F12 | M | Verified | `.ttc` and `.otc` collections cannot be imported. The file picker does not offer them and the header check rejects `ttcf`. | Support collections and explain that activating a collection switches on all its styles. |
| F13 | L | Verified | An empty folder ends as a success: a checkmark, 0 added, 0 duplicates. | A separate message "No font files found". |
| F14 | M | Verified | Files dragged from Finder: when `loadObject` fails, no fallback path is tried. Cancelling the import does not stop loading. | Try a fallback representation and keep the `Progress` for cancelling. |

### State, selection and Compare

| # | Sev. | Status | Finding | Fix |
|---|---|---|---|---|
| F15 | M | Verified | **Groups and manual assignments are keyed by family name.** A family in the library and another family in macOS with the same name share the analysis and the manual reassignment. | Add the source (library/macOS) to the key. |
| F16 | M | Fixed | At start the classification may be computed before the manual corrections are loaded. After they load, the learned groups are not recomputed (`LibraryModel.load`). | Load the corrections before classification, or call `decideCategories()` after loading. A one-line fix. |
| F17 | M | Verified | The selection survives filtering. The drag badge also counts hidden cards ("+4", but 1 is carried). A ⌘-click that deselects leaves the anchor on the deselected card, so the ←→ arrows change the style of a card that is not selected. | Derive both the selection and the drag count from the visible cards. Move the anchor after a ⌘-deselect. |
| F18 | M | Verified | Cards in Compare are a snapshot. After a font is removed or changed, they do not reconcile with the library. | Keep the style's identity, check it when the library changes, and mark unavailable ones. |
| F19 | M | Verified | The axes panel is bound to a card's index in Compare. If the cards are reordered in the meantime, an edit may go to another card. | Bind by the card's UUID and close the panel when the card disappears. |
| F20 | M | Verified | The Compare button and the P key do not add the same style twice, but dragging does. | One rule for all paths. |
| F21 | M | Fixed | **The Compare button disappears in an empty source** (`if !currentFamilies.isEmpty { toolbar; secondaryBar }`). In an empty library you cannot open Compare with macOS fonts. | Keep the Compare button visible when there is at least one card in Compare. |
| F22 | L | Fixed | Switching the source keeps the selected group, which may not exist in the new source. The list is then empty and the sidebar lacks a row to clear the filter. | Clear the group when switching the source, or remember it per source. |

### Data storage and concurrency

| # | Sev. | Status | Finding | Fix |
|---|---|---|---|---|
| F23 | M | Verified | A damaged `tags.json` or `categories.json` blocks all further edits. Group errors are also reported as "The tag change cannot be saved". | On a read error, back the file up and start again. Separate tag and group errors. |
| F24 | M | Verified | The migration from the old Glyfontic name is skipped when the target folder already exists (even empty). A move error is not shown anywhere. | Merge the contents and report errors. |
| F25 | L | Verified | A bulk drop on a tag or group writes the file once per family. The results of concurrent writes may land in the opposite order. | A batch method in the actor: one write for the whole drop. |
| F26 | L | Fixed | The stored preview size is not checked against the range 24–160. | Clamp the value to that range when reading. |

### Missing font manager features

| # | Sev. | Finding |
|---|---|---|
| F27 | M | **A font cannot be removed from the library, exported or shown in Finder.** |
| F28 | M | **The finished `FamilySpecimen` view (all styles, axes, large samples) is not shown anywhere.** The code exists, but there is no path to it from the library. |
| F29 | L | The Compare contents are lost when the app quits, but the Compare text and colours stay saved. |
| F30 | – | Already proposed: automatic activation, a choice of activation scope (while the app runs / until restart / permanent), a foundry view. |

---

## 2. Performance

| # | Sev. | Status | Finding | Fix |
|---|---|---|---|---|
| P1 | H | Verified | **During a character search the list is replaced by a progress indicator** (`advancedResult?.request != current`). The list disappears for the 130 ms delay and for the whole search (a cold search takes 445 ms). The scroll position, focus and loaded previews are lost and then load again. | Keep the last result displayed with a small "searching" indicator and swap the new result in place. |
| P2 | M | Verified | Filtering (`model.families(matching:)`) and the group counts in the sidebar are computed on every evaluation of the `LibraryView` body. That happens while dragging the size slider, changing the selection or changing the height of Compare. | Store the filter result and the counts as state and recompute only when the inputs change. Split `LibraryView` into smaller views. |
| P3 | M | Verified | `TextLanguage.detect` runs twice on every evaluation of results, about 2.5 ms. A comment in the code claims it runs only when the text changes. | Store the result by text (`onChange`). |
| P4 | M | Verified | Each preview typesets the text twice: once for "Missing …" and once for drawing. On every evaluation the font is also recreated at the new size, with both OpenType feature variants. | One prepared line (`CTLine`) per combination of text + font + size, used both for drawing and for counting missing characters. |
| P5 | M | Verified | `Task.detached` tasks that load a font keep running after cancellation (fast scrolling). Loaded fonts are not shared between the list and Compare. | A shared size-limited cache of loaded fonts that merges repeated requests for the same style. |
| P6 | M | Verified | The paragraph in Compare builds a `CTFramesetter` on every draw and separately typesets the text again for the warning. | Prepare once per text or font change. Related to F5. |
| P7 | M | Fixed | **The fallback sample walks the whole range U+21–U+2FFFF** even when it already has 24 characters (`where` does not end the loop). That is about 196,000 iterations per font without a language sample. | `break` after 24 characters. A one-line fix. |
| P8 | H | Verified | **Every import reloads the whole library** even when it added nothing (only duplicates or a cancel): it walks all entries, groups and sorts them. At 10,000 styles this will be noticeable. | Return only the newly added entries and merge them. Recompute nothing when nothing changed. |
| P9 | M | Verified | `refreshActivation()` walks all macOS fonts and resolves symbolic links on the main thread, on every window activation and every change of registered fonts. | Move it off the main thread and coalesce notifications that arrive in quick succession. |
| P10 | M | Verified | Import copies every file before the duplicate check and then reads it whole for the hash. Copying a large file cannot be interrupted. | Compute the hash while copying, or first from the source. |
| P11 | H | Verified | **The coverage cache of macOS fonts is cleared on every refresh of the list**, even when nothing changed. Searching therefore goes from 6 ms back to 445 ms after every switch into the app. The cache has no upper bound. | Clear only the styles that disappeared and set a reasonable limit. |
| P12 | M | Verified | The character search restarts on every change of the name in the search and ignores the selected group, so it searches more fonts than necessary. Adding a tag does not change the request, so the result stays stale. | Store coverage results by query and apply the name, tag and group to them afterwards. |
| P13 | L | Verified | `model.tags` is built and sorted on every read. `lookup(entryID:)` joins two arrays and walks them linearly. | Store ready values and an ID → style map. |
| P14 | L | Verified | The list of problems at import is not lazy (`VStack`). With thousands of errors it is all created at once. | `LazyVStack`. |

---

## 3. Design and UX

### Fidelity of the preview

| # | Sev. | Status | Finding | Fix |
|---|---|---|---|---|
| D1 | H | Fixed | Compare shows a fallback font. The same finding as F5. | – |
| D2 | M | Verified | **The preview shrinks to fit** (down to 55 %) and is then clipped. With the same size setting a wide font is therefore smaller than a narrow one, and the user cannot tell that something is missing. | Keep the chosen size and hint at clipping with a fade-out, or offer a "fit to width" mode as a separate option. |
| D3 | M | Verified | The paragraph in Compare can silently clip text, so different fonts show different amounts of text. | Show that the text continues. |
| D4 | M | Verified | After the preview text is cleared, the menu keeps a language (e.g. CS), but the cards have their own automatic sample in another language. | When the text is cleared, return the language to Auto, or insert the sample of the chosen language instead of empty text. |

### Layout and hierarchy

| # | Sev. | Status | Finding | Fix |
|---|---|---|---|---|
| D5 | H | Verified | **A long tag name as a heading overflows** (`fixedSize()` even in the two-line fallback layout). The filter row shares space with the size and Compare and does not fit with a long tag or a character query. | Truncate the heading and show it in full in the tooltip. Put the filters in their own row that wraps. |
| D6 | M | Verified | A long tag in the sidebar overflows the width, because `FlowLayout` measures with `.unspecified`. | Limit the item's width to the row width and truncate. |
| D7 | M | To verify | The bar below the preview (name, style, group, origin, 4 controls) has no fallback layout for long style names or for English and Czech ("Neproporcionální"). | An adaptive two-line layout and a decision of what is truncated first. |
| D8 | M | Verified | The right panel (348 points) at the smallest window width (920) covers more than half of the main column. | At a small width open the panel as a popover or push the content aside. |
| D9 | M | Verified | The height limit of Compare uses a fixed reserve of 300 points and ignores the real height of the header. | Compute it from the measured height of the header and the status row. |
| D10 | L | Verified | **The grid drifts:** the header has a 32-point margin, cards 24 and the card content a further 28, Compare 22. Radii of 9–12 points and icons of 10–16 points differ across similar elements. | Introduce one guide line of the main column and a small set of values for spacing, radii and icons. This is the main step towards a Swiss grid. |
| D11 | L | Mitigated | According to Codex the counts have type that is too large (22 and 28 points) against the small section labels (10 points). You set the size of the counts deliberately, so I take this only as a prompt: 10-point section labels are at the edge of legibility. | Enlarge section labels to 11 points. |

### Selection, dragging and macOS

| # | Sev. | Status | Finding | Fix |
|---|---|---|---|---|
| D12 | M | Verified | The keyboard anchor after a ⌘-deselect. The same finding as F17. | – |
| D13 | M | Verified | When dropping onto a card in Compare, the whole border is highlighted, but the card is inserted before it. A drop on a tag gives no confirmation of how many families changed. Empty groups are missing in the sidebar, so nothing can be dropped on them. | Show an insertion marker. A short confirmation "Added to 3 families". Show all groups while dragging. |
| D14 | M | Partly fixed (the hint text; the on state of the button remains) | **The Compare button has no visible on state.** The hint for an empty Compare talks about a "Pin" button that does not exist (the card has a Compare icon). | Mark the on state with a fill. Fix the hint text. |
| D15 | M | Verified | Search, Compare and actions on a selection are not in the app menu. ⌘F is missing. The N and P keys are not listed anywhere. | A View menu (Compare, preview size), ⌘F for search, list the shortcuts in the help. |
| D16 | L | To verify | The hidden window title: each part adds its own top padding (54, 40 and 38 points). | Check the traffic lights, full screen and window dragging. |

### Accessibility and dark mode

| # | Sev. | Status | Finding | Fix |
|---|---|---|---|---|
| D17 | M | Fixed | **The import success icon is not visible in light mode.** It has the colour `ink` (charcoal) on the charcoal background of the status row. | Colour the icon linen (success) or sunflower (warning). |
| D18 | M | Verified | The list switches off the focus effect (`focusEffectDisabled`) and nothing replaces it, so a keyboard user does not know where the focus is. | A custom focus indicator on the card. Add ⇧↑/⇧↓ to extend the selection. |
| D19 | M | To verify | A card is selected with a tap gesture. VoiceOver has no named action for selecting. | `accessibilityAction(named: "Select")`. |
| D20 | M | Verified | An open panel does not take focus and does not return it when closed. Escape is handled by the window and the panel at once. | Hand focus to the panel and return it on close. |
| D21 | M | Verified | Reduce Motion is respected only for the contrast icon. The negative card animations, the sliding of the panel and Compare, arrow-key scrolling and the enlarging of the drop target do not respect it. | Check `accessibilityReduceMotion` for every animation. |
| D22 | M | Verified | The axis slider (19 points) and the Compare handle (18 points) are below the app's own minimum target size of 24 points and cannot be operated with the keyboard. | Use a native `Slider` for axes, enlarge the handle and make it focusable. |
| D23 | M | Fixed | In dark mode the negative card has secondary text with an opacity meant for a dark background, but on a light surface. The contrast may be below 4.5 : 1. | Derive the opacity from the card's surface colour. |
| D24 | L | Verified | A selected tag differs only by fill colour. OpenType feature presets have no "selected" property for VoiceOver. | Add a checkmark or another shape and the `.isSelected` trait. |
| D25 | L | Verified | VoiceOver reads "0 families" until the macOS fonts load (the screen shows a dash). Loading indicators have no label. | Add the label "Loading". |
| D26 | L | Verified | The app's default appearance is Light, not Follow macOS. | Intentional? If not, set `.system`. |

### Localization and inputs

| # | Sev. | Status | Finding | Fix |
|---|---|---|---|---|
| D27 | M | Verified | An invalid hex in the palette or an invalid axis value silently reverts to the previous value. The axis parses the comma by replacement, not by locale. | Leave the faulty text in the field with an error message. Parse through `NumberFormatter`. |
| D28 | L | Verified | Some VoiceOver labels are assembled outside the translation catalogue ("\(title), \(count)", "\(size) pt"). | Put whole sentences in the catalogue. |
| – | – | Verified | Codex marked the plural forms as "to verify", because it did not see the catalogue. The catalogue has them (cs: one/few/many/other, en: one/other), so this finding drops. | – |

---

## Recommended order

1. **Quick fixes** (each one to three lines): F16 corrections after start, P7 the `break` in the sample, D17 the icon in the status row, D14 the Compare hint text, F21 the Compare button in an empty source, F22 and F26.
2. **The rule "never a fallback font" everywhere:** F5/D1, F6 and P4/P6. One shared drawing code for a line and a paragraph.
3. **Activation:** F1–F3. The whole family, three states, activation one after another. It makes sense to do it together with the new activation scope and automatic activation.
4. **A smooth list:** P1, P2, P3, P11 and P8.
5. **Library management:** F27 remove, export and show in Finder, F28 family detail, F11 and F12.
6. **Accessibility and the grid:** D10, D18, D20–D22 and D5–D8.
