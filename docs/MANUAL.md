# Glyfontix user manual

**English** · [Česky](MANUAL.cs.md) · [Back to the README](../README.md)

This manual walks through Glyfontix from the first import to the details. For a compact list of every feature, see [FEATURES.md](../FEATURES.md); for what changed in each version, see the [changelog](../CHANGELOG.md).

![A quick tour: library, search, activation, family details, glyphs, foundries](img/tour.gif)

> The screenshots show a small demo library of system fonts and EB Garamond. Your library will look like yours.

## Contents

1. [Getting started](#1-getting-started)
2. [The window at a glance](#2-the-window-at-a-glance)
3. [Importing fonts](#3-importing-fonts)
4. [Activating fonts](#4-activating-fonts)
5. [Finding fonts](#5-finding-fonts)
6. [Organizing: groups, tags, smart sets and projects](#6-organizing-groups-tags-smart-sets-and-projects)
7. [Cards, previews and typography](#7-cards-previews-and-typography)
8. [Family details and glyphs](#8-family-details-and-glyphs)
9. [Comparison](#9-comparison)
10. [Pairing studio](#10-pairing-studio)
11. [Similar fonts](#11-similar-fonts)
12. [Foundries](#12-foundries)
13. [Google Fonts](#13-google-fonts)
14. [Duplicates and conflicts](#14-duplicates-and-conflicts)
15. [Removing fonts from the library](#15-removing-fonts-from-the-library)
16. [Settings](#16-settings)
17. [Updates](#17-updates)
18. [macOS integration](#18-macos-integration)
19. [Keyboard shortcuts](#19-keyboard-shortcuts)
20. [Accessibility and language](#20-accessibility-and-language)
21. [Troubleshooting and good to know](#21-troubleshooting-and-good-to-know)

---

## 1. Getting started

**Requirements:** macOS 14 Sonoma or later; OpenType (`.otf`) and TrueType (`.ttf`) fonts.

1. Download `Glyfontix-<version>.zip` from the [latest release](https://github.com/yaneczech/Glyfontix/releases/latest). The app is signed with a Developer ID and notarized by Apple.
2. Unzip it and move **Glyfontix.app** to the Applications folder.
3. Open it. Click **Add fonts** (or press ⌘O) and choose some fonts or a folder, or drop them onto the window.

You can also build it from source; see "Build from source" in the [README](../README.md#build-from-source).

## 2. The window at a glance

![The library: every card is a live specimen](img/library.png)

- **Sidebar.** Two sources at the top: **Library** (the fonts Glyfontix manages) and **Active in macOS** (every font macOS currently provides, with its origin). Below them: **Groups**, **Projects**, **Smart sets** and **Tags**. **Add fonts** sits at the bottom.
- **Workspaces.** The tabs above the list switch between **Fonts**, **Foundries**, **Pairing**, **Google Fonts** and **Typography** (⌘1 to ⌘5).
- **Typography.** Open it with ⌘5. Choose a language from **Article language**. Search covers the full text of the articles in that language. Article buttons can set sample text or apply filters in Fonts.
- **Toolbar.** A search field, the preview text field with a **Samples** menu and a language choice, **Filters**, the preview size (slider, number field and A buttons), the negative toggle, and **Comparison**. The two buttons at the top right switch between **Rows** and **Cards**.
- **Cards.** Every family is a live specimen set in the font itself. The bolt before the name activates it.

## 3. Importing fonts

- Use **Add fonts**, ⌘O, or drop files and folders onto the window. Folders are read recursively.
- Glyfontix keeps **its own copy** of each font in its library. Your original files stay where they are.
- Byte-identical files are skipped. The report after an import says how many fonts were added and how many were duplicates, and lists files that could not be read.
- You can cancel an import. A cancelled import activates nothing.
- **Watched folders** import new and changed fonts automatically while Glyfontix runs (Settings → Library). Two options per folder:
  - **Activate automatically** (on for new folders): new and overwritten fonts are switched on in macOS, deleted ones off.
  - **Keep previous versions** (off for new folders): when it is off, an overwritten file replaces its earlier copy, which goes to the Trash.

  To test a font you are drawing, export into a watched folder. Apps that have already loaded the font may need a restart to show the new version. Removing a file from a watched folder leaves its copy in the library.

### Sharing fonts in a team

You can share fonts through a folder that a cloud service (such as iCloud Drive, Google Drive or Dropbox) or a company server keeps in sync for everyone.

1. Put the fonts in a shared folder and give your colleagues access. Those who only use the fonts need no more than read access.
2. Set the folder to be **available offline** in the cloud service. Files kept only in the cloud have to download during the import, and the library waits for them.
3. Everyone adds the folder in Settings → Library → **Watched folders**. For a large folder choose **Watch Only**, otherwise all its fonts are switched on.

New fonts and new versions then reach everyone who has Glyfontix running. When someone deletes a font from the shared folder, it is switched off for everyone who uses automatic activation. The copies in their libraries stay.

Only the font files are shared. Tags, projects and smart sets stay personal; a [backup](#backup-and-restore) hands them over once. Check that the font licences cover everyone in the team.

Only OTF and TTF files are supported. TrueType and OpenType collections (`.ttc`, `.otc`) are not imported yet.

## 4. Activating fonts

A font in the library is not available to other apps until you **activate** it.

![Activating EB Garamond: the bolt turns sun yellow](img/activated.png)

- **The bolt** before a family name switches the whole family on or off. Filled sun yellow means active, half-filled means only some styles are active, a grey outline means inactive. A half-filled bolt completes the family when clicked.
- **A single style.** Open the family (see [section 8](#8-family-details-and-glyphs)). Every style has its own bolt and a context menu: *Activate This Style*, *Deactivate This Style*, *Activate Only This Style*. Styles that share one file (variable fonts) switch together.
- **All or nothing.** If one file fails to activate, the ones already switched on are released again.
- **Scope.** In Settings → Activation, choose how long activated fonts stay on: while Glyfontix runs, until logout or restart, or permanently.

  ![Activation settings](img/settings-activation.png)

- **Restore.** Turn on *Reactivate last session's fonts at launch* to bring back yesterday's fonts. A family that fails to restore does not hold up the others.
- **Automatic activation.** When an app opens a document with a font macOS lacks but your library has, Glyfontix activates it for as long as fonts you switch on yourself. It works only while Glyfontix is running, and apps from the App Store do not ask for fonts.
- **Font activation notifications.** Turn them on in Settings → Activation and allow them in macOS to see new automatic activations and the result of activation from Finder or the Dock.
- **Menu bar.** *Show in menu bar* adds an icon with the number of active fonts, the automatic-activation switch, *Deactivate All*, and shortcuts to open the app and its settings.

### When a font is already active elsewhere

macOS can only use one copy of a style at a time. If the same style is already active from another file, Glyfontix tells you and offers to open the duplicates view.

![The alert when a style is already active from another file](img/conflict-alert.png)

See [section 14](#14-duplicates-and-conflicts).

## 5. Finding fonts

![Searching the library](img/search.png)

- **Search** matches family, style, PostScript name and file name. Case, diacritics and character width are ignored. ⌘F jumps to the field.
- **Filters** opens the advanced filters:

  ![The filters panel](img/filters.png)

  - **Language coverage** (Latin orthographies from Hyperglot and CLDR).
  - **Characters:** specific characters or `U+` codes.
  - **OpenType features:** pick several as chips and choose whether a font needs all of them or any. The field suggests tags by code or name ("figures" finds `onum`, `lnum`, `tnum`).
  - **Shape:** sliders for weight, width, x-height and contrast, measured from the outlines.
  - **Activation:** active, partly active or inactive families.
- Active filters appear as removable chips, and the header shows how many families passed ("16 of 329 families").

## 6. Organizing: groups, tags, smart sets and projects

- **Groups.** Nine automatic typeface groups (sans, serif, slab, script, handwriting, blackletter, monospace, emoji, other). If a family is in the wrong group, correct it from its card; the classifier learns from your corrections. Drag families onto a group, and ⌘-click or ⇧-click to show several groups at once.
- **Tags.** Create, assign and remove tags, filter by a tag, or drag a family or a selection onto a tag.
- **Smart sets.** Set up a search or filter you like and press **Save as Set**. The set appears in the sidebar with a live count. You can rename it, delete it (it asks first) and save changed filters back into it. The bolt before a set switches all its families on or off at once.
- **Projects.** A project is a saved selection of *specific styles* for a job, including the exact copy you chose. Drag cards onto a project in the sidebar, or onto the **Projects** heading to start a new one, or use *Add to Project* on a card. A project's bolt switches just its styles. Deleting a project never deletes fonts.
- **Multiple selection.** ⌘-click and ⇧-click cards, then drag the selection to a tag, group or the comparison shelf.

## 7. Cards, previews and typography

- **Preview text.** Type your own text in the preview field and every card uses it. The language setting (automatic by default) picks the right localized forms and right-to-left shaping. The **Samples** menu offers pangrams in the languages you use plus your own sample groups (Settings → Samples).
- **Size.** Use the slider, the number field, the A buttons, or ⌘− / ⌘= in 8 pt steps.
- **No fallback fonts.** If a font lacks a glyph, it is drawn as a crossed box and the card lists the missing characters, so you notice before the client does.
- **Type specimen.** Click a family name or press Return on a selected card to open its specimen: headline, running text, figures and adjustable variable axes.
- **The "Aa" menu** on each card gives you alignment and case (small caps if the font has them), the discretionary OpenType features the font really contains, and variable axes. A dot on "Aa" marks a changed card.
- **Negative** shows light text on dark, per card (N) or for all (⇧⌘N).
- **Double-click** a card to open or close it. **Space** expands the selected cards.

## 8. Family details and glyphs

Open the details of a family with **Details** on its card. A panel opens beside the grid with four tabs.

**Styles** lists every style, ordered by width and weight, italics after their upright. Click one to show it on the card.

![Family details: Styles](img/details-styles.png)

**Glyphs** shows every encoded character, grouped into letters, digits, punctuation, symbols and other.

![Family details: Glyphs](img/details-glyphs.png)

Click a glyph to see its detail: a large outline with the metric lines (ascender, cap height, x-height, baseline, descender), advance width and side bearings, the Unicode name and code point, category, glyph name and ID, HTML entity and UTF-8 bytes. Step to the previous or next glyph with the arrows, copy the character or its code point, or drag it into another app.

![A glyph in detail](img/glyph-detail.png)

**Check** measures the accents of the chosen style for one of 14 languages, from Czech to Vietnamese. It looks at whether an accent sits on the optical centre of its letter, how large and heavy it is, and whether it hits something in common words. For Czech and Slovak it also watches the caron of ď, ť and ľ: its height against the ascender, its size, the space after it and the room before the next ascender (“Vlaďka s taťkou”). The capitals Ď and Ť should have the ordinary caron on top. Findings are sorted into faults, places to check and notes. Notes also tell you when accents are unusually low, close to the letter or far from it, and when an ogonek reaches past its letter or stays short. These limits follow the literature on diacritics (J. V. Gaultney, David Březina, Adam Twardoch, the Diacritics Project of TYPO magazine, Microsoft) and measurements of some 40 Google Fonts families. An unusual accent may be intended, so look at the words before you judge. Click a finding to put them into the preview text.

The mark at the top sums the findings up for the chosen language. The circle fills up as trouble grows: an empty green ring is ready for setting text, a half-filled orange one asks for a check before use and a full red one means a fault that will show. The worst finding decides, and notes do not change the colour. Script, blackletter, decorative and symbol fonts are not rated, since they often differ on purpose, and have a dash. A font without the chosen language has a crossed-out circle. Below the findings are facts that do not affect the mark: kerning, stem thickness, breaks in curves and the line height on Mac and Windows.

To see the mark next to every font name, turn on **Settings → General → Show quality on font cards** and choose the language. It describes the style shown on the card, and a click opens the Check tab.

**Info** lists the maker, designer, version, PostScript name, glyph and character counts, OpenType features, variable axes, licence, copyright and the file, which you can reveal in Finder.

## 9. Comparison

The comparison shelf lives under every workspace. Show or hide it with ⇧⌘P or the **Comparison** button.

![The comparison shelf](img/compare.png)

- **Add styles** with the button on a card, the P key, drag and drop, or from the Pairing studio. A style that is already on the shelf with the same axes is not added twice.
- **Reorder** by the grip or the arrows; remove single cards with their close button.
- All cards share one comparison text. Drag the shelf's top edge to change its height, double-click to reset.
- **Variable axes** can be adjusted per comparison card.
- **Palette and contrast.** Choose from 20 ink and paper presets in five groups (Paper & Print, Dark Surfaces, Color & Brand, High Contrast, Stress Tests), or enter custom hex colours and swap them. The panel shows the WCAG contrast ratio with AAA body text, AA body text and AA large text results.
- Save the styles on the shelf as a project.

## 10. Pairing studio

Open it with ⌘3. Pick an anchor font (the selected card is used when you enter) and look for a body-text partner for a heading, or a heading for body text.

![The Pairing studio](img/pairing.png)

- Suggestions are ranked by a score with short reasons: contrast between groups, shared superfamily, matching x-height, a calm text face, italic and bold available.
- A live specimen shows heading, lead, paragraph and caption. Edit the four texts or reset them.
- Choose any partner by hand, swap heading and text, or send both to the comparison shelf.
- **Save pairs** in the Saved tab and reopen or remove them later.
- Rate pairs with 👍 / 👎: the scoring learns your taste. You can take a rating back or reset the learned weights.
- When nothing fits, **Choose Your Own Pair…** lets you pick a partner yourself.

## 11. Similar fonts

Press the scan button on a card (or S) to list **up to 40 families that look most like it**, closest first, from the same source (library or active in macOS). The measure combines letter construction (serifs, contrast, spacing, slant), x-height, width, darkness and group. Only faces of the same script are offered. ⌘[ leads back.

![Similar fonts](img/similar.png)

## 12. Foundries

Open the workspace with ⌘2. Every foundry is a tile with an "Aa" specimen, a family count and example families.

![The foundries workspace](img/foundries.png)

Open a tile like a folder; ⌘[ leads back. Search foundries and families at the top. Families without a known foundry are collected in a "Not named" tile. Drag an SVG, PDF, or PNG file from Finder onto the named foundry tile in the overview. Right-click that tile to choose or remove its logo. Logos are shown in one colour.

## 13. Google Fonts

Open the workspace with ⌘4. It is **off until you agree**, and nothing is downloaded beforehand. Enable it in Settings → General.

![General settings](img/settings-general.png)

- Click the card to select a family. Double-click it or click the style count to open the detail. The **Info** tab contains catalogue metadata and axis ranges for variable families.
- Browse the public Google Fonts catalogue (nearly 2,000 families) as live previews. The catalogue is cached and refreshed when it is more than a day old.
- The Google Fonts tab has its own preview text. For a custom text, Google receives only its characters, sorted and without repeats, never the text itself.
- Search by family or designer; filter by group, Central European Latin coverage and variable fonts; sort by popularity, trending, newest or name.
- The bolt before the name **adds and activates** a family. *Add only* downloads it into the library. Families you already have show "In library".

## 14. Duplicates and conflicts

Open it from Settings → Library or from the alert that appears when an activation conflicts.

![The duplicates and conflicts window](img/conflicts.png)

It lists every style with more than one copy, in the library or registered in macOS from elsewhere. Each copy shows its origin, version, original location, path and whether macOS currently uses it. You can:

- **prefer** a copy (used by batch and automatic activation);
- **activate** a specific copy in place of the active one;
- **deactivate** a copy, or **reveal** it in Finder;
- move an inactive library copy to the **Trash** (after confirmation).

If switching copies fails, the previous copy comes back in its original scope.

## 15. Removing fonts from the library

Open the context menu of a card or row and choose **Remove from library**. Glyfontix deactivates the style if it is active, then moves **its managed copy** to the Trash after you confirm. **Your original file is not touched.** The dialog lists the styles in the file, because one file can hold several. You can restore the copy from the Trash if you change your mind.

## 16. Settings

Open Settings with ⌘, or from the Glyfontix menu.

| Tab | What it holds |
| --- | --- |
| **General** | Appearance (light, dark, follow macOS), interface language (follow macOS, Czech, English; needs a relaunch), the Google Fonts switch. |
| **Activation** | Scope, restore at launch, activating fonts dropped on the Dock icon, automatic activation with recent events, the menu bar icon. |
| **Library** | Location with *Show in Finder*, counts, backup and restore, damaged files, watched folders and *Show Duplicates and Conflicts*. |
| **Samples** | Your own groups of sample strings, one per line, each group a submenu of the Samples menu. Import, export and restore defaults. |

Version, licence, third-party notices and the update check are in a separate window, **Glyfontix → About**.

![Library settings](img/settings-library.png)

![Samples settings](img/settings-samples.png)

### Backup and restore

**Settings → Library → Backup** (also in the File menu) saves everything you built in one ZIP: the font files in the library, tags, hand-set groups, projects, saved sets and pairs, your sample texts and the display settings.

- **Export Backup…** writes the file where you choose. Keep it on another disk or in the cloud.
- **Restore from Backup…** only **adds**: fonts, tags, projects, sets, pairs and sample texts this Mac lacks. It never replaces or removes anything, and any other setting is filled in only where this Mac has none. So it is safe on a Mac that already has a library, and it is how you move to a new one.
- A backup does not carry what switches things on in macOS: automatic activation, the menu bar icon, notifications, which fonts are active, the Google Fonts consent and watched folders. Set those again on the new Mac.
- Fonts in a backup are checked on the way in: a damaged or altered font is skipped and reported.

## 17. Updates

Glyfontix can tell you when a new version is published on GitHub.

![About, with the Updates row](img/about.png)

- **Check now** (Glyfontix → About) or **Glyfontix → Check for Updates…** asks GitHub for the latest release. If a newer one exists, a dialog offers to open its release page, where you download it yourself.
- **Check for updates at launch** is **off by default**. When on, Glyfontix checks at most once a day, quietly.
- Glyfontix only asks GitHub for the latest release. It **downloads and installs nothing**, and sends no personal data.

## 18. macOS integration

- **Dock icon.** Fonts and folders dropped on the icon are imported and, by default, activated (switchable in Settings → Activation).
- **Open With** from Finder imports fonts without activating them.
- **Activate with Glyfontix** (a Finder service) always imports and activates the selected fonts and folders.
- **Menu bar.** With the menu bar icon or automatic activation on, Glyfontix keeps running after its last window closes.

## 19. Keyboard shortcuts

⌘ is Command, ⇧ is Shift, and Esc is Escape. Press the keys in a shortcut together. A slash means you can use either key.

### In the main window

| Shortcut | Action |
| --- | --- |
| ⌘O | Add fonts |
| ⌘F | Focus font search |
| ⌘, | Open Settings |
| ⌘1 | Open Fonts |
| ⌘2 | Open Foundries |
| ⌘3 | Open Pairing |
| ⌘4 | Open Google Fonts if enabled in Settings |
| ⌘5 | Open Typography |
| ⌘= | Increase preview size by 8 points |
| ⌘- | Decrease preview size by 8 points |
| ⌘⇧N | Toggle negative mode for all previews |
| ⌘⇧P | Show or hide Comparison |
| ⌘[ | Go back from a foundry or similar fonts |
| Esc | Exit the tour, close the inspector or specimen, or clear the selection |

### When the font list has focus

| Shortcut | Action |
| --- | --- |
| ↑ / ↓ | Select the family above or below |
| ← / → | Change style in Rows or select an adjacent card in Cards |
| ⇧ + ↑ / ↓ | Extend the selection up or down |
| ⇧ + ← / → | Extend the selection left or right in Cards |
| ⌘A | Select all visible families |
| Space | Expand or collapse selected families in Rows or toggle the inspector in Cards |
| Return | Open the specimen for the selected family |
| N | Toggle light text on a dark background for the selection |
| P | Add the selected styles to Comparison |
| S | Find similar fonts |

### In the preview size field

| Shortcut | Action |
| --- | --- |
| ↑ / ↓ | Increase or decrease preview size by 1 point |

## 20. Accessibility and language

- The interface is in **Czech and English**. Sample texts are generated automatically in 28 languages.
- **VoiceOver** is supported: described specimens, labelled icon buttons, glyph actions, adjustable sliders.
- Glyfontix respects **Reduce Motion** and **Reduce Transparency**.
- Keyboard navigation in the glyph grid is only partial for now.

## 21. Troubleshooting and good to know

- **"The font can't be activated, the style is already active from another file."** The same style is active from another copy, often a system font. Open *Duplicates and Conflicts* and activate the copy you want.
- **A font does not appear in another app.** Check that it is active (yellow bolt) and that the scope suits you. Some apps need a restart to notice new fonts.
- **Drops on the Dock icon do not activate.** Check Settings → Activation. *Open With* only imports by design; use the *Activate with Glyfontix* service to activate.
- **A `.ttc` or `.otc` collection is not imported.** Collections are not supported yet; see the [roadmap](../PLAN.md).
- **Where are my fonts?** In the library folder shown in Settings → Library. Your original files are never moved or changed.
- **Found a bug?** [Open an issue](https://github.com/yaneczech/Glyfontix/issues/new).
