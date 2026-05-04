#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Faceyourself"
SCHEME="${SCHEME:-Faceyourself}"
CONFIGURATION="${CONFIGURATION:-Release}"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

DERIVED_DATA_DIR="$ROOT_DIR/build/DerivedData"
DIST_DIR="$ROOT_DIR/dist"
DMG_ROOT="$DIST_DIR/dmg-root"
APP_PATH="$DERIVED_DATA_DIR/Build/Products/$CONFIGURATION/$APP_NAME.app"
ENTITLEMENTS="$ROOT_DIR/Faceyourself/Resources/Faceyourself.entitlements"
DMG_PATH="$DIST_DIR/$APP_NAME.dmg"

echo "==> Generating Xcode project"
if command -v xcodegen >/dev/null 2>&1; then
  xcodegen generate --spec "$ROOT_DIR/project.yml"
else
  echo "xcodegen is required to regenerate the project. Install it with: brew install xcodegen" >&2
  exit 1
fi

echo "==> Building $APP_NAME ($CONFIGURATION)"
rm -rf "$DERIVED_DATA_DIR" "$DMG_ROOT"
mkdir -p "$DIST_DIR" "$DMG_ROOT"

xcodebuild build \
  -scheme "$SCHEME" \
  -configuration "$CONFIGURATION" \
  -destination "platform=macOS" \
  -derivedDataPath "$DERIVED_DATA_DIR" \
  CODE_SIGNING_ALLOWED=NO

if [[ ! -d "$APP_PATH" ]]; then
  echo "Expected app was not produced at: $APP_PATH" >&2
  exit 1
fi

USE_RUNTIME=0
if [[ "$SIGN_IDENTITY" != "-" ]]; then
  USE_RUNTIME=1
fi

echo "==> Signing app with identity: $SIGN_IDENTITY"
if [[ "$USE_RUNTIME" == "0" ]]; then
  echo "==> Ad-hoc signing without hardened runtime for local testing"
else
  echo "==> Hardened runtime enabled for Developer ID signing"
fi

if [[ -d "$APP_PATH/Contents/Frameworks" ]]; then
  while IFS= read -r framework; do
    if [[ "$USE_RUNTIME" == "1" ]]; then
      codesign --force --sign "$SIGN_IDENTITY" --options runtime "$framework"
    else
      codesign --force --sign "$SIGN_IDENTITY" "$framework"
    fi
  done < <(find "$APP_PATH/Contents/Frameworks" -maxdepth 1 -type d -name "*.framework" -print)
fi

if [[ "$USE_RUNTIME" == "1" ]]; then
  codesign \
    --force \
    --sign "$SIGN_IDENTITY" \
    --entitlements "$ENTITLEMENTS" \
    --options runtime \
    "$APP_PATH"
else
  codesign \
    --force \
    --sign "$SIGN_IDENTITY" \
    --entitlements "$ENTITLEMENTS" \
    "$APP_PATH"
fi

codesign --verify --deep --strict --verbose=2 "$APP_PATH"

echo "==> Creating DMG"
cp -R "$APP_PATH" "$DMG_ROOT/"
ln -s /Applications "$DMG_ROOT/Applications"

rm -f "$DMG_PATH" "$DMG_PATH.sha256"
hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$DMG_ROOT" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

shasum -a 256 "$DMG_PATH" > "$DMG_PATH.sha256"

echo "==> Wrote $DMG_PATH"
cat "$DMG_PATH.sha256"
