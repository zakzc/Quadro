#!/bin/bash
# Builds the Release app, checks its signature and entitlements, installs it into /Applications
# and writes dist/Quadro.dmg (the app plus an /Applications shortcut).
# Usage: scripts/release.sh [--no-install]
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

BUILD=build/release
APP="$BUILD/Build/Products/Release/Quadro.app"

pkill -x Quadro 2>/dev/null || true
xcodebuild -scheme Quadro -configuration Release -destination 'generic/platform=macOS' -derivedDataPath "$BUILD" \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO ENABLE_HARDENED_RUNTIME=YES build | tail -1

# Sign again with the app's own entitlements (ad hoc; no Developer ID is configured).
codesign --force --options runtime --entitlements Quadro.entitlements -s - "$APP"

codesign --verify --deep --strict "$APP"
ENT=$(codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -convert xml1 -o - - 2>/dev/null || true)
grep -q "com.apple.security.app-sandbox" <<<"$ENT" || { echo "sandbox entitlement missing" >&2; exit 1; }
if grep -q "get-task-allow" <<<"$ENT"; then echo "get-task-allow must not be in a release build" >&2; exit 1; fi
if grep -q "network" <<<"$ENT"; then echo "unexpected network entitlement" >&2; exit 1; fi
codesign -dv "$APP" 2>&1 | grep -q "runtime" || echo "warning: hardened runtime flag not set" >&2

if [ "${1:-}" != "--no-install" ]; then
  rm -rf /Applications/Quadro.app
  cp -R "$APP" /Applications/Quadro.app
  echo "Installed /Applications/Quadro.app"
fi

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
cp -R "$APP" "$STAGE/Quadro.app"
ln -s /Applications "$STAGE/Applications"
mkdir -p dist
rm -f dist/Quadro.dmg
hdiutil create -volname Quadro -srcfolder "$STAGE" -ov -format UDZO dist/Quadro.dmg >/dev/null
hdiutil verify dist/Quadro.dmg | tail -1
echo "Wrote dist/Quadro.dmg"
