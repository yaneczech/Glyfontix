# Vydání Glyfontixu

`release.sh` sestaví aplikaci v konfiguraci Release, podepíše ji certifikátem Developer ID s Hardened Runtime, pošle ji k notarizaci Applu, přilepí k ní notarizační lístek a zabalí ji do `dist/Glyfontix-<verze>[-<štítek>].zip` se souborem `.sha256`. Předtím spustí `Tools/run-checks.sh`.

## Jednorázová příprava

1. **Certifikát** „Developer ID Application“ v přihlašovacím klíčence: Xcode → Settings → Accounts → tým → Manage Certificates → + → Developer ID Application. Skript najde první takový certifikát, nebo použij `DEVELOPER_ID="Developer ID Application: …"`.
2. **Notarizační přístup** pod názvem profilu (výchozí `glyfontix-notary`). Heslo je heslo pro konkrétní aplikaci z appleid.apple.com, ne heslo k Apple ID:

   ```zsh
   xcrun notarytool store-credentials glyfontix-notary --apple-id <apple id> --team-id <team id> --password <heslo pro aplikaci>
   ```

## Vydání

```zsh
Tools/Release/release.sh beta.1
```

Číslo verze se bere z `MARKETING_VERSION` v projektu; štítek se jen přidá k názvu souboru. Před novou verzí zvedni `MARKETING_VERSION` a `CURRENT_PROJECT_VERSION` a doplň `CHANGELOG.md`.

Výsledek ověř na jiném Macu (nebo v jiném uživatelském účtu): stažený zip rozbal, otevři aplikaci a Gatekeeper ji má pustit bez varování.

## Poznámky

- Tento Mac zatím nemá žádný certifikát Developer ID v klíčence, proto skript tady nebyl spuštěn. Syntaxe je ověřená (`bash -n`) a Release build s Hardened Runtime byl sestaven a spuštěn nad izolovanou knihovnou.
- Notarizace trvá obvykle několik minut. Při odmítnutí vypíše `xcrun notarytool log <id> --keychain-profile glyfontix-notary` důvod.
- Aplikace není v sandboxu a nepotřebuje žádná entitlements.
