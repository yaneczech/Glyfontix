# Releasing Glyfontix

`release.sh` builds the app in the Release configuration, signs it with a Developer ID certificate and the hardened runtime, submits it to Apple for notarization, staples the ticket, and zips the result to `dist/Glyfontix-<version>[-<label>].zip` with a `.sha256` file. It runs `Tools/run-checks.sh` first.

## One-time setup

1. **A "Developer ID Application" certificate** in your login keychain: Xcode → Settings → Accounts → your team → Manage Certificates → + → Developer ID Application. The script picks the first such certificate, or set `DEVELOPER_ID="Developer ID Application: …"`.
2. **Notary credentials** stored under a profile name (default `glyfontix-notary`). The password is an app-specific password from appleid.apple.com, not your Apple ID password:

   ```zsh
   xcrun notarytool store-credentials glyfontix-notary --apple-id <apple id> --team-id <team id> --password <app-specific password>
   ```

## Releasing

```zsh
Tools/Release/release.sh beta.1
```

The version comes from `MARKETING_VERSION` in the project; the label is only added to the file name. Before a new version, raise `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` and update `CHANGELOG.md`.

Verify the result on another Mac (or in another user account): unzip the download and open the app. Gatekeeper should let it run without a warning.

## Notes

- The Mac this was written on had no Developer ID certificate in its keychain, so the script has not been run end to end. Its syntax is checked (`bash -n`), and a hardened-runtime Release build was built and launched against an isolated library.
- Notarization usually takes a few minutes. If Apple rejects the build, `xcrun notarytool log <id> --keychain-profile glyfontix-notary` prints the reason.
- The app is not sandboxed and needs no entitlements.
