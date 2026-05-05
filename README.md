# Faceyourself

[![CI](https://github.com/keryilmaz/faceyourself/actions/workflows/ci.yml/badge.svg)](https://github.com/keryilmaz/faceyourself/actions/workflows/ci.yml)

![Faceyourself showing a live camera mirror over a social media feed](docs/assets/faceyourself-hero.png)

Faceyourself is a small macOS app that puts your own face back in view when you drift onto social media.

When a supported browser is focused on a configured social domain, Faceyourself opens a live mirrored camera pill near the MacBook notch or top-center of the active display. When you leave the site, the mirror hides and the camera session stops.

It is intentionally simple: no accounts, no recording, no cloud service, no analytics.

## Download

Public builds are distributed as notarized macOS DMGs through [GitHub Releases](https://github.com/keryilmaz/faceyourself/releases).

If no release is listed yet, build from source or check back once the first notarized DMG is published.

The app also includes `Check for Updates...` in the menu bar and settings, which opens the same Releases page. Automatic Sparkle updates are planned after the first signed appcast is published.

## What It Does

- Shows a floating mirrored camera preview while social browsing is active.
- Reads only the active browser URL through macOS Automation / AppleScript.
- Tracks total social-media time across browsing sessions.
- Shows a subtle timer and rotating nudge text over the camera view.
- Lets you pause detection, reset the timer, edit domains, open settings, and quit from the menu bar.
- Includes a first-run checklist for camera permission, browser automation, and a social-site test.
- Can appear in the Dock by default, with a setting to hide the Dock icon.
- Stops the camera when the overlay is hidden.

## Why

Social sites are very good at making time disappear. Faceyourself is a lightweight mirror and timer that gives you a small moment of awareness without blocking sites, judging you, or taking over your workflow.

## Privacy

Faceyourself is designed to stay local.

- Camera video is displayed locally and is not recorded or saved.
- The app does not upload video, URLs, timers, or settings.
- Browser detection uses AppleScript to read the active tab URL from supported browsers.
- URL matching happens locally against your configured domain list.

See [PRIVACY.md](PRIVACY.md) for the full privacy note.

## Supported Browsers

Faceyourself currently supports:

- Safari
- Safari Technology Preview
- Google Chrome, Chrome Beta, and Chrome Canary
- Arc
- Brave
- Microsoft Edge
- Chromium
- Opera
- Vivaldi
- Comet

Safari and Chromium-family browsers use different AppleScript APIs, so support may vary for unusual browser builds.

## Known Limitations

- Faceyourself needs macOS Camera permission before it can show the mirror.
- Faceyourself needs macOS Automation permission for each browser it reads.
- Browser detection depends on Safari and Chromium AppleScript support.
- If another app owns the camera, macOS may prevent Faceyourself from starting its camera session.
- External displays, clamshell mode, Continuity Camera, Center Stage, and Studio Display cameras can behave differently across macOS versions.

## Default Social Domains

The default list includes:

- `instagram.com`
- `tiktok.com`
- `x.com`
- `twitter.com`
- `reddit.com`
- `youtube.com`
- `facebook.com`
- `threads.net`
- `linkedin.com`
- `pinterest.com`

You can edit this list in the app settings.

## Requirements

- macOS 14 or newer
- Xcode 15 or newer for local development
- XcodeGen for regenerating the Xcode project

```sh
brew install xcodegen
```

## Build From Source

Clone the repo, generate the project, and run the test suite:

```sh
git clone https://github.com/keryilmaz/faceyourself.git
cd faceyourself
xcodegen generate
xcodebuild test -scheme Faceyourself -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO
```

Open `Faceyourself.xcodeproj` in Xcode to run the app locally.

The public project does not hard-code a Developer Team ID. If Xcode asks for signing when running locally, choose your own development team in Xcode.

## Create a Local DMG

For local testing:

```sh
./scripts/create-dmg.sh
```

The DMG is written to `dist/Faceyourself.dmg` with a SHA-256 checksum next to it.

## Create a Signed Release DMG

Public direct-download builds should be signed and notarized with a paid Apple Developer account. The app is configured for Developer ID distribution with Hardened Runtime, camera access, Apple Events access, and no App Sandbox for v1.

To build a signed DMG:

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./scripts/create-dmg.sh
```

To build, sign, notarize, staple, and verify:

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARIZE=1 \
NOTARY_PROFILE="faceyourself-notary" \
./scripts/create-dmg.sh
```

The notarized DMG is written to `dist/Faceyourself.dmg`.

## Project Structure

```text
Faceyourself/       macOS app target: AppKit, SwiftUI, camera overlay, menu bar, settings
FaceyourselfCore/   Testable core logic: domains, browser reading, monitor state, timer, text
FaceyourselfTests/  Unit tests
scripts/            Release packaging helpers
project.yml         XcodeGen project definition
```

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for setup details.

Good first areas:

- Browser compatibility fixes
- Camera edge cases across displays and external cameras
- Overlay animation polish
- Accessibility improvements
- Cleaner release automation
- More focused tests around monitor behavior and timer state

Before opening a pull request, run:

```sh
xcodegen generate
xcodebuild test -scheme Faceyourself -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO
```

## License

Faceyourself is open source under the MIT License. See [LICENSE](LICENSE).
