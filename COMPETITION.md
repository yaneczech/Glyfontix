# Competition: practical features and what to adopt

Competitor observations from December 2026. The Glyfontix column reflects the current implementation. Compared apps:
- **Typeface 4**: Mac.
- **RightFont 9**: Mac and Windows.
- **FontBase**: Mac, Windows and Linux, free with a paid Awesome plan.
- **Monotype Connect**: formerly Extensis Connect and Suitcase Fusion, for teams and companies.
- **Font Book**: part of macOS.

Sources are listed at the end of the document.

## Product comparison

**Where we are ahead or on par:**
- **An honest preview.** Missing characters are drawn as a crossed-out rectangle, never in a fallback font. None of the competitors explicitly does this.
- **Correct typesetting by language.** Localized forms (locl), right-to-left setting and automatic detection of the text's language. Typeface added a language switch only in version 4.4.
- **Automatic font groups that learn from your corrections.** RightFont has AI classification, the others only manual tags.
- **Side-by-side comparison with variable font axes**, a palette and positive/negative.
- **Search by characters, language and OpenType feature**, including a check that the feature really changes glyphs.

**Open gaps:** in-place font indexing, tabular browsing, and family notes.

## Feature overview

| Feature | Typeface | RightFont | FontBase | Connect | Glyfontix |
|---|---|---|---|---|---|
| Automatic activation (Adobe, native apps) | yes | yes, about 23 apps | Awesome | yes, Adobe plug-ins | Available with compatible apps |
| Temporary activation (until quit or restart) | yes | – | – | – | While running, until logout, or permanent |
| Restore active fonts at launch | yes | – | – | – | Yes |
| Saved searches (smart sets) | – | Smart Sets | – | Smart Search | Yes |
| Shape filter (weight, width, x-height, contrast) | x-height | yes | Awesome | – | Yes |
| Duplicate detection with rules | yes | yes | – | – | Manual preference and version conflict resolution |
| Notes on a font | yes | – | – | – | No |
| Font detail (styles, glyphs, waterfall, metadata) | yes | yes | yes | yes | Yes |
| Glyph browser, copying and dragging a glyph | yes, also as a vector | yes | yes | yes | Yes |
| Watched folders without copying | yes | yes | yes | – | Watched folders import copies |
| Sets for a project or client | tags | Sets | Collections | Sets | Exact saved styles and copies |
| A list with tabular data and sorting | yes | – | – | tables | No |
| Chart of a family's weight range | yes | – | – | – | No |
| A studio for pairing fonts | Pairing Studio | – | Playground | pair suggestions | Pairing Studio |
| Licence, copyright, foundry, date | yes | – | team licences | yes | In font Info |
| Google Fonts and Adobe Fonts | yes | yes | Google | Monotype | Google Fonts Discover and Adobe Fonts source labels |
| Sync and teams | – | Dropbox and others | Awesome | yes | No |
| Document font check (missing, matching, different version) | – | yes | – | risk check | Deferred |
| MCP server for AI assistants | – | yes | – | – | No |

## Ideas still worth evaluating

- Optional in-place indexing for shared font folders. The current watched-folder workflow imports managed copies.
- A sortable table for large libraries, with foundry, style count, tags and activation state.
- Searchable family notes and a compact summary of a family’s weight range.

Document checking is deferred. See the [roadmap](PLAN.md) for release priorities.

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
