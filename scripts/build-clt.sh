#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="/Users/barissimsek/Desktop/faceyourself"
APP_NAME="Faceyourself"
BUNDLE_ID="com.faceyourself.Faceyourself"
DEPLOYMENT_TARGET="14.0"
SDK_PATH="$(xcrun --sdk macosx --show-sdk-path)"
ARCH="$(uname -m)"
TARGET="${ARCH}-apple-macosx${DEPLOYMENT_TARGET}"
BUILD_DIR="$ROOT_DIR/build/clt"
APP_PATH="$BUILD_DIR/$APP_NAME.app"
CONTENTS="$APP_PATH/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"
FW_DIR="$CONTENTS/Frameworks"
CORE_NAME="FaceyourselfCore"
CORE_FW="$FW_DIR/$CORE_NAME.framework"
ENTITLEMENTS="$ROOT_DIR/Faceyourself/Resources/Faceyourself.entitlements"

echo "==> swiftc: $(xcrun --sdk macosx swiftc --version | head -1)"
echo "==> target: $TARGET"
rm -rf "$BUILD_DIR"
mkdir -p "$MACOS_DIR" "$RES_DIR" "$CORE_FW/Versions/A/Resources" "$CORE_FW/Versions/A/Modules/$CORE_NAME.swiftmodule"

echo "==> Compiling $CORE_NAME framework"
xcrun --sdk macosx swiftc \
  -emit-library -emit-module \
  -module-name "$CORE_NAME" \
  -target "$TARGET" -sdk "$SDK_PATH" -O \
  -emit-module-path "$CORE_FW/Versions/A/Modules/$CORE_NAME.swiftmodule/$ARCH.swiftmodule" \
  -o "$CORE_FW/Versions/A/$CORE_NAME" \
  -Xlinker -install_name -Xlinker "@rpath/$CORE_NAME.framework/Versions/A/$CORE_NAME" \
  "$ROOT_DIR/$CORE_NAME"/*.swift

ln -sf A "$CORE_FW/Versions/Current"
ln -sf "Versions/Current/$CORE_NAME" "$CORE_FW/$CORE_NAME"
ln -sf Versions/Current/Modules "$CORE_FW/Modules"
ln -sf Versions/Current/Resources "$CORE_FW/Resources"
cat > "$CORE_FW/Versions/A/Resources/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.faceyourself.FaceyourselfCore</string>
<key>CFBundleName</key><string>$CORE_NAME</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
</dict></plist>
PLIST

echo "==> Compiling $APP_NAME executable"
xcrun --sdk macosx swiftc \
  -target "$TARGET" -sdk "$SDK_PATH" -O \
  -F "$FW_DIR" \
  -I "$CORE_FW/Versions/A/Modules/$CORE_NAME.swiftmodule" \
  -framework "$CORE_NAME" \
  -Xlinker -rpath -Xlinker "@executable_path/../Frameworks" \
  -o "$MACOS_DIR/$APP_NAME" \
  "$ROOT_DIR/Faceyourself"/*.swift
echo "==> Building AppIcon.icns"
ICONSET_SRC="$ROOT_DIR/Faceyourself/Resources/Assets.xcassets/AppIcon.appiconset"
ICONSET_TMP="$BUILD_DIR/AppIcon.iconset"; mkdir -p "$ICONSET_TMP"
cp "$ICONSET_SRC"/icon_*.png "$ICONSET_TMP"/
ICON_KEY=""
if iconutil -c icns "$ICONSET_TMP" -o "$RES_DIR/AppIcon.icns" 2>/dev/null; then
  ICON_KEY="<key>CFBundleIconFile</key><string>AppIcon</string>"
  echo "    icon ok"
else echo "    icon skipped"; fi

echo "==> Info.plist"
cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleExecutable</key><string>$APP_NAME</string>
<key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleName</key><string>$APP_NAME</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
$ICON_KEY
<key>LSMinimumSystemVersion</key><string>$DEPLOYMENT_TARGET</string>
<key>NSAppleEventsUsageDescription</key><string>Faceyourself reads the active browser URL so it can show the camera overlay only on configured social media sites.</string>
<key>NSCameraUsageDescription</key><string>Faceyourself shows a live local camera preview while you browse configured social media sites. It does not record or save video.</string>
<key>NSCameraUseContinuityCameraDeviceType</key><true/>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
printf 'APPL????' > "$CONTENTS/PkgInfo"

echo "==> Signing"
codesign --force --sign - "$CORE_FW"
codesign --force --sign - --entitlements "$ENTITLEMENTS" "$APP_PATH"
codesign --verify --deep --strict --verbose=2 "$APP_PATH"

echo "==> DMG"
DIST_DIR="$ROOT_DIR/dist"; DMG_ROOT="$DIST_DIR/dmg-root"; DMG_PATH="$DIST_DIR/$APP_NAME.dmg"
rm -rf "$DMG_ROOT"; mkdir -p "$DMG_ROOT" "$DIST_DIR"
cp -R "$APP_PATH" "$DMG_ROOT/"; ln -s /Applications "$DMG_ROOT/Applications"
rm -f "$DMG_PATH" "$DMG_PATH.sha256"
hdiutil create -volname "$APP_NAME" -srcfolder "$DMG_ROOT" -ov -format UDZO "$DMG_PATH" >/dev/null
hdiutil verify "$DMG_PATH" >/dev/null
shasum -a 256 "$DMG_PATH" > "$DMG_PATH.sha256"
echo "==> done"
