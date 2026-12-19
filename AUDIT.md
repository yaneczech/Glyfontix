# Audit Glyfontixu: design, výkon a funkce

Prosinec 2026. Tři samostatné audity udělal Codex (GPT‑6.2, vysoká úroveň uvažování) nad celým zdrojovým kódem a zadáním designu. Nálezy jsem pak prošel v kódu a přidal vlastní měření.

U každého nálezu je stav (**Opraveno** znamená, že oprava je už v kódu):
- **Ověřeno**: chybu vidím přímo v kódu.
- **K ověření**: záleží na chování macOS nebo běžící aplikace, ze zdrojového kódu se to rozhodnout nedá.
- **Zmírněno**: problém existuje, ale je menší, než jak ho Codex ohodnotil. Důvod je uveden.

Závažnost: **V** vysoká, **S** střední, **N** nízká.

## Shrnutí

Aplikace je v dobrém stavu a měřené operace jsou rychlé. Nejvážnější problémy jsou čtyři:

1. **Porovnání porušuje pravidlo „nikdy náhradní písmo“.** Odstavec v kartě porovnání se kreslí přes `CTFrameDraw`, který vykreslí i znaky z náhradního písma.
2. **Přepínač Aktivní pracuje jen s odfiltrovanými řezy.** Když hledáš „Bold“, přepínač aktivuje jen tučné řezy a stav ukazuje jen pro ně.
3. **Částečná aktivace vypadá jako vypnutá.** Když selže druhý soubor rodiny, první zůstane aktivní, ale přepínač ukazuje „vypnuto“.
4. **Při hledání podle znaků zmizí seznam.** Po dobu hledání (až 0,5 s) se celý seznam nahradí ukazatelem průběhu. Ztratí se pozice posunu, výběr a načtené náhledy.

## Měření (1 478 řezů, 329 rodin, macOS 27.3)

| Operace | Čas |
|---|---|
| Seznam písem aktivních v macOS | 16 ms |
| Hledání znaků, poprvé / podruhé | 445 ms / 6 ms |
| Náhled jedné karty (načtení, vzorek, chybějící znaky) | asi 0,8 ms |
| Zařazení 329 rodin do skupin (na pozadí) | 0,3 s |
| Rozpoznání jazyka textu | 1,25 ms na volání |
| Paměť | asi 170 MB |

V měření není vykreslování SwiftUI. To by šlo změřit jen v Instruments při skutečném používání.

---

## 1. Funkčnost a správnost

### Aktivace písem

| # | Záv. | Stav | Nález | Oprava |
|---|---|---|---|---|
| F1 | V | Ověřeno | **Přepínač Aktivní dostává odfiltrovanou rodinu** (`LibraryView.results`, `model.setActive(family, …)`, `model.isActive(family)`). Při hledání nebo filtru znaků se aktivují a ukazují jen viditelné řezy. | Stav i akci počítat z celé rodiny v knihovně (podle jména z `model.families`), ne z výsledku filtru. |
| F2 | V | Ověřeno | **Při chybě zůstane rodina zčásti aktivní a přepínač ukazuje vypnuto** (`FontActivation.setActive`, `isActive` vrací `isSubset`). Kontrola konfliktů navíc nevidí dva soubory téže dávky se stejným PostScript názvem. | Tři stavy: nic, část, vše. U části nabídnout „Aktivovat zbytek“ a „Deaktivovat vše“. Při chybě vrátit už provedené registrace. Konflikty kontrolovat i uvnitř dávky. |
| F3 | S | Ověřeno | **Aktivace dvou různých rodin může běžet souběžně.** Obě projdou kontrolou konfliktů dřív, než se cokoli zaregistruje. | Řadit aktivace za sebou v jednom actoru. |
| F4 | S | K ověření | Za „aktivní z Glyfontixu“ se považuje každá URL ze `CTFontManagerCopyAvailableFontURLs`. Dnes to platí, protože soubory knihovny leží v naší složce, ale nevíme, který soubor Core Text pro daný název skutečně použije. | Po změně ověřit, že název vede na náš soubor. |

### Náhledy a pokrytí znaků

| # | Záv. | Stav | Nález | Oprava |
|---|---|---|---|---|
| F5 | V | Opraveno | **Porovnání kreslí znaky z náhradního písma** (`TypeSpecimen.swift:146`, `CTFrameDraw`). Varování se ukáže až potom. | Odstavec kreslit po řádcích a bězích stejně jako `FontLine`: běhy jiného písma nahradit přeškrtnutým obdélníkem. Jeden společný kreslicí kód pro seznam i porovnání. |
| F6 | S | Zčásti opraveno (glyf .notdef a znaky bez šířky; text „Chybí“ zatím bez jazyka) | Běh v požadovaném písmu se kreslí bez kontroly glyfu 0 (`.notdef`). Obdélníky se kreslí jen pro glyfy s nenulovou šířkou, takže kombinující znaky mohou uniknout. Text „Chybí …“ se počítá zvlášť a bez jazyka, takže se může od obdélníků lišit. | Jeden průchod sazbou s jazykem, z něj odvodit obdélníky i text „Chybí“. Kontrolovat glyf 0. |
| F7 | N | Zmírněno | Pokrytí se ukládá pro soubor podle prvního řezu. Codex dal S, ale knihovna bere jen samostatné OTF/TTF. Více řezů v jednom souboru mají jen pojmenované instance proměnného písma a ty sdílejí stejnou tabulku znaků. | Až přibudou kolekce TTC/OTC (F13), ukládat pokrytí po řezech a zvýšit verzi cache. |
| F8 | S | Ověřeno | Ověření funkce OpenType porovnává jen čísla glyfů. Funkce, které mění jen polohu (kerning, umístění diakritiky), neprojdou. Ověření navíc běží bez jazyka sazby. | Porovnávat i polohy a šířky a použít stejný jazyk jako náhled. |
| F9 | S | Ověřeno | Posuvník osy zaokrouhluje na 0,01, takže úzký rozsah os se zaokrouhlí na nulu. Textové pole uloží zaokrouhlenou hodnotu i bez úpravy. | Držet plnou přesnost a zobrazovat ji podle rozsahu osy. Uložit jen upravený text. |
| F10 | N | Ověřeno | Filtr jazyka pokrývá jen latinku, ale nadpis zní obecně „Jazyk“. | Přejmenovat na „Jazyk (latinka)“, nebo doplnit další písma. |

### Import a integrita knihovny

| # | Záv. | Stav | Nález | Oprava |
|---|---|---|---|---|
| F11 | V | Ověřeno | **Poškozená složka v knihovně zablokuje opětovný import** (`FontLibrary.store`). Neplatný záznam neprojde kontrolou duplicity, ale složka cíl stále zabírá a přesun selže. | Rozlišit platný duplikát a obsazený neplatný cíl. Neplatný cíl atomicky nahradit novým. |
| F12 | S | Ověřeno | Kolekce `.ttc` a `.otc` nejde importovat. Výběr souborů je nenabízí a kontrola hlavičky odmítne `ttcf`. | Podporovat kolekce a vysvětlit, že aktivace kolekce zapne všechny řezy v ní. |
| F13 | N | Ověřeno | Prázdná složka skončí jako úspěch: fajfka, 0 přidáno, 0 duplicit. | Samostatná hláška „Nenalezeny žádné soubory písem“. |
| F14 | S | Ověřeno | Soubory přetažené z Finderu: když `loadObject` selže, nezkusí se náhradní cesta. Zrušení importu nezastaví načítání. | Zkusit záložní reprezentaci a uchovat `Progress` kvůli zrušení. |

### Stav, výběr a porovnání

| # | Záv. | Stav | Nález | Oprava |
|---|---|---|---|---|
| F15 | S | Ověřeno | **Skupiny a ruční zařazení jsou podle jména rodiny.** Rodina v knihovně a jiná rodina v macOS se stejným jménem sdílejí analýzu i ruční přeřazení. | Klíč doplnit o zdroj (knihovna/macOS). |
| F16 | S | Opraveno | Při startu se může zařazení dopočítat dřív, než se načtou ruční opravy. Po jejich načtení se naučené skupiny nepřepočítají (`LibraryModel.load`). | Načíst opravy před klasifikací, nebo po načtení zavolat `decideCategories()`. Oprava na jeden řádek. |
| F17 | S | Ověřeno | Výběr přežívá filtrování. Odznak u tažení počítá i skryté karty („+4“, ale přenese se 1). ⌘‑klik na zrušení výběru nechá kotvu na odznačené kartě, takže šipky ←→ mění řez karty, která není vybraná. | Výběr i počet u tažení odvozovat z viditelných karet. Po ⌘‑odznačení přesunout kotvu. |
| F18 | S | Ověřeno | Karty v porovnání jsou snímek. Po odebrání nebo změně písma se nesmíří s knihovnou. | Uchovávat identitu řezu a při změně knihovny je zkontrolovat a nedostupné označit. |
| F19 | S | Ověřeno | Panel os se váže na index karty v porovnání. Když se karty mezitím přeskládají, úprava může jít do jiné karty. | Vazbu řešit podle UUID karty a panel zavřít, když karta zmizí. |
| F20 | S | Ověřeno | Tlačítko Porovnat a klávesa P nepřidají stejný řez dvakrát, ale přetažení ano. | Jedno pravidlo pro všechny cesty. |
| F21 | S | Opraveno | **Tlačítko Porovnání zmizí v prázdném zdroji** (`if !currentFamilies.isEmpty { toolbar; secondaryBar }`). V prázdné knihovně se nedá otevřít porovnání s písmy z macOS. | Tlačítko porovnání nechat viditelné, když je v porovnání aspoň jedna karta. |
| F22 | N | Opraveno | Přepnutí zdroje ponechá vybranou skupinu, která v novém zdroji nemusí existovat. Seznam je pak prázdný a ve stranovém panelu chybí řádek, kterým by se filtr zrušil. | Skupinu při přepnutí zdroje zrušit, nebo si ji pamatovat pro každý zdroj zvlášť. |

### Ukládání dat a souběh

| # | Záv. | Stav | Nález | Oprava |
|---|---|---|---|---|
| F23 | S | Ověřeno | Poškozený `tags.json` nebo `categories.json` zablokuje všechny další úpravy. Chyby skupin se navíc hlásí jako „Změnu tagů nelze uložit“. | Při chybě čtení soubor zazálohovat a začít znovu. Oddělit chyby tagů a skupin. |
| F24 | S | Ověřeno | Migrace ze starého názvu Glyfontic přeskočí, když cílová složka už existuje (i prázdná). Chyba přesunu se nikde neukáže. | Slučovat obsah a chyby hlásit. |
| F25 | N | Ověřeno | Hromadné přetažení na tag nebo skupinu zapíše soubor jednou za každou rodinu. Výsledky souběžných zápisů se mohou propsat v opačném pořadí. | Dávková metoda v actoru: jeden zápis na celé přetažení. |
| F26 | N | Opraveno | Uložená velikost náhledu se nekontroluje na rozsah 24–160. | Hodnotu při čtení omezit na tento rozsah. |

### Chybějící funkce správce písem

| # | Záv. | Nález |
|---|---|---|
| F27 | S | **Nejde odebrat písmo z knihovny, exportovat ho ani zobrazit ve Finderu.** |
| F28 | S | **Hotový pohled `FamilySpecimen` (všechny řezy, osy, velké vzorky) se nikde nezobrazuje.** Kód existuje, ale z knihovny k němu nevede žádná cesta. |
| F29 | N | Obsah porovnání se po ukončení aplikace ztratí, ale text a barvy porovnání zůstanou uložené. |
| F30 | – | Už navržené: automatická aktivace, volba rozsahu aktivace (dokud běží aplikace / do restartu / trvale), pohled podle písmolijen. |

---

## 2. Výkon

| # | Záv. | Stav | Nález | Oprava |
|---|---|---|---|---|
| P1 | V | Ověřeno | **Při hledání podle znaků se seznam nahradí ukazatelem průběhu** (`advancedResult?.request != current`). Seznam zmizí na 130 ms odkladu a celé hledání (studené hledání trvá 445 ms). Ztratí se posun, fokus i načtené náhledy, které se pak načítají znovu. | Nechat poslední výsledek zobrazený s malým ukazatelem „hledám“ a nový výsledek vyměnit na místě. |
| P2 | S | Ověřeno | Filtrování (`model.families(matching:)`) a počty skupin v postranním panelu se počítají při každém vyhodnocení těla `LibraryView`. To se děje i při tažení posuvníku velikosti, změně výběru nebo změně výšky porovnání. | Výsledek filtru a počty uložit jako stav a přepočítat jen při změně vstupů. Rozdělit `LibraryView` na menší pohledy. |
| P3 | S | Ověřeno | `TextLanguage.detect` běží dvakrát při každém vyhodnocení výsledků, asi 2,5 ms. Komentář v kódu tvrdí, že běží jen při změně textu. | Uložit výsledek podle textu (`onChange`). |
| P4 | S | Ověřeno | Každý náhled sází text dvakrát: jednou kvůli „Chybí …“ a jednou ke kreslení. Při každém vyhodnocení se navíc znovu vytváří písmo v nové velikosti a obě varianty funkce OpenType. | Jedna připravená řádka (`CTLine`) na kombinaci text + písmo + velikost, z ní kreslit i počítat chybějící znaky. |
| P5 | S | Ověřeno | Úlohy `Task.detached` pro načtení písma běží dál i po zrušení (rychlé posouvání). Mezi seznamem a porovnáním se načtená písma nesdílejí. | Sdílená cache načtených písem s omezenou velikostí, která spojuje opakované požadavky na stejný řez. |
| P6 | S | Ověřeno | Odstavec v porovnání sestavuje `CTFramesetter` při každém kreslení a zvlášť ještě sází text kvůli varování. | Připravit jednou na změnu textu nebo písma. Souvisí s F5. |
| P7 | S | Opraveno | **Náhradní vzorek prochází celý rozsah U+21–U+2FFFF**, i když už má 24 znaků (`where` neukončí smyčku). To je asi 196 000 iterací na písmo bez jazykového vzorku. | `break` po 24 znacích. Oprava na jeden řádek. |
| P8 | V | Ověřeno | **Každý import znovu načte celou knihovnu**, i když nic nepřidal (jen duplicity nebo zrušení): projde všechny záznamy, seskupí a seřadí je. U 10 000 řezů to bude znát. | Vracet jen nově přidané záznamy a sloučit je. Bez změny nic nepřepočítávat. |
| P9 | S | Ověřeno | `refreshActivation()` prochází všechna písma macOS a rozlišuje symbolické odkazy na hlavním vlákně, a to při každé aktivaci okna a každé změně registrovaných písem. | Přesunout mimo hlavní vlákno a sloučit rychle po sobě jdoucí upozornění. |
| P10 | S | Ověřeno | Import zkopíruje každý soubor ještě před kontrolou duplicity a pak ho celý přečte kvůli otisku. Kopii velkého souboru nejde přerušit. | Počítat otisk během kopírování, nebo nejdřív ze zdroje. |
| P11 | V | Ověřeno | **Cache pokrytí písem macOS se smaže při každém obnovení seznamu**, i když se nic nezměnilo. Hledání se tak vrací ze 6 ms na 445 ms po každém přepnutí do aplikace. Cache nemá žádnou horní mez. | Mazat jen u řezů, které zmizely, a nastavit rozumný limit. |
| P12 | S | Ověřeno | Hledání podle znaků se spouští znovu při každé změně jména v hledání a nezohledňuje vybranou skupinu, takže prohledává víc písem, než je třeba. Přidání tagu nezmění požadavek, takže výsledek zůstane neaktuální. | Výsledky pokrytí ukládat podle dotazu a jméno, tag a skupinu aplikovat až na ně. |
| P13 | N | Ověřeno | `model.tags` se při každém čtení sestavuje a řadí. `lookup(entryID:)` spojuje dvě pole a prochází je lineárně. | Ukládat hotové hodnoty, mapu ID → řez. |
| P14 | N | Ověřeno | Seznam potíží při importu není líný (`VStack`). U tisíců chyb se celý vytvoří najednou. | `LazyVStack`. |

---

## 3. Design a UX

### Věrnost náhledu

| # | Záv. | Stav | Nález | Oprava |
|---|---|---|---|---|
| D1 | V | Opraveno | Porovnání ukazuje náhradní písmo. Stejný nález jako F5. | – |
| D2 | S | Ověřeno | **Náhled se zmenšuje, aby se vešel** (až na 55 %), a pak se ořízne. Při stejném nastavení velikosti je tak široké písmo menší než úzké a uživatel nepozná, že něco chybí. | Držet zvolenou velikost a oříznutí naznačit přechodem do ztracena, nebo nabídnout režim „přizpůsobit šířce“ jako samostatnou volbu. |
| D3 | S | Ověřeno | Odstavec v porovnání může tiše oříznout text a různá písma pak ukazují různé množství textu. | Ukázat, že text pokračuje. |
| D4 | S | Ověřeno | Po smazání textu náhledu zůstane v nabídce jazyk (např. CS), ale karty mají vlastní automatický vzorek v jiném jazyce. | Při vymazání textu vrátit jazyk na Auto, nebo místo prázdného textu vložit vzorek zvoleného jazyka. |

### Rozložení a hierarchie

| # | Záv. | Stav | Nález | Oprava |
|---|---|---|---|---|
| D5 | V | Ověřeno | **Dlouhý název tagu jako nadpis přeteče** (`fixedSize()` i v záložním rozložení na dva řádky). Řádek filtrů sdílí místo s velikostí a porovnáním a při dlouhém tagu nebo dotazu na znaky se nevejde. | Nadpis zkracovat a celý ho ukázat v nápovědě. Filtry dát do vlastního řádku, který se zalamuje. |
| D6 | S | Ověřeno | Dlouhý tag v postranním panelu přeteče šířku, protože `FlowLayout` měří s `.unspecified`. | Omezit šířku položky na šířku řádku a zkracovat. |
| D7 | S | K ověření | Lišta pod náhledem (jméno, řez, skupina, původ, 4 ovládací prvky) nemá záložní rozložení pro dlouhé názvy řezů ani pro angličtinu a češtinu („Neproporcionální“). | Přizpůsobivé rozložení na dva řádky a určit, co se zkracuje dřív. |
| D8 | S | Ověřeno | Panel vpravo (348 bodů) při nejmenší šířce okna (920) zakryje víc než polovinu hlavního sloupce. | Při malé šířce otevírat panel jako popover nebo pro něj odsunout obsah. |
| D9 | S | Ověřeno | Mez výšky porovnání počítá s pevnou rezervou 300 bodů a nezohledňuje skutečnou výšku hlavičky. | Počítat z naměřené výšky hlavičky a stavového řádku. |
| D10 | N | Ověřeno | **Mřížka se rozjíždí:** hlavička má okraj 32 bodů, karty 24 a obsah karty dalších 28, porovnání 22. Rádiusy 9–12 bodů a ikony 10–16 bodů se u podobných prvků liší. | Zavést jednu vodicí linku hlavního sloupce a malou sadu hodnot pro mezery, rádiusy a ikony. To je hlavní krok ke švýcarské mřížce. |
| D11 | N | Zmírněno | Počty mají podle Codexu příliš velké písmo (22 a 28 bodů) proti malým popiskům sekcí (10 bodů). Velikost počtů jsi ale nastavoval záměrně, takže to beru jen jako podnět: popisky sekcí 10 bodů jsou na hranici čitelnosti. | Popisky sekcí zvětšit na 11 bodů. |

### Výběr, tažení a macOS

| # | Záv. | Stav | Nález | Oprava |
|---|---|---|---|---|
| D12 | S | Ověřeno | Kotva klávesnice po ⌘‑odznačení. Stejný nález jako F17. | – |
| D13 | S | Ověřeno | Při přetažení na kartu v porovnání se zvýrazní celý okraj, ale karta se vloží před ni. Přetažení na tag nedá žádné potvrzení, kolik rodin se změnilo. Prázdné skupiny ve stranovém panelu chybí, takže na ně nejde nic přetáhnout. | Ukazovat značku místa vložení. Krátké potvrzení „Přidáno 3 rodinám“. Během tažení zobrazit všechny skupiny. |
| D14 | S | Zčásti opraveno (text nápovědy; zapnutý stav tlačítka zbývá) | **Tlačítko Porovnání nemá viditelný zapnutý stav.** Nápověda u prázdného porovnání mluví o tlačítku „Připnout“, které neexistuje (na kartě je ikona Porovnat). | Zapnutý stav vyznačit výplní. Opravit text nápovědy. |
| D15 | S | Ověřeno | Hledání, porovnání ani akce s výběrem nejsou v nabídce aplikace. Chybí ⌘F. Klávesy N a P nikde nejsou uvedené. | Nabídka Zobrazení (Porovnání, velikost náhledu), ⌘F pro hledání, zkratky uvést v nápovědě. |
| D16 | N | K ověření | Skrytý titulek okna: každá část si sama přidává horní odsazení (54, 40 a 38 bodů). | Zkontrolovat semafor okna, celou obrazovku a tažení okna. |

### Přístupnost a tmavý režim

| # | Záv. | Stav | Nález | Oprava |
|---|---|---|---|---|
| D17 | S | Opraveno | **Ikona úspěchu importu ve světlém režimu není vidět.** Má barvu `ink` (uhel) na uhlovém pozadí stavového řádku. | Ikonu vybarvit lnem (úspěch) nebo slunečnicí (varování). |
| D18 | S | Ověřeno | Seznam vypíná efekt fokusu (`focusEffectDisabled`) a nic ho nenahrazuje, takže uživatel klávesnice neví, kde je fokus. | Vlastní indikátor fokusu na kartě. Přidat ⇧↑/⇧↓ pro rozšíření výběru. |
| D19 | S | K ověření | Karta se vybírá gestem klepnutí. VoiceOver pro výběr nemá pojmenovanou akci. | `accessibilityAction(named: "Vybrat")`. |
| D20 | S | Ověřeno | Otevřený panel nepřebírá fokus a po zavření ho nevrací. Escape obsluhuje okno i panel současně. | Předat fokus do panelu a po zavření ho vrátit. |
| D21 | S | Ověřeno | Omezení pohybu (Reduce Motion) se respektuje jen u ikony kontrastu. Nerespektují ho animace negativu karty, vysunutí panelu a porovnání, posun šipkami ani zvětšení cíle přetažení. | Kontrolovat `accessibilityReduceMotion` u každé animace. |
| D22 | S | Ověřeno | Posuvník osy (19 bodů) a úchyt porovnání (18 bodů) jsou pod vlastní minimální velikostí cíle 24 bodů a nejde je ovládat klávesnicí. | Pro osy použít nativní `Slider`, úchyt zvětšit a umožnit na něj fokus. |
| D23 | S | Opraveno | V tmavém režimu má negativní karta druhotný text s průhledností pro tmavé pozadí, ale na světlé ploše. Kontrast může být pod 4,5 : 1. | Průhlednost odvozovat od barvy plochy karty. |
| D24 | N | Ověřeno | Vybraný tag se liší jen barvou výplně. Předvolby funkcí OpenType nemají vlastnost „vybráno“ pro VoiceOver. | Přidat fajfku nebo jiný tvar a vlastnost `.isSelected`. |
| D25 | N | Ověřeno | VoiceOver přečte „0 rodin“, dokud se písma macOS nenačtou (na obrazovce je pomlčka). Ukazatele načítání nemají popisek. | Přidat popisek „Načítám“. |
| D26 | N | Ověřeno | Výchozí vzhled aplikace je Světlý, ne Podle macOS. | Záměr? Pokud ne, nastavit `.system`. |

### Lokalizace a vstupy

| # | Záv. | Stav | Nález | Oprava |
|---|---|---|---|---|
| D27 | S | Ověřeno | Neplatný hex v paletě nebo neplatná hodnota osy se tiše vrátí na předchozí hodnotu. Osa parsuje čárku nahrazením, ne podle národního prostředí. | Nechat chybný text v poli s chybovou hláškou. Parsovat přes `NumberFormatter`. |
| D28 | N | Ověřeno | Některé popisky pro VoiceOver se skládají mimo katalog překladů („\(title), \(count)“, „\(size) pt“). | Celé věty dát do katalogu. |
| – | – | Ověřeno | Codex označil tvary množného čísla jako „k ověření“, protože neviděl katalog. Katalog je má (cs: one/few/many/other, en: one/other), takže tenhle nález odpadá. | – |

---

## Doporučené pořadí

1. **Rychlé opravy** (každá na jeden až tři řádky): F16 opravy po startu, P7 `break` ve vzorku, D17 ikona ve stavovém řádku, D14 text nápovědy porovnání, F21 tlačítko porovnání v prázdném zdroji, F22 a F26.
2. **Pravidlo „nikdy náhradní písmo“ všude:** F5/D1, F6 a P4/P6. Jeden společný kreslicí kód pro řádek i odstavec.
3. **Aktivace:** F1–F3. Celá rodina, tři stavy, aktivace za sebou. Hodí se udělat spolu s novým rozsahem aktivace a automatickou aktivací.
4. **Plynulost seznamu:** P1, P2, P3, P11 a P8.
5. **Správa knihovny:** F27 odebrat, exportovat a zobrazit ve Finderu, F28 detail rodiny, F11 a F12.
6. **Přístupnost a mřížka:** D10, D18, D20–D22 a D5–D8.
