#!/usr/bin/env bash
# Builds "Worktree Stacks.app" as a universal (Apple Silicon + Intel) app in build/.
#
#   ./build.sh              build
#   ./build.sh --install    build, then install to ~/Applications (quits a running copy first)
#
# Environment:
#   BUNDLE_ID       bundle identifier (default: local.worktree-stacks)
#   SIGN_IDENTITY   codesign identity (default: "-", ad hoc). Use your "Developer ID Application: …" to ship.
#   BUILD_NUMBER    CFBundleVersion (default: number of git commits, or 1)
#   ARCHS           architectures (default: "arm64 x86_64")
set -euo pipefail
cd "$(dirname "$0")"

VERSION="$(tr -d '[:space:]' < VERSION)"
BUNDLE_ID="${BUNDLE_ID:-local.worktree-stacks}"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
BUILD_NUMBER="${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}"
ARCHS="${ARCHS:-arm64 x86_64}"
OUT=build
APP="$OUT/Worktree Stacks.app"

for tool in swiftc lipo codesign iconutil; do
  command -v "$tool" >/dev/null || { echo "error: $tool not found. Install the Xcode command line tools: xcode-select --install" >&2; exit 1; }
done

rm -rf "$OUT"
mkdir -p "$OUT"
binaries=()
for arch in $ARCHS; do
  echo "== compiling $arch"
  swiftc -O -swift-version 5 -parse-as-library -target "$arch-apple-macos14.0" \
    -o "$OUT/WorktreeStacks-$arch" Sources/WorktreeStacks/*.swift
  binaries+=("$OUT/WorktreeStacks-$arch")
done

# The app is assembled and signed outside the project: in a folder synced by iCloud Drive,
# macOS adds Finder information to the bundle, and codesign rejects a bundle that has it.
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
STAGED="$WORK/$(basename "$APP")"

mkdir -p "$STAGED/Contents/MacOS" "$STAGED/Contents/Resources"
lipo -create -output "$STAGED/Contents/MacOS/WorktreeStacks" "${binaries[@]}"

if [ ! -f Resources/AppIcon.icns ]; then
  swift scripts/make-icon.swift "$OUT/AppIcon.iconset"
  iconutil -c icns "$OUT/AppIcon.iconset" -o Resources/AppIcon.icns
fi
cp Resources/AppIcon.icns "$STAGED/Contents/Resources/AppIcon.icns"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD_NUMBER/" -e "s/__BUNDLE_ID__/$BUNDLE_ID/" \
  Resources/Info.plist > "$STAGED/Contents/Info.plist"
plutil -lint "$STAGED/Contents/Info.plist" >/dev/null
xattr -cr "$STAGED"   # e.g. quarantine on a downloaded icon

timestamp=(--timestamp=none)
[ "$SIGN_IDENTITY" != "-" ] && timestamp=(--timestamp)
codesign --force --options runtime "${timestamp[@]}" --sign "$SIGN_IDENTITY" "$STAGED"
codesign --verify --strict "$STAGED"
echo "built: $APP  ($VERSION build $BUILD_NUMBER, $(lipo -archs "$STAGED/Contents/MacOS/WorktreeStacks"))"

if [ "${1:-}" = "--install" ]; then
  DEST="$HOME/Applications/Worktree Stacks.app"
  # Quit the menu bar app only; running stacks are separate processes and keep running.
  osascript -e "tell application id \"$BUNDLE_ID\" to quit" >/dev/null 2>&1 || true
  sleep 1
  mkdir -p "$HOME/Applications"
  rm -rf "$DEST"
  ditto --norsrc --noextattr "$STAGED" "$DEST"
  codesign --verify --strict "$DEST"
  echo "installed: $DEST"
  open "$DEST"
fi

# The copy in build/ is for scripts/release.sh, which signs and notarizes its own staged copy.
ditto --norsrc --noextattr "$STAGED" "$APP"
