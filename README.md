# Faceyourself

Faceyourself is a macOS app that shows a small mirrored camera preview near the notch while you browse configured social media domains in Safari or Chromium-family browsers. It appears in the Dock by default, also keeps a menu-bar control for quick access, and can hide its Dock icon from Settings. When you leave those domains, the overlay hides and the camera session stops.

## Build

```sh
xcodegen generate
xcodebuild test -scheme Faceyourself -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO
```

Open `Faceyourself.xcodeproj` in Xcode to run the app locally.

## Create a DMG

```sh
./scripts/create-dmg.sh
```

The DMG is written to `dist/Faceyourself.dmg` with a SHA-256 checksum next to it. By default the script ad-hoc signs the app without Hardened Runtime, which is useful for local testing but not enough for polished public distribution. To sign with a Developer ID certificate and enable Hardened Runtime, run:

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./scripts/create-dmg.sh
```

Notarization is still a separate release step.

## Permissions

The first-run setup window checks:

- Camera access, used for the local live preview.
- Browser Automation access, used to read the active browser tab URL through AppleScript.

The app is configured as a direct-download macOS app with Hardened Runtime, camera and Apple Events entitlements, and no App Sandbox for v1.

## Supported Browsers

Safari, Safari Technology Preview, Chrome, Chrome Beta/Canary, Arc, Brave, Microsoft Edge, Chromium, Opera, and Vivaldi are wired through AppleScript adapters.
