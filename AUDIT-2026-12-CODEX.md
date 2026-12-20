# Glyfontix — nezávislý audit aplikace

**Datum:** 20. prosince 2026  
**Revize:** `07b1c87`  
**Rozsah:** 24 souborů Swift, 10 388 řádků zdrojového kódu, projekt Xcode, lokalizační katalogy, dokumentace a dostupné testovací nástroje.

## 1. Celkové hodnocení

Glyfontix má promyšlenou vizuální identitu, dobře zvládnutou práci s Core Textem a na svou velikost mimořádně širokou funkcionalitu. Největší rezervy před vydáním verze 1.0 vidím ve spolehlivosti aktivace, správě odvozeného stavu, ochraně uživatelských dat a ovládání klávesnicí.

**Nejdůležitější nové nálezy**

- Po zrušení importu může aplikace přesto aktivovat písma.
- Obnova po pádu může ztratit evidenci dočasně aktivovaných písem.
- Poškozená chytrá sada může způsobit aktivaci výrazně většího množství písem, než uživatel zamýšlel.
- Párování a podobná písma mohou pracovat se zastaralými profily i po změně knihovny.
- Několik asynchronních pohledů může zobrazit výsledek předchozího požadavku pod názvem aktuálně vybraného písma.
- Objevit odesílá Googlu část vlastního textu náhledu bez dostatečného vysvětlení v souhlasu.

### Orientační hodnocení

| Oblast | Hodnocení | Hlavní rezerva |
|---|---:|---|
| Vizuální identita | 8/10 | Konzistence detailů |
| Typografie a rozložení | 7/10 | Příliš mnoho velikostí a pevných rozměrů |
| UX a macOS integrace | 7/10 | Nabídky, návrat zpět, práce s výběrem |
| Přístupnost | 6/10 | Fokus, klávesnice, systémové preference |
| Lokalizace | 8,5/10 | Skládání textů a několik výjimek |
| Architektura SwiftUI | 6,5/10 | Rozsah pohledů a odvozený stav |
| Správnost a spolehlivost | 6/10 | Aktivace, invalidace dat, souběh |
| Testovatelnost | 4/10 | Chybějící automatizované regresní testy |

Hodnocení je odborný odhad ze zdrojového kódu.

### Metodika a omezení

Přečetl jsem `AUDIT.md`, `DESIGN-AUDIT.md`, `FEATURES.md`, `PLAN.md` a `LOCALIZATION.md`. Nálezy jsem porovnával s aktuální implementací, včetně míst, kde si dokumentace odporuje.

Audit proběhl **výhradně pro čtení**. Nezměnil jsem žádné soubory. Vzhledem k tomuto omezení jsem nespouštěl sestavení, aplikaci, Instruments ani testy měnící registraci písem. Vizuální audit vychází z implementace a nezávislého přepočtu barev. Chování skutečného VoiceOveru, materiálů nad různými pozadími a rozložení běžící aplikace vyžaduje samostatné ověření.

Všechny odkazy na soubory Swift jsou relativní ke složce `Glyfontix/`.

**Závažnost**

- 🔴 **Kritická** — zásadní ztráta dat nebo bezpečnostní problém. Takový nález jsem nepotvrdil.
- 🟠 **Vysoká** — nesprávná operace, významné porušení očekávání či ohrožení důvěry uživatele.
- 🟡 **Střední** — opakovatelný problém používané funkce, přístupnosti nebo výkonu.
- 🔵 **Nízká** — menší nekonzistence, drobná chyba nebo technický dluh.

Označení **already known** znamená, že problém popisuje některý z předchozích auditů a nadále je v kódu přítomen. Uvedené opravy jsou návrhy.

---

# 2. Kontrola předchozích auditů

## Co už vypadá opravené

Řada nejzávažnějších položek původního auditu už neodpovídá aktuálnímu zdrojovému kódu.

| Původní nález | Současný stav | Důkaz |
|---|---|---|
| F1 — aktivace odfiltrované rodiny | ✅ Opraveno | `LibraryModel.swift:390–395, 505–508` používá celou rodinu přes `familiesByName`. |
| F2 — chybějící částečný stav | ✅ Stav opraven | `FontLibrary.swift:431–439`, `LibraryTheme.swift:614–618`. |
| F2 — vrácení neúspěšné aktivace | 🟡 Částečně | `FontLibrary.swift:348–358` provádí rollback, ale ignoruje jeho chyby. |
| F3 — souběžné aktivace | ✅ Opraveno | `FontLibrary.swift:321–332` serializuje dávky zámkem. |
| Obnova po odhlášení z DESIGN-AUDIT | ✅ Opraveno | `LibraryModel.swift:105–119, 398–404` blokuje předčasné přepsání seznamu. |
| A1 — velikost a popisek blesku | ✅ Opraveno | `LibraryTheme.swift:542–585, 623–627`, plocha 28 × 28 pt a dynamický popisek. |
| A3 — nevybraný tab jednořezové rodiny | ✅ Opraveno | `LibraryFilters.swift:184–193` váže výběr na skutečně zobrazený tab. |
| F5/D1 — náhradní písmo v porovnání | ✅ Opraveno | `TypeSpecimen.swift:155–175`, společný `StrictText`. |
| F6 — glyf 0 a značky bez šířky | 🟡 Převážně | `FontPreview.swift:165–196`, `FontSearch.swift:228–237`. Jazyk varování stále chybí. |
| F16 — přepočet klasifikace po načtení oprav | ✅ Opraveno | `LibraryModel.swift:111–116`. |
| F19 — osy vázané na index porovnání | ✅ Opraveno | `LibraryView.swift:219–221, 462–468` používá UUID. |
| F21/F22 — prázdný zdroj a změna skupiny | ✅ Opraveno | `LibraryView.swift:449–456, 609–615`. |
| F28 — nedostupný vzorník | ✅ Opraveno | `LibraryFilters.swift:293–300`, `LibraryView.swift:883–890, 997–1000`. |
| P7 — průchod celým Unicode rozsahem | ✅ Opraveno | `SampleText.swift:111–116`. |
| D7 — dlouhá lišta metadat | 🟡 Zlepšeno | `LibraryFilters.swift:279–289, 331–347` nabízí kompaktní variantu. |
| D15 — nedostupné zkratky N, P | 🟡 Zlepšeno | `LibraryView.swift:814–815`, `LibraryFilters.swift:362–369` obsahují nápovědy. |
| D17 — neviditelná ikona importu | ✅ Opraveno | `LibraryView.swift:1338–1341`. |
| D21 — animace jednotlivých karet | 🟡 Zlepšeno | `LibraryFilters.swift:208, 240–242, 404–443`. |
| D23/A12 — negativní karta | 🟡 Zlepšeno | `LibraryFilters.swift:169–174, 240` mění také prostředí potomků. |
| D25/A11 — VoiceOver čte nula rodin | ✅ Opraveno | `LibraryView.swift:1407–1409` vypustí neznámý počet. |
| D27 — neplatná barva | 🟡 Zlepšeno | `ComparisonShelf.swift:240–248` ukazuje chybu během zadávání. |

Dokumentace potřebuje aktualizovat zejména `PLAN.md:138`, kde se stále tvrdí, že vzorník nemá vstup.

---

# 3. Správnost, import a aktivace

## F01 — Zrušený import může pokračovat aktivací

🟠 **Vysoká · nový nález**

`LibraryModel.swift:622–635, 665–667, 688–714`  
`FontLibrary.swift:152–179`

`importAndActivate` nejprve získá PostScript názvy všech vstupních písem. Po dokončení importu pokračuje následovně.

```swift
await finishImport(urls, unreadableDrops: 0)
guard activate else { return }
```

Nekontroluje zrušení úlohy, `ImportReport.cancelled` ani úspěšnost importu.

Následně hledá názvy v celé knihovně. Aktivovat tak může i dříve importovanou verzi písma, jehož nový import uživatel právě zastavil nebo který se nepodařil.

**Dopad:** Uživatel klikne na Zastavit, ale stav písem v macOS se přesto změní. U trvalé aktivace změna přežije restart.

**Oprava:** Vrátit z importu strukturovaný výsledek s přesnými identifikátory úspěšně importovaných a ověřených duplicitních souborů. Před aktivací kontrolovat zrušení a aktivovat pouze soubory z tohoto výsledku.

---

## F02 — Obnova po pádu ztrácí vlastnictví dočasných aktivací

🟠 **Vysoká · nový nález**

`LibraryModel.swift:414–437`  
`FontLibrary.swift:335–338, 388–403, 442–457`

Rozsah „Dokud běží Glyfontix“ se realizuje registrací `.session` a ručním odregistrováním při ukončení.

Při startu však aplikace rovnou odstraní uloženou evidenci.

```swift
defaults.removeObject(forKey: FontActivation.whileRunningKey)
```

Pokud aplikace předtím spadla, písmo může být stále registrované. Opětovná aktivace jej přeskočí, protože už je aktivní. Při dalším řádném ukončení už nebude na seznamu souborů k uvolnění.

Apple potvrzuje, že rozsah [CTFontManagerScope.session](https://developer.apple.com/documentation/coretext/ctfontmanagerscope/session) trvá po dobu uživatelského přihlášení.

**Dopad:** Dočasně aktivovaná písma mohou zůstat dostupná ostatním aplikacím i po následném ukončení Glyfontixu.

**Oprava:** Při startu starou evidenci nejprve porovnat s registrovanými soubory a knihovnou. Zachovat stále platné dočasné registrace, případně je řízeně uvolnit. Evidenci mazat až po úspěšném vypořádání.

---

## F03 — Dávková aktivace stále není spolehlivě atomická

🟠 **Vysoká · already known, F2 · částečně opraveno**

`FontLibrary.swift:334–358, 368–385`

Kontrola konfliktů porovnává připravované soubory pouze s názvy dostupnými před začátkem dávky. Dva nové soubory se stejným PostScript názvem tak mohou projít předběžnou kontrolou současně.

Při chybě registrace se navíc případná chyba návratu ignoruje.

```swift
for file in registered { try? unregister(file) }
```

Deaktivace má přitom na řádcích 368–385 podstatně lepší implementaci, která chyby obnovy sbírá a hlásí.

**Dopad:** Aplikace může oznámit neúspěšnou aktivaci a ponechat některá písma registrovaná. Uživatel nemá informaci, která konkrétně.

**Oprava:** Před registrací vytvořit mapu PostScript názvů na URL celé připravované dávky. Pro aktivaci doplnit stejnou úroveň zpracování rollbacku, jakou již má deaktivace.

---

## F04 — Obnova jednoho konfliktního písma může zmařit obnovu celé knihovny

🟠 **Vysoká · nový nález**

`LibraryModel.swift:117–119, 398–405, 414–424`  
`FontLibrary.swift:334–358`

Zapamatovaná písma se obnovují jedním voláním dávkové aktivace. Pokud je byť jen jeden soubor v konfliktu, může být odmítnuta celá dávka.

Po neúspěchu se povolí zápis aktuálního stavu a zavolá se `refreshActivation()`.

**Dopad:** Jedna konfliktní verze může zabránit obnovení desítek jinak platných písem. Původní seznam se poté přepíše aktuálním, potenciálně prázdným stavem.

**Oprava:** Obnovovat po rodinách, evidovat neúspěšné položky odděleně a nabídnout opakování. Přání uživatele obnovit písmo ukládat odděleně od okamžitého stavu registru.

---

## F05 — Poškozená chytrá sada může rozšířit hromadnou aktivaci

🟠 **Vysoká · nový nález**

`SmartSets.swift:67–86, 95–108`  
`LibraryView.swift:360–363, 412–430`

Dekodér potlačuje chyby jednotlivých polí pomocí `try?`. Při chybě se například seznam kategorií může změnit na `nil`, dotaz na prázdný řetězec a `system` na `false`.

Sada, která původně obsahovala jediný filtr, tak může po neúspěšném dekódování odpovídat celé knihovně. Následně získá ovládání pro hromadnou aktivaci.

Záloha `.unreadable` tuto situaci nemusí zachytit, protože samotný objekt byl úspěšně dekódován.

**Dopad:** Uživatel klikne na blesk známé sady a aktivuje podstatně více písem, než očekával.

**Oprava:** Rozlišovat chybějící volitelné pole a pole přítomné v neplatném formátu. Neúplně obnovené sady označit, zálohovat a zakázat jejich hromadné operace až do opravy.

---

## F06 — Poškozený obsah knihovny se může tvářit jako platná duplicita

🟠 **Vysoká · rozšíření already known, F11**

`FontLibrary.swift:220–255`

Původní audit správně identifikoval problém s obsazenou nečitelnou cílovou složkou. Aktuální implementace navíc za platný záznam považuje soubor s čitelnými metadaty a čitelnou cestou k písmu.

Nekontroluje, zda obsah uloženého písma stále odpovídá otisku adresáře nebo zda jej lze otevřít jako font.

**Dopad:** Poškozený, ale čitelný soubor může zabránit opravě opětovným importem originálu. Import oznámí duplicitu.

**Oprava:** Při kolizi cíle ověřit integritu uloženého písma. Neplatný objekt přesunout do karantény a bezpečně nahradit ověřeným importem. Úplnou kontrolu knihovny nabídnout v Údržbě.

---

## F07 — Automatická aktivace má jiný rozsah, než slibuje Nastavení

🟡 **Střední · nový nález**

`SettingsView.swift:431–453`  
`FontLibrary.swift:535–554`  
`Resources/Localizable.xcstrings:1604`

Nastavení říká, že automatická aktivace platí do odhlášení. Implementace používá `ActivationScope.current`, tedy i trvalou aktivaci nebo aktivaci po dobu běhu aplikace.

**Dopad:** Uživatel může neúmyslně trvale aktivovat písma pouhým otevřením dokumentu v jiné aplikaci.

**Oprava:** Aktualizovat české i anglické vysvětlení podle skutečně zvoleného rozsahu. U trvalé automatické aktivace výslovně upozornit na její trvání.

---

## F08 — Automatická aktivace může být zapnutá pouze v uživatelském rozhraní

🟡 **Střední · nový nález**

`FontLibrary.swift:497, 516–533`  
`LibraryModel.swift:448–452`  
`SettingsView.swift:441–454, 525–526`

Registrace obsluhy požadavků může skončit předčasným `return`, pokud není dostupný symbol nebo se nepodaří vytvořit příslušný zdroj událostí.

Preference je ale tou dobou již uložena jako zapnutá. Existující `isRunning` se v nastavení nepoužívá.

**Dopad:** Při selhání této integrace uživatel vidí zapnutou funkci, která nic nedělá. Konkrétní četnost selhání vyžaduje ověření na podporovaných verzích macOS.

**Oprava:** Vrátit z `setEnabled` výsledek, oddělit požadovaný a skutečný stav a zobrazit případnou nedostupnost funkce.

---

# 4. Objevit, síťová komunikace a soukromí

## S01 — Souhlas nevysvětluje odesílání uživatelského textu

🟠 **Vysoká · nový nález v auditu, evidováno v PLAN.md:54**

`DiscoverView.swift:9–11, 197–205, 230–244`  
`GoogleFonts.swift:288–303`  
`SettingsView.swift:262–265`

Objevit sdílí `PreviewText` s knihovnou. Při generování náhledu z něj vytvoří posloupnost až 200 různých neprázdných znaků v pořadí jejich prvního výskytu a odešle je Googlu v parametru `text=`.

Souhlas zmiňuje IP adresu, ale tuto skutečnost neuvádí.

U krátkého textu bez opakujících se znaků může odeslaná posloupnost zachovat téměř celý jeho obsah. Text přitom mohl uživatel zadat už v lokální knihovně.

**Dopad:** Potenciální předání části neveřejného názvu projektu, klientského textu nebo jiného citlivého obsahu externí službě.

**Oprava:**

1. Použít pro Objevit samostatný výchozí text.
2. Přenos vlastního textu podmínit samostatnou srozumitelnou volbou.
3. Popsat přenos přímo v souhlasu i Nastavení.
4. Pokud API umožňuje, před odesláním znaky seřadit a odstranit informaci o jejich původním pořadí.

---

## S02 — Kontrola cílového serveru je příliš volná

🟡 **Střední · nový nález**

`GoogleFonts.swift:86–114, 245–268, 316–320`

Kontrola používá `host()?.hasSuffix("gstatic.com")`. Taková podmínka neověřuje přesnou hranici domény. Současně není v aplikaci vidět konzistentní kontrola schématu, cíle přesměrování nebo maximální velikosti odpovědi.

Neprokázal jsem zneužití ani kompromitaci služby. Jde o nedostatečnou obranu při zpracování externích dat.

**Dopad:** Při nečekané odpovědi služby může aplikace přijmout obsah z jiného místa nebo načíst nepřiměřeně velké množství dat do paměti.

**Oprava:** Centralizovat ověření HTTPS a konkrétních povolených domén včetně hranice subdomény. Kontrolovat přesměrování, velikost stažených dat a počet souborů. Pro práci s přesměrováním použít příslušný [URLSessionTaskDelegate](https://developer.apple.com/documentation/foundation/urlsessiontaskdelegate/urlsession(_:task:willperformhttpredirection:newrequest:completionhandler:)).

---

## S03 — Zastaralý náhled může být vydáván za aktuální

🟠 **Vysoká · already known, A9**

`DiscoverView.swift:312–332`  
`GoogleFonts.swift:288–313`

Při změně textu se nastaví `failed = false`, ale předchozí `descriptor` zůstává. Úspěšný výsledek se uloží bez závěrečné kontroly `Task.isCancelled`.

Stažené písmo je přitom podmnožinou znaků konkrétního textu.

**Dopad:** Nový text se může vykreslovat starou podmnožinou písma. Aplikace pak může chybně tvrdit, že písmo nepodporuje například české znaky. Při neúspěšném načtení může být chyba zcela skryta.

**Oprava:** Udržovat stav `loading / ready(key, descriptor) / failed(key)` a kreslit jen výsledek odpovídající aktuálnímu klíči. Před publikováním výsledku kontrolovat zrušení úlohy. Změny textu krátce slučovat.

---

## S04 — Stav „V knihovně“ závisí na historii navigace

🟡 **Střední · rozšíření already known, A9**

`DiscoverView.swift:40–50, 184–207, 300–307, 364–381`  
`LibraryView.swift:192–201`

Objevit spojuje rodiny knihovny a systémových písem do jednoho množinového příznaku `owned`. Systémová písma se však při vstupu do Objevit samostatně nenačtou.

**Dopad:** Stejná rodina může být po čistém startu nabízena ke stažení a po návštěvě zdroje Aktivní v macOS označena jako „V knihovně“. Systémová přítomnost současně blokuje přidání vlastní kopie.

**Oprava:** Používat jeden konzistentní stav `.absent`, `.system`, `.library`, `.both` a aktualizovat systémový seznam i při vstupu do Objevit.

---

## S05 — Obnovení katalogu může selhat bez jakékoliv zpětné vazby

🟡 **Střední · already known, A9**

`GoogleFonts.swift:150–175`  
`DiscoverView.swift:147–155`

Pokud už katalog existuje, neúspěšná aktualizace se v bloku `catch` ignoruje.

**Dopad:** Uživatel nepozná rozdíl mezi aktuálním katalogem a neúspěšným ručním obnovením.

**Oprava:** Zachovat poslední dostupná data a doplnit stav „Obnovení se nezdařilo“ s datem posledního úspěchu a možností opakování.

---

# 5. Vyhledávání, chytré sady a párování

## P01 — Profily písem se během běhu aplikace neinvalidují

🟠 **Vysoká · nový nález**

`LibraryModel.swift:202–256, 265–274, 519–527, 717–732`  
`FontPairing.swift:499–519`

`preparePairing()` považuje existující profil rodiny za aktuální pouze na základě přítomnosti jejího názvu v `pairProfiles`.

```swift
let pending = pairingFamilies.filter { pairProfiles[$0.name] == nil }
```

Ověření otisku souborů se provede až pro takto vybrané rodiny. Existující paměťové profily se při změně knihovny neodstraní ani neaktualizují.

**Dopad:**

- Nově importovaný Bold nebo Italic nemusí ovlivnit návrhy párování.
- Po deaktivaci systémového písma může zůstat mezi kandidáty.
- Filtr tvaru a podobná písma mohou používat staré metriky.
- Profil může obsahovat ID řezu, který již není dostupný.

**Oprava:** Při každé změně zdroje porovnat identitu a otisk rodin s aktuální paměťovou cache. Změněné přepočítat a odstraněné vyřadit. Výsledkům měření přidat revizi vstupních dat.

---

## P02 — Kolize stejně pojmenovaných rodin napříč zdroji

🟡 **Střední · already known, F15**

`LibraryModel.swift:73–82, 171–196, 207–215`

Klasifikace, ruční opravy, písmolijny a profily jsou založené na názvu rodiny.

**Dopad:** Dvě různé verze stejnojmenné rodiny mohou sdílet cizí klasifikaci, písmolijnu či naměřené vlastnosti. O pořadí zpracování může záviset, která informace zvítězí.

**Oprava:** Zavést stabilní identitu rodiny zahrnující zdroj a identifikátory souborů. Sdílení ručních kategorií mezi verzemi případně zavést jako explicitní produktové rozhodnutí.

---

## P03 — Párování neověřuje skutečné pokrytí ukázky

🟠 **Vysoká · nový nález**

`FontPairing.swift:66–76, 101–106, 208–214, 232–240`  
`PairingStudio.swift:591–605, 617–626, 641–644`  
`PLAN.md:105`

Algoritmus odstraňuje interpunkci z ověřovaného textu. Pokrytí navíc pochází z jednoho reprezentativního řezu rodiny, přestože ukázka používá také tučný řez a kurzívu.

**Dopad:** Aplikace doporučí dvojici, která nezvládne skutečný text. Typickým příkladem jsou chybějící uvozovky, pomlčky nebo diakritika v některém z řezů.

To přímo odporuje záměru popsanému v plánu.

**Oprava:** Zachovat rychlé předběžné filtrování podle profilu. U nejlepších kandidátů ověřit úplný text včetně interpunkce nad skutečnými řezy pomocí stejného mechanismu jako v náhledech.

---

## P04 — Rodina obsahující pouze kurzívu může vytvořit prázdnou ukázku

🟡 **Střední · nový nález**

`FontPairing.swift:15–19, 67–72`  
`PairingStudio.swift:233–249, 597–605`

Výběr reprezentativního řezu `regular` má záložní cestu pro rodinu bez stojatého řezu. Výběr `face(for:)` ji nemá.

U rodiny obsahující pouze kurzívu proto může být vytvořen profil, ale nelze sestavit `PairFaces`.

**Dopad:** Doporučení nebo ručně vybraná dvojice může skončit prázdnou plochou `Color.clear`.

**Oprava:** Definovat jednotné pravidlo pro rodiny bez stojatého řezu, případně je z automatických návrhů vyřadit. U ručně vybrané dvojice zobrazit dostupný řez nebo vysvětlení.

---

## P05 — Když automatika nenajde dvojici, zmizí možnost vytvořit vlastní

🟡 **Střední · nový nález**

`PairingStudio.swift:97–114, 353–370`

Při prázdných návrzích, žádné vlastní dvojici a prázdném seznamu uložených párů se zobrazí pouze placeholder.

Tlačítko **Vlastní** leží uvnitř sloupce návrhů, který se v tomto stavu vůbec nevytvoří.

**Dopad:** Právě v okamžiku, kdy automatické doporučení selže, se uživatel nedostane k ruční alternativě.

**Oprava:** Tlačítko „Vybrat vlastní dvojici“ umístit také do prázdného stavu nebo ponechat pravý sloupec dostupný vždy.

---

## P06 — Podobná písma ignorují viditelné filtry

🟡 **Střední · nový nález**

`LibraryView.swift:211–226, 565–571, 859–879, 914–924, 1031–1038`

Režim podobných písem používá vlastní seznam výsledků. Změna skupiny či názvu jej ukončí, změna jazyka, požadovaných znaků, OpenType nebo tvaru však nikoliv.

**Dopad:** Uživatel může mít v hlavičce aktivní filtr češtiny nebo konkrétního znaku a současně vidět podobná písma, která filtr nesplňují.

**Oprava:** Aplikovat všechny aktivní filtry na kandidáty před seřazením podobnosti. Alternativně při vstupu do režimu filtry výslovně pozastavit a srozumitelně to zobrazit.

---

## P07 — Pokročilé hledání má zastaralé výsledky po změně tagů

🟡 **Střední · already known, P12**

`LibraryView.swift:6–12, 109–113, 202–210`  
`LibraryModel.swift:375–385`

Požadavek vyhledávání obsahuje název tagu, ale neobsahuje revizi jeho přiřazení.

**Dopad:** Nově přiřazená rodina nemusí při aktivním znakovém filtru vstoupit do výsledků, dokud uživatel nezmění jiný filtr.

**Oprava:** Oddělit výsledek výpočtu pokrytí od jména, tagů a skupin. Výpočet pokrytí cachovat samostatně a ostatní podmínky aplikovat na aktuální data.

---

## P08 — Filtr OpenType nepozná některé funkční změny

🟡 **Střední · already known, F8**

`FontSearch.swift:136–142, 252–271`

Ověření porovnává sekvence ID glyfů. Změny pozic nebo vzdáleností glyfů se do výsledku nepromítnou.

**Dopad:** Platná funkce pracující pouze s polohou znaků může být vyhodnocena jako nefunkční.

**Oprava:** Porovnávat strukturovaný výsledek sazby obsahující glyfy, pozice a šířky. Nastavit stejné jazykové atributy jako v náhledu.

---

# 6. Vizuální design

## 6.1 Barevný systém a kontrast

Základ palety je kvalitní. Lněná plocha, tmavý uhlový text, korálový akcent a slunečnicový výběr tvoří dobře rozpoznatelnou identitu.

Znovu jsem přepočítal kontrast z hodnot v `LibraryTheme.swift:13–49` podle relativního jasu sRGB.

Pro běžný text používám referenční hranici 4,5 : 1 a pro důležité netextové prvky 3 : 1 podle [WCAG 2.2 — kontrast textu](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html) a [kontrast netextových prvků](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html).

| Barevná role | Světlá plocha | Světlá karta | Světlý panel | Tmavá plocha | Tmavá karta | Tmavý panel |
|---|---:|---:|---:|---:|---:|---:|
| Hlavní text | 13,03 | 14,26 | 10,91 | 13,03 | 10,37 | 11,47 |
| Sekundární text | 4,99 | 5,20 | 4,58 | 5,61 | 4,84 | 5,18 |
| Korálový akcent | **4,20** | 4,60 | **3,52** | 5,73 | 4,56 | 5,05 |
| Text s 45% krytím | **2,63** | **2,68** | **2,52** | **3,80** | **3,42** | **3,60** |

Jde o nominální hodnoty na neprůhledných plochách. Skutečné materiály mohou výsledky ovlivnit.

### V01 — Označení variabilního písma má nedostatečný kontrast

🟡 **Střední · nový nález**

`LibraryFilters.swift:499–513`

Tlačítko „variable“ používá 10,5pt text s krytím 45 %. Na běžné světlé kartě vychází kontrast přibližně **2,68 : 1**, na tmavé **3,42 : 1**.

Po najetí myší se čitelnost zlepší, ale uživatel musí ovládací prvek nejprve najít.

**Dopad:** Snadno přehlédnutelná funkce variabilních os, zvlášť pro uživatele se slabším zrakem.

**Oprava:** Použít sekundární text karty, zvětšit velikost alespoň na 11 pt a ponechat jemnost prostřednictvím rámečku a typografické váhy.

### V02 — Jeden korálový token má příliš mnoho rolí

🟡 **Střední · already known, DESIGN-AUDIT B**

`LibraryTheme.swift:39–49`  
`SettingsView.swift:121–123, 195–209`  
`FontPreview.swift:40–43`

Korál slouží současně jako výplň, text, ikona a indikátor. Na světlé ploše a panelu není pro malý text dostatečný. Nastavení navíc pevně vyžaduje světlou variantu `.tint(LibraryTheme.accent(.light))` i v tmavém režimu.

Chybový text náhledu stále používá pevné krytí 55 %, což na světlé kartě vychází přibližně na 3,53 : 1.

**Dopad:** Nekonzistentní čitelnost odkazů, chyb a drobných ovládacích prvků.

**Oprava:** Oddělit tokeny `accentText`, `accentFill`, `accentIndicator` a `errorText`. Nastavení musí používat aktuální barevné prostředí.

### V03 — Značka výběru negativní karty může mít nízký kontrast

🟡 **Střední · nový nález**

`LibraryFilters.swift:169–174, 232–240`

Barva výběrového rámečku se odvozuje od schématu nadřazeného okna, přestože negativní karta převrací vlastní povrch.

V tmavém režimu se tak na světlém negativním pozadí může objevit světlý korál s kontrastem přibližně **2,27 : 1** vůči vnitřní ploše.

**Dopad:** Výběr negativní karty může být obtížně rozpoznatelný. Celkový vzhled rámečku je potřeba ověřit i vůči vnějšímu pozadí.

**Oprava:** Pro výběrový rámeček používat samostatný token závislý na skutečné ploše karty. Při zvýšeném kontrastu přidat druhou kontrastní linku.

---

## 6.2 Typografie, rozestupy a geometrie

### V04 — Typografická stupnice se dál rozrůstá

🟡 **Střední · already known, DESIGN-AUDIT B**

`LibraryTheme.swift:51–73, 165–172`  
`LibraryFilters.swift:260, 294–295, 314–315, 501–505`  
`TypeSpecimen.swift:28–43`

V aktuálním kódu jsem napočítal **126 explicitních číselných použití `.system(size:)` a `.heading(size:)`**, celkem v 17 různých velikostech.

| Velikost | Výskytů |
|---|---:|
| 10 | 4 |
| 10,5 | 5 |
| 11 | 9 |
| 11,5 | 32 |
| 12 | 25 |
| 12,5 | 9 |
| 13 | 13 |
| 14–15 | 7 |
| 17–24 | 16 |
| 32–44 | 6 |

Samotných 11,5–12,5 pt tvoří 66 výskytů.

**Dopad:** Drobné rozdíly komplikují rozpoznání hierarchie a prodražují změny čitelnosti celého rozhraní.

**Oprava:** Zavést významové typografické tokeny.

| Role | Doporučená velikost |
|---|---:|
| Sekční popisek | 11 pt |
| Metadata | 12 pt |
| Ovládací prvek | 12–13 pt |
| Název rodiny | 13 pt semibold |
| Nadpis karty | 15 pt |
| Nadpis panelu | 20 pt |
| Počty | 22 pt |
| Nadpis pracoviště | 32 pt |

Vzorky písem a technické ukázky mají vlastní stupnici.

### V05 — Nejednotná mřížka, rádiusy a ikony

🔵 **Nízká · already known, D10**

`LibraryTheme.swift:8–11, 88–99, 167`  
`LibraryView.swift:623–628, 984–985, 1275–1282`  
`FoundryBrowser.swift:124–130, 145–153`  
`ComparisonShelf.swift:34, 59, 134–137`  
`TypeSpecimen.swift:75`

| Část | Odsazení |
|---|---:|
| Hlavička knihovny | 32 pt |
| Seznam karet | 24 pt |
| Vnitřek karty | 28 pt |
| Písmolijny | 32 pt |
| Porovnání | 22 pt |
| Vzorník | 28 pt |
| Ukázka párování | 44 pt |

Vyhledávání v Písmolijnách má navíc dvojité vnitřní odsazení 14 + 14 pt přes `WorkspaceField` na `LibraryTheme.swift:347–352`.

**Dopad:** Při přechodu mezi obrazovkami se mění vodicí linka obsahu. Podobné ovládací prvky působí různě velké.

**Oprava:** Sjednotit základní okraje na 24 a 32 pt, definovat stupnici mezer, rádiusy 6/10/18/24 pt a velikosti ikon podle role. Pro skutečné kapsle používat `Capsule()`.

### V06 — Pevné rozměry jsou problematické při minimální velikosti okna

🟡 **Střední · already known, D5–D9, A7–A8, A13**

`GlyfontixApp.swift:37–43`  
`LibraryTheme.swift:10–11, 404–433`  
`LibraryView.swift:574–607, 766–775, 1152–1158`  
`PairingStudio.swift:110–114, 233–245`  
`FoundryBrowser.swift:194–218`

Při minimální šířce 920 pt zůstává po odečtení sidebaru přibližně 672 pt. Inspektor zabere 348 pt. Párování po odečtení sloupce návrhů a odsazení ponechává pro samotnou sazbu přibližně 216 pt.

Nadpisy mají `fixedSize()`, tagy se měří bez šířkového omezení a filtrům chybí skutečné zalamování. Nové vícenásobné skupiny a filtry tvaru tento problém dále zvyšují.

**Dopad:** Oříznuté ovládání, přetékání textu a obtížně hodnotitelná ukázka párování.

**Oprava:** Přidat kompaktní režim pro úzká okna, omezit šířku jednotlivých tagů a přesunout přebytečné filtry do nabídky nebo vodorovně posuvného řádku. Výšku police odvozovat od skutečné výšky hlavičky.

### V07 — Přizpůsobování velikosti náhledu zkresluje porovnání

🟡 **Střední · already known, D2/D3, A2**

`FontPreview.swift:117–132`  
`TypeSpecimen.swift:143–145, 161–175`  
`ComparisonShelf.swift:108–115`

Náhled automaticky mění měřítko podle šířky i výšky. Výškové omezení může výsledné měřítko stáhnout i pod deklarovaných 55 %. Odstavec neupozorňuje na pokračování mimo viditelnou část.

**Dopad:** Dvě písma při stejném nastavení 72 pt nemusí být vizuálně zobrazena ve stejné velikosti. Uživatel může zaměnit oříznutí za vlastnost písma.

**Oprava:** Nabídnout explicitní režim „Skutečná velikost“ a „Přizpůsobit šířce“. Přetečení signalizovat a u odstavce kontrolovat viditelný rozsah Core Textu.

---

# 7. UX a macOS Human Interface Guidelines

Pro posouzení používám zejména doporučení Apple pro [klávesnici](https://developer.apple.com/design/human-interface-guidelines/keyboards), [nabídky](https://developer.apple.com/design/human-interface-guidelines/menus), [toolbary](https://developer.apple.com/design/human-interface-guidelines/toolbars) a [Undo/Redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo).

## U01 — Nabídka aplikace nepokrývá hlavní pracovní postupy

🟡 **Střední · already known, D15**

`GlyfontixApp.swift:36–55`  
`LibraryView.swift:631–643, 820–856, 993–1025`  
`PairingStudio.swift:14–38`

Aplikace používá vlastní hlavičku místo standardního toolbaru. V `.commands` přidává prakticky pouze import.

Některé zkratky fungují přímo na tlačítkách, další jsou zachycené pouze uvnitř seznamu. Chybí explicitní příkaz ⌘F pro fokus hledání.

**Dopad:** Funkce jsou hůře objevitelné přes standardní macOS nabídky a jejich dostupnost závisí na aktuálním fokusu.

**Oprava:** Zavést nabídku Zobrazení a příkazy pro výběr, hledání, pracoviště, vzorník a porovnání. Použít `Commands`, `FocusedValues` a `FocusState`. Vlastní vizuální hlavička může zůstat.

---

## U02 — Výběr, klávesnice a přetažení mají rozdílnou představu o vybraných kartách

🟡 **Střední · already known, F17/D12**

`LibraryView.swift:997–1015, 1055–1109`

Při odznačení pomocí ⌘ zůstane kotva na odznačené rodině. Šipky a Return pracují s kotvou. Náhled přetažení počítá všechny vybrané rodiny, ale předávaná data pouze viditelné.

**Dopad:** Return může otevřít nevybranou kartu a přetažení může slibovat více písem, než skutečně přenese.

**Oprava:** Zavést samostatný `SelectionModel` s invariantem, že kotva patří platnému výběru. Všechny akce i jejich počty odvozovat ze stejné kolekce.

---

## U03 — Vzorník ponechává aktivní ovládání seznamu

🟡 **Střední · nový nález**

`LibraryView.swift:587–615, 631–672, 882–890, 1045–1051`  
`TypeSpecimen.swift:24–55`

Vzorník se vykreslí místo seznamu, ale běžná hlavička s hledáním, filtry, velikostí a přepínačem negativu zůstává.

Vzorník má vlastní `pointSize` a nepoužívá všechny parametry hlavního náhledu.

**Dopad:** Uživatel posune velikost v hlavní hlavičce nebo změní filtr a na otevřeném vzorníku nemusí pozorovat žádnou změnu. Změna se projeví až po návratu.

**Oprava:** Při otevření vzorníku použít kontextovou hlavičku s názvem rodiny, návratem a ovládáním dostupným pro tento pohled. Sdílené funkce skutečně propojit.

---

## U04 — Porovnání není konzistentní mezi různými způsoby přidání a přesunu

🟡 **Střední · already known, F20/D13/D14, s novým příkladem**

`LibraryView.swift:476–478, 843–856, 886–889, 1200–1225`  
`SpecimenModels.swift:180–195`

Tlačítko, klávesa P a párování kontrolují duplicity. Přetažení a připnutí ze vzorníku volají `board.add` přímo.

Přesun již existující karty navíc vypočítá cílový index před odstraněním zdroje.

Příklad původního pořadí `A B C`:

- Přetažení A na C vytvoří `B C A`.
- Přetažení C na A vytvoří `C A B`.

Význam cílové oblasti se mění podle směru pohybu.

**Dopad:** Obtížně předvídatelné pořadí, nechtěné duplicity a slabá zpětná vazba otevřeného porovnání.

**Oprava:** Centralizovat pravidla v `ComparisonBoard`. Výslovně definovat vložení před nebo za kartu, po odebrání přepočítat cíl a zobrazit čáru místa vložení. Aktivnímu tlačítku porovnání přidat viditelný stav.

---

## U05 — Destruktivní a hromadné operace nemají jednotnou ochranu

🟠 **Vysoká · nový nález**

`LibraryView.swift:425–431, 778–787`  
`SmartSets.swift:111–124`  
`PairingStudio.swift:174–180, 342–346`  
`SettingsView.swift:488–499, 523–536`  
`FontLibrary.swift:91–102`

Okamžitě prováděné operace zahrnují:

- smazání chytré sady,
- přepsání pravidel existující sady,
- zapomenutí všech naučených hodnocení,
- odebrání uložené dvojice,
- přesun poškozených položek do koše,
- deaktivaci všech písem z nabídky v řádku macOS.

V kódu jsem nenašel registraci těchto operací do `UndoManager`.

**Dopad:** Jediné chybné kliknutí může odstranit dlouhodobě budovaný stav nebo změnit dostupnost písem pro otevřené dokumenty.

**Oprava:** Pro sady, uložené páry a hodnocení implementovat Undo. U rozsáhlých operací zobrazit počet ovlivněných objektů a potvrzení. Vzor již existuje v `SettingsView.swift:323–337` při obnově ukázek.

---

## U06 — Menu bar extra nemá vlastní cestu pro zobrazení chyby

🟡 **Střední · nový nález**

`SettingsView.swift:518–537, 593–596`  
`LibraryModel.swift:440–446`  
`LibraryView.swift:236–241`

Aplikace může se zavřeným hlavním oknem dál běžet v řádku nabídek. Chyba deaktivace se však uloží do `activationError` a její jediný zjevný alert je navázán na hlavní pohled.

Alert se navíc jmenuje „Písmo nelze aktivovat“, i když selhala deaktivace.

**Dopad:** Uživatel provede hromadnou operaci z menu a nemusí dostat bezprostřední informaci o jejím selhání.

**Oprava:** Přidat výsledek a průběh operace do menu bar extra. Při chybě umožnit otevření detailu a používat přesný název operace.

---

## U07 — Prázdný import se hlásí jako úspěch

🔵 **Nízká · already known, F13**

`FontLibrary.swift:152–157`  
`LibraryView.swift:1336–1346`

Prázdná složka vytvoří report s nulovým počtem nových písem, duplicit i problémů. Stavová lišta proto ukáže fajfku.

**Dopad:** Uživatel neví, zda složka obsahovala nepodporované formáty nebo aplikace nic nenalezla.

**Oprava:** Rozlišit prázdný vstup, nenalezené podporované formáty, duplicity, přerušení a úspěšný import.

---

## 7.1 Shrnutí podle Nielsenových heuristik

| Heuristika | Stav | Nejvýznamnější příklad |
|---|---|---|
| Viditelnost stavu systému | Částečná | Skryté selhání aktualizace katalogu, S05 |
| Shoda s očekáváním uživatele | Částečná | Dočasná aktivace po pádu, F02 |
| Kontrola a svoboda uživatele | Slabší | Zrušení neukončí celou operaci, F01 |
| Konzistence a standardy | Částečná | Různá pravidla porovnání, U04 |
| Prevence chyb | Slabší | Neplatná chytrá sada, F05 |
| Rozpoznání místo zapamatování | Dobrá | Nápovědy a aktivní filtry, mezery v menu, U01 |
| Efektivita zkušených uživatelů | Dobrá | P, N, S, Space a přetahování |
| Estetika a minimalismus | Dobrá | Silná hierarchie vzorků, příliš hustá hlavička, V06 |
| Rozpoznání a náprava chyb | Částečná | Chyby aktivace a obnovy, F03–F04 |
| Nápověda | Částečná | Kontextové nápovědy existují, hlavní příkazy chybí v nabídkách, U01 |

---

# 8. Přístupnost

## A01 — Fokus seznamu je výslovně potlačen

🟠 **Vysoká · already known, D18/A10**

`LibraryView.swift:978–1002, 1072–1080`  
`LibraryFilters.swift:232–240`

Seznam používá `.focusable()` následované `.focusEffectDisabled()`. Vlastní indikátor fokusu není vykreslen. Korálový rámeček reprezentuje pouze výběr.

**Dopad:** Uživatel klávesnice nepozná, zda následující klávesa ovládá seznam, vyhledávání, nebo jinou část okna.

**Oprava:** Obnovit systémový indikátor nebo nakreslit samostatný fokusový rámeček kotvy. Doplnit ⇧↑/⇧↓, výběr všeho a konzistentní návrat fokusu.

---

## A02 — Inspektor nepřebírá ani nevrací fokus

🟡 **Střední · already known, D20/A10**

`LibraryView.swift:178–191, 1253–1287`

Inspektor je překryv bez samostatného řízení klávesnicového a přístupnostního fokusu. Escape současně obsluhuje nadřazený pohled a tlačítko s `.cancelAction`.

**Dopad:** Klávesnicová navigace může pokračovat pod překryvem. Přesná interakce Escape vyžaduje běhové ověření.

**Oprava:** Pamatovat původní ovládací prvek, po otevření přesunout fokus do panelu a při zavření jej obnovit. Escape obsluhovat na jednom místě.

---

## A03 — Glyph Grid nemá plnohodnotnou klávesnicovou navigaci

🟡 **Střední · already known, A4**

`CardDetails.swift:105–139`

Buňky mají kliknutí, přetažení, kontextové menu, popisek VoiceOver a přístupnostní akce. Nemají však explicitní klávesnicový fokus a pohyb šipkami.

**Dopad:** Uživatel bez myši nemůže pohodlně procházet stovky znaků.

**Oprava:** Zavést jednu fokusovanou buňku, pohyb šipkami podle počtu sloupců, Return pro detail, Escape pro návrat a ⌘C pro kopírování.

---

## A04 — Ovládací prvky nejsou vždy označeny stavem nebo dostupné z klávesnice

🟡 **Střední · částečně already known, D19/D22/D24**

`LibraryFilters.swift:38–43`  
`LibraryView.swift:978–981, 1169–1196, 1578–1591`  
`ShapeFilter.swift:224–244`  
`TypeSpecimen.swift:230–255`

Konkrétní nedostatky:

- Předvolby `liga`, `dlig`, `salt`, `ss01` a `smcp` nemají `.isSelected`.
- Výběr celé rodiny závisí především na gestu kliknutí.
- Úchyt porovnání má výšku 18 pt.
- Posuvníky os mají výšku 22 pt a spoléhají na gesto a přístupnostní akci.
- Výběr tagu mění pouze barevné provedení kapsle.

VoiceOver má u některých prvků již dobře implementované nastavování hodnot. To samo o sobě nezajišťuje běžnou navigaci klávesnicí.

**Dopad:** Rozdílná dostupnost stejných funkcí pro myš, klávesnici a asistivní technologie.

**Oprava:** Přidat chybějící stavy, pojmenovanou akci výběru, fokus a ovládání šipkami. Použít jednotné cíle alespoň 24–28 pt podle vlastního systému aplikace. Výběr tagu doplnit fajfkou.

---

## A05 — Reduce Motion se respektuje jen částečně

🟡 **Střední · already known, D21**

`LibraryView.swift:180–183, 503–506, 1018–1020, 1079, 1422–1426`  
`LibraryTheme.swift:119–129`  
`FoundryBrowser.swift:210–216`

Nadále se bez kontroly preference animuje:

- vysunutí inspektoru,
- otevření porovnání,
- přepnutí negativu klávesou N,
- automatické posouvání seznamu,
- zvětšení cíle přetažení,
- pohyb dlaždice písmolijny a změna velikosti posuvníku.

**Dopad:** Část rozhraní ignoruje systémovou preferenci omezit pohyb.

**Oprava:** Zavést společnou politiku animací. Při Reduce Motion vypnout prostorové přechody, změny měřítka a animované posouvání. Jemnou změnu krytí zachovat jen tam, kde pomáhá orientaci.

---

## A06 — Chybí podpora zvýšeného kontrastu a škálování rozhraní

🟡 **Střední · nový nález**

`LibraryTheme.swift:39–52, 67–72, 165–189`  
`SettingsView.swift:121, 133–145`  
`LibraryView.swift:162–163, 820–840`

Aplikace pracuje s `colorScheme`, Reduce Motion a Reduce Transparency. Nenašel jsem systematické použití `colorSchemeContrast`, `accessibilityDifferentiateWithoutColor` ani škálování textu rozhraní.

Posuvník velikosti náhledu mění pouze vzorky písem.

**Dopad:** Uživatel, který potřebuje větší popisky a výraznější ovládací prvky, má omezené možnosti přizpůsobení. Zejména text o velikosti 10–11,5 pt zůstává malý.

**Oprava:** Rozšířit tokeny tématu o zvýšený kontrast, použít systémové textové styly nebo vlastní tři velikosti UI a ověřit přizpůsobení rozložení. Referenční rámec poskytují [Apple HIG — Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility).

### Reduce Transparency je vyřešeno dobře

`LibraryTheme.swift:361–383`

`FrostedSurface` při zapnuté preferenci nahrazuje materiál plnou barvou. Toto řešení bych zachoval a rozšířil na všechny budoucí překryvy.

---

# 9. Lokalizace a mezinárodní sazba

## Výsledek kontroly katalogu

`Resources/Localizable.xcstrings`

| Kontrola | Výsledek |
|---|---:|
| Klíčů | 517 |
| Překládaných klíčů | 516 |
| Záměrně nepřekládaných | 1 — Glyfontix |
| Kontrolovaných anglických překladových jednotek včetně plurálů | 522 |
| Chybějících anglických jednotek mezi překládanými klíči | 0 |
| Zjištěných nesouladů typů a počtů formátovacích zástupných symbolů | 0 |
| Plurálových klíčů | 6 |

Všech šest základních plurálů má české tvary `one`, `few`, `many`, `other` a anglické `one`, `other`.

Důkaz poskytují `Resources/Localizable.xcstrings:48, 101, 154, 207, 260, 341` a `LibraryTheme.swift:436–462`.

Také samostatný katalog `Resources/ServicesMenu.xcstrings:5–14` obsahuje anglický překlad služby Finderu. Český text v `Info.plist:27` tedy nepovažuji za zapomenutý překlad.

## L01 — Pevný anglický text „variable“

🔵 **Nízká · nový nález**

`LibraryFilters.swift:501–513`  
`LOCALIZATION.md:40–50`

Viditelný nápis používá `Text(verbatim: "variable")`. Odpovídající nápověda a přístupnostní popisek se přitom lokalizují.

**Dopad:** Český uživatel vidí anglický příkaz uvnitř jinak českého rozhraní.

**Oprava:** Přidat lokalizovaný krátký název „Variabilní“ / „Variable“, případně používat technickou značku `VF` s plně lokalizovanou nápovědou.

---

## L02 — Punctuation a formátované věty se skládají mimo katalog

🔵 **Nízká · částečně already known, D28**

`SmartSets.swift:52–63`  
`ShapeFilter.swift:109–120`  
`PairingStudio.swift:264–265, 549`  
`LibraryView.swift:554–556, 1408, 1567`  
`ComparisonShelf.swift:314–318`

Příklady:

```swift
parts.append("„\(query)“")
```

```swift
return "\(axis.title): \(word)"
```

Anglické rozhraní tak může převzít české uvozovky. Překladatel nemůže měnit pořadí některých částí věty nebo způsob zápisu procent.

**Dopad:** Menší typografické nekonzistence v angličtině a komplikace při přidání dalších jazyků.

**Oprava:** Přenést celé fráze do katalogu a používat lokalizované formátování procent a seznamů. Technické hodnoty a názvy písem mohou zůstat samostatné.

---

## L03 — Lokalizované názvy výchozích ukázek se po změně jazyka nemusí změnit

🔵 **Nízká · nový nález**

`TestStrings.swift:23–49`  
`SettingsView.swift:318–321, 365–375`

Při první návštěvě nastavení ukázek se uloží aktuálně lokalizované názvy výchozích skupin do JSON.

**Dopad:** Po změně jazyka aplikace mohou výchozí skupiny zůstat například „Číslice“ nebo „Velká a malá písmena“ v anglickém rozhraní.

**Oprava:** Vestavěným skupinám dát stabilní ID a lokalizovat jejich názvy až při zobrazení. Uživatelské přejmenování ukládat samostatně.

---

## L04 — Směr zarovnání neodpovídá popisku při RTL sazbě

🟡 **Střední · nový nález**

`LibraryFilters.swift:698–703`  
`FontPreview.swift:123–131`

Volba „Vlevo“ nastavuje `.leading`, volba „Vpravo“ nastavuje `.trailing`. U arabštiny nebo hebrejštiny se jejich skutečný význam obrátí.

**Dopad:** Při sazbě zprava doleva může kliknutí na ikonu zarovnání vlevo umístit text doprava.

**Oprava:** Rozlišit absolutní `.left/.right` od logického `.leading/.trailing`. Pokud je záměrem logické zarovnání, změnit názvy na „Začátek“ a „Konec“ a odpovídajícím způsobem zobrazovat ikony.

---

## L05 — Ručně vybraný jazyk se nepřenáší do vzorníku

🟡 **Střední · nový nález**

`LibraryView.swift:729–755, 883–889, 942–946`  
`TypeSpecimen.swift:46–51, 156–160`  
`FontSearch.swift:219–222`

Karta respektuje `previewLanguage`, ale po otevření vzorníku se jazyk znovu automaticky detekuje. Odstavcová sazba a kontrola chybějících znaků navíc nemají společný jazykový atribut.

**Dopad:** Stejný text může mít na kartě a ve vzorníku odlišné lokalizované tvary glyfů. Zvlášť problematické je to u srbské a bulharské cyrilice nebo jazykově závislých alternativ.

**Oprava:** Přenášet společný model textu a jazyka mezi náhledem a vzorníkem. Stejnou konfiguraci použít pro kreslení i detekci chybějících znaků.

České testovací věty v `TypeSpecimen.swift:60–70` samy o sobě nepovažuji za chybu lokalizace. `LOCALIZATION.md:69` je výslovně klasifikuje jako obsah.

---

# 10. Swift, SwiftUI, výkon a souběh

## C01 — Asynchronní výsledky mohou přepsat novější stav

🟠 **Vysoká · nový nález**

`CardDetails.swift:146–166, 500–509`  
`LibraryFilters.swift:222–225, 837–858`  
`PairingStudio.swift:649–655`  
`FoundryBrowser.swift:231–235`

Opakující se vzor je následující.

```swift
.task(id: entry.id) {
    loaded = await Task.detached {
        // náročný výpočet
    }.value
}
```

Po změně ID SwiftUI zruší původní vnější úlohu, ale vnitřní `Task.detached` má vlastní životní cyklus. Uvedená místa po dokončení výpočtu neověřují zrušení ani aktuálnost výsledku.

**Dopad:** Při rychlém přepínání řezů může pozdě dokončená úloha přepsat glyfy, informace, osy nebo ukázku aktuálně zvoleného písma. Přesné načasování je závislé na běhu.

**Oprava:** Publikovat výsledek až po kontrole `Task.isCancelled` a shody identity požadavku. Omezovat práci i uvnitř dlouhých smyček. Dobrý lokální vzor už existuje v `FontPreview.swift:48–58` a `TypeSpecimen.swift:117–123`.

---

## C02 — Příliš mnoho drahých výpočtů během vyhodnocení pohledů

🟡 **Střední · rozšíření already known, P2/P3/P13**

`LibraryView.swift:147–151, 337, 412–419, 542–571, 941–946`  
`LibraryModel.swift:371–373, 481–485`  
`DiscoverView.swift:22–37, 75–77, 184–196`

Při vyhodnocení rozhraní se mohou opakovaně provádět:

- filtrování všech rodin,
- počítání skupin,
- sestavování a řazení tagů,
- vyhodnocení stejné chytré sady pro počet a pro aktivaci,
- normalizace cest souborů,
- detekce jazyka,
- filtrování a řazení celého katalogu Google Fonts.

U chytrých sad se náklady násobí jejich počtem. V Objevit se `shown` používá samostatně pro hlavičku a seznam.

**Dopad:** Potenciální zadrhávání při změnách parametrů, psaní a aktualizaci výběru. Konkrétní časy bez Instruments nelze určit.

**Oprava:** Vytvořit samostatné výsledkové modely závislé pouze na relevantních vstupech. Ukládat výsledky, počty a stav aktivace společně.

---

## C03 — Hlavní vlákno provádí synchronní práci s registrem písem

🟡 **Střední · already known, P9, s dalším dopadem**

`LibraryModel.swift:398–410`  
`FontLibrary.swift:314–327, 543–561`  
`LibraryView.swift:194–201`

`refreshActivation()` synchronně čte všechny dostupné URL a resolvuje symbolické odkazy. Automatická aktivace na hlavním vlákně navíc čeká na stejný `NSLock`, který drží dávková registrace na pozadí.

**Dopad:** Dlouhá dávka může dočasně blokovat hlavní vlákno. Četnost a délku blokování je nutné změřit.

**Oprava:** Přesunout sestavení snímku registru mimo `MainActor`, sloučit rychle následující oznámení a zkrátit kritickou sekci. Zachovat serializaci zápisů.

---

## C04 — Cache pokrytí se ruší i při nezměněném seznamu

🟡 **Střední · already known, P11**

`FontSearch.swift:104–106, 146–165`  
`LibraryModel.swift:519–526`

`systemCoverage.removeAll()` proběhne před tím, než model porovná nový systémový seznam s předchozím.

**Dopad:** I návrat do aplikace bez skutečné změny může zneplatnit dříve vypočítané pokrytí a prodloužit následující hledání.

**Oprava:** Invalidovat pouze změněné položky. Klíčovat systémové pokrytí názvem, URL a případně změnou souboru. Stanovit paměťový limit.

---

## C05 — Náhledy opakovaně provádějí stejnou sazbu

🟡 **Střední · already known, P4/P5/P6**

`FontPreview.swift:24–36, 48–58, 86–116`  
`FontSearch.swift:219–249`  
`TypeSpecimen.swift:134–161`  
`PairingStudio.swift:670–710`

Kontrola chybějících znaků vytváří samostatný `CTLine`. Kreslení vytváří další. `SetText` vytváří framesetter pro měření i kreslení.

**Dopad:** Zbytečná práce Core Textu, zejména u dlouhých vlastních textů a při změně velikosti okna.

**Oprava:** Připravovat společný výsledek sazby podle kombinace písma, os, funkcí, textu, jazyka a dostupné šířky. Z něj získávat rozměry, chybějící znaky i podklady pro kreslení.

---

## C06 — Pokročilé hledání při každé změně nahrazuje seznam

🟡 **Střední · already known, P1**

`LibraryView.swift:202–210, 914–938`

Po dobu odkladu 130 ms a následného vyhledávání je seznam nahrazen `ProgressView`.

**Dopad:** Může docházet ke ztrátě pozice seznamu, lokálního stavu karet a fokusu. Na pomalém hledání uživatel vnímá blikání obsahu.

**Oprava:** Zachovat poslední dostupný seznam, signalizovat probíhající aktualizaci u filtrů a výsledky vyměnit až po dokončení.

---

## C07 — Každý import znovu načte celou knihovnu

🟡 **Střední · already known, P8/P10**

`FontLibrary.swift:129–143, 220–230`  
`LibraryModel.swift:698–732`

Každý kandidát se před kontrolou duplicity kompletně kopíruje. Po importu se vždy provede úplný `refresh()`, včetně importů bez nových souborů.

**Dopad:** Náklady rostou s velikostí knihovny i při importu jediné duplicity.

**Oprava:** Vrátit seznam skutečně změněných záznamů a aktualizovat pouze dotčené rodiny. Pokud se nic nezměnilo, úplnou obnovu vynechat.

---

## C08 — `LibraryView` soustřeďuje příliš mnoho odpovědností

🟡 **Střední · částečně already known, P2**

`LibraryView.swift:5–113, 170–258, 1053–1226, 1253–1367`

| Soubor | Řádků |
|---|---:|
| `LibraryView.swift` | 1 689 |
| `LibraryFilters.swift` | 861 |
| `LibraryModel.swift` | 771 |
| `PairingStudio.swift` | 724 |
| `LibraryTheme.swift` | 629 |
| `SettingsView.swift` | 597 |

Samotná délka není chybou. Problémem je, že jeden pohled koordinuje navigaci, výběr, pokročilé vyhledávání, inspektor, aktivaci projektů, vzorník, přetahování a porovnání.

**Dopad:** Změny v jedné části snadno ovlivní nesouvisející funkce. Přibývají ručně synchronizované proměnné a obtížně testovatelné kombinace stavů.

**Oprava:** Postupně oddělit následující odpovědnosti.

- `LibraryNavigation`
- `LibrarySelection`
- `LibrarySearchState`
- `LibrarySidebar`
- `LibraryHeader`
- `LibraryResults`
- `ComparisonController`
- `InspectorHost`

Zachovat dobré využití Observation a izolaci hlavního modelu na `MainActor`.

---

# 11. Persistence, soubory a integrita dat

## D01 — Nahrazení loga písmolijny může odstranit původní logo

🟡 **Střední · nový nález**

`FoundryBrowser.swift:27–33, 48–82, 219–242`

Nové logo se nejprve zkopíruje do dočasného souboru. Před jeho přesunem na cílovou cestu se ale odstraní původní logo. Pokud závěrečný přesun selže, původní soubor už neexistuje.

Navíc se při tvorbě názvu nahrazuje `/` znakem `-`. Názvy `A/B` a `A-B` tak kolidují.

**Dopad:** Přepsání nebo ztráta vlastního loga jiné písmolijny. Výsledek operace z kontextového menu se nehlásí.

**Oprava:** Používat stabilní nekolidující klíč, atomickou výměnu cíle a hlásit chyby uživateli. Původní varianty mazat teprve po úspěšném uložení nové.

---

## D02 — Uložené dvojice mohou být tiše přepsány po chybě dekódování

🟡 **Střední · nový nález**

`PairingStudio.swift:60, 80–83, 274–275, 342–345`

Neúspěšné dekódování všech uložených dvojic vrací prázdné pole. Následující uložení může původní data definitivně přepsat.

**Dopad:** Jediný poškozený záznam nebo nekompatibilní změna formátu může způsobit ztrátu celé sbírky dvojic.

**Oprava:** Zavést verzovaný formát, obnovu po jednotlivých položkách a zálohu nečitelných dat. Podobný základ je již v `SmartSets.swift:95–108`.

---

## D03 — Chyby kategorií jsou vydávány za chyby tagů

🟡 **Střední · already known, F23**

`FontLibrary.swift:72–85, 109–126`  
`LibraryModel.swift:111–114, 149–151`  
`LibraryView.swift:230–235`

Kategorie i tagy zapisují chybu do `tagError`. Poškozený JSON navíc blokuje následující změny, protože každá operace znovu čte nečitelný soubor.

**Dopad:** Nesprávné hlášení a prakticky neopravitelná funkce bez ručního zásahu do Application Support.

**Oprava:** Zavést typované chyby podle oblasti dat. Nabídnout obnovu ze zálohy nebo vytvoření čistého souboru po bezpečném zazálohování původního.

---

## D04 — Počet znaků v Info zahrnuje metadata bitmapy

🟡 **Střední · nový nález**

`CardDetails.swift:535–538`

Počet znaků se počítá jako počet nastavených bitů v celé `bitmapRepresentation`.

```swift
.bitmapRepresentation.reduce(0) {
    $0 + $1.nonzeroBitCount
}
```

Formát bitmapy však pro doplňkové roviny Unicode obsahuje také samostatné bajty s číslem roviny. Potvrzuje to [dokumentace Apple k bitmapové reprezentaci CharacterSet](https://developer.apple.com/documentation/corefoundation/cfcharactersetcreatewithbitmaprepresentation%28_%3A_%3A%29).

**Dopad:** Písma s emoji nebo dalšími znaky mimo základní rovinu Unicode mohou mít v Info nadhodnocený počet znaků.

**Oprava:** Při počítání přeskočit identifikační bajty doplňkových rovin nebo použít ověřenou enumeraci znaků. Přidat test se znaky například U+0041 a U+1F600.

---

## D05 — Migrace staré knihovny může selhat beze zprávy

🟡 **Střední · already known, F24**

`GlyfontixApp.swift:4–18`

Existence nové složky zcela zablokuje migraci staré. Chyba přesunu je potlačena pomocí `try?`.

**Dopad:** Po aktualizaci se může zobrazit prázdná knihovna, přestože původní data na disku existují.

**Oprava:** Detekovat obě umístění, bezpečně sloučit ověřené položky a výsledek migrace uložit. Původní data zachovat do potvrzení úspěchu.

---

# 12. Testovatelnost a chybějící testy

## T01 — Projekt nemá standardní automatizovanou testovací sadu

🟠 **Vysoká · nový nález**

`Glyfontix.xcodeproj/project.pbxproj:99–111`  
`Tools/FontActivation/deactivation-rollback.swift:4–48`

Projekt obsahuje jediný aplikační target. Existuje samostatná kontrola rollbacku deaktivace, což je dobrý začátek. Nenašel jsem však běžný testovací target s regresními testy ostatních funkcí.

**Dopad:** Nejrizikovější části aplikace se mohou změnit bez automatického odhalení regrese. Platí to zejména pro aktivaci na úrovni operačního systému.

**Oprava:** Přidat testovací target se Swift Testing nebo XCTest a zavést injektovatelné rozhraní registru písem, síťové vrstvy, `UserDefaults` a souborového úložiště.

### Doporučená první sada regresních testů

| Priorita | Test | Očekávaný výsledek |
|---|---|---|
| P0 | Zrušení importu se službou Aktivovat | Žádná následná registrace |
| P0 | Selhání druhého souboru dávky | Obnovení původního stavu |
| P0 | Selhání samotného rollbacku | Přesná informace o zbývajících registracích |
| P0 | Restart po pádu s `whileRunning` | Zachování evidence a následné uvolnění |
| P0 | Konflikt jednoho souboru při obnově | Ostatní rodiny se obnoví |
| P0 | Poškozený filtr chytré sady | Hromadná aktivace není dovolena |
| P0 | Vypnuté Objevit | Žádné síťové požadavky |
| P1 | Rychlé přepnutí mezi třemi řezy | Zobrazen je pouze poslední výsledek |
| P1 | Import nového řezu již profilované rodiny | Aktualizace profilu |
| P1 | Rodina obsahující pouze kurzívu | Použitelná ukázka nebo vysvětlení |
| P1 | Odstranění tagu během hledání znaků | Okamžitá aktualizace výsledků |
| P1 | Přesun porovnání v obou směrech | Konzistentní cílová pozice |
| P1 | Počty znaků mimo BMP | Přesné počty |
| P1 | České plurály 0, 1, 2, 4, 5, 21 | Správné gramatické tvary |
| P1 | RTL a ruční jazyk sazby | Shodná sazba v kartě a vzorníku |

### Doporučená matice ručních testů

Před vydáním ověřit zejména:

- macOS 14 a nejnovější podporovanou verzi,
- češtinu a angličtinu,
- světlý a tmavý režim,
- okna 920 × 560 a 1200 × 760,
- Reduce Motion, Reduce Transparency a Increase Contrast,
- ovládání bez myši a s VoiceOverem,
- prázdnou knihovnu, rozsáhlou knihovnu a poškozená data,
- přechod offline během načítání Objevit,
- uzavření hlavního okna při aktivním menu bar extra,
- násilné ukončení, nové spuštění a odhlášení.

---

# 13. Deset nejvyšších priorit

Doporučené pořadí podle dopadu na uživatele, důvěryhodnosti aplikace a pravděpodobnosti regresí.

| # | Priorita | Nálezy | Náročnost |
|---:|---|---|---|
| **1** | Zabránit aktivaci po zrušeném nebo neúspěšném importu | F01 | Střední |
| **2** | Opravit obnovu dočasných registrací a konfliktních písem | F02, F04 | Střední |
| **3** | Dokončit atomickou aktivaci včetně kontroly konfliktů a rollbacku | F03 | Střední |
| **4** | Opravit souhlas a přenos vlastního textu do Google Fonts | S01 | Malá až střední |
| **5** | Zavést regresní testy aktivace, importu a persistence | T01 | Střední |
| **6** | Zabezpečit chytré sady a opravu poškozených záznamů | F05, F06, D02–D03 | Střední |
| **7** | Odstranit zastaralé asynchronní výsledky v náhledech | C01, S03 | Střední |
| **8** | Správně invalidovat profily a ověřovat párování | P01–P04 | Střední až větší |
| **9** | Dokončit klávesnicový fokus, výběr a ochranu hromadných operací | A01–A04, U02, U05 | Střední |
| **10** | Sjednotit designové tokeny, kontrast a chování úzkého okna | V01–V07, A05–A06 | Střední |

Pro verzi 1.0 bych upřednostnil stabilizaci současných funkcí. Největší přínos nyní přinese jistota, že aplikace správně zachází s písmy, která jí uživatel svěřil.

---

# 14. Co je uděláno dobře

## Výrazná a konzistentní identita

`LibraryTheme.swift:5–54`

Glyfontix má vlastní rozpoznatelný vizuální jazyk. Kombinace uhlového textu, lněné plochy, korálu a žlutého výběru funguje dobře v obou režimech. Hlavní text má velmi dobrou kontrastní rezervu.

## Písmo je skutečným obsahem aplikace

`LibraryFilters.swift:176–215`  
`FontPreview.swift:24–37`

Velké náhledy, klidná metadata a postupné odkrývání detailů dávají font manageru správnou informační hierarchii.

## Nadstandardní práce s Core Textem

`FontPreview.swift:153–204`  
`FontSearch.swift:181–195, 212–249`  
`TypeSpecimen.swift:155–175`

Kontrola skutečně použitého písma, práce s `.notdef` a společné vykreslování chybějících glyfů jsou mimořádně hodnotné. Pro profesionální práci s písmem jde o jednu z nejsilnějších vlastností aplikace.

## Dobré základy persistence

`FontLibrary.swift:47–69, 220–247, 258–267`

Vlastní kopie souborů, obsahové otisky, izolovaný actor, příprava v dočasném adresáři a atomické zápisy tvoří solidní základ správy knihovny.

## Promyšlená logika párování a podobnosti

`FontPairing.swift:208–227, 236–320, 446–493`

Měření skutečných vlastností písem, vysvětlitelná doporučení, omezení opakování příbuzných rodin a personalizace představují výraznou produktovou výhodu.

## Kvalitní lokalizační základ

`LibraryTheme.swift:436–462`  
`Resources/Localizable.xcstrings:48–393`  
`Resources/ServicesMenu.xcstrings:5–14`

Úplnost anglického katalogu, komentáře pro překladatele a správně založené plurály jsou na velmi dobré úrovni.

## Viditelný pokrok v přístupnosti

`LibraryTheme.swift:361–383, 542–585`  
`CardDetails.swift:119–124`  
`LibraryView.swift:1190–1196`

Dynamické popisky aktivace, přístupnostní akce glyfů, nastavitelné ovládací prvky a respektování Reduce Transparency ukazují, že přístupnost je součástí vývoje už nyní.

## Dobrá reakce na předchozí audity

Aktuální kód řeší řadu dřívějších závažných problémů, zejména aktivaci celé rodiny, obnovu po odhlášení, částečný stav, bezpečné vazby os v porovnání a zpřístupnění vzorníku.

**Závěr:** Glyfontix má dostatečně silný funkční i vizuální základ pro kvalitní profesionální aplikaci. Před vydáním bych soustředil vývoj především na spolehlivost aktivace, důvěryhodnost zobrazovaných výsledků, soukromí a automatizované testy. Tyto oblasti nyní představují největší rozdíl mezi velmi schopnou aplikací a správcem písem, na který se lze každodenně spolehnout.