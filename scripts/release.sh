#!/usr/bin/env bash
# Builds a signed, notarized, stapled DMG for distribution outside the Mac App Store.
#
# One-time setup:
#   1. A "Developer ID Application" certificate in your keychain (Xcode → Settings → Accounts → Manage Certificates).
#   2. Notary credentials stored in the keychain:
#        xcrun notarytool store-credentials worktree-stacks \
#          --apple-id you@example.com --team-id TEAMID --password <app-specific password>
#
# Then:
#   DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)" \
#   NOTARY_PROFILE=worktree-stacks \
#   BUNDLE_ID=com.yourname.worktree-stacks \
#   scripts/release.sh
#
# Output: build/WorktreeStacks-<version>.dmg and its .sha256.
set -euo pipefail
cd "$(dirname "$0")/.."

: "${DEVELOPER_ID:?Set DEVELOPER_ID to your \"Developer ID Application: …\" signing identity}"
: "${NOTARY_PROFILE:?Set NOTARY_PROFILE to a notarytool keychain profile (see the top of this script)}"
: "${BUNDLE_ID:?Set BUNDLE_ID to a reverse-DNS identifier you own, e.g. com.yourname.worktree-stacks}"

VERSION="$(tr -d '[:space:]' < VERSION)"
APP="build/Worktree Stacks.app"
DMG="build/WorktreeStacks-$VERSION.dmg"

SIGN_IDENTITY="$DEVELOPER_ID" BUNDLE_ID="$BUNDLE_ID" ./build.sh

# Notarize and package a copy outside the project: in a folder synced by iCloud Drive, macOS adds
# Finder information to the app bundle, which breaks its signature.
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
STAGE="$WORK/dmg"
STAGED="$STAGE/$(basename "$APP")"
mkdir -p "$STAGE"
ditto --norsrc --noextattr "$APP" "$STAGED"
codesign --verify --strict "$STAGED"

echo "== notarizing the app"
ditto -c -k --keepParent "$STAGED" "$WORK/app.zip"
xcrun notarytool submit "$WORK/app.zip" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$STAGED"
spctl --assess --type execute --verbose "$STAGED"

echo "== building the DMG"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "Worktree Stacks $VERSION" -srcfolder "$STAGE" -ov -format UDZO "$WORK/release.dmg" >/dev/null
codesign --force --timestamp --sign "$DEVELOPER_ID" "$WORK/release.dmg"

echo "== notarizing the DMG"
xcrun notarytool submit "$WORK/release.dmg" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$WORK/release.dmg"
spctl --assess --type open --context context:primary-signature --verbose "$WORK/release.dmg"

rm -rf "$APP" "$DMG"
ditto --norsrc --noextattr "$STAGED" "$APP"   # the stapled app
mv "$WORK/release.dmg" "$DMG"
(cd "$(dirname "$DMG")" && shasum -a 256 "$(basename "$DMG")") | tee "$DMG.sha256"
echo "release: $DMG"
