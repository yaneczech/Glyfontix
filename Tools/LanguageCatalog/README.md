# Language catalog

The app bundles a derived catalog of Latin-script orthographies from Hyperglot and Unicode CLDR. The generator first expands rule inheritance in Hyperglot, then fills in missing profiles from CLDR's exemplar character sets. Coverage is checked per style, using the basic orthographic characters and the diacritical marks a language needs.

## Refreshing the data

In a Python 3.12 environment, install Hyperglot from revision `12d0c093c800a3966e0fd84f60b492cb670696d3` together with the `pyicu` and `pycountry` packages. PyICU needs local ICU development libraries. Download the archives `cldr-core@48.1.0` and `cldr-misc-full@48.1.0` from npm. From the project root, run:

```sh
python Tools/LanguageCatalog/generate.py cldr-core-48.1.0.tgz cldr-misc-full-48.1.0.tgz Glyfontix/Resources/LatinLanguages.json
```

When you change the source versions, also update the licence notice in `Glyfontix/Resources/LanguageData.txt` and the bundled licences. The app loads the JSON straight from the bundle and needs neither Python nor a network connection.
