# Překlady Glyfontixu

Všechny texty rozhraní jsou v jednom souboru: [`Glyfontix/Resources/Localizable.xcstrings`](Glyfontix/Resources/Localizable.xcstrings) (String Catalog). Zdrojovým jazykem je čeština. Klíčem každého textu je jeho české znění a každý text má poznámku pro překladatele, která říká, kde se v aplikaci objeví a co znamenají zástupné symboly.

Teď jsou hotové jazyky **čeština** a **angličtina**.

## Pro překladatele

### Přidání jazyka v Xcode

1. Otevřete `Glyfontix.xcodeproj` a v navigátoru vyberte `Localizable.xcstrings`.
2. Dole klikněte na **+** a vyberte jazyk.
3. Projděte texty. Sloupec **Comment** popisuje kontext. Stav každého textu (nový, přeložený, potřebuje kontrolu) ukazuje Xcode.
4. Ověřte vzhled: **Product → Scheme → Edit Scheme… → Run → Options → App Language**.

### Přidání jazyka bez Xcode (XLIFF)

Překladatelský nástroj (Crowdin, Lokalise, Poedit, memoQ…) dostane standardní soubor XLIFF:

```sh
xcodebuild -exportLocalizations -project Glyfontix.xcodeproj -localizationPath Localizations -exportLanguage de
```

Hotový překlad vrátíte zpět:

```sh
xcodebuild -importLocalizations -project Glyfontix.xcodeproj -localizationPath Localizations/de.xcloc
```

Nový jazyk pak ještě přidejte do `knownRegions` v projektu. V Xcode to udělá tlačítko **+** v kroku 2.

### Na co dát pozor

- **Zástupné symboly** `%@` (text) a `%lld` (číslo) musí v překladu zůstat. Jejich pořadí můžete změnit, pokud to jazyk vyžaduje (`%1$@`, `%2$lld`).
- **Počty** („%lld rodin“, „%lld řezů“, „%lld souborů“) mají tvary podle čísla. V Xcode zvolte **Vary by Plural** a vyplňte tvary, které jazyk má. Čeština potřebuje tři tvary (1 rodina · 2 rodiny · 5 rodin) a „many“ pro desetinná čísla (1,5 rodiny).
- **Odborné názvy** OpenType, Unicode, Core Text, OTF, TTF a kódy funkcí jako `liga` nebo `ss01` nechte beze změny. Poznámka u textu na to upozorní.
- **Příklady v polích** (třeba „ď ť ů €“) nahraďte znaky typickými pro váš jazyk.
- **Název aplikace** Glyfontix se nepřekládá.

## Pro vývojáře

Pravidlo je jedno: **každý text, který uvidí uživatel, se zapisuje jako**

```swift
String(localized: "České znění", comment: "Kde se text objeví a co znamenají %@ / %lld")
```

- Komentář píšeme anglicky, aby mu rozuměl každý překladatel.
- Text, který se nepřekládá (čísla, názvy písem, technické hodnoty), patří do `Text(verbatim:)`.
- Počty nikdy nesestavujte z čísla a pevného slova. Přidejte funkci do `Plural` v [`LibraryTheme.swift`](Glyfontix/LibraryTheme.swift) a v katalogu jí dejte plurálové tvary.
- Nový text se do katalogu dostane sám při sestavení v Xcode. Z příkazové řádky katalog obnovíte skriptem:

  ```sh
  Tools/Localization/sync.sh
  ```

  Existující překlady skript zachová. Texty, které z kódu zmizely, označí jako zastaralé.

## Ukázkové věty v náhledu

Pokud uživatel nezadá vlastní text náhledu, každá karta vybere první větu z [`SampleText.swift`](Glyfontix/SampleText.swift), kterou dané písmo **celou** pokrývá. Přednost mají jazyky nastavené v macOS, pak zbytek seznamu. Když písmo nepokryje žádnou větu, zobrazí se řada znaků, které písmo skutečně obsahuje. Ukázka tak nikdy nepotřebuje náhradní písmo.

### Jazyk sazby

Každá ukázková věta nese kód jazyka a náhled ho předá Core Textu (`kCTLanguageAttributeName`). Díky tomu se použijí lokalizované tvary písma (OpenType `locl`). Jde například o srbskou a bulharskou cyrilici, rumunské ș ț s čárkou, turecké i, nizozemské IJ, katalánské l·l a japonské nebo čínské tvary znaků Han. Složité skripty (arabské napojování, indické ligatury, thajská diakritika) a obousměrný text sází Core Text sám. Pravolevé jazyky se zarovnají doprava.

U vlastního textu se jazyk rozpozná automaticky (`TextLanguage.detect`). Když si rozpoznávání není jisté, jazyk se nenastaví a použijí se výchozí tvary. Špatně zvolený jazyk by byl horší než žádný. Jazyk jde nastavit i ručně v nabídce na konci pole pro text náhledu.

Ukázkové věty jsou obsah, ne texty rozhraní, takže se nepřekládají. Pro nový jazyk stačí do seznamu přidat jeho větu s kódem jazyka. Volba jazyka v nabídce pole pro text náhledu zároveň vloží jeho ukázkovou větu, pokud pole neobsahuje vlastní text.
