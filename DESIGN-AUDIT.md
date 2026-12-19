# Vizuální a grafický audit Glyfontixu

Prosinec 2026. Audit udělal Codex (GPT‑6.2, vysoká úroveň uvažování) ve dvou kolech: nejdřív jen z devíti snímků aplikace (světlý a tmavý režim), pak nad celým zdrojovým kódem. Nálezy jsem prošel. Ty, které rozhodují o pořadí práce, jsem ověřil přímo v kódu.

Stav nálezu:
- **Ověřeno:** viděl jsem to v kódu nebo v běžící aplikaci.
- **Codex:** Codex to doložil odkazem do kódu, já jsem to znovu nekontroloval.

Závažnost: **V** vysoká, **S** střední, **N** nízká. Funkční chyby, které už má [AUDIT.md](AUDIT.md), tu nejsou rozepsané znovu, jen odkázané.

## Shrnutí

Značka drží: lněný papír, slunečný výběr v postranním panelu, korál jen jako akcent a logo. Nejlépe vypadají obrazovky, kde vládne jeden vzorek písma (seznam aktivních písem, písmolijny, párování). Obecný dojem dělají ovládací prvky pod vzorkem. Systémové pickery, vlastní pilulky, textová menu a samotné ikony působí jako čtyři různé systémy.

Tři nejdůležitější věci:

1. **Blesk ukazuje a mění jen odfiltrované řezy (V, Ověřeno).** Když hledáte „Bold“, seznam dostane rodinu zúženou na tučné řezy ([LibraryModel.swift](Glyfontix/LibraryModel.swift) `families(matching:)`). Blesk pak ukáže stav jen pro ně a jen je aktivuje. Je to nález F2 z AUDIT.md, nový blesk ho zdědil.
2. **Obnovení aktivních písem po odhlášení nefunguje (V, Ověřeno).** Při startu `load()` nejdřív zavolá `refresh()` a ten přes `refreshActivation()` uloží seznam aktuálně aktivních souborů. Po odhlášení je ten seznam prázdný, takže přepíše zapamatovaná písma dřív, než je `restoreActiveFonts()` přečte.
3. **Typografie rozhraní má 17 velikostí písma (S, Codex).** V malém pásmu se tlačí 10, 10,5, 11, 11,5, 12 a 12,5 pt. Ovládací prvky a pasivní popisky se proto od sebe těžko rozlišují.

## A. Vizuální audit (co vidí uživatel)

| # | Záv. | Stav | Obrazovka | Nález | Oprava |
|---|---|---|---|---|---|
| A1 | V | Ověřeno | Karta, Objevit | Blesk má jen 18 × 18 pt plochu pro klik. VoiceOver ho vždy čte jako „Aktivovat v macOS“, i když klik písmo vypne. U Objevit klik přidá a aktivuje, ale VoiceOver to neřekne. | Plocha 28 pt. Popisek podle akce: Aktivovat / Deaktivovat / Přidat a aktivovat. Bublina podle zvoleného rozsahu aktivace, ne vždy „do odhlášení“. `LibraryTheme.swift › ActivationBolt` |
| A2 | S | Codex | Karta | Vzorek uřízne slovo i glyf uprostřed. Výška řádku navíc může zmenšit písmo pod 55 %, takže dva vzorky stejné velikosti vypadají různě velké. | Na pravém okraji krátké vyblednutí jako znak přetečení. V rozbalené kartě zalomený text. `FontPreview.swift › FontLine` |
| A3 | S | Ověřeno | Karta | U rodiny s jedním řezem se karta otevře na Glyfech, ale žádný tab není označený jako vybraný. Tlačítko rozbalení se jednou jmenuje „31 řezů“ a jindy „Detail“, i když otevírá totéž. | Vázat vybraný tab na skutečně zobrazený. Jedno pojmenování „Detail ⌄“, počet řezů jako běžný údaj vedle. `LibraryFilters.swift › LibraryFamilyRow.body, metadata` |
| A4 | S | Codex | Glyfy | Najetí myší i výběr znaku mají stejnou 10% výplň, výběr navíc korálový okraj. Klávesnicí se po glyfech pohybovat nedá. | Najetí jen jemná výplň, výběr výplň s okrajem, zvlášť kroužek pro fokus klávesnice, šipky pro pohyb. `CardDetails.swift › GlyphCell` |
| A5 | S | Codex | Detail glyfu | Po zklidnění barev mají vodítka metrik vůči pozadí jen 1,9–2,7 : 1. Ve světlém režimu skoro mizí (ověřeno na snímku). | Zesílit vodorovná vodítka asi na 3 : 1, účaří nechat nejsilnější. `CardDetails.swift › GlyphDetail.horizontalColor, verticalColor` |
| A6 | S | Codex | Hlavička Písma | Velikost písma a Porovnání stojí jen 10 pt od sebe a čtou se jako jedna skupina. Porovnání vypadá stejně otevřené i zavřené. | Mezi skupinami 16 pt. Otevřené Porovnání zvýraznit stejně jako vybraný stav jinde. `LibraryView.swift › sizeControl, compareToggle` |
| A7 | S | Codex | Písmolijny | Název písmolijny má jeden řádek a zkrátí se („SCREEN Graphic Solutio…“). Bublina celý název neukáže. | Dva řádky pro název, celý název v bublině. `FoundryBrowser.swift › FoundryTile` |
| A8 | S | Codex | Párování | Lišta „Text Arial Narrow ⌄ · Hledám · Text · Nadpis“ se čte těžko: slovo „Text“ je tam dvakrát v jiném významu. Při minimální šířce okna zbude na ukázku asi 214 pt. | Popisky „Výchozí písmo“ a „Hledám písmo pro: Text / Nadpis“. Pro úzké okno sloupec návrhů zúžit nebo přesunout pod ukázku. `PairingStudio.swift › anchorButton, rolePicker` |
| A9 | S | Codex | Objevit | Po změně textu náhledu zůstane starý náhled a chyba načtení se neukáže. Neúspěšné obnovení katalogu (když už nějaký je) nic neohlásí. „V knihovně“ se ukazuje i u písma, které je jen v systému. | Náhled vázat na konkrétní text. Chybu obnovení ukázat vedle data aktualizace. Rozlišit „V knihovně“ a „V macOS“. `DiscoverView.swift › DiscoverCard`, `GoogleFonts.swift › load` |
| A10 | S | Codex | Seznam | Fokus klávesnice není vidět (`focusEffectDisabled`). Výběr karty má stejný 2pt okraj, ať má seznam fokus, nebo ne. Inspektor po zavření nevrací fokus. | Odlišit fokus od výběru. Po zavření inspektoru vrátit fokus na tlačítko, které ho otevřelo. `LibraryView.swift › results, inspector` |
| A11 | N | Codex | Postranní panel | Pomlčka u „Aktivní v macOS“ znamená „ještě nenačteno“, ale čte se jako nula. Rada u Chytrých sad odkazuje na tlačítko, které se ukáže až po zúžení výběru. | Místo pomlčky malý ukazatel načítání. Radu ukázat, jen když jde sadu uložit. `LibraryView.swift › SourceBlock, smartSetList` |
| A12 | N | Codex | Negativ, náhled | Poznámka o chybějících znacích na negativní kartě v tmavém okně má jen asi 4,2 : 1. Text chyby náhledu má pevných 55 % (3,5 : 1 na světlé kartě). | Brát barvu textu karty (ink a průhlednost sekundárního textu) i pro tyto stavy. `FontPreview.swift › FontLine, FontPreview` |
| A13 | N | Codex | Dlouhé názvy | Nadpis, počty a dlouhý tag v postranním panelu se nezkracují a umí přetéct sloupec. | Zkrácení se slovy v bublině. Omezit šířku položek ve `FlowLayout`. `LibraryView.swift › titleText, TagPill`, `LibraryTheme.swift › FlowLayout` |

## B. Grafický systém

### Typografie rozhraní

Codex napočítal 118 pevných velikostí písma v kódu, k tomu 7× `.caption`, 13× `.callout` a 1× `.headline`.

| Velikost (pt) | Výskytů | Kde hlavně |
|---:|---:|---|
| 10 | 4 | sekční popisky, licence |
| 10,5 | 3 | postranní panel, kódy OpenType |
| 11 | 8 | filtry, menu jazyka |
| **11,5** | **31** | metadata karet, metriky, počty, tagy |
| **12** | **22** | příkazy, pole, Párování |
| 12,5 | 9 | Info, prázdné stavy |
| **13** | **12** | názvy rodin, pole |
| 14 / 15 | 1 / 6 | malé nadpisy |
| 17 / 19 / 20 | 5 / 1 / 3 | nadpisy panelů |
| 22 / 24 | 4 / 3 | počty v hlavičkách, značka |
| 32 / 34 | 4 / 1 | nadpisy pracovišť |
| 44 | 1 | otazník u neznámé písmolijny |

Návrh stupnice: **11** (sekční popisky, tagy), **12** (metadata, metriky, příkazy), **13** (názvy, pole), **15** (malé nadpisy), **20** (nadpisy panelů), **22** (počty), **24** (značka), **32** (nadpisy pracovišť). Výjimky: 10 pt neproporcionální písmo pro licenci a 44 pt otazník. Vzorky písem mají vlastní stupnici a do téhle nepatří.

### Rádiusy, tahy, mezery, ikony

| Vlastnost | Dnes | Návrh |
|---|---|---|
| Rádius rohů | 5, 6, 7, 9, 10, 11, 12, 18, 24, 26, 100 | **6** buňky a vzorníky, **10** ovládací prvky a vnitřní panely, **18** karty, **24** překryvy, kapsle místo 100 |
| Tah | 1; 1,25; 1,5; 2; 3 pt | **1** hranice, **2** fokus a aktivní stav, přerušovaný tah jen pro cíl přetažení |
| Mezery | v jednom souboru až 24 různých hodnot (−14 až 40) | **2 / 4 / 8 / 12 / 16 / 24 / 32**, okraj obsahu 24 pt, odsazení vzorku 32 pt, 40 pt hlavička |
| Ikony | 10–18 pt v devíti velikostech, prázdné stavy 22–30 | **12** drobné, **14** běžné akce, **18** navigace, **24/28** prázdné stavy; plocha pro klik 28 pt nezávisle na kresbě |

Hlavičky a dlaždice písmolijen začínají na 32 pt, karty v Písmech a Objevit na 24 pt, police Porovnání na 22 pt. Proto se okraje mezi obrazovkami mírně rozjíždějí. Pole hledání v Písmolijnách má vnitřní odsazení dvakrát (14 + 14 pt).

### Barvy a kontrast (WCAG, spočteno z hodnot v `LibraryTheme.swift`)

| Popředí | Světlá plocha E8EDDF | Světlá karta F4F6EF | Světlý panel CFDBD5 | Tmavá plocha 242423 | Tmavá karta 333533 | Tmavý panel 2C2E2D |
|---|---:|---:|---:|---:|---:|---:|
| Text (carbon / len) | 13,0 | 14,3 | 10,9 | 13,0 | 10,4 | 11,5 |
| Sekundární text (68 % / 60 %) | 5,0 | 5,2 | 4,6 | 5,6 | 4,8 | 5,2 |
| Hranice ovládacích prvků (55 % / 42 %) | 3,4 | 3,5 | 3,2 | 3,5 | 3,2 | 3,3 |
| Akcent (C2461F / FF7247) | **4,2** | 4,6 | **3,5** | 5,7 | 4,6 | 5,0 |
| Slunce F5CB5C | 1,3 | 1,4 | 1,1 | 10,0 | 8,0 | 8,8 |

- Korálový text na světlé ploše (4,2) a v postranním panelu (3,5) nesplní 4,5 : 1 pro malý text. Návrh: zvláštní role „akcentový text“ s tmavším korálem pro malé popisky na světlých plochách.
- Žlutý blesk má ve světlém režimu tmavý obrys, takže nízký kontrast slunce (1,3) mu nevadí.
- Sekundární text i hranice ovládacích prvků splňují WCAG na všech plochách.

### Barevné předvolby porovnání (hotovo)

Čtyři předvolby (Papír, Inkoust, Mech, Švestka) měly kontrast 10–14 : 1, ale pokrývaly hlavně tlumené tmavé na světlém. Chyběl novinový papír, kraftový karton, plochy aplikace, výrazné barvy, značení a schválně slabý kontrast. Codex navrhl 20 dvojic v pěti skupinách. Kontrast všech jsem přepočítal a sedí. Všech 16 běžných dvojic splňuje AAA (≥ 7 : 1). Skupina Zátěžové testy je pod ním schválně, ukazuje, kde se tenké tahy ztrácejí.

| Skupina | Předvolby |
|---|---|
| Papír a tisk | Papír 10,32 · Noviny 8,08 · Karton 7,92 · Rubín 8,32 |
| Tmavé plochy | Inkoust 14,17 · Břidlice 8,58 · Uhel 13,03 · Terminál 10,34 |
| Barvy a značka | Len 13,03 · Švestka 10,73 · Mech 11,15 · Slunce 10,05 |
| Vysoký kontrast | Saze 21,00 · Reflektor 19,46 · Smalt 10,16 · Laguna 10,93 |
| Zátěžové testy | Korál 5,73 · Prach 3,85 · Mlha 2,47 · Jíl 1,62 |

V panelu je místo mřížky jeden řádek s aktuální dvojicí. Předvolby se otevírají v popoveru po skupinách, název a kontrast se ukáže při najetí myší. Přibylo tlačítko Prohodit barvy a řádek „AAA běžný text“.

## 10 oprav s nejlepším poměrem účinku a práce

1. **Blesk pracuje s celou rodinou** a umí stav „částečně aktivní“. `LibraryView.swift › results`, `LibraryModel.swift › isActive, setActive`
2. **Přečíst zapamatovaná aktivní písma dřív, než je `refresh()` přepíše.** `LibraryModel.swift › load, refreshActivation, restoreActiveFonts`
3. **Blesk: plocha 28 pt a popisky podle akce** (Aktivovat, Deaktivovat, Přidat a aktivovat, probíhá). `LibraryTheme.swift › ActivationBolt`
4. **Při pokročilém hledání nechat seznam na místě** a průběh ukázat u Filtrů. `LibraryView.swift › results`
5. **Opravit vybraný tab u rodiny s jedním řezem, jeden popisek „Detail“, viditelný stav Porovnání.** `LibraryFilters.swift`, `LibraryView.swift › compareToggle`
6. **Objevit: náhled vázaný na text a viditelná chyba obnovení katalogu.** `DiscoverView.swift`, `GoogleFonts.swift`
7. **Viditelný fokus klávesnice a návrat fokusu z inspektoru.** `LibraryView.swift`
8. **Znak přetečení u vzorku a barva karty i pro chybové stavy náhledu.** `FontPreview.swift`
9. **Zkracování dlouhých názvů a dva řádky pro název písmolijny.** `LibraryView.swift`, `FoundryBrowser.swift`
10. **Typografická stupnice a mezery jako tokeny v `LibraryTheme`**, převést obrazovku po obrazovce.
