# Nimaz engineering guide

## Product

Nimaz is a personal, menu-bar-only macOS app for prayer times in Islamabad.

- Target macOS 26 (Tahoe) and the current Swift toolchain.
- Calculate times locally; the app must not require a prayer-time API, network access, or location permission.
- Use Islamabad coordinates and the `Asia/Karachi` time zone explicitly.
- Treat calculation method and Asr madhab as user-visible religious choices. Never silently change them.
- Default the first-run controls to University of Islamic Sciences, Karachi and Hanafi, but require the user to confirm setup.

## Architecture

- Keep prayer calculation, schedule selection, and countdown formatting in a UI-independent core target.
- Keep SwiftUI/AppKit and per-user LaunchAgent integration in the app target.
- Prefer the smallest implementation that satisfies the MVP; do not add notifications, remote APIs, geolocation, analytics, or update infrastructure.
- Persist only app preferences locally.
- Pin third-party dependencies and retain required license notices.

## Verification

- Run `swift test` for core behavior.
- Run `make app` to verify the distributable app bundle builds and is signed.
- Report anything not verified, especially interactive UI and launch-at-login behavior.
