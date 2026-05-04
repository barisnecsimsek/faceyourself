# Faceyourself

Faceyourself is a macOS menu-bar app that shows a small mirrored camera preview near the notch while you browse configured social media domains in Safari or Chromium-family browsers. When you leave those domains, the overlay hides and the camera session stops.

## Build

```sh
xcodegen generate
xcodebuild test -scheme Faceyourself -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO
```

Open `Faceyourself.xcodeproj` in Xcode to run the app locally.

## Permissions

The first-run setup window checks:

- Camera access, used for the local live preview.
- Browser Automation access, used to read the active browser tab URL through AppleScript.

The app is configured as a direct-download macOS app with Hardened Runtime, camera and Apple Events entitlements, and no App Sandbox for v1.

## Supported Browsers

Safari, Safari Technology Preview, Chrome, Chrome Beta/Canary, Arc, Brave, Microsoft Edge, Chromium, Opera, and Vivaldi are wired through AppleScript adapters.
