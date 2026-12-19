# Glyfontix: plán funkcí a rozvržení

Prosinec 2026, revize 19. 12. 2026 po vizuálním a grafickém auditu ([DESIGN-AUDIT.md](DESIGN-AUDIT.md)). Vychází z [AUDIT.md](AUDIT.md), [COMPETITION.md](COMPETITION.md) a tvých požadavků. Úplný seznam funkcí v angličtině je ve [FEATURES.md](FEATURES.md).

**Hlavní pravidlo:** okno ukazuje písma, nastavení ukazuje volby. Každá funkce má jedno místo a nepřidává do hlavičky další řádek.

## Rozvržení

```
┌──────────────┬──────────────────────────────────────────────┐
│ Symbol       │  Písma | Písmolijny | Párování | Objevit  ⌘1–4 │
│ Glyfontix    │  Nadpis · počty                               │
│              │  Hledat   Text náhledu · jazyk   Filtry        │
│ Knihovna     │                  Velikost   Porovnání          │
│ Aktivní      ├──────────────────────────────────────────────┤
│              │  Karta písma                                  │
│ Skupiny      │   ├ náhled                                    │
│ Chytré sady  │   ├ lišta: ⚡ rodina · řez · ⌄ · skupina · Aa │
│ Tagy         │   └ rozbalená rodina:  Řezy | Glyfy | Info    │
│              ├──────────────────────────────────────────────┤
│ + Přidat     │  Porovnání (police) · Paleta a kontrast        │
└──────────────┴──────────────────────────────────────────────┘
     Nastavení (⌘,): Obecné · Aktivace · Knihovna · O aplikaci
         Řádek nabídek: ikona s počtem aktivních písem
```

### Taby pracovišť (hotovo)
- **Písma (⌘1):** seznam karet z knihovny nebo z písem aktivních v macOS.
- **Písmolijny (⌘2):** dlaždice písmolijen se vzorkem, složky s drobečkovou navigací (zpět ⌘[), vlastní loga přetažením.
- **Párování (⌘3):** Pairing Studio, viz níže.
- **Objevit (⌘4):** veřejný katalog Google Fonts, viz níže.

Porovnání zůstává jako police pod pracovištěm, protože se do ní přetahuje přímo ze seznamu. Panel Paleta a kontrast má 20 barevných předvoleb v pěti skupinách (popover), prohození barev a hodnocení AA/AAA.

### Karta písma (hotovo)
Detail písma je rozbalení karty, ne samostatné okno. Kartu rozbalí tlačítko u počtu řezů nebo mezerník. Uvnitř jsou tři taby:
- **Řezy:** všechny řezy pod sebou, seřazené podle šířky, pak tloušťky, kurzíva za stojatým řezem. Klik na řez ho nastaví na kartě. Pojmenované instance variabilních písem se zatím zvlášť neukazují.
- **Glyfy:** mřížka znaků podle skupin. Klik otevře detail znaku s metrikami (vodorovné korálově, svislé modře), názvem, Unicode, glyfem, HTML a UTF-8. Kopírování je v detailu a v kontextové nabídce, tažení vloží znak do jiné aplikace.
- **Info:** výrobce, designér, licence, verze, počty glyfů, funkce, osy, soubor s odhalením ve Finderu.

**Aktivace:** blesk před názvem rodiny. Vyplněný žlutě = aktivní v macOS, šedý obrys = neaktivní, klik přepne. Stejný blesk je na kartách v Objevit.

**Nabídka typografie „Aa“:** zarovnání, velikost písmen, kapitálky, funkce OpenType, které písmo má, osy variabilního písma, negativ. Tečka u „Aa“ ukazuje změnu proti výchozímu stavu.

### Postranní panel (hotovo)
- **Zdroj:** Knihovna, nebo Aktivní v macOS.
- **Skupiny:** devět automatických skupin s učením z oprav. Rodinu jde do skupiny přetáhnout.
- **Chytré sady:** uložená hledání (zdroj, název, tag, skupina, písmolijna, znaky, OpenType, jazyk), přejmenování, smazání, uložení změn zpět.
- **Tagy:** přiřazení přetažením na štítek.

### Objevit (hotovo, fáze 1–3)
Veřejný katalog Google Fonts (fonts.google.com/metadata/fonts, bez API klíče). Zapíná se souhlasem, nic se nestahuje předem. Katalog se ukládá do Application Support; při otevření se obnoví, je-li starší než den. Náhledy jsou malé podmnožiny přes CSS API `text=` v mezipaměti Caches. Blesk před názvem přidá a aktivuje, Přidat jen stáhne do knihovny. Filtry skupina, latin-ext, variabilní; řazení oblíbenost, trend, nejnovější, název.

Zbývá: rozbalená karta s řezy, upozornění na nové verze, Fontshare. Text souhlasu musí říct, že se do Googlu posílají i znaky textu náhledu (až 200 různých).

### Nastavení (⌘,) (hotovo)
- **Obecné:** vzhled, jazyk aplikace (systém / čeština / angličtina), výchozí text a velikost náhledu, Objevit.
- **Aktivace:** rozsah (dokud běží Glyfontix / do odhlášení / trvale), obnovení aktivních písem po spuštění, automatická aktivace s posledními událostmi, ikona v řádku nabídek.
- **Knihovna:** umístění s odhalením ve Finderu, poškozené položky do koše, přehled duplicit (prvních 8 skupin).
- **O aplikaci:** verze, licence GPL, poznámky k Lucide, Hyperglot a CLDR.

Zbývá: změna umístění knihovny, sledované složky, řešení duplicit (dnes jen přehled).

## Párování písem (Pairing Studio)

**Stav:** hotovo (prosinec 2026): pracoviště (⌘3), profily, skóre, zdůvodnění, učení z 👍/👎, vlastní dvojice (libovolný partner, prohození nadpisu a textu), uložené dvojice (tab Uložené v pravém sloupci) a vlastní text ukázky. Jazyk ukázky se zatím bere z jazyka systému, volba jazyka v editoru ukázky chybí.

### Pracoviště
- **Vlevo:** výchozí písmo (vybraná karta nebo přetažené písmo) a role, kterou hledám: k nadpisu hledám text, nebo k textu nadpis.
- **Uprostřed:** živá ukázka: nadpis, perex, odstavec, popisek. Vlastní text a jazyk sazby.
- **Vpravo:** návrhy seřazené podle skóre, každý s krátkým zdůvodněním („Kontrast: serif × grotesk“, „Shodná x‑výška ±2 %“, „Stejný designér“).
- **Ovládání návrhů:** 👍 a 👎 u návrhu, uložení dvojice do knihovny a přetažení do porovnání.

### Algoritmus
Každá rodina dostane profil. Většinu údajů už počítá klasifikace a čte se jednou na pozadí:

| Údaj | Zdroj |
|---|---|
| Skupina, patky, kontrast, sklon, spojitost | `FontClassifier` |
| x‑výška / výška verzálek, výška verzálek / em | `CTFontGetXHeight`, `CTFontGetCapHeight` |
| Šířka (průměrná šířka a–z proti výšce x) | glyfy |
| Tmavost (podíl inkoustu v „nadh“) | glyfy, stejně jako měření patek |
| Rozsah řezů (tloušťky, kurzívy, variabilní osy) | `usWeightClass`, rodina |
| Pokrytí jazyků a funkce OpenType | `FontCoverage` |
| Písmolijna, designér, rok | tabulka `name` |

**Skóre dvojice (nadpis H, text T)** je vážený součet:

1. **Vhodnost pro text (T):**
   - středně velká x‑výška (0,48–0,56 em);
   - nízký až střední kontrast, normální šířka;
   - má Regular, Italic a Bold;
   - pokrývá jazyk ukázky.

   Skript, lomená písma, emoji a dekorativní písma jsou vyloučené.
2. **Vhodnost pro nadpis (H):** výraznost (odchylka od průměru knihovny v kontrastu, šířce a tmavosti). Nadpis smí být cokoli kromě emoji.
3. **Harmonie proporcí:** podobná x‑výška a výška verzálek, aby se v jednom řádku nerozjížděly, a příbuzná šířka.
4. **Kontrast, nebo shoda, ale ne konflikt:** to je jádro. Vzdálenost tvarů *d* (stejná metrika jako u učení skupin):
   - malá *d* znamená shodu: stejná rodina nebo superrodina, dobré;
   - velká *d* s jinou skupinou znamená kontrast: serif × grotesk, dobré;
   - střední *d* (dvě skoro stejné grotesky) znamená konflikt a dostane penalizaci.

   Křivka skóre má tvar „U“.
5. **Příbuznost:** bonus za stejnou písmolijnu, designéra nebo superrodinu (Sans + Serif se stejným kmenem jména). (Bonus za podobný rok vzniku zatím není.)
6. **Pokrytí:** obě písma musí pokrýt text ukázky. Jinak se dvojice nenabídne, ne jen sníží v pořadí.
7. **Učení:** 👍 a 👎 posunou váhy kritérií 1–5 pro tohoto uživatele (jednoduchá online logistická regrese s malým krokem a stropem). Navíc si zapamatují konkrétní dvojice.

Hledá se jen v knihovně a aktivních písmech, jedna rodina proti všem předpočítaným profilům. Výsledkem je nejvýš 30 návrhů, z jednoho designového kmene nejvýš 2. Předvýběr kandidátů pro tisíce rodin zatím není; až bude knihovna takhle velká, je potřeba změřit čas.

## Cesta k verzi 1.0

Revize 19. 12. 2026. Původní body 1–6 jsou hotové (ikona a logo, rozbalení rodiny a „Aa“, nastavení a rozsahy aktivace, glyfy a info, párování, chytré sady, písmolijny, automatická aktivace, Objevit). Zbývá dotáhnout spolehlivost a konzistenci.

1. ✅ **Aktivace bez překvapení** (hotovo 19. 12. 2026).
   - Blesk pracuje s celou rodinou, i když hledání ukazuje jen některé řezy.
   - Tři stavy: zapnuto, částečně (spodní polovina blesku), vypnuto. Klik na částečný stav zapne celou rodinu.
   - Zapnutí je všechno, nebo nic: když jeden soubor selže, už zapnuté se zase uvolní.
   - Po spuštění se zapamatovaná písma přečtou dřív, než je cokoli přepíše.
   - Písma zapnutá s rozsahem „Dokud běží Glyfontix“ (i automatickou aktivací) se evidují zvlášť a při ukončení se uvolní právě ona, ať je nastavení mezitím jakékoli.
   - Soubory z Finderu čekají ve frontě, dokud aplikace startuje nebo importuje.
   - Blesk má plochu 28 pt, VoiceOver ho čte podle akce (Aktivovat, Deaktivovat, Přidat a aktivovat, Probíhá…) a bublina říká zvolený rozsah.
2. **Úplný život písma v knihovně.**
   - Odebrání písma z knihovny (s deaktivací a odebráním z porovnání).
   - Import do obsazeného, ale nečitelného místa; jasné hlášení „nic k importu“.
   - Přehled duplicit s identitou souborů a možností vybrat, co ponechat.
3. **Konzistentní prohlížení.**
   - Typografická stupnice, rádiusy a mezery jako tokeny v `LibraryTheme` (DESIGN-AUDIT B).
   - Seznam zůstává při pokročilém hledání, viditelný fokus, návrat fokusu z inspektoru.
   - Znak přetečení u vzorků, jedno pojmenování „Detail“, správně vybraný tab u jednořezové rodiny.
   - Akcentový text s kontrastem 4,5 : 1 i na světlé ploše a v postranním panelu.
4. **Objevit a porovnání.**
   - Náhled vázaný na text, viditelná chyba obnovení, „V knihovně“ vs. „V macOS“, přesnější text souhlasu.
   - Porovnání: stejná pravidla pro duplicity u tlačítka i přetažení, osy svázané s kartou i po přeřazení.
5. **Ověření před vydáním.** Čeština i angličtina, světlý i tmavý režim, nejmenší okno, Objevit offline, restart a odhlášení, služba Finderu, řádek nabídek, VoiceOver. Pak aktualizovat COMPETITION.md.

**Hotovo mimo pořadí:** Podobná písma (tlačítko na kartě a klávesa S, 40 nejbližších rodin podle tvaru). Filtr podle tvaru (tloušťka, šířka, výška x, kontrast; i v chytrých sadách). Kompaktní řádek karty v úzkém okně.

**Po verzi 1.0:** sledované složky a indexování na místě, Fontshare, upozornění na nové verze v Objevit, rozbalená karta katalogu, tabulkový pohled, export glyfů, kontrola dokumentů, synchronizace a týmy. Samostatný vzorník `FamilySpecimen` nemá v aplikaci žádný vstup: buď ho odstranit, nebo mu dát konkrétní úlohu.
