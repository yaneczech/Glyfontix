#!/bin/bash
# Builds, signs with Developer ID, notarizes and zips Glyfontix for distribution.
#
#   Tools/Release/release.sh [label]      e.g.  Tools/Release/release.sh beta.1
#
# One-time setup (see README.md in this folder):
#   1. A "Developer ID Application" certificate in your login keychain.
#   2. Notary credentials stored under a profile name:
#        xcrun notarytool store-credentials glyfontix-notary --apple-id <id> --team-id <team> --password <app-specific password>
#
# Environment:
#   DEVELOPER_ID    signing identity (default: the first "Developer ID Application" in the keychain)
#   NOTARY_PROFILE  notarytool keychain profile (default: glyfontix-notary)
#   SKIP_CHECKS=1   do not run Tools/run-checks.sh first
set -euo pipefail

cd "$(dirname "$0")/../.."
root=$(pwd)
label="${1:-}"
profile="${NOTARY_PROFILE:-glyfontix-notary}"
# Outside the repository: a project in iCloud-synced Documents gets Finder/File Provider attributes on the .app,
# which codesign and notarization reject ("resource fork, Finder information, or similar detritus").
build="${BUILD_DIR:-${TMPDIR:-/tmp}/glyfontix-release}"
dist="$root/dist"

fail() { echo "error: $*" >&2; exit 1; }

identity="${DEVELOPER_ID:-}"
if [ -z "$identity" ]; then
    identity=$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' | head -1)
fi
[ -n "$identity" ] || fail "no 'Developer ID Application' certificate in the keychain. Create one in Xcode → Settings → Accounts → Manage Certificates."

xcrun notarytool history --keychain-profile "$profile" >/dev/null 2>&1 \
    || fail "notary profile '$profile' not found or not valid. Run: xcrun notarytool store-credentials $profile --apple-id <id> --team-id <team> --password <app-specific password>"

if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
    echo "warning: the working tree has uncommitted changes; the build will include them." >&2
fi

if [ "${SKIP_CHECKS:-0}" != 1 ]; then
    echo "→ Running checks"
    Tools/run-checks.sh
fi

version=$(xcodebuild -project Glyfontix.xcodeproj -scheme Glyfontix -configuration Release -showBuildSettings 2>/dev/null \
    | sed -n 's/^ *MARKETING_VERSION = //p' | head -1)
name="Glyfontix-${version}${label:+-$label}"

echo "→ Building $name with $identity"
rm -rf "$build"
xcodebuild -project Glyfontix.xcodeproj -scheme Glyfontix -configuration Release -destination 'generic/platform=macOS' -derivedDataPath "$build" \
    ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
    CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$identity" ENABLE_HARDENED_RUNTIME=YES CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
    OTHER_CODE_SIGN_FLAGS="--timestamp" build | tail -3
app="$build/Build/Products/Release/Glyfontix.app"
[ -d "$app" ] || fail "build produced no app"

echo "→ Verifying signature"
architectures=$(lipo -archs "$app/Contents/MacOS/Glyfontix")
[[ " $architectures " == *" arm64 "* && " $architectures " == *" x86_64 "* ]] \
    || fail "expected arm64 and x86_64, got $architectures"
codesign --verify --deep --strict --all-architectures --verbose=2 "$app"
# Not `codesign | grep -q`: grep exits early and pipefail would report a failure for a correct signature.
details=$(codesign -dv "$app" 2>&1)
[[ "$details" == *"flags="*"runtime"* ]] || fail "hardened runtime is not set"

entitlements=$(codesign -d --entitlements - "$app" 2>&1 || true)
[[ "$entitlements" != *get-task-allow* ]] || fail "the app requests com.apple.security.get-task-allow, which notarization rejects"

mkdir -p "$dist"
upload="$dist/$name-notarize.zip"
rm -f "$upload"
ditto -c -k --keepParent "$app" "$upload"

echo "→ Notarizing (this takes a few minutes)"
xcrun notarytool submit "$upload" --keychain-profile "$profile" --wait
xcrun stapler staple "$app"
xcrun stapler validate "$app"
spctl --assess --type execute --verbose=2 "$app"

final="$dist/$name.zip"
rm -f "$final" "$upload"
ditto -c -k --keepParent "$app" "$final"
# Only the file name, so the checksum can be checked anywhere.
(cd "$dist" && shasum -a 256 "$name.zip" | tee "$name.zip.sha256")
echo "✓ $final"
