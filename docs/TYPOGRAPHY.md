# Writing typography articles

The **Typography** tab (⌘5), next to Google Fonts, is made of plain Markdown files. Adding, fixing or translating an article needs no Swift.

Articles live in `Glyfontix/Resources/Typography/<language>/`, one folder per language code (`cs`, `en`, `de`…). A new language is a new folder. The Article language menu lists the bundled languages and shows one at a time. The initial selection uses the app language if available, then a preferred macOS language, then English or the first available language.

## File format

```markdown
---
id: tabular-figures
title: Tabular figures
summary: One line, at most 140 characters.
category: Practical tips
order: 60
scope: general
links:
- Practical Typography | https://practicaltypography.com/ | Optional note
---
Body text. Headings start with ##, lists with - or 1., quotes with >.
**Bold**, *italic*, ~~strikethrough~~ and [web links](https://example.com) work.

[Show fonts with tabular figures](glyfontix:filter?feature=tnum)
```

### Tables

Lines that start with `|` become a table; the first row names the columns. Every row needs the same number of cells.

In Czech articles, one-letter prepositions and spaced dashes are bound to their neighbour automatically when shown, so write plain spaces.

### Figures

A line `![Caption|label|label](figure:name)` draws a sample with real fonts, in light and dark. The labels are written in the article's language. The names and how many labels each takes are in `GuideFigure` (`TypographyGuide.swift`); the drawings are in `TypographyFigures.swift`. Translations of one article show the same figures.

### House style

Start with a short lead, then `##` sections. Show a rule with ✓ and ✗ lines where there is a right and a wrong way. Summaries are sentences; headings and captions take no full stop; use curly quotes, … and real dashes. `Tools/run-checks.sh typography` enforces this.

### Right and wrong examples

Lines that start with ✓ or ✗ become a table of examples: green for the spelling to use, red with a thin line for the spelling to avoid. Fields are separated by `|`; a field without a mark is the explanation. Consecutive lines form one table, so keep them together without blank lines.

```
✓ Sleva 10 % | ✗ sleva 10% | Značka vyjadřuje počet procent.
✓ 5 kg | ✓ 25 m² | ✗ 5kg | ✗ 25 m2 | Several spellings can share one row.
```

Inside a sentence, `~~struck~~` text is shown the same muted red. Spaces in a sample are non-breaking, so a value stays with its unit.

- `id` is shared by the translations of one article (lowercase letters, digits, hyphens).
- `scope: language` marks an article that only makes sense in that language (Czech diacritics, local punctuation rules). Readers can find it by choosing its language in the Article language menu. Leave the field out for general articles. Every general article needs an English version.
- `order` sorts the list; lower comes first. `category` groups it.
- `links` are the "Further reading" list at the end. Only `https` addresses.

## Buttons that act on the library

A paragraph that consists of one `glyfontix:` link becomes a button. It switches to the font list with those filters set, shows a banner "Filters from …" with a button to clear them. Allowed actions:

| Link | Effect |
| --- | --- |
| `glyfontix:filter?feature=tnum` | families with an OpenType feature; several with spaces, `&any=1` for any of them |
| `…&sample=0123456789` | text shown in the preview while the feature filter is on |
| `glyfontix:filter?language=ces` | families that cover a language (ISO 639-3 id as used in the language filter) |
| `glyfontix:filter?group=serif,sans` | typeface groups: sans, serif, slab, script, handwritten, blackletter, mono, emoji, other |
| `glyfontix:filter?query=…&characters=…` | search text, characters to cover |
| `glyfontix:filter?source=macos` | search the macOS fonts instead of the library |
| `glyfontix:workspace?name=pairing` | fonts, foundries, pairing, discover |
| `glyfontix:preview?text=…` | set the preview text (URL-encode it) |

Anything else is ignored. Articles cannot run code.

## Checking

```bash
Tools/run-checks.sh typography
```

validates the header, the links and the action addresses.

## Sources and licences

Write in your own words. Link to books and websites instead of copying them. The typographic rule summaries draw on the open rule data of [Typofix](https://typofix.org) (Typofix-org/typofix-data, CC BY 4.0), which is credited in those articles.
