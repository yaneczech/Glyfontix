# Glyfontix — independent application audit

**Date:** 20 December 2026  
**Revision:** `07b1c87`  
**Scope:** 24 Swift files, 10,388 lines of source code, the Xcode project, localization catalogues, documentation and the available test tools.

## 1. Overall assessment

Glyfontix has a thoughtful visual identity, well-handled work with Core Text and, for its size, exceptionally broad functionality. I see the largest gaps before the release of version 1.0 in activation reliability, management of derived state, protection of user data and keyboard control.

**The most important new findings**

- After an import is cancelled, the app can still activate fonts.
- Recovery after a crash can lose the record of temporarily activated fonts.
- A damaged smart set can cause activation of a much larger number of fonts than the user intended.
- Pairing and similar fonts can work with stale profiles even after the library changes.
- Several asynchronous views can show the result of a previous request under the name of the currently selected font.
- Discover sends Google part of the custom preview text without enough explanation in the consent.

### Indicative rating

| Area | Rating | Main gap |
|---|---:|---|
| Visual identity | 8/10 | Consistency of details |
| Typography and layout | 7/10 | Too many sizes and fixed dimensions |
| UX and macOS integration | 7/10 | Menus, undo, handling of selection |
| Accessibility | 6/10 | Focus, keyboard, system preferences |
| Localization | 8.5/10 | Assembling texts and a few exceptions |
| SwiftUI architecture | 6.5/10 | Size of views and derived state |
| Correctness and reliability | 6/10 | Activation, data invalidation, concurrency |
| Testability | 4/10 | No automated regression tests |

The rating is an expert estimate from the source code.

### Method and limits

I read `AUDIT.md`, `DESIGN-AUDIT.md`, `FEATURES.md`, `PLAN.md` and `LOCALIZATION.md`. I compared the findings with the current implementation, including places where the documentation contradicts itself.

The audit was **read-only**. I changed no files. Given that restriction, I did not run a build, the app, Instruments or tests that change font registration. The visual audit rests on the implementation and an independent recomputation of colours. The behaviour of real VoiceOver, of materials over different backgrounds and the layout of the running app need separate verification.

All references to Swift files are relative to the `Glyfontix/` folder.

**Severity**

- 🔴 **Critical** — major data loss or a security problem. I did not confirm such a finding.
- 🟠 **High** — an incorrect operation, a significant breach of expectations or a threat to the user's trust.
- 🟡 **Medium** — a repeatable problem in a used feature, in accessibility or in performance.
- 🔵 **Low** — a smaller inconsistency, a minor bug or technical debt.

The label **already known** means that the problem is described by one of the earlier audits and is still present in the code. The fixes given are proposals.

---

# 2. Review of earlier audits

## What already looks fixed

Many of the most serious items of the original audit no longer match the current source code.

| Original finding | Current state | Evidence |
|---|---|---|
| F1 — activation of a filtered family | ✅ Fixed | `LibraryModel.swift:390–395, 505–508` uses the whole family via `familiesByName`. |
| F2 — missing partial state | ✅ State fixed | `FontLibrary.swift:431–439`, `LibraryTheme.swift:614–618`. |
| F2 — rollback of a failed activation | 🟡 Partly | `FontLibrary.swift:348–358` performs a rollback but ignores its errors. |
| F3 — concurrent activations | ✅ Fixed | `FontLibrary.swift:321–332` serializes batches with a lock. |
| Restore after logout from DESIGN-AUDIT | ✅ Fixed | `LibraryModel.swift:105–119, 398–404` blocks a premature overwrite of the list. |
| A1 — bolt size and label | ✅ Fixed | `LibraryTheme.swift:542–585, 623–627`, a 28 × 28 pt area and a dynamic label. |
| A3 — unselected tab of a one-style family | ✅ Fixed | `LibraryFilters.swift:184–193` binds the selection to the tab actually shown. |
| F5/D1 — fallback font in Compare | ✅ Fixed | `TypeSpecimen.swift:155–175`, shared `StrictText`. |
| F6 — glyph 0 and zero-width marks | 🟡 Mostly | `FontPreview.swift:165–196`, `FontSearch.swift:228–237`. The language of the warning is still missing. |
| F16 — recomputing classification after corrections load | ✅ Fixed | `LibraryModel.swift:111–116`. |
| F19 — axes bound to a Compare index | ✅ Fixed | `LibraryView.swift:219–221, 462–468` uses a UUID. |
| F21/F22 — empty source and group change | ✅ Fixed | `LibraryView.swift:449–456, 609–615`. |
| F28 — unreachable specimen | ✅ Fixed | `LibraryFilters.swift:293–300`, `LibraryView.swift:883–890, 997–1000`. |
| P7 — walking the whole Unicode range | ✅ Fixed | `SampleText.swift:111–116`. |
| D7 — long metadata bar | 🟡 Improved | `LibraryFilters.swift:279–289, 331–347` offers a compact variant. |
| D15 — unreachable shortcuts N, P | 🟡 Improved | `LibraryView.swift:814–815`, `LibraryFilters.swift:362–369` contain hints. |
| D17 — invisible import icon | ✅ Fixed | `LibraryView.swift:1338–1341`. |
| D21 — animation of individual cards | 🟡 Improved | `LibraryFilters.swift:208, 240–242, 404–443`. |
| D23/A12 — negative card | 🟡 Improved | `LibraryFilters.swift:169–174, 240` also changes the environment of descendants. |
| D25/A11 — VoiceOver reads zero families | ✅ Fixed | `LibraryView.swift:1407–1409` omits an unknown count. |
| D27 — invalid colour | 🟡 Improved | `ComparisonShelf.swift:240–248` shows the error while typing. |

The documentation needs updating, above all `PLAN.md:138`, which still claims the specimen has no entry point.

---

# 3. Correctness, import and activation

## F01 — A cancelled import can continue with activation

🟠 **High · new finding**

`LibraryModel.swift:622–635, 665–667, 688–714`  
`FontLibrary.swift:152–179`

`importAndActivate` first obtains the PostScript names of all input fonts. After the import finishes, it continues as follows.

```swift
await finishImport(urls, unreadableDrops: 0)
guard activate else { return }
```

It checks neither the cancellation of the task, nor `ImportReport.cancelled`, nor the success of the import.

It then looks up the names in the whole library. It can therefore also activate a previously imported version of a font whose new import the user has just stopped or which failed.

**Impact:** The user clicks Stop, yet the state of fonts in macOS still changes. With a permanent activation, the change survives a restart.

**Fix:** Return a structured result from the import with the exact identifiers of the successfully imported and verified duplicate files. Check cancellation before activating and activate only the files from that result.

---

## F02 — Recovery after a crash loses ownership of temporary activations

🟠 **High · new finding**

`LibraryModel.swift:414–437`  
`FontLibrary.swift:335–338, 388–403, 442–457`

The scope "While Glyfontix runs" is realized by a `.session` registration and a manual unregistration at quit.

At start, however, the app immediately removes the stored record.

```swift
defaults.removeObject(forKey: FontActivation.whileRunningKey)
```

If the app crashed before, a font can still be registered. A repeated activation skips it because it is already active. At the next orderly quit it will no longer be on the list of files to release.

Apple confirms that the scope [CTFontManagerScope.session](https://developer.apple.com/documentation/coretext/ctfontmanagerscope/session) lasts for the user's login session.

**Impact:** Temporarily activated fonts can remain available to other apps even after Glyfontix is later quit.

**Fix:** At start, first compare the old record with the registered files and the library. Keep still-valid temporary registrations, or release them in a controlled way. Delete the record only after a successful settlement.

---

## F03 — Batch activation is still not reliably atomic

🟠 **High · already known, F2 · partly fixed**

`FontLibrary.swift:334–358, 368–385`

The conflict check compares the files being prepared only with names available before the batch started. Two new files with the same PostScript name can therefore pass the preliminary check at the same time.

When registration fails, any error of the rollback is also ignored.

```swift
for file in registered { try? unregister(file) }
```

Deactivation, on lines 368–385, has a much better implementation that collects and reports restore errors.

**Impact:** The app can report a failed activation and leave some fonts registered. The user has no information which ones.

**Fix:** Before registering, build a map of PostScript names to URLs for the whole batch being prepared. For activation add the same level of rollback handling that deactivation already has.

---

## F04 — Restoring one conflicting font can defeat the restore of the whole library

🟠 **High · new finding**

`LibraryModel.swift:117–119, 398–405, 414–424`  
`FontLibrary.swift:334–358`

Remembered fonts are restored by a single call of batch activation. If even one file is in conflict, the whole batch can be rejected.

After a failure, writing the current state is enabled and `refreshActivation()` is called.

**Impact:** One conflicting version can prevent the restore of dozens of otherwise valid fonts. The original list is then overwritten with the current, potentially empty state.

**Fix:** Restore by family, record failed items separately and offer a retry. Store the user's wish to restore a font separately from the immediate state of the registry.

---

## F05 — A damaged smart set can widen bulk activation

🟠 **High · new finding**

`SmartSets.swift:67–86, 95–108`  
`LibraryView.swift:360–363, 412–430`

The decoder suppresses errors of individual fields with `try?`. On an error, for example, the list of categories can become `nil`, the query an empty string and `system` `false`.

A set that originally contained a single filter can then, after a failed decoding, match the whole library. It then gets the control for bulk activation.

The `.unreadable` backup may not catch this situation, because the object itself was decoded successfully.

**Impact:** The user clicks the bolt of a familiar set and activates considerably more fonts than expected.

**Fix:** Distinguish a missing optional field from a field present in an invalid format. Mark incompletely restored sets, back them up and forbid their bulk operations until repaired.

---

## F06 — Damaged library content can pose as a valid duplicate

🟠 **High · extension of already known, F11**

`FontLibrary.swift:220–255`

The original audit correctly identified the problem with an occupied unreadable target folder. The current implementation also treats as a valid record a file with readable metadata and a readable path to the font.

It does not check whether the content of the stored font still matches the directory hash or whether it can be opened as a font.

**Impact:** A damaged but readable file can prevent repair by re-importing the original. The import reports a duplicate.

**Fix:** On a target collision verify the integrity of the stored font. Move an invalid object to quarantine and safely replace it with a verified import. Offer a full library check in Maintenance.

---

## F07 — Automatic activation has a different scope than Settings promises

🟡 **Medium · new finding**

`SettingsView.swift:431–453`  
`FontLibrary.swift:535–554`  
`Resources/Localizable.xcstrings:1604`

Settings says that automatic activation lasts until logout. The implementation uses `ActivationScope.current`, so also permanent activation or activation for the time the app runs.

**Impact:** The user can unintentionally activate fonts permanently by merely opening a document in another app.

**Fix:** Update the Czech and English explanations by the scope actually chosen. For permanent automatic activation, warn explicitly about its duration.

---

## F08 — Automatic activation can be on only in the user interface

🟡 **Medium · new finding**

`FontLibrary.swift:497, 516–533`  
`LibraryModel.swift:448–452`  
`SettingsView.swift:441–454, 525–526`

Registering the request handler can end with an early `return` if the symbol is unavailable or the relevant event source cannot be created.

By then, however, the preference has already been stored as on. The existing `isRunning` is not used in Settings.

**Impact:** When this integration fails, the user sees a feature switched on that does nothing. The actual frequency of failure needs verification on supported macOS versions.

**Fix:** Return a result from `setEnabled`, separate the requested and the actual state and show any unavailability of the feature.

---

# 4. Discover, network communication and privacy

## S01 — The consent does not explain sending the user's text

🟠 **High · new finding in the audit, recorded in PLAN.md:54**

`DiscoverView.swift:9–11, 197–205, 230–244`  
`GoogleFonts.swift:288–303`  
`SettingsView.swift:262–265`

Discover shares `PreviewText` with the library. When generating a preview, it builds from it a sequence of up to 200 distinct non-blank characters in order of first occurrence and sends it to Google in the `text=` parameter.

The consent mentions the IP address but does not state this.

For a short text with no repeated characters, the sent sequence can preserve almost its whole content. The user may have entered that text in the local library already.

**Impact:** A potential handover of part of a non-public project name, a client's text or other sensitive content to an external service.

**Fix:**

1. Use a separate default text for Discover.
2. Make sending custom text conditional on a separate, understandable option.
3. Describe the transfer directly in the consent and in Settings.
4. If the API allows, sort the characters before sending and remove the information about their original order.

---

## S02 — The check of the destination server is too loose

🟡 **Medium · new finding**

`GoogleFonts.swift:86–114, 245–268, 316–320`

The check uses `host()?.hasSuffix("gstatic.com")`. Such a condition does not verify the exact boundary of the domain. At the same time, no consistent check of the scheme, the redirect target or the maximum response size is visible in the app.

I did not demonstrate abuse or a compromise of the service. This is insufficient defence when processing external data.

**Impact:** With an unexpected response from the service, the app can accept content from another place or load an excessive amount of data into memory.

**Fix:** Centralize the verification of HTTPS and of specific allowed domains, including the subdomain boundary. Check redirects, the size of downloaded data and the number of files. To handle redirects use the relevant [URLSessionTaskDelegate](https://developer.apple.com/documentation/foundation/urlsessiontaskdelegate/urlsession(_:task:willperformhttpredirection:newrequest:completionhandler:)).

---

## S03 — A stale preview can be passed off as current

🟠 **High · already known, A9**

`DiscoverView.swift:312–332`  
`GoogleFonts.swift:288–313`

When the text changes, `failed = false` is set, but the previous `descriptor` stays. A successful result is stored without a final `Task.isCancelled` check.

The downloaded font is a subset of the characters of a specific text.

**Impact:** The new text can be rendered with the old subset of the font. The app can then wrongly claim that the font does not support, for example, Czech characters. When loading fails, the error can be completely hidden.

**Fix:** Keep a state `loading / ready(key, descriptor) / failed(key)` and draw only the result matching the current key. Check task cancellation before publishing the result. Briefly coalesce text changes.

---

## S04 — The "In library" state depends on navigation history

🟡 **Medium · extension of already known, A9**

`DiscoverView.swift:40–50, 184–207, 300–307, 364–381`  
`LibraryView.swift:192–201`

Discover merges library and system font families into one set flag `owned`. System fonts, however, are not loaded separately when entering Discover.

**Impact:** After a clean start the same family can be offered for download, and after a visit to the Active in macOS source it is marked "In library". A system presence also blocks adding one's own copy.

**Fix:** Use one consistent state `.absent`, `.system`, `.library`, `.both` and refresh the system list when entering Discover too.

---

## S05 — A catalogue refresh can fail without any feedback

🟡 **Medium · already known, A9**

`GoogleFonts.swift:150–175`  
`DiscoverView.swift:147–155`

If a catalogue already exists, a failed update is ignored in the `catch` block.

**Impact:** The user cannot tell the difference between a current catalogue and a failed manual refresh.

**Fix:** Keep the last available data and add a state "Refresh failed" with the date of the last success and an option to retry.

---

# 5. Search, smart sets and pairing

## P01 — Font profiles are not invalidated while the app runs

🟠 **High · new finding**

`LibraryModel.swift:202–256, 265–274, 519–527, 717–732`  
`FontPairing.swift:499–519`

`preparePairing()` treats an existing family profile as current solely by the presence of its name in `pairProfiles`.

```swift
let pending = pairingFamilies.filter { pairProfiles[$0.name] == nil }
```

The verification of the file fingerprint is done only for the families selected this way. Existing in-memory profiles are neither removed nor updated when the library changes.

**Impact:**

- A newly imported Bold or Italic may not influence pairing suggestions.
- After a system font is deactivated it can remain among the candidates.
- The shape filter and similar fonts can use old metrics.
- A profile can contain a style ID that is no longer available.

**Fix:** On every change of source, compare the identity and fingerprint of families with the current in-memory cache. Recompute changed ones and drop removed ones. Add a revision of the input data to measurement results.

---

## P02 — Collision of same-named families across sources

🟡 **Medium · already known, F15**

`LibraryModel.swift:73–82, 171–196, 207–215`

Classification, manual corrections, foundries and profiles are based on the family name.

**Impact:** Two different versions of a same-named family can share a foreign classification, foundry or measured properties. The order of processing may decide which information wins.

**Fix:** Introduce a stable family identity that includes the source and file identifiers. Sharing manual categories between versions can optionally be introduced as an explicit product decision.

---

## P03 — Pairing does not verify the real coverage of the sample

🟠 **High · new finding**

`FontPairing.swift:66–76, 101–106, 208–214, 232–240`  
`PairingStudio.swift:591–605, 617–626, 641–644`  
`PLAN.md:105`

The algorithm removes punctuation from the verified text. Coverage also comes from one representative style of the family, although the sample also uses the bold and the italic.

**Impact:** The app recommends a pair that cannot handle the real text. A typical example is missing quotation marks, dashes or diacritics in one of the styles.

That directly contradicts the intent described in the plan.

**Fix:** Keep the fast preliminary filtering by profile. For the best candidates verify the full text, including punctuation, on the real styles with the same mechanism as in the previews.

---

## P04 — A family containing only an italic can produce an empty sample

🟡 **Medium · new finding**

`FontPairing.swift:15–19, 67–72`  
`PairingStudio.swift:233–249, 597–605`

The selection of the representative `regular` style has a fallback for a family without an upright style. The `face(for:)` selection does not have one.

For a family containing only an italic, a profile can therefore be created but `PairFaces` cannot be assembled.

**Impact:** A recommendation or a manually chosen pair can end with an empty `Color.clear` area.

**Fix:** Define a single rule for families without an upright style, or exclude them from automatic suggestions. For a manually chosen pair, show the available style or an explanation.

---

## P05 — When the automation finds no pair, the option to create a custom one disappears

🟡 **Medium · new finding**

`PairingStudio.swift:97–114, 353–370`

With empty suggestions, no custom pair and an empty list of saved pairs, only a placeholder is shown.

The **Custom** button sits inside the suggestions column, which is not created at all in this state.

**Impact:** Exactly when the automatic recommendation fails, the user cannot reach the manual alternative.

**Fix:** Put a "Choose a custom pair" button in the empty state as well, or keep the right column always available.

---

## P06 — Similar fonts ignore visible filters

🟡 **Medium · new finding**

`LibraryView.swift:211–226, 565–571, 859–879, 914–924, 1031–1038`

The similar-fonts mode uses its own list of results. Changing the group or name ends it, but changing the language, required characters, OpenType or shape does not.

**Impact:** The user can have a Czech or specific-character filter active in the header and at the same time see similar fonts that do not meet the filter.

**Fix:** Apply all active filters to the candidates before sorting by similarity. Alternatively, explicitly pause the filters when entering the mode and show that clearly.

---

## P07 — An advanced search has stale results after a tag change

🟡 **Medium · already known, P12**

`LibraryView.swift:6–12, 109–113, 202–210`  
`LibraryModel.swift:375–385`

The search request contains the tag name but not the revision of its assignment.

**Impact:** A newly assigned family may not enter the results while a character filter is active until the user changes another filter.

**Fix:** Separate the result of the coverage computation from the name, tags and groups. Cache the coverage computation separately and apply the other conditions to current data.

---

## P08 — The OpenType filter does not recognise some functional changes

🟡 **Medium · already known, F8**

`FontSearch.swift:136–142, 252–271`

The check compares sequences of glyph IDs. Changes in glyph positions or spacing do not show in the result.

**Impact:** A valid feature that works only with the position of characters can be judged as not working.

**Fix:** Compare a structured typesetting result containing glyphs, positions and widths. Set the same language attributes as in the preview.

---

# 6. Visual design

## 6.1 Colour system and contrast

The basis of the palette is good. The linen surface, dark charcoal text, coral accent and sunflower selection make a well recognisable identity.

I recomputed the contrast from the values in `LibraryTheme.swift:13–49` by the relative luminance of sRGB.

For ordinary text I use a reference threshold of 4.5 : 1 and for important non-text elements 3 : 1, according to [WCAG 2.2 — text contrast](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html) and [non-text contrast](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html).

| Colour role | Light surface | Light card | Light panel | Dark surface | Dark card | Dark panel |
|---|---:|---:|---:|---:|---:|---:|
| Main text | 13.03 | 14.26 | 10.91 | 13.03 | 10.37 | 11.47 |
| Secondary text | 4.99 | 5.20 | 4.58 | 5.61 | 4.84 | 5.18 |
| Coral accent | **4.20** | 4.60 | **3.52** | 5.73 | 4.56 | 5.05 |
| Text at 45 % opacity | **2.63** | **2.68** | **2.52** | **3.80** | **3.42** | **3.60** |

These are nominal values on opaque surfaces. Real materials may affect the results.

### V01 — The variable font mark has insufficient contrast

🟡 **Medium · new finding**

`LibraryFilters.swift:499–513`

The "variable" button uses 10.5 pt text at 45 % opacity. On an ordinary light card the contrast is about **2.68 : 1**, on a dark one **3.42 : 1**.

On hover the legibility improves, but the user must first find the control.

**Impact:** An easily overlooked variable axes feature, especially for users with weaker eyesight.

**Fix:** Use the card's secondary text, enlarge the size to at least 11 pt and keep the subtlety through the border and the typographic weight.

### V02 — One coral token has too many roles

🟡 **Medium · already known, DESIGN-AUDIT B**

`LibraryTheme.swift:39–49`  
`SettingsView.swift:121–123, 195–209`  
`FontPreview.swift:40–43`

Coral serves at once as fill, text, icon and indicator. On a light surface and panel it is not sufficient for small text. Settings also hard-codes the light variant `.tint(LibraryTheme.accent(.light))` even in dark mode.

The preview error text still uses a fixed 55 % opacity, which on a light card comes to about 3.53 : 1.

**Impact:** Inconsistent legibility of links, errors and small controls.

**Fix:** Separate the tokens `accentText`, `accentFill`, `accentIndicator` and `errorText`. Settings must use the current colour environment.

### V03 — The selection mark of a negative card can have low contrast

🟡 **Medium · new finding**

`LibraryFilters.swift:169–174, 232–240`

The colour of the selection border derives from the scheme of the parent window, although the negative card inverts its own surface.

In dark mode a light coral can thus appear on a light negative background with a contrast of about **2.27 : 1** against the inner surface.

**Impact:** The selection of a negative card can be hard to recognise. The overall look of the border also needs verifying against the outer background.

**Fix:** Use a separate token for the selection border that depends on the card's real surface. Add a second contrasting line for increased contrast.

---

## 6.2 Typography, spacing and geometry

### V04 — The type scale keeps growing

🟡 **Medium · already known, DESIGN-AUDIT B**

`LibraryTheme.swift:51–73, 165–172`  
`LibraryFilters.swift:260, 294–295, 314–315, 501–505`  
`TypeSpecimen.swift:28–43`

In the current code I counted **126 explicit numeric uses of `.system(size:)` and `.heading(size:)`**, in 17 different sizes in total.

| Size | Occurrences |
|---|---:|
| 10 | 4 |
| 10.5 | 5 |
| 11 | 9 |
| 11.5 | 32 |
| 12 | 25 |
| 12.5 | 9 |
| 13 | 13 |
| 14–15 | 7 |
| 17–24 | 16 |
| 32–44 | 6 |

11.5–12.5 pt alone account for 66 occurrences.

**Impact:** Small differences make the hierarchy harder to recognise and make changes to the legibility of the whole interface more expensive.

**Fix:** Introduce semantic typographic tokens.

| Role | Recommended size |
|---|---:|
| Section label | 11 pt |
| Metadata | 12 pt |
| Control | 12–13 pt |
| Family name | 13 pt semibold |
| Card heading | 15 pt |
| Panel heading | 20 pt |
| Counts | 22 pt |
| Workspace heading | 32 pt |

Font samples and technical specimens have their own scale.

### V05 — Inconsistent grid, radii and icons

🔵 **Low · already known, D10**

`LibraryTheme.swift:8–11, 88–99, 167`  
`LibraryView.swift:623–628, 984–985, 1275–1282`  
`FoundryBrowser.swift:124–130, 145–153`  
`ComparisonShelf.swift:34, 59, 134–137`  
`TypeSpecimen.swift:75`

| Part | Padding |
|---|---:|
| Library header | 32 pt |
| Card list | 24 pt |
| Card interior | 28 pt |
| Foundries | 32 pt |
| Compare | 22 pt |
| Specimen | 28 pt |
| Pairing sample | 44 pt |

The search in Foundries also has a double inner padding of 14 + 14 pt through `WorkspaceField` at `LibraryTheme.swift:347–352`.

**Impact:** When moving between screens, the content guide line changes. Similar controls look different in size.

**Fix:** Unify the basic margins to 24 and 32 pt, define a spacing scale, radii of 6/10/18/24 pt and icon sizes by role. Use `Capsule()` for real capsules.

### V06 — Fixed dimensions are a problem at the minimum window size

🟡 **Medium · already known, D5–D9, A7–A8, A13**

`GlyfontixApp.swift:37–43`  
`LibraryTheme.swift:10–11, 404–433`  
`LibraryView.swift:574–607, 766–775, 1152–1158`  
`PairingStudio.swift:110–114, 233–245`  
`FoundryBrowser.swift:194–218`

At the minimum width of 920 pt about 672 pt remains after subtracting the sidebar. The inspector takes 348 pt. After subtracting the suggestions column and padding, Pairing leaves about 216 pt for the typesetting itself.

Headings have `fixedSize()`, tags are measured without a width constraint and filters lack real wrapping. The new multiple groups and shape filters make this problem worse.

**Impact:** Clipped controls, overflowing text and a pairing sample that is hard to judge.

**Fix:** Add a compact mode for narrow windows, limit the width of individual tags and move surplus filters into a menu or a horizontally scrolling row. Derive the shelf height from the real height of the header.

### V07 — Fitting the preview size distorts comparison

🟡 **Medium · already known, D2/D3, A2**

`FontPreview.swift:117–132`  
`TypeSpecimen.swift:143–145, 161–175`  
`ComparisonShelf.swift:108–115`

The preview automatically changes scale by width and height. The height constraint can pull the resulting scale below the declared 55 %. A paragraph gives no hint of continuing beyond the visible part.

**Impact:** Two fonts with the same 72 pt setting need not be displayed visually at the same size. The user can mistake clipping for a property of the font.

**Fix:** Offer explicit modes "Actual size" and "Fit to width". Signal overflow and, for a paragraph, check the visible range of Core Text.

---

# 7. UX and macOS Human Interface Guidelines

For the assessment I use mainly Apple's recommendations for [keyboards](https://developer.apple.com/design/human-interface-guidelines/keyboards), [menus](https://developer.apple.com/design/human-interface-guidelines/menus), [toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars) and [Undo/Redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo).

## U01 — The app menu does not cover the main workflows

🟡 **Medium · already known, D15**

`GlyfontixApp.swift:36–55`  
`LibraryView.swift:631–643, 820–856, 993–1025`  
`PairingStudio.swift:14–38`

The app uses its own header instead of a standard toolbar. In `.commands` it adds practically only import.

Some shortcuts work directly on buttons, others are captured only inside the list. An explicit ⌘F command to focus search is missing.

**Impact:** Features are harder to discover through the standard macOS menus and their availability depends on the current focus.

**Fix:** Introduce a View menu and commands for selection, search, workspaces, specimen and Compare. Use `Commands`, `FocusedValues` and `FocusState`. The custom visual header can stay.

---

## U02 — Selection, keyboard and drag have different ideas of which cards are selected

🟡 **Medium · already known, F17/D12**

`LibraryView.swift:997–1015, 1055–1109`

When deselecting with ⌘, the anchor stays on the deselected family. Arrows and Return work with the anchor. The drag preview counts all selected families but passes on only the visible ones.

**Impact:** Return can open an unselected card and a drag can promise more fonts than it actually carries.

**Fix:** Introduce a separate `SelectionModel` with the invariant that the anchor belongs to a valid selection. Derive all actions and their counts from the same collection.

---

## U03 — The specimen leaves the list controls active

🟡 **Medium · new finding**

`LibraryView.swift:587–615, 631–672, 882–890, 1045–1051`  
`TypeSpecimen.swift:24–55`

The specimen is drawn instead of the list, but the ordinary header with search, filters, size and the negative toggle stays.

The specimen has its own `pointSize` and does not use all the parameters of the main preview.

**Impact:** The user moves the size in the main header or changes a filter and may see no change on the open specimen. The change shows only after returning.

**Fix:** When the specimen opens, use a contextual header with the family name, a way back and controls available for this view. Actually connect the shared features.

---

## U04 — Compare is not consistent between the different ways of adding and moving

🟡 **Medium · already known, F20/D13/D14, with a new example**

`LibraryView.swift:476–478, 843–856, 886–889, 1200–1225`  
`SpecimenModels.swift:180–195`

The button, the P key and pairing check for duplicates. Dragging and pinning from the specimen call `board.add` directly.

Moving an already existing card also computes the target index before the source is removed.

An example with the original order `A B C`:

- Dragging A onto C produces `B C A`.
- Dragging C onto A produces `C A B`.

The meaning of the target area changes with the direction of movement.

**Impact:** A hard-to-predict order, unwanted duplicates and weak feedback of an open Compare.

**Fix:** Centralize the rules in `ComparisonBoard`. Define explicitly insertion before or after a card, recompute the target after removal and show an insertion line. Give the active Compare button a visible state.

---

## U05 — Destructive and bulk operations have no uniform protection

🟠 **High · new finding**

`LibraryView.swift:425–431, 778–787`  
`SmartSets.swift:111–124`  
`PairingStudio.swift:174–180, 342–346`  
`SettingsView.swift:488–499, 523–536`  
`FontLibrary.swift:91–102`

Operations performed immediately include:

- deleting a smart set,
- overwriting the rules of an existing set,
- forgetting all learned ratings,
- removing a saved pair,
- moving damaged items to the Trash,
- deactivating all fonts from the menu in the macOS menu bar.

I found no registration of these operations with `UndoManager` in the code.

**Impact:** A single wrong click can remove a long-built state or change the availability of fonts for open documents.

**Fix:** Implement Undo for sets, saved pairs and ratings. For extensive operations show the number of affected objects and a confirmation. A pattern already exists in `SettingsView.swift:323–337` when restoring samples.

---

## U06 — The menu bar extra has no path of its own to show an error

🟡 **Medium · new finding**

`SettingsView.swift:518–537, 593–596`  
`LibraryModel.swift:440–446`  
`LibraryView.swift:236–241`

With the main window closed, the app can keep running in the menu bar. A deactivation error, however, is stored in `activationError` and its only visible alert is attached to the main view.

The alert is also called "The font cannot be activated" even when deactivation failed.

**Impact:** The user performs a bulk operation from the menu and may not get immediate information that it failed.

**Fix:** Add the result and progress of the operation to the menu bar extra. On an error allow opening the detail and use the exact name of the operation.

---

## U07 — An empty import is reported as a success

🔵 **Low · already known, F13**

`FontLibrary.swift:152–157`  
`LibraryView.swift:1336–1346`

An empty folder creates a report with zero new fonts, duplicates and problems. The status bar therefore shows a checkmark.

**Impact:** The user does not know whether the folder contained unsupported formats or the app found nothing.

**Fix:** Distinguish empty input, no supported formats found, duplicates, interruption and a successful import.

---

## 7.1 Summary by Nielsen's heuristics

| Heuristic | State | Most significant example |
|---|---|---|
| Visibility of system status | Partial | A hidden failure of a catalogue update, S05 |
| Match with the user's expectations | Partial | Temporary activation after a crash, F02 |
| User control and freedom | Weaker | Cancelling does not end the whole operation, F01 |
| Consistency and standards | Partial | Different Compare rules, U04 |
| Error prevention | Weaker | An invalid smart set, F05 |
| Recognition rather than recall | Good | Hints and active filters, gaps in menus, U01 |
| Efficiency for experienced users | Good | P, N, S, Space and dragging |
| Aesthetics and minimalism | Good | A strong hierarchy of samples, an overly dense header, V06 |
| Recognising and recovering from errors | Partial | Activation and restore errors, F03–F04 |
| Help | Partial | Contextual hints exist, main commands missing from menus, U01 |

---

# 8. Accessibility

## A01 — List focus is explicitly suppressed

🟠 **High · already known, D18/A10**

`LibraryView.swift:978–1002, 1072–1080`  
`LibraryFilters.swift:232–240`

The list uses `.focusable()` followed by `.focusEffectDisabled()`. No custom focus indicator is drawn. The coral border represents only selection.

**Impact:** A keyboard user cannot tell whether the next key controls the list, the search or another part of the window.

**Fix:** Restore the system indicator or draw a separate focus border for the anchor. Add ⇧↑/⇧↓, select all and a consistent return of focus.

---

## A02 — The inspector neither takes nor returns focus

🟡 **Medium · already known, D20/A10**

`LibraryView.swift:178–191, 1253–1287`

The inspector is an overlay without separate management of keyboard and accessibility focus. Escape is handled at once by the parent view and by a button with `.cancelAction`.

**Impact:** Keyboard navigation can continue beneath the overlay. The exact behaviour of Escape needs verification at run time.

**Fix:** Remember the original control, move focus into the panel on opening and restore it on closing. Handle Escape in one place.

---

## A03 — The Glyph Grid has no full keyboard navigation

🟡 **Medium · already known, A4**

`CardDetails.swift:105–139`

Cells have click, drag, a context menu, a VoiceOver label and accessibility actions. They have no explicit keyboard focus and no arrow-key movement, however.

**Impact:** A user without a mouse cannot comfortably browse hundreds of characters.

**Fix:** Introduce one focused cell, arrow movement by the number of columns, Return for the detail, Escape to go back and ⌘C to copy.

---

## A04 — Controls are not always marked with a state or reachable from the keyboard

🟡 **Medium · partly already known, D19/D22/D24**

`LibraryFilters.swift:38–43`  
`LibraryView.swift:978–981, 1169–1196, 1578–1591`  
`ShapeFilter.swift:224–244`  
`TypeSpecimen.swift:230–255`

Specific shortcomings:

- The presets `liga`, `dlig`, `salt`, `ss01` and `smcp` have no `.isSelected`.
- Selecting a whole family depends mainly on a click gesture.
- The Compare handle is 18 pt high.
- The axis sliders are 22 pt high and rely on a gesture and an accessibility action.
- Selecting a tag changes only the colour treatment of the capsule.

For some elements VoiceOver already has well-implemented value adjustment. That alone does not ensure ordinary keyboard navigation.

**Impact:** Different availability of the same functions for the mouse, the keyboard and assistive technologies.

**Fix:** Add the missing states, a named selection action, focus and arrow-key control. Use uniform targets of at least 24–28 pt according to the app's own system. Add a checkmark to tag selection.

---

## A05 — Reduce Motion is respected only in part

🟡 **Medium · already known, D21**

`LibraryView.swift:180–183, 503–506, 1018–1020, 1079, 1422–1426`  
`LibraryTheme.swift:119–129`  
`FoundryBrowser.swift:210–216`

These still animate without checking the preference:

- sliding out the inspector,
- opening Compare,
- toggling the negative with the N key,
- automatic scrolling of the list,
- enlarging the drop target,
- the movement of a foundry tile and the change of slider size.

**Impact:** Part of the interface ignores the system preference to reduce motion.

**Fix:** Introduce a common animation policy. With Reduce Motion, switch off spatial transitions, scale changes and animated scrolling. Keep a gentle opacity change only where it helps orientation.

---

## A06 — Support for increased contrast and interface scaling is missing

🟡 **Medium · new finding**

`LibraryTheme.swift:39–52, 67–72, 165–189`  
`SettingsView.swift:121, 133–145`  
`LibraryView.swift:162–163, 820–840`

The app works with `colorScheme`, Reduce Motion and Reduce Transparency. I found no systematic use of `colorSchemeContrast`, `accessibilityDifferentiateWithoutColor` or scaling of interface text.

The preview size slider changes only the font samples.

**Impact:** A user who needs larger labels and more distinct controls has limited options for adjustment. Text of 10–11.5 pt in particular stays small.

**Fix:** Extend the theme tokens with increased contrast, use system text styles or three custom UI sizes, and verify that the layout adapts. [Apple HIG — Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility) provides the reference framework.

### Reduce Transparency is handled well

`LibraryTheme.swift:361–383`

When the preference is on, `FrostedSurface` replaces the material with a solid colour. I would keep this solution and extend it to all future overlays.

---

# 9. Localization and international typesetting

## Result of the catalogue check

`Resources/Localizable.xcstrings`

| Check | Result |
|---|---:|
| Keys | 517 |
| Translated keys | 516 |
| Intentionally untranslated | 1 — Glyfontix |
| English translation units checked, including plurals | 522 |
| Missing English units among translated keys | 0 |
| Mismatches of types and counts of format placeholders found | 0 |
| Plural keys | 6 |

All six basic plurals have the Czech forms `one`, `few`, `many`, `other` and the English `one`, `other`.

The evidence is in `Resources/Localizable.xcstrings:48, 101, 154, 207, 260, 341` and `LibraryTheme.swift:436–462`.

The separate catalogue `Resources/ServicesMenu.xcstrings:5–14` also contains an English translation of the Finder service. I therefore do not consider the Czech text in `Info.plist:27` a forgotten translation.

## L01 — Hard-coded English text "variable"

🔵 **Low · new finding**

`LibraryFilters.swift:501–513`  
`LOCALIZATION.md:40–50`

The visible label uses `Text(verbatim: "variable")`. The corresponding hint and accessibility label are localized.

**Impact:** A Czech user sees an English command inside an otherwise Czech interface.

**Fix:** Add a localized short name "Variabilní" / "Variable", or use the technical mark `VF` with a fully localized hint.

---

## L02 — Punctuation and formatted sentences are assembled outside the catalogue

🔵 **Low · partly already known, D28**

`SmartSets.swift:52–63`  
`ShapeFilter.swift:109–120`  
`PairingStudio.swift:264–265, 549`  
`LibraryView.swift:554–556, 1408, 1567`  
`ComparisonShelf.swift:314–318`

Examples:

```swift
parts.append("„\(query)“")
```

```swift
return "\(axis.title): \(word)"
```

The English interface can thus take over Czech quotation marks. A translator cannot change the order of some parts of a sentence or the way percentages are written.

**Impact:** Minor typographic inconsistencies in English and complications when adding further languages.

**Fix:** Move whole phrases into the catalogue and use localized formatting of percentages and lists. Technical values and font names can stay separate.

---

## L03 — Localized names of the default samples may not change after the language changes

🔵 **Low · new finding**

`TestStrings.swift:23–49`  
`SettingsView.swift:318–321, 365–375`

On the first visit to the samples settings, the currently localized names of the default groups are stored in JSON.

**Impact:** After the app language changes, the default groups can remain, for example, "Číslice" or "Velká a malá písmena" in the English interface.

**Fix:** Give built-in groups a stable ID and localize their names only when displaying. Store a user's rename separately.

---

## L04 — The alignment direction does not match the label in RTL typesetting

🟡 **Medium · new finding**

`LibraryFilters.swift:698–703`  
`FontPreview.swift:123–131`

The choice "Left" sets `.leading`, the choice "Right" sets `.trailing`. For Arabic or Hebrew their real meaning is reversed.

**Impact:** In right-to-left typesetting a click on the left-alignment icon can place the text on the right.

**Fix:** Distinguish absolute `.left/.right` from logical `.leading/.trailing`. If logical alignment is intended, rename them "Start" and "End" and show the icons accordingly.

---

## L05 — A manually chosen language is not carried to the specimen

🟡 **Medium · new finding**

`LibraryView.swift:729–755, 883–889, 942–946`  
`TypeSpecimen.swift:46–51, 156–160`  
`FontSearch.swift:219–222`

The card respects `previewLanguage`, but after the specimen opens the language is detected automatically again. Paragraph typesetting and the check for missing characters also lack a common language attribute.

**Impact:** The same text can have different localized glyph forms on the card and in the specimen. This is especially problematic for Serbian and Bulgarian Cyrillic or language-dependent alternates.

**Fix:** Carry a shared text and language model between the preview and the specimen. Use the same configuration both for drawing and for detecting missing characters.

I do not consider the Czech test sentences in `TypeSpecimen.swift:60–70` an error of localization in themselves. `LOCALIZATION.md:69` explicitly classifies them as content.

---

# 10. Swift, SwiftUI, performance and concurrency

## C01 — Asynchronous results can overwrite a newer state

🟠 **High · new finding**

`CardDetails.swift:146–166, 500–509`  
`LibraryFilters.swift:222–225, 837–858`  
`PairingStudio.swift:649–655`  
`FoundryBrowser.swift:231–235`

A repeated pattern is the following.

```swift
.task(id: entry.id) {
    loaded = await Task.detached {
        // expensive computation
    }.value
}
```

When the ID changes, SwiftUI cancels the original outer task, but the inner `Task.detached` has a lifecycle of its own. The places listed check neither cancellation nor the currency of the result when the computation finishes.

**Impact:** When styles are switched quickly, a late-finishing task can overwrite the glyphs, information, axes or sample of the currently selected font. The exact timing depends on the run.

**Fix:** Publish the result only after checking `Task.isCancelled` and that the request identity matches. Limit the work inside long loops as well. A good local pattern already exists in `FontPreview.swift:48–58` and `TypeSpecimen.swift:117–123`.

---

## C02 — Too many expensive computations during view evaluation

🟡 **Medium · extension of already known, P2/P3/P13**

`LibraryView.swift:147–151, 337, 412–419, 542–571, 941–946`  
`LibraryModel.swift:371–373, 481–485`  
`DiscoverView.swift:22–37, 75–77, 184–196`

When the interface is evaluated, the following can be done repeatedly:

- filtering all families,
- counting groups,
- building and sorting tags,
- evaluating the same smart set for the count and for activation,
- normalizing file paths,
- language detection,
- filtering and sorting the whole Google Fonts catalogue.

With smart sets the cost multiplies by their number. In Discover, `shown` is used separately for the header and the list.

**Impact:** Potential stutter when parameters change, while typing and when the selection updates. Concrete times cannot be determined without Instruments.

**Fix:** Create separate result models that depend only on relevant inputs. Store results, counts and the activation state together.

---

## C03 — The main thread does synchronous work with the font registry

🟡 **Medium · already known, P9, with a further impact**

`LibraryModel.swift:398–410`  
`FontLibrary.swift:314–327, 543–561`  
`LibraryView.swift:194–201`

`refreshActivation()` synchronously reads all available URLs and resolves symbolic links. Automatic activation on the main thread also waits for the same `NSLock` that batch registration holds in the background.

**Impact:** A long batch can temporarily block the main thread. The frequency and length of the blocking need to be measured.

**Fix:** Move the building of the registry snapshot off the `MainActor`, coalesce notifications that follow quickly and shorten the critical section. Keep the serialization of writes.

---

## C04 — The coverage cache is cleared even when the list is unchanged

🟡 **Medium · already known, P11**

`FontSearch.swift:104–106, 146–165`  
`LibraryModel.swift:519–526`

`systemCoverage.removeAll()` happens before the model compares the new system list with the previous one.

**Impact:** Even returning to the app without a real change can invalidate previously computed coverage and lengthen the next search.

**Fix:** Invalidate only changed items. Key system coverage by name, URL and, where needed, a file change. Set a memory limit.

---

## C05 — Previews repeatedly perform the same typesetting

🟡 **Medium · already known, P4/P5/P6**

`FontPreview.swift:24–36, 48–58, 86–116`  
`FontSearch.swift:219–249`  
`TypeSpecimen.swift:134–161`  
`PairingStudio.swift:670–710`

The check for missing characters creates a separate `CTLine`. Drawing creates another. `SetText` creates a framesetter for both measuring and drawing.

**Impact:** Needless Core Text work, especially for long custom texts and when the window is resized.

**Fix:** Prepare a shared typesetting result by the combination of font, axes, features, text, language and available width. Obtain dimensions, missing characters and the data for drawing from it.

---

## C06 — An advanced search replaces the list on every change

🟡 **Medium · already known, P1**

`LibraryView.swift:202–210, 914–938`

During the 130 ms delay and the subsequent search the list is replaced by a `ProgressView`.

**Impact:** The list position, the local state of cards and the focus can be lost. During a slow search the user perceives the content flickering.

**Fix:** Keep the last available list, signal the update in progress at the filters and swap the results only when finished.

---

## C07 — Every import reloads the whole library

🟡 **Medium · already known, P8/P10**

`FontLibrary.swift:129–143, 220–230`  
`LibraryModel.swift:698–732`

Every candidate is copied completely before the duplicate check. After an import a full `refresh()` is always done, including imports with no new files.

**Impact:** The cost grows with the size of the library even when importing a single duplicate.

**Fix:** Return a list of the records that really changed and update only the affected families. If nothing changed, skip the full refresh.

---

## C08 — `LibraryView` concentrates too many responsibilities

🟡 **Medium · partly already known, P2**

`LibraryView.swift:5–113, 170–258, 1053–1226, 1253–1367`

| File | Lines |
|---|---:|
| `LibraryView.swift` | 1,689 |
| `LibraryFilters.swift` | 861 |
| `LibraryModel.swift` | 771 |
| `PairingStudio.swift` | 724 |
| `LibraryTheme.swift` | 629 |
| `SettingsView.swift` | 597 |

Length alone is not a fault. The problem is that one view coordinates navigation, selection, advanced search, the inspector, project activation, the specimen, dragging and Compare.

**Impact:** Changes in one part easily affect unrelated features. Manually synchronized variables and hard-to-test combinations of state pile up.

**Fix:** Gradually separate the following responsibilities.

- `LibraryNavigation`
- `LibrarySelection`
- `LibrarySearchState`
- `LibrarySidebar`
- `LibraryHeader`
- `LibraryResults`
- `ComparisonController`
- `InspectorHost`

Keep the good use of Observation and the isolation of the main model on the `MainActor`.

---

# 11. Persistence, files and data integrity

## D01 — Replacing a foundry logo can delete the original logo

🟡 **Medium · new finding**

`FoundryBrowser.swift:27–33, 48–82, 219–242`

The new logo is first copied to a temporary file. Before it is moved to the target path, however, the original logo is deleted. If the final move fails, the original file no longer exists.

In addition, when building the name `/` is replaced by `-`. The names `A/B` and `A-B` therefore collide.

**Impact:** Overwriting or losing another foundry's custom logo. The result of the context-menu operation is not reported.

**Fix:** Use a stable non-colliding key, an atomic replacement of the target and report errors to the user. Delete the original variants only after the new one is saved.

---

## D02 — Saved pairs can be silently overwritten after a decoding error

🟡 **Medium · new finding**

`PairingStudio.swift:60, 80–83, 274–275, 342–345`

A failed decoding of all saved pairs returns an empty array. The following save can overwrite the original data for good.

**Impact:** A single damaged record or an incompatible format change can cause the loss of the whole collection of pairs.

**Fix:** Introduce a versioned format, recovery item by item and a backup of unreadable data. A similar basis already exists in `SmartSets.swift:95–108`.

---

## D03 — Category errors are passed off as tag errors

🟡 **Medium · already known, F23**

`FontLibrary.swift:72–85, 109–126`  
`LibraryModel.swift:111–114, 149–151`  
`LibraryView.swift:230–235`

Both categories and tags write the error to `tagError`. A damaged JSON also blocks the following changes, because every operation reads the unreadable file again.

**Impact:** Incorrect reporting and a feature that practically cannot be repaired without manual intervention in Application Support.

**Fix:** Introduce typed errors by data area. Offer recovery from a backup or the creation of a clean file after safely backing up the original.

---

## D04 — The character count in Info includes bitmap metadata

🟡 **Medium · new finding**

`CardDetails.swift:535–538`

The character count is computed as the number of set bits in the whole `bitmapRepresentation`.

```swift
.bitmapRepresentation.reduce(0) {
    $0 + $1.nonzeroBitCount
}
```

For the supplementary Unicode planes, however, the bitmap format also contains separate bytes with the plane number. This is confirmed by [Apple's documentation on the bitmap representation of a CharacterSet](https://developer.apple.com/documentation/corefoundation/cfcharactersetcreatewithbitmaprepresentation%28_%3A_%3A%29).

**Impact:** Fonts with emoji or other characters outside the Basic Multilingual Plane can have an overstated character count in Info.

**Fix:** When counting, skip the identifying bytes of the supplementary planes or use a verified enumeration of characters. Add a test with characters such as U+0041 and U+1F600.

---

## D05 — The migration of an old library can fail without a message

🟡 **Medium · already known, F24**

`GlyfontixApp.swift:4–18`

The existence of the new folder blocks the migration of the old one completely. A move error is suppressed with `try?`.

**Impact:** After an update an empty library can appear although the original data exists on disk.

**Fix:** Detect both locations, safely merge the verified items and store the result of the migration. Keep the original data until success is confirmed.

---

# 12. Testability and missing tests

## T01 — The project has no standard automated test suite

🟠 **High · new finding**

`Glyfontix.xcodeproj/project.pbxproj:99–111`  
`Tools/FontActivation/deactivation-rollback.swift:4–48`

The project contains a single app target. There is a separate check of the deactivation rollback, which is a good start. I did not find an ordinary test target with regression tests of the other features, however.

**Impact:** The riskiest parts of the app can change without automatic detection of a regression. This applies especially to activation at the operating system level.

**Fix:** Add a test target with Swift Testing or XCTest and introduce injectable interfaces for the font registry, the network layer, `UserDefaults` and file storage.

### Recommended first suite of regression tests

| Priority | Test | Expected result |
|---|---|---|
| P0 | Cancelling an import with the Activate option | No subsequent registration |
| P0 | Failure of the second file of a batch | The original state is restored |
| P0 | Failure of the rollback itself | Exact information about the remaining registrations |
| P0 | Restart after a crash with `whileRunning` | The record is kept and released afterwards |
| P0 | A conflict of one file during restore | The other families are restored |
| P0 | A damaged smart set filter | Bulk activation is not allowed |
| P0 | Discover switched off | No network requests |
| P1 | A quick switch between three styles | Only the last result is shown |
| P1 | Importing a new style of an already profiled family | The profile is updated |
| P1 | A family containing only an italic | A usable sample or an explanation |
| P1 | Removing a tag during a character search | An immediate update of results |
| P1 | Moving in Compare in both directions | A consistent target position |
| P1 | Character counts outside the BMP | Exact counts |
| P1 | Czech plurals 0, 1, 2, 4, 5, 21 | Correct grammatical forms |
| P1 | RTL and a manual typesetting language | Identical typesetting in the card and the specimen |

### Recommended matrix of manual tests

Before release verify in particular:

- macOS 14 and the latest supported version,
- Czech and English,
- light and dark mode,
- windows of 920 × 560 and 1200 × 760,
- Reduce Motion, Reduce Transparency and Increase Contrast,
- control without a mouse and with VoiceOver,
- an empty library, a large library and damaged data,
- going offline while Discover loads,
- closing the main window with the menu bar extra active,
- a forced quit, a new launch and a logout.

---

# 13. The ten highest priorities

A recommended order by impact on the user, the app's trustworthiness and the likelihood of regressions.

| # | Priority | Findings | Effort |
|---:|---|---|---|
| **1** | Prevent activation after a cancelled or failed import | F01 | Medium |
| **2** | Fix the restore of temporary registrations and conflicting fonts | F02, F04 | Medium |
| **3** | Complete atomic activation including conflict checking and rollback | F03 | Medium |
| **4** | Fix the consent and the transfer of custom text to Google Fonts | S01 | Small to medium |
| **5** | Introduce regression tests of activation, import and persistence | T01 | Medium |
| **6** | Secure smart sets and the repair of damaged records | F05, F06, D02–D03 | Medium |
| **7** | Eliminate stale asynchronous results in previews | C01, S03 | Medium |
| **8** | Correctly invalidate profiles and verify pairing | P01–P04 | Medium to larger |
| **9** | Finish keyboard focus, selection and protection of bulk operations | A01–A04, U02, U05 | Medium |
| **10** | Unify design tokens, contrast and the narrow window behaviour | V01–V07, A05–A06 | Medium |

For version 1.0 I would prioritise stabilising the current features. The greatest benefit now comes from certainty that the app treats the fonts the user entrusts to it correctly.

---

# 14. What is done well

## A distinctive and consistent identity

`LibraryTheme.swift:5–54`

Glyfontix has a recognisable visual language of its own. The combination of charcoal text, linen surface, coral and yellow selection works well in both modes. The main text has a very good contrast margin.

## The font is the real content of the app

`LibraryFilters.swift:176–215`  
`FontPreview.swift:24–37`

Large previews, calm metadata and the gradual revealing of detail give a font manager the right information hierarchy.

## Above-standard work with Core Text

`FontPreview.swift:153–204`  
`FontSearch.swift:181–195, 212–249`  
`TypeSpecimen.swift:155–175`

Checking the font actually used, handling `.notdef` and the shared drawing of missing glyphs are exceptionally valuable. For professional work with type this is one of the app's strongest properties.

## Good foundations of persistence

`FontLibrary.swift:47–69, 220–247, 258–267`

Own copies of files, content hashes, an isolated actor, preparation in a temporary directory and atomic writes make a solid basis for library management.

## Thoughtful logic of pairing and similarity

`FontPairing.swift:208–227, 236–320, 446–493`

Measuring the real properties of fonts, explainable recommendations, limiting repetition of related families and personalization are a significant product advantage.

## A quality localization base

`LibraryTheme.swift:436–462`  
`Resources/Localizable.xcstrings:48–393`  
`Resources/ServicesMenu.xcstrings:5–14`

The completeness of the English catalogue, the comments for translators and correctly set up plurals are at a very good level.

## Visible progress in accessibility

`LibraryTheme.swift:361–383, 542–585`  
`CardDetails.swift:119–124`  
`LibraryView.swift:1190–1196`

Dynamic activation labels, accessibility actions of glyphs, adjustable controls and respecting Reduce Transparency show that accessibility is part of development already now.

## A good response to earlier audits

The current code resolves many earlier serious problems, in particular activation of the whole family, restore after logout, the partial state, safe axis bindings in Compare and making the specimen reachable.
