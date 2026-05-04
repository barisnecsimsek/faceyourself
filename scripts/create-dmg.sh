#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="Faceyourself"
SCHEME="${SCHEME:-Faceyourself}"
CONFIGURATION="${CONFIGURATION:-Release}"
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
NOTARIZE="${NOTARIZE:-0}"
NOTARY_PROFILE="${NOTARY_PROFILE:-faceyourself-notary}"

DERIVED_DATA_DIR="$ROOT_DIR/build/DerivedData"
DIST_DIR="$ROOT_DIR/dist"
DMG_ROOT="$DIST_DIR/dmg-root"
APP_PATH="$DERIVED_DATA_DIR/Build/Products/$CONFIGURATION/$APP_NAME.app"
ENTITLEMENTS="$ROOT_DIR/Faceyourself/Resources/Faceyourself.entitlements"
DMG_PATH="$DIST_DIR/$APP_NAME.dmg"
NOTARY_ZIP_PATH="$DIST_DIR/$APP_NAME-notary.zip"

if [[ "$NOTARIZE" == "1" && "$SIGN_IDENTITY" == "-" ]]; then
  echo "NOTARIZE=1 requires SIGN_IDENTITY to be a Developer ID Application certificate." >&2
  echo "Example: SIGN_IDENTITY=\"Developer ID Application: Your Name (TEAMID)\" NOTARIZE=1 ./scripts/create-dmg.sh" >&2
  exit 1
fi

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

if [[ "$NOTARIZE" == "1" ]]; then
  echo "==> Creating notarization archive for app"
  rm -f "$NOTARY_ZIP_PATH"
  ditto -c -k --keepParent "$APP_PATH" "$NOTARY_ZIP_PATH"

  echo "==> Notarizing app archive with keychain profile: $NOTARY_PROFILE"
  xcrun notarytool submit "$NOTARY_ZIP_PATH" \
    --keychain-profile "$NOTARY_PROFILE" \
    --wait

  echo "==> Stapling notarization ticket to app"
  xcrun stapler staple "$APP_PATH"
  xcrun stapler validate "$APP_PATH"
  spctl --assess --type execute --verbose=4 "$APP_PATH"
fi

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

if [[ "$NOTARIZE" == "1" ]]; then
  echo "==> Signing DMG"
  codesign --force --sign "$SIGN_IDENTITY" "$DMG_PATH"
  codesign --verify --verbose=2 "$DMG_PATH"

  echo "==> Notarizing DMG with keychain profile: $NOTARY_PROFILE"
  xcrun notarytool submit "$DMG_PATH" \
    --keychain-profile "$NOTARY_PROFILE" \
    --wait

  echo "==> Stapling notarization ticket to DMG"
  xcrun stapler staple "$DMG_PATH"
  xcrun stapler validate "$DMG_PATH"
  spctl --assess --type open --context context:primary-signature --verbose=4 "$DMG_PATH"
fi

hdiutil verify "$DMG_PATH"
shasum -a 256 "$DMG_PATH" > "$DMG_PATH.sha256"

echo "==> Wrote $DMG_PATH"
cat "$DMG_PATH.sha256"
