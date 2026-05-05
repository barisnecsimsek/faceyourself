# Privacy

Faceyourself is built to be local-first.

## Camera

Faceyourself requests camera access so it can show a live mirrored preview near the notch or top-center of your display while social browsing is active.

The app does not record, save, upload, stream, or analyze camera video. The camera session starts when the overlay is visible and stops when the overlay hides.

## Browser Automation

Faceyourself requests macOS Automation permission so it can read the active URL from supported browsers through AppleScript.

The app uses this URL only to decide whether the current tab matches your configured social domains. URL matching happens locally on your Mac.

## Data Stored Locally

Faceyourself stores app settings in macOS `UserDefaults`, including:

- configured social domains
- pause/resume state
- Dock icon preference
- setup completion state
- accumulated social browsing timer

## What Is Not Collected

Faceyourself does not collect or transmit:

- camera video
- screenshots
- browsing history
- active URLs
- social timer data
- analytics
- crash reports
- personal identifiers

## Network Access

Faceyourself does not need a network service to work. Browser URL detection, domain matching, camera preview, and timer tracking all happen locally.

## Permissions You Can Revoke

You can revoke camera or browser automation permissions at any time in macOS System Settings:

- Privacy & Security -> Camera
- Privacy & Security -> Automation

If camera access is revoked, the mirror cannot appear. If browser automation access is revoked, Faceyourself cannot detect matching social sites.
