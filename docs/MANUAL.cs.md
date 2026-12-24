# Uživatelský manuál Glyfontixu

[English](MANUAL.md) · **Česky** · [Zpět na README](../README.md)

Manuál provede Glyfontixem od prvního importu až po detaily. Stručný výčet všech funkcí je ve [FEATURES.md](../FEATURES.md) (anglicky), změny po verzích v [changelogu](../CHANGELOG.md).

![Rychlá prohlídka: knihovna, hledání, aktivace, detail rodiny, glyfy, písmolijny](img/tour.gif)

> Snímky obrazovky jsou **v anglickém rozhraní** a ukazují malou demo knihovnu ze systémových písem a EB Garamondu. U názvů tlačítek a nabídek je v závorce česká podoba, jak ji uvidíte v aplikaci. Vaše knihovna bude vypadat podle vašich písem.

## Obsah

1. [Začínáme](#1-začínáme)
2. [Okno na první pohled](#2-okno-na-první-pohled)
3. [Import písem](#3-import-písem)
4. [Aktivace písem](#4-aktivace-písem)
5. [Hledání písem](#5-hledání-písem)
6. [Třídění: skupiny, tagy, chytré sady a projekty](#6-třídění-skupiny-tagy-chytré-sady-a-projekty)
7. [Karty, náhledy a typografie](#7-karty-náhledy-a-typografie)
8. [Detail rodiny a glyfy](#8-detail-rodiny-a-glyfy)
9. [Porovnání](#9-porovnání)
10. [Párování](#10-párování)
11. [Podobná písma](#11-podobná-písma)
12. [Písmolijny](#12-písmolijny)
13. [Google Fonts](#13-google-fonts)
14. [Duplicity a konflikty](#14-duplicity-a-konflikty)
15. [Odebrání písma z knihovny](#15-odebrání-písma-z-knihovny)
16. [Nastavení](#16-nastavení)
17. [Aktualizace](#17-aktualizace)
18. [Integrace s macOS](#18-integrace-s-macos)
19. [Klávesové zkratky](#19-klávesové-zkratky)
20. [Přístupnost a jazyk](#20-přístupnost-a-jazyk)
21. [Řešení potíží a dobré vědět](#21-řešení-potíží-a-dobré-vědět)

---

## 1. Začínáme

**Požadavky:** macOS 14 Sonoma nebo novější; písma OpenType (`.otf`) a TrueType (`.ttf`).

1. Stáhněte `Glyfontix-<verze>.zip` z [nejnovějšího vydání](https://github.com/yaneczech/Glyfontix/releases/latest). Aplikace je podepsaná Developer ID a notarizovaná Applem.
2. Rozbalte ji a přesuňte **Glyfontix.app** do složky Aplikace.
3. Otevřete ji. Klikněte na **Přidat písma** (nebo ⌘O) a vyberte písma či složku, případně je přetáhněte do okna.

Lze ji také sestavit ze zdrojů; viz „Build from source“ v [README](../README.md#build-from-source).

## 2. Okno na první pohled

![Knihovna: každá karta je živá ukázka písma](img/library.png)

- **Postranní panel.** Nahoře dva zdroje: **Knihovna** (písma, která Glyfontix spravuje) a **Aktivní v macOS** (všechna písma, která macOS právě poskytuje, s původem). Pod nimi **Skupiny**, **Projekty**, **Chytré sady** a **Tagy**. Dole je tlačítko **Přidat písma**.
- **Pracovní plochy.** Záložky nad seznamem přepínají mezi **Písma**, **Písmolijny**, **Párování**, **Google Fonts** a **Typografie** (⌘1 až ⌘5).
- **Typografie.** Otevřete ji zkratkou ⌘5. V nabídce **Jazyk článků** vyberte jazyk. Hledání prochází celý text článků v tomto jazyce. Tlačítka v článcích mohou nastavit ukázkový text nebo filtry v Písmech.
- **Lišta nástrojů.** Pole hledání, pole s textem náhledu s nabídkou **Ukázky** a volbou jazyka, **Filtry**, velikost náhledu (posuvník, číselné pole a tlačítka A), přepínač negativu a **Porovnání**. Dvě tlačítka vpravo nahoře přepínají **Řádky** a **Karty**.
- **Karty.** Každá rodina je živá ukázka vysazená tím písmem. Blesk před názvem ji aktivuje.

## 3. Import písem

- Použijte **Přidat písma**, ⌘O, nebo soubory a složky přetáhněte do okna. Složky se čtou rekurzivně.
- Glyfontix si ukládá **vlastní kopii** každého písma do své knihovny. Vaše původní soubory zůstávají, kde jsou.
- Souborově totožné kopie se přeskočí. Zpráva po importu řekne, kolik písem přibylo a kolik bylo duplicit, a vypíše soubory, které nešly přečíst.
- Import lze zrušit. Zrušený import nic neaktivuje.
- **Sledované složky** importují nová a změněná písma automaticky, dokud Glyfontix běží (Nastavení → Knihovna). Každá složka má dvě volby:
  - **Automaticky aktivovat** (u nové složky zapnuto): nová a přepsaná písma se v macOS zapnou, smazaná vypnou.
  - **Uchovávat předchozí verze** (u nové složky vypnuto): je-li vypnuto, přepsaný soubor nahradí svou starší kopii, která přejde do koše.

  Kreslíte-li vlastní písmo, exportujte ho do sledované složky. Programy, které ho už načetly, mohou novou verzi ukázat až po restartu. Smazání souboru ze sledované složky nechá jeho kopii v knihovně.

### Sdílení písem v týmu

Písma můžete sdílet přes složku, kterou všem synchronizuje cloudová služba (například iCloud Drive, Google Drive nebo Dropbox) nebo firemní server.

1. Uložte písma do sdílené složky a zpřístupněte ji kolegům. Komu stačí písma používat, tomu dejte jen právo ke čtení.
2. Nastavte v cloudové službě, aby byla složka **dostupná offline**. Soubory uložené jen v cloudu se při importu teprve stahují a knihovna na ně čeká.
3. Každý si složku přidá v Nastavení → Knihovna → **Sledované složky**. U velké složky zvolte **Jen sledovat**, jinak se zapnou všechna písma.

Nová písma a nové verze pak dorazí všem, kdo mají Glyfontix spuštěný. Když někdo písmo ze sdílené složky smaže, vypne se všem, kdo mají zapnutou automatickou aktivaci. Kopie v jejich knihovnách zůstanou.

Sdílejí se jen soubory písem. Tagy, projekty a chytré sady má každý své; jednorázově je předáte [zálohou](#záloha-a-obnovení). Ověřte si, že licence písem dovoluje použití všem v týmu.

Podporované jsou jen soubory OTF a TTF. Kolekce TrueType a OpenType (`.ttc`, `.otc`) se zatím neimportují.

## 4. Aktivace písem

Písmo v knihovně není dostupné ostatním aplikacím, dokud ho **neaktivujete**.

![Aktivace EB Garamondu: blesk zežloutne](img/activated.png)

- **Blesk** před názvem rodiny zapne nebo vypne celou rodinu. Plný slunečně žlutý znamená aktivní, poloviční jen některé řezy, šedý obrys neaktivní. Klik na poloviční blesk rodinu dokončí.
- **Jediný řez.** Otevřete rodinu (viz [oddíl 8](#8-detail-rodiny-a-glyfy)). Každý řez má vlastní blesk a kontextovou nabídku: aktivovat tento řez, deaktivovat tento řez, aktivovat jen tento řez. Řezy ve společném souboru (variabilní písma) se přepínají společně.
- **Všechno, nebo nic.** Pokud se některý soubor nepodaří aktivovat, už zapnuté se zase uvolní.
- **Rozsah.** V Nastavení → Aktivace volíte, jak dlouho aktivovaná písma zůstanou: dokud běží Glyfontix, do odhlášení nebo restartu, nebo trvale.

  ![Nastavení aktivace](img/settings-activation.png)

- **Obnovení.** Zapněte „Po spuštění znovu aktivovat písma z minula“. Rodina, která se nepodaří obnovit, nezdrží ostatní.
- **Automatická aktivace.** Když aplikace otevře dokument s písmem, které macOS nemá, ale vaše knihovna ano, Glyfontix ho aktivuje na stejně dlouho jako písma, která zapnete sami. Funguje jen při běžícím Glyfontixu a aplikace z App Storu o písma nežádají.
- **Oznámení o aktivaci písem.** Zapněte je v Nastavení → Aktivace a povolte v macOS. Dozvíte se o nové automatické aktivaci nebo o výsledku aktivace z Finderu či Docku.
- **Řádek nabídek.** „Ikona v řádku nabídek“ přidá ikonu s počtem aktivních písem, přepínačem automatické aktivace, příkazem Deaktivovat všechna písma a zkratkami pro otevření aplikace a nastavení.

### Když je písmo už aktivní odjinud

macOS umí používat jen jednu kopii řezu najednou. Pokud je stejný řez už aktivní z jiného souboru, Glyfontix to oznámí a nabídne zobrazení duplicit.

![Upozornění, že řez je už aktivní z jiného souboru](img/conflict-alert.png)

Viz [oddíl 14](#14-duplicity-a-konflikty).

## 5. Hledání písem

![Hledání v knihovně](img/search.png)

- **Hledání** (Hledat rodinu nebo řez) porovnává rodinu, řez, PostScript název a název souboru. Velikost písmen, diakritika a šířka znaků se ignorují. ⌘F skočí do pole.
- **Filtry** otevřou pokročilé filtrování:

  ![Panel filtrů](img/filters.png)

  - **Pokrytí jazyka** (latinské ortografie z Hyperglotu a CLDR).
  - **Znaky:** konkrétní znaky nebo kódy `U+`.
  - **Funkce OpenType:** vyberte několik jako čipy a určete, zda je písmo musí mít všechny, nebo stačí některá. Pole napovídá značky podle kódu i názvu („figures“ najde `onum`, `lnum`, `tnum`).
  - **Tvar:** posuvníky pro tloušťku, šířku, střední výšku a kontrast, změřené z obrysů.
  - **Aktivace:** aktivní, částečně aktivní nebo neaktivní rodiny.
- Aktivní filtry se zobrazí jako čipy, které lze odebrat, a hlavička ukáže, kolik rodin prošlo („16 z 329 rodin“).

## 6. Třídění: skupiny, tagy, chytré sady a projekty

- **Skupiny.** Devět automatických skupin písem (bezpatková, patková, slab serif, kaligrafická, ručně psaná, lomená, neproporcionální, emoji, ostatní). Je-li rodina ve špatné skupině, opravte ji na její kartě; klasifikátor se z oprav učí. Rodiny můžete přetáhnout na skupinu a ⌘-klikem či ⇧-klikem zobrazit více skupin najednou.
- **Tagy.** Vytvářejte, přiřazujte a odebírejte tagy, filtrujte podle nich, nebo na ně přetáhněte rodinu či výběr.
- **Chytré sady.** Nastavte hledání nebo filtr a stiskněte **Uložit jako sadu**. Sada se objeví v postranním panelu s živým počtem. Lze ji přejmenovat, smazat (nejdřív se zeptá) a uložit do ní změněné filtry. Blesk před sadou zapne či vypne všechny její rodiny najednou.
- **Projekty.** Projekt je uložený výběr *konkrétních řezů* pro zakázku, včetně přesné kopie, kterou jste vybrali. Přetáhněte karty na projekt v postranním panelu, nebo na nadpis **Projekty** pro založení nového, případně použijte „Přidat do projektu“ na kartě. Blesk projektu přepíná jen jeho řezy. Smazání projektu písma nikdy nemaže.
- **Vícenásobný výběr.** ⌘-klik a ⇧-klik na karty, pak výběr přetáhněte na tag, skupinu nebo lištu porovnání.

## 7. Karty, náhledy a typografie

- **Text náhledu.** Napište vlastní text do pole náhledu a použijí ho všechny karty. Jazyk (ve výchozím stavu automatický) volí správné lokalizované tvary a sazbu zprava doleva. Nabídka **Ukázky** nabízí pangramy v jazycích, které používáte, a vaše vlastní skupiny ukázek (Nastavení → Ukázky).
- **Velikost.** Posuvník, číselné pole, tlačítka A, nebo ⌘− / ⌘= po 8 bodech.
- **Žádné náhradní písmo.** Když písmu chybí glyf, nakreslí se jako přeškrtnutý čtverec a karta vypíše chybějící znaky, takže to zjistíte dřív než klient.
- **Typografická ukázka.** Klikněte na název rodiny nebo stiskněte Return na vybrané kartě: nadpis, plynulý text, číslice a nastavitelné osy variabilního písma.
- **Nabídka „Aa“** na každé kartě nabízí zarovnání a velikost písmen (kapitálky, pokud je písmo má), volitelné funkce OpenType, které písmo skutečně obsahuje, a osy variabilního písma. Tečka na „Aa“ označuje změněnou kartu.
- **Negativ** ukáže světlý text na tmavém, pro kartu (N) nebo pro všechny (⇧⌘N).
- **Dvojklik** na kartu ji otevře či zavře. **Mezerník** rozbalí vybrané karty.

## 8. Detail rodiny a glyfy

Detail rodiny otevřete tlačítkem **Detail** na kartě. Vedle mřížky se otevře panel se čtyřmi záložkami.

**Řezy** vypíšou každý řez seřazený podle šířky a tloušťky, kurzívy za svými základními řezy. Klik řez zobrazí na kartě.

![Detail rodiny: Řezy](img/details-styles.png)

**Glyfy** ukážou každý kódovaný znak, seskupený na písmena, číslice, interpunkci, symboly a ostatní.

![Detail rodiny: Glyfy](img/details-glyphs.png)

Klikněte na glyf pro jeho detail: velký obrys s metrickými čarami (horní délka, výška verzálek, střední výška, účaří, dolní délka), šířka a boční mezery, unicodový název a kód, kategorie, název a ID glyfu, HTML entita a bajty UTF-8. Šipkami přejdete na předchozí či další glyf, můžete zkopírovat znak nebo jeho kód, nebo ho přetáhnout do jiné aplikace.

![Glyf zblízka](img/glyph-detail.png)

**Kontrola** změří akcenty ve vybraném řezu pro jeden ze 14 jazyků, od češtiny po vietnamštinu. Zkoumá, zda akcent sedí na optickém středu písmene, jak je velký a silný a zda v běžných slovech do něčeho nenaráží. U češtiny a slovenštiny hlídá i háček u ď, ť a ľ: jeho výšku proti dotahu, velikost, mezeru za ním a místo před dalším dotahem („Vlaďka s taťkou“). Verzálky Ď a Ť mají mít obyčejný háček nad písmenem. Nálezy jsou rozdělené na vady, místa ke kontrole a poznámky. Poznámky upozorní i na akcenty nezvykle nízké, nalepené na písmeno nebo daleko od něj a na ocásek, který přesahuje písmeno nebo je krátký. Tyto meze vycházejí z odborné literatury (J. V. Gaultney, David Březina, Adam Twardoch, Diacritics Project časopisu TYPO, Microsoft) a z měření asi 40 rodin z Google Fonts. Neobvyklý akcent může být záměr, proto se před úsudkem podívejte na slova. Kliknutím na nález je vložíte do textu náhledu.

Značka nahoře shrnuje nálezy pro zvolený jazyk. Kroužek se plní podle závažnosti: prázdný zelený je připravený k sazbě, napůl plný oranžový si říká o kontrolu před použitím a plný červený znamená vadu, která bude vidět. Rozhoduje nejhorší nález, poznámky barvu nemění. Písaná, lomená, ozdobná a symbolová písma se nehodnotí, protože mívají odchylky schválně, a mají jen čárku. Písmo, které zvolený jazyk neumí, má přeškrtnutý kroužek. Pod nálezy jsou údaje bez vlivu na značku: kerning, síla dříků, zlomy v křivkách a výška řádku na Macu a ve Windows.

Značku u názvu každého písma zapnete v **Nastavení → Obecné → Ukazovat na kartách kvalitu zpracování**, kde vyberete i jazyk. Platí pro řez zobrazený na kartě a klik na ni otevře záložku Kontrola.

**Info** uvádí výrobce, autora, verzi, PostScript název, počty glyfů a znaků, funkce OpenType, osy, licenci, copyright a soubor, který lze zobrazit ve Finderu.

## 9. Porovnání

Lišta porovnání je pod každou pracovní plochou. Zobrazíte či skryjete ji ⇧⌘P nebo tlačítkem **Porovnání**.

![Lišta porovnání](img/compare.png)

- **Přidání řezů** tlačítkem na kartě, klávesou P, přetažením, nebo z Párování. Řez, který už na liště je se stejnými osami, se nepřidá dvakrát.
- **Změna pořadí** úchytem nebo šipkami; jednotlivé karty odeberete jejich křížkem.
- Všechny karty sdílejí jeden text porovnání. Tažením horního okraje lišty změníte výšku, dvojklik ji vrátí.
- **Osy variabilních písem** lze nastavit u každé karty.
- **Paleta a kontrast.** Vyberte z 20 předvoleb inkoustu a papíru v pěti skupinách, nebo zadejte vlastní hex barvy a prohoďte je. Panel ukáže poměr kontrastu WCAG s výsledky AAA pro běžný text, AA pro běžný text a AA pro velký text.
- Řezy z lišty lze uložit jako projekt.

## 10. Párování

Otevřete ho ⌘3. Vyberte kotvící písmo (při vstupu se použije vybraná karta) a hledejte partnera pro text k nadpisu, nebo nadpis k textu.

![Párování](img/pairing.png)

- Návrhy jsou seřazené podle skóre s krátkými důvody: kontrast mezi skupinami, společná nadrodina, shodná střední výška, klidné textové písmo, dostupná kurzíva a tučné řezy.
- Živá ukázka zobrazí nadpis, úvod, odstavec a popisek. Čtyři texty lze upravit nebo vrátit.
- Partnera lze vybrat ručně, prohodit nadpis a text, nebo poslat oba řezy do porovnání.
- **Páry ukládejte** v záložce Uložené a později je znovu otevřete či odeberte.
- Páry hodnoťte 👍 / 👎: skórování se učí vašemu vkusu. Hodnocení lze vzít zpět a naučené váhy vynulovat.
- Když nic nesedí, **Vybrat vlastní dvojici…** umožní partnera zvolit ručně.

## 11. Podobná písma

Tlačítkem skenování na kartě (nebo klávesou S) zobrazíte **až 40 rodin, které ji nejvíc připomínají**, od nejbližší, ze stejného zdroje (knihovna nebo aktivní v macOS). Míra spojuje konstrukci písmen (patky, kontrast, prostrkání, sklon), střední výšku, šířku, tmavost a skupinu. Nabízí se jen písma stejného písemného systému, například latinky nebo cyrilice. ⌘[ vede zpět.

![Podobná písma](img/similar.png)

## 12. Písmolijny

Pracovní plochu otevřete ⌘2. Každá písmolijna je dlaždice s ukázkou „Aa“, počtem rodin a příklady rodin.

![Písmolijny](img/foundries.png)

Dlaždici otevřete jako složku; ⌘[ vede zpět. Nahoře hledáte písmolijny i rodiny. Rodiny bez známé písmolijny se shromáždí v dlaždici „Neuvedená“. Logo ve formátu SVG, PDF nebo PNG přetáhněte z Finderu přímo na dlaždici konkrétní písmolijny v přehledu. Pravým tlačítkem na dlaždici otevřete nabídku Vybrat logo… nebo Odebrat logo. Loga se zobrazují jednobarevně.

## 13. Google Fonts

Pracovní plochu otevřete ⌘4. Je **vypnutá, dokud nesouhlasíte**, a nic se předem nestahuje. Zapnete ji v Nastavení → Obecné.

![Obecné nastavení](img/settings-general.png)

- Procházejte veřejný katalog Google Fonts (téměř 2 000 rodin) jako živé náhledy. Katalog se ukládá a obnovuje, je-li starší než den.
- Kliknutím na kartu rodinu vyberete. Dvojklikem nebo kliknutím na počet řezů otevřete detail. Záložka **Info** obsahuje údaje katalogu a u variabilních rodin rozsahy os.
- Záložka Google Fonts má vlastní text náhledu. U vlastního textu Google dostane jen jeho znaky, seřazené a bez opakování, nikdy ne text samotný.
- Hledejte podle rodiny nebo autora; filtrujte podle skupiny, pokrytí středoevropské latinky a variabilních písem; řaďte podle oblíbenosti, trendu, novosti nebo názvu.
- Blesk před názvem rodinu **přidá a aktivuje**. „Jen přidat“ ji stáhne do knihovny. Rodiny, které už máte, ukazují „V knihovně“.

## 14. Duplicity a konflikty

Otevřete je z Nastavení → Knihovna nebo z upozornění, které se objeví při konfliktu aktivace.

![Okno Duplicity a konflikty](img/conflicts.png)

Vypíše každý řez s více než jednou kopií, v knihovně nebo registrovanou v macOS odjinud. U každé kopie vidíte původ, verzi, původní umístění, cestu a zda ji macOS právě používá. Můžete:

- kopii **upřednostnit** (použije ji hromadná a automatická aktivace);
- konkrétní kopii **aktivovat** místo aktivní;
- kopii **deaktivovat** nebo ji **ukázat** ve Finderu;
- neaktivní kopii z knihovny přesunout do **koše** (po potvrzení).

Pokud se přepnutí kopií nepodaří, vrátí se předchozí kopie do původního rozsahu.

## 15. Odebrání písma z knihovny

Otevřete kontextovou nabídku karty nebo řádku a zvolte **Odebrat z knihovny**. Glyfontix řez deaktivuje, je-li aktivní, a po vašem potvrzení přesune **svou spravovanou kopii** do koše. **Váš původní soubor se nedotkne.** Dialog vypíše řezy v souboru, protože jeden soubor jich může obsahovat víc. Kopii lze z koše vrátit, když si to rozmyslíte.

## 16. Nastavení

Nastavení otevřete ⌘, nebo z nabídky Glyfontix.

| Záložka | Co obsahuje |
| --- | --- |
| **Obecné** | Vzhled (světlý, tmavý, podle macOS), jazyk aplikace (podle macOS, čeština, angličtina; vyžaduje restart), přepínač Google Fonts. |
| **Aktivace** | Rozsah, obnovení po spuštění, aktivace písem přetažených na ikonu v Docku, automatická aktivace s posledními událostmi, ikona v řádku nabídek. |
| **Knihovna** | Umístění s tlačítkem „Zobrazit ve Finderu“, počty, záloha a obnovení, poškozené soubory, sledované složky a „Zobrazit duplicity a konflikty“. |
| **Ukázky** | Vlastní skupiny ukázkových řetězců, jeden na řádek, každá skupina je podnabídkou nabídky Ukázky. Import, export a obnovení výchozích. |

Verzi, licence, oznámení třetích stran a kontrolu aktualizací najdete v samostatném okně **Glyfontix → O aplikaci**.

![Nastavení knihovny](img/settings-library.png)

![Nastavení ukázek](img/settings-samples.png)

### Záloha a obnovení

**Nastavení → Knihovna → Záloha** (také v nabídce Soubor) uloží vše, co jste vytvořili, do jednoho souboru ZIP: soubory písem z knihovny, tagy, ručně nastavené skupiny, projekty, uložené sady a páry, vlastní ukázkové texty a nastavení zobrazení.

- **Exportovat zálohu…** soubor zapíše, kam určíte. Uschovejte ho na jiném disku nebo v cloudu.
- **Obnovit ze zálohy…** jen **přidává**: písma, tagy, projekty, sady, páry a ukázkové texty, které na tomto Macu chybí. Nic nenahrazuje ani neodstraňuje a ostatní nastavení doplní jen tam, kde ho tento Mac nemá. Je tedy bezpečné i na Macu, který už knihovnu má, a takto se stěhujete na nový.
- Záloha nepřenáší to, co v macOS něco zapíná: automatickou aktivaci, ikonu v řádku nabídek, oznámení, která písma jsou aktivní, souhlas s Google Fonts a sledované složky. Na novém Macu je nastavte znovu.
- Písma se při načtení kontrolují: poškozené nebo pozměněné se přeskočí a oznámí.

## 17. Aktualizace

Glyfontix vás upozorní, když je na GitHubu zveřejněná nová verze.

![Okno O aplikaci s řádkem Aktualizace](img/about.png)

- **Zkontrolovat** (Glyfontix → O aplikaci) nebo **Glyfontix → Zkontrolovat aktualizace…** se zeptá GitHubu na nejnovější vydání. Existuje-li novější, dialog nabídne otevření stránky vydání, odkud si ji stáhnete sami.
- **Kontrolovat aktualizace při spuštění** je ve výchozím stavu **vypnuté**. Po zapnutí Glyfontix kontroluje nejvýš jednou denně, nenápadně.
- Glyfontix se GitHubu ptá jen na nejnovější vydání. **Nic nestahuje ani neinstaluje** a neposílá žádné osobní údaje.

## 18. Integrace s macOS

- **Ikona v Docku.** Písma a složky přetažené na ikonu se importují a ve výchozím stavu aktivují (přepíná se v Nastavení → Aktivace).
- **Otevřít v aplikaci** z Finderu písma jen importuje, neaktivuje.
- **Aktivovat pomocí Glyfontixu** (služba Finderu) vybraná písma a složky vždy importuje a aktivuje.
- **Řádek nabídek.** Při zapnuté ikoně v řádku nabídek nebo automatické aktivaci Glyfontix běží dál i po zavření posledního okna.

## 19. Klávesové zkratky

⌘ je Command, ⇧ je Shift a Esc je Escape. Klávesy ve zkratce stiskněte současně. Lomítko znamená, že si vyberete jednu z kláves.

### V hlavním okně

| Zkratka | Akce |
| --- | --- |
| ⌘O | Přidat písma |
| ⌘F | Přejít do hledání písem |
| ⌘, | Otevřít Nastavení |
| ⌘1 | Otevřít Písma |
| ⌘2 | Otevřít Písmolijny |
| ⌘3 | Otevřít Párování |
| ⌘4 | Otevřít Google Fonts, pokud jsou povolené v Nastavení |
| ⌘5 | Otevřít Typografii |
| ⌘= | Zvětšit náhled o 8 bodů |
| ⌘- | Zmenšit náhled o 8 bodů |
| ⌘⇧N | Přepnout negativ všech náhledů |
| ⌘⇧P | Zobrazit nebo skrýt Porovnání |
| ⌘[ | Vrátit se z písmolijny nebo z podobných písem |
| Esc | Ukončit prohlídku, zavřít detail či vzorník nebo zrušit výběr |

### Po kliknutí do seznamu písem

| Zkratka | Akce |
| --- | --- |
| ↑ / ↓ | Vybrat rodinu nahoře nebo dole |
| ← / → | V Řádcích změnit řez, v Kartách vybrat sousední kartu |
| ⇧ + ↑ / ↓ | Rozšířit výběr nahoru nebo dolů |
| ⇧ + ← / → | Rozšířit výběr doleva nebo doprava v Kartách |
| ⌘A | Vybrat všechny zobrazené rodiny |
| Mezerník | V Řádcích rozbalit nebo sbalit vybrané rodiny, v Kartách otevřít nebo zavřít boční detail |
| Return | Otevřít vzorník vybrané rodiny |
| N | Přepnout světlý text na tmavém pozadí u výběru |
| P | Přidat vybrané řezy do Porovnání |
| S | Najít podobná písma |

### V poli velikosti náhledu

| Zkratka | Akce |
| --- | --- |
| ↑ / ↓ | Zvětšit nebo zmenšit náhled o 1 bod |

## 20. Přístupnost a jazyk

- Rozhraní je **česky a anglicky**. Ukázkové texty se automaticky tvoří v 28 jazycích.
- Podporován je **VoiceOver**: popsané ukázky, popsaná tlačítka s ikonami, akce s glyfy, nastavitelné posuvníky.
- Glyfontix respektuje **Omezit pohyb** a **Omezit průhlednost**.
- Ovládání mřížky glyfů klávesnicí je zatím jen částečné.

## 21. Řešení potíží a dobré vědět

- **„Písmo nelze aktivovat, řez je už aktivní z jiného souboru.“** Stejný řez je aktivní z jiné kopie, často jde o systémové písmo. Otevřete *Duplicity a konflikty* a aktivujte kopii, kterou chcete.
- **Písmo se v jiné aplikaci neobjevuje.** Zkontrolujte, že je aktivní (žlutý blesk) a že vám vyhovuje rozsah. Některé aplikace potřebují restart, aby nová písma zaznamenaly.
- **Přetažení na ikonu v Docku neaktivuje.** Zkontrolujte Nastavení → Aktivace. *Otevřít v aplikaci* z principu jen importuje; k aktivaci použijte službu *Aktivovat pomocí Glyfontixu*.
- **Kolekce `.ttc` nebo `.otc` se neimportuje.** Kolekce zatím nejsou podporované; viz [plán](../PLAN.md).
- **Kde jsou moje písma?** Ve složce knihovny uvedené v Nastavení → Knihovna. Vaše původní soubory se nikdy nepřesouvají ani neupravují.
- **Našli jste chybu?** [Založte issue](https://github.com/yaneczech/Glyfontix/issues/new).
