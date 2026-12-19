# Konkurence: praktické funkce a co z nich převzít

Prosinec 2026. Porovnané aplikace:
- **Typeface 4**: Mac.
- **RightFont 9**: Mac a Windows.
- **FontBase**: Mac, Windows a Linux, zdarma s placeným tarifem Awesome.
- **Monotype Connect**: dřív Extensis Connect a Suitcase Fusion, pro týmy a firmy.
- **Font Book**: součást macOS.

Zdroje jsou uvedené na konci dokumentu.

## Kde Glyfontix stojí dnes

**Kde jsme napřed nebo na úrovni:**
- **Poctivý náhled.** Chybějící znaky kreslíme jako přeškrtnutý obdélník, nikdy náhradním písmem. Žádný z konkurentů to výslovně nedělá.
- **Správná sazba podle jazyka.** Lokalizované tvary (locl), sazba zprava doleva a automaticky rozpoznaný jazyk textu. Typeface přidal přepínač jazyka teprve ve verzi 4.4.
- **Automatické skupiny písem, které se učí z tvých oprav.** RightFont má klasifikaci pomocí AI, ostatní jen ruční tagy.
- **Porovnání vedle sebe s osami proměnného písma**, paletou a pozitivem/negativem.
- **Hledání podle znaků, jazyka a funkce OpenType**, včetně ověření, že funkce skutečně mění glyfy.

**Kde zaostáváme:** automatická aktivace, správa duplicit, detail písma, ukládání hledání, práce s písmy bez kopírování a údaje z písma (metadata).

## Přehled funkcí

| Funkce | Typeface | RightFont | FontBase | Connect | Glyfontix |
|---|---|---|---|---|---|
| Automatická aktivace (Adobe, nativní aplikace) | ano | ano, asi 23 aplikací | Awesome | ano, moduly Adobe | ověřeno, zatím ne |
| Dočasná aktivace (do zavření nebo restartu) | ano | – | – | – | jen do odhlášení, bez volby |
| Obnovení aktivních písem po spuštění | ano | – | – | – | ne |
| Uložená hledání (chytré sady) | – | Smart Sets | – | Smart Search | ne |
| Filtr podle tvaru (tloušťka, šířka, x‑výška, kontrast) | x‑výška | ano | Awesome | – | jen skupiny |
| Hledání duplicit s pravidly | ano | ano | – | – | ne |
| Poznámky k písmu | ano | – | – | – | ne |
| Detail písma (řezy, glyfy, waterfall, metadata) | ano | ano | ano | ano | kód existuje, není dostupný |
| Prohlížeč glyfů a kopírování a tažení glyfu | ano, i jako vektor | ano | ano | ano | ne |
| Sledované složky bez kopírování | ano | ano | ano | – | ne, import kopíruje |
| Sady pro projekt nebo klienta | tagy | Sets | Collections | Sets | tagy |
| Seznam s tabulkovými údaji a řazením | ano | – | – | tabulky | ne |
| Graf rozsahu tlouštěk rodiny | ano | – | – | – | ne |
| Studio pro párování písem | Pairing Studio | – | Playground | návrhy párů | porovnání |
| Licence, copyright, výrobce, datum | ano | – | licence pro tým | ano | ne |
| Google Fonts a Adobe Fonts | ano | ano | Google | Monotype | jen jako zdroj „Aktivní v macOS“ |
| Synchronizace a týmy | – | Dropbox a další | Awesome | ano | ne |
| Kontrola písem v dokumentu (chybí, sedí, jiná verze) | – | ano | – | kontrola rizik | ne |
| MCP server pro AI asistenty | – | ano | – | – | ne |

## Doporučení

Seřazená podle poměru užitku a práce. U každého je navržený způsob implementace.

### 1. Aktivace: rozsah, obnovení a automatika (velký užitek)

- **Volba rozsahu u přepínače:** „dokud běží Glyfontix“, „do restartu“ (dnes, `.session`) a „trvale“ (`.persistent`). Volba „dokud běží Glyfontix“ odregistruje písma v `applicationWillTerminate`.
- **Obnovení po spuštění** (jako Typeface): pamatovat si aktivní rodiny v `activation.json` a nabídnout „Obnovit aktivní písma“, protože aktivace do restartu po restartu zmizí.
- **Automatická aktivace:** prototyp jsem ověřil na macOS 27. Glyfontix poslouchá žádosti přes `CTFontManagerCreateFontRequestRunLoopSource` a vrací URL souboru z knihovny. Aby fungovala i se zavřeným oknem, hodí se ikona v řádku nabídek. Omezení: aplikace v sandboxu (App Store) žádosti v macOS 27 neposílají a rozhraní je od macOS 11 označené jako zastaralé.
- **Tři stavy přepínače a aktivace za sebou** (nálezy F1–F3 z auditu) patří do stejného kroku.

### 2. Detail písma (velký užitek, menší práce)

`FamilySpecimen` už v kódu je. Stačí ho zpřístupnit a doplnit:
- **Otevření:** dvojklik na kartu, mezerník (jako Quick Look) nebo ⌘I (jako Typeface).
- **Záložky:**
  - Řezy: waterfall a odstavec.
  - Glyfy: mřížka s tooltipem Unicode, klik zkopíruje znak, tažení vloží znak, ⌥ při tažení vloží SVG obrys z `CTFontCreatePathForGlyph`.
  - Funkce OpenType: podle písma a jazyka.
  - Osy proměnného písma.
  - Informace: výrobce, designér, licence, copyright, verze, počet glyfů, datum, cesta k souboru.

  Údaje se čtou z tabulky `name` přes `CTFontCopyName`.
- **Písmolijny v postranním panelu** (už jsme se domluvili): ze stejných údajů (výrobce a kód dodavatele v tabulce OS/2) a se sjednocením názvů. Údaj má 326 z 329 rodin.

### 3. Uložená hledání a filtr podle tvaru (velký užitek)

- **Chytré sady:** aktuální kombinaci hledání, skupiny, tagu, jazyka, znaků a funkce OpenType uložit pod jménem do sekce „Chytré sady“ v postranním panelu (`smartsets.json`). Hodnota je `Codable` struktura se stejnými poli jako `SearchRequest`.
- **Filtr podle tvaru:** posuvníky rozsahu tloušťky, šířky, x‑výšky a kontrastu. Většinu měříme už při klasifikaci (`FontClassifier.Measurements`), takže stačí přidat tloušťku (podíl tmavé plochy), šířku (průměrná šířka malých písmen proti výšce) a x‑výšku (`CTFontGetXHeight` / `CTFontGetCapHeight`). Žádné další otevírání písem.

### 4. Duplicity a konflikty (střední užitek, malá práce)

Knihovna už zná otisk souboru (SHA‑256) i PostScript názvy. Navrhuji panel „Duplicity“:
- **Stejný otisk:** na disku jen jednou, už dnes.
- **Stejný PostScript název z různých souborů:** typicky stará a nová verze. Ukázat verzi, datum a počet glyfů, předvybrat novější nebo úplnější (pravidlo jako u Typeface) a starší dát do Koše.

Stejná kontrola zabrání konfliktu při aktivaci (nález F2 z auditu).

### 5. Sledované složky místo kopírování (velký užitek pro profesionály)

Typeface, RightFont i FontBase umí indexovat existující složky na místě. Profesionálové mají písma v Dropboxu nebo na NAS a kopie do knihovny jim nevyhovuje.
- Přidat zdroj „Složka“, který se indexuje (`FSEventStream` pro změny) a aktivuje přímo z místa.
- Import s kopírováním zůstane jako výchozí pro jednotlivé soubory.

### 6. Seznam s tabulkovými údaji (střední užitek)

Druhé zobrazení vedle karet: `Table` se sloupci rodina, skupina, počet řezů, rozsah tloušťek (malý graf jako Typeface), výrobce, tagy, aktivní a datum přidání. Sloupce půjdou řadit. Přepínání ⌘1 / ⌘2. Hodí se pro velké knihovny, kde karty zabírají moc místa.

### 7. Poznámky a sady pro projekty (malá práce)

- **Poznámka k rodině:** jedno textové pole v detailu (`notes.json`), prohledávatelné hlavním hledáním.
- **Sady:** tagy už jsou. Stačí tagům dovolit „Aktivovat vše v tagu“ a „Deaktivovat vše“, což je přesně workflow „písma pro klienta X“.

### 8. Kontrola dokumentu (střední užitek, větší práce)

Přetáhnout PDF nebo IDML na Glyfontix a dostat seznam písem: aktivní / v knihovně (aktivovat jedním klikem) / chybí.
- **PDF:** `PDFDocument` a slovník `/Font` na stránkách.
- **IDML:** ZIP s XML v `Resources/Fonts.xml`.

Funguje bez modulů pro Adobe a doplňuje automatickou aktivaci tam, kde aplikace v sandboxu žádosti neposílají.

### 9. Později

- **Google Fonts:** stahování do sledované složky (jako Typeface). Licence OFL to dovoluje.
- **Synchronizace knihovny přes iCloud Drive nebo Dropbox:** složka knihovny je už obsahově adresovaná (otisk), takže se synchronizuje dobře. Konflikty řeší jen `tags.json` a `categories.json`.
- **MCP server** (jako RightFont): „najdi mi grotesk s českou diakritikou a ss01“. Rozhraní na to máme hotové v `FontSearch`.
- **Týmové licence** (FontBase, Connect) jsou mimo zaměření osobního správce. Nedoporučuji.

## Navržené pořadí

1. Detail písma s glyfy, informacemi a písmolijnami (body 2 a 3, střední práce, vysoce viditelné).
2. Aktivace: rozsahy, obnovení, tři stavy, pak automatika (bod 1).
3. Chytré sady a filtr podle tvaru (bod 3).
4. Duplicity (bod 4), poznámky a „aktivovat tag“ (bod 7).
5. Sledované složky (bod 5), tabulkový seznam (bod 6), kontrola dokumentu (bod 8).

## Zdroje

- [Typeface: release notes](https://typefaceapp.com/changelog)
- [Typeface: automatická aktivace](https://typefaceapp.com/help/articles/auto-activation)
- [Typeface 4 v Mac App Store](https://apps.apple.com/app/id1062679359)
- [RightFont](https://www.rightfontapp.com)
- [RightFont 9.0 na Product Hunt](https://www.producthunt.com/posts/rightfont-9-0)
- [FontBase](https://fontba.se/) a [FontBase Awesome](https://fontba.se/awesome)
- [Monotype/Extensis Connect Fonts: release notes](https://extensis.com/support/connect-fonts/release-notes)
- [Extensis: automatická aktivace](https://help.extensis.com/hc/en-us/articles/12133795454619)
- [Apple Developer Forums: font request v macOS 27](https://developer.apple.com/forums/thread/845853)
