#!/bin/zsh
# Adds every localizable string from the source code to Glyfontix/Resources/Localizable.xcstrings,
# with the developer comments, and marks strings that disappeared from the code as stale.
# Existing translations are kept. Building in Xcode does the same automatically.
set -euo pipefail
root=${0:A:h:h:h}
derived=$(mktemp -d)
trap 'rm -rf "$derived"' EXIT
xcodebuild -project "$root/Glyfontix.xcodeproj" -scheme Glyfontix -configuration Debug \
  -derivedDataPath "$derived" SWIFT_EMIT_LOC_STRINGS=YES build -quiet
args=()
for file in "$derived"/Build/Intermediates.noindex/Glyfontix.build/**/*.stringsdata(N); do
  args+=(--stringsdata "$file")
done
xcrun xcstringstool sync "$root/Glyfontix/Resources/Localizable.xcstrings" "${args[@]}"
echo "Catalogue is up to date: Glyfontix/Resources/Localizable.xcstrings"
