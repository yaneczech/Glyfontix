# Verifying font activation in Illustrator

`probe.swift` registers an OTF or TTF file through Core Text for the current login session. `illustrator.applescript` checks Illustrator's font list and, in `apply` mode, uses the style in a new temporary document that it closes without saving.

## Procedure

Start with Illustrator open and a local copy of a test font that is not active yet. Use its PostScript name, for example `SourceSerif4-Bold` for `SourceSerif4-Bold.otf`. After registering, switch to Illustrator from another app so that it refreshes its font list.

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
# Switch back to Illustrator from another app.
osascript illustrator.applescript apply "$font_name"
"$probe" deactivate "$font_file"
# Switch back to Illustrator from another app.
osascript illustrator.applescript lookup "$font_name"
```

The first and last Illustrator lookups should return `missing`. `apply` should return the PostScript name of the style it used. To confirm where a style came from, `visible` also prints the file path when Core Text provides one.

## Results

On Apple Silicon (Mac14,5, macOS 27.3, Illustrator 31.0.1), after switching back to an already open Illustrator, it was possible to use the static OTF Source Serif 4 Bold, a synthetic static TTF and the variable TTF Source Serif 4. The process that registered the font had already exited when the font was used, and Illustrator stayed in the same process. After deactivation the font disappeared from Core Text at once and from Illustrator after the next switch into the app. [Adobe's test fonts](https://github.com/adobe-fonts/source-serif/releases)

On a collision Core Text accepted two files with the same PostScript name. The original file supplied the drawing first, and after it was deactivated the second one did. A successful registration call therefore does not by itself confirm that the system chose the requested version. When production activation detects a collision, it should check the source of the selected style and must not change existing registrations automatically.

Building a universal binary for `arm64` and `x86_64` with a minimum of macOS 14 was verified as well. Still to do: repeat the run on a physical Intel Mac, verify macOS 14, and confirm that activated fonts disappear after logging out and back in.

## Bulk deactivation regression

The test injects a failure on the third file and checks that the previous registrations are restored in their original scopes. It uses an in-memory test registry. Run it from the project root in Zsh.

```zsh
test_dir=$(mktemp -d)
sources=(Glyfontix/*.swift)
sources=("${(@)sources:#Glyfontix/GlyfontixApp.swift}")
xcrun swiftc -swift-version 6 "${sources[@]}" Tools/FontActivation/deactivation-rollback.swift -o "$test_dir/check-deactivation"
"$test_dir/check-deactivation"
```
