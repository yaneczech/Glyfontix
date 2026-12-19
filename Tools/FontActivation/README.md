# Ověření aktivace písem v Illustratoru

`probe.swift` registruje soubor OTF nebo TTF přes Core Text v rozsahu aktuálního přihlášení. `illustrator.applescript` zkontroluje seznam písem v Illustratoru a v režimu `apply` použije řez v novém dočasném dokumentu, který zavře bez uložení.

## Postup

Začni s otevřeným Illustratorem a místní kopií zkušebního písma, které zatím není aktivní. Použij jeho PostScript název, například `SourceSerif4-Bold` pro `SourceSerif4-Bold.otf`. Po registraci přepni z jiné aplikace zpět do Illustratoru, aby obnovil seznam písem.

```zsh
cd Tools/FontActivation
probe_dir=$(mktemp -d)
xcrun swiftc -warnings-as-errors -target arm64-apple-macos14.0 probe.swift -o "$probe_dir/arm64"
xcrun swiftc -warnings-as-errors -target x86_64-apple-macos14.0 probe.swift -o "$probe_dir/x86_64"
lipo -create "$probe_dir/arm64" "$probe_dir/x86_64" -output "$probe_dir/font-activation-probe"

probe="$probe_dir/font-activation-probe"
font_file='/absolute/path/to/SourceSerif4-Bold.otf'
font_name='SourceSerif4-Bold'
osascript illustrator.applescript lookup "$font_name"
"$probe" activate "$font_file"
"$probe" visible "$font_name"
# Vrať se z jiné aplikace do Illustratoru.
osascript illustrator.applescript apply "$font_name"
"$probe" deactivate "$font_file"
# Vrať se z jiné aplikace do Illustratoru.
osascript illustrator.applescript lookup "$font_name"
```

První a poslední dotaz v Illustratoru mají vrátit `missing`. Příkaz `apply` má vrátit PostScript název použitého řezu. Pro ověření konkrétního původu řezu vypisuje `visible` také cestu k souboru, když ji Core Text poskytne.

## Výsledky

Na Apple Silicon (Mac14,5, macOS 27.3, Illustrator 31.0.1) se po návratu do již otevřeného Illustratoru podařilo použít statický OTF Source Serif 4 Bold, syntetický statický TTF a variabilní TTF Source Serif 4. Proces, který písmo registroval, už v okamžiku použití skončil a Illustrator zůstal ve stejném procesu. Po deaktivaci písmo zmizelo z Core Text hned a z Illustratoru po dalším přepnutí do aplikace. [Zdroj testovacích písem Adobe](https://github.com/adobe-fonts/source-serif/releases)

Při kolizi Core Text přijal dva soubory se stejným PostScript názvem. Kresbu nejprve poskytoval původní soubor a po jeho deaktivaci druhý. Úspěch volání registrace tedy sám o sobě nepotvrzuje, že systém vybral požadovanou verzi. Produkční aktivace má při zjištěné kolizi ověřit zdroj vybraného řezu a existující registrace automaticky neměnit.

Ověřeno je i sestavení univerzálního programu pro `arm64` a `x86_64` s minimální verzí macOS 14. Zbývá zopakovat průchod na fyzickém Intelu, ověřit macOS 14 a potvrdit zmizení aktivovaných písem po odhlášení a opětovném přihlášení.

## Regrese hromadné deaktivace

Test vkládá chybu na třetím souboru a kontroluje obnovení předchozích registrací v jejich původních rozsazích. Používá zkušební registr v paměti. Spouští se z kořene projektu v Zsh.

```zsh
test_dir=$(mktemp -d)
sources=(Glyfontix/*.swift)
sources=("${(@)sources:#Glyfontix/GlyfontixApp.swift}")
xcrun swiftc -swift-version 6 "${sources[@]}" Tools/FontActivation/deactivation-rollback.swift -o "$test_dir/check-deactivation"
"$test_dir/check-deactivation"
```
