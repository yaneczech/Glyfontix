# Jazykový katalog

Aplikace přibaluje odvozený katalog latinkových pravopisů z Hyperglotu a Unicode CLDR. Generátor nejprve rozbalí dědičnost pravidel v Hyperglotu, pak doplní chybějící profily ze základních znakových sad CLDR. Ověření pokrytí je po jednotlivých řezech a používá základní pravopisné znaky a potřebná diakritická znaménka.

## Obnovení dat

V prostředí Python 3.12 nainstalujte Hyperglot z revize `12d0c093c800a3966e0fd84f60b492cb670696d3` a balíčky `pyicu` a `pycountry`. PyICU potřebuje lokální vývojové knihovny ICU. Stáhněte archiv `cldr-core@48.1.0` a `cldr-misc-full@48.1.0` z npm. Z kořene projektu spusťte:

```sh
python Tools/LanguageCatalog/generate.py cldr-core-48.1.0.tgz cldr-misc-full-48.1.0.tgz Glyfontix/Resources/LatinLanguages.json
```

Při změně zdrojových verzí aktualizujte také licenční oznámení v `Glyfontix/Resources/LanguageData.txt` a přiložené licence. Aplikace načítá JSON přímo z balíčku a nevyžaduje Python ani připojení k síti.
