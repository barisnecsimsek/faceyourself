# Contributing

Thanks for considering a contribution to Faceyourself.

## Development Setup

Requirements:

- macOS 14 or newer
- Xcode 15 or newer
- XcodeGen

Install XcodeGen:

```sh
brew install xcodegen
```

Generate the Xcode project:

```sh
xcodegen generate
```

Open `Faceyourself.xcodeproj` in Xcode to run the app locally.

## Tests

Run the unit test suite before opening a pull request:

```sh
xcodegen generate
xcodebuild test -scheme Faceyourself -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO
```

## Code Signing

The public project does not hard-code a Developer Team ID.

For local Xcode runs, select your own team in Xcode if signing is required. For release packaging, use the environment variables documented in `README.md` and `scripts/create-dmg.sh`.

## Pull Requests

Good pull requests are small, focused, and include tests when changing behavior in `FaceyourselfCore`.

Useful areas:

- browser compatibility
- camera edge cases
- display and notch positioning
- overlay animation polish
- accessibility
- release automation
- tests for timer, domain, and monitor behavior

## Bug Reports

Camera and browser automation bugs are often environment-specific. Please include:

- macOS version
- Mac model
- display setup
- camera in use
- browser and version
- whether camera and automation permissions are granted
- steps to reproduce
