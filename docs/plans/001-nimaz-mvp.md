# Nimaz MVP implementation plan

## Goal

Build a personal, menu-bar-only macOS 26 app named **Nimaz** that shows offline prayer times for Islamabad and the countdown to the next obligatory prayer.

## Approved product decisions

- Platform: latest macOS, target macOS 26 Tahoe.
- Location: fixed Islamabad, Pakistan; no location permission.
- Data: local calculation only; no runtime network requests or API keys.
- First-run setup: user confirms calculation method and Asr madhab.
- MVP: menu-bar countdown, today’s schedule, settings, and launch-at-login.
- Bundle identifier: `com.danish.nimaz`.
- Non-goals: notifications, App Store distribution, multiple cities, geolocation, remote timetable providers, analytics, and auto-update.

## Implementation

1. Create a Swift 6.2 package targeting macOS 26 with:
   - `NimazCore`, a library target for location/profile models, Adhan-backed calculation, obligatory-prayer selection, and countdown formatting.
   - `NimazApp`, a thin SwiftUI executable containing the `MenuBarExtra`, app-scoped presentation model, preferences, onboarding/settings views, and launch-at-login adapter.
   - Core and app test targets.
2. Pin `batoulapps/adhan-swift` exactly at version `1.5.0`, commit `Package.resolved`, and retain its MIT notice.
3. Model Islamabad with coordinates `33.6844, 73.0479` and time zone `Asia/Karachi`. Derive Gregorian civil dates and format times using that explicit time zone, never the Mac’s current zone.
4. Build schedules with Adhan but do not use Adhan’s `nextPrayer` convenience method because it includes Sunrise and returns `nil` after Isha. Select only Fajr, Dhuhr, Asr, Maghrib, and Isha. At or after today’s Isha, advance one Islamabad calendar day—not 86,400 seconds—and select tomorrow’s Fajr. Surface calculation failures.
5. Default fresh first-run controls to University of Islamic Sciences, Karachi and Hanafi, while setup remains incomplete. On confirmation, persist method and madhab before completion. Missing or unknown values in a completed profile return the UI to setup instead of silently substituting defaults.
6. Implement one window-style `MenuBarExtra` scene with app-scoped state:
   - Before confirmation: label `Setup required`; inline onboarding in the popover.
   - After confirmation: label with moon symbol, next obligatory prayer, and minute-level countdown.
   - Popover: Islamabad/date, next-prayer summary, five prayer rows, Sunrise as secondary information, settings, launch-at-login, and Quit.
   - Tick at least once per minute even while the popover is closed; refresh immediately after settings changes and app activation/wake.
   - On calculation failure: keep the menu item and show `Times unavailable` plus the error in the popover.
7. Persist only setup completion, method, and madhab in `UserDefaults`. Make persistence injectable for partial/corrupt-state tests.
8. Implement launch-at-login as a per-user LaunchAgent because this Mac has no valid Apple code-signing identity and the app is a personal ad-hoc build:
   - Default off; enable only after explicit user action.
   - Write `~/Library/LaunchAgents/com.danish.nimaz.launch-at-login.plist` atomically for the installed app path and bootstrap it in `gui/<uid>`.
   - Disable by booting it out and removing the plist.
   - Expose enabled, disabled, misconfigured, and error states; never persist a duplicate Boolean.
   - Refuse to enable from a raw executable or unstable non-app path and direct the user to install first.
9. Package the SwiftPM executable into `.build/Nimaz.app` with a complete `Info.plist`, `LSUIElement=true`, minimum macOS 26, and the stable bundle identifier. Ad-hoc sign the personal build. `make run` must use LaunchServices to open the bundle; `make install` copies it to `~/Applications/Nimaz.app`.

## Acceptance contract

- The project builds on the installed Swift/Xcode toolchain without warnings attributable to project code.
- It makes no runtime network request and requests no protected permissions.
- Before setup, the menu label and popover require method/madhab confirmation and show no schedule.
- After setup, the menu bar shows the next obligatory prayer and countdown; the popover shows all five prayers plus Sunrise for Islamabad.
- Sunrise is never selected as the next prayer.
- At and after Isha, the next prayer is tomorrow’s Fajr.
- Times are derived and formatted in `Asia/Karachi`, even if the Mac uses another time zone.
- Closing the popover does not stop menu-label refresh; explicit Quit terminates the app.
- Launch-at-login failures or stale paths are visible to the user.
- Core and persistence/launch-service behavior has deterministic tests.
- A valid, signed `.build/Nimaz.app` is produced.

## Verification

Automated:

- `swift test`.
- Release compilation and `make app`.
- `plutil -lint` plus assertions for required bundle keys.
- `codesign --verify --strict --verbose=2`.
- Presence of the Adhan MIT notice.
- Boundary tests: before Fajr; immediately before, exactly at, and after Isha; Karachi midnight; a Mac civil date different from Islamabad; Sunrise exclusion; next-day calculation; calculation failure; countdown rounding; fresh/valid/partial/corrupt preferences; LaunchAgent state and command failures with fakes.

Manual smoke checks where automation permits:

- Launch the packaged bundle and confirm the process remains running after its initial launch.
- Confirm there is no Dock icon.
- Do not enable or mutate the real login item during automated verification; report real login/logout behavior as unverified until the user opts in through the UI.

## Rollback

Disable launch-at-login inside Nimaz before deleting the installed app. If needed, boot out and remove `~/Library/LaunchAgents/com.danish.nimaz.launch-at-login.plist`, remove `~/Applications/Nimaz.app`, and optionally clear the `com.danish.nimaz` defaults domain. Deleting the source directory removes the development copy; there is no migration or server-side state.
