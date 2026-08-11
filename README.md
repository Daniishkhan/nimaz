# Nimaz

Nimaz is a personal, menu-bar-only macOS app that calculates prayer times locally for Islamabad, Pakistan. It is offline by design: it does not use a prayer-time API, network access, Core Location, notifications, analytics, or an updater.

## Requirements

- macOS 26 (Tahoe)
- Current Swift 6.2 / Xcode toolchain

## Run and install

```sh
make app       # builds .build/Nimaz.app and ad-hoc signs it
make run       # opens the bundle with LaunchServices
make install   # copies it to ~/Applications/Nimaz.app
```

`make run` intentionally opens the packaged app rather than a raw SwiftPM executable. Nimaz has no Dock icon; use the menu-bar item and **Quit Nimaz** to exit.

## First run and preferences

On first run, the menu label says **Setup required**. Confirm both religious choices before any schedule is shown:

- Calculation method defaults to **University of Islamic Sciences, Karachi**.
- Asr madhab defaults to **Hanafi**.

Nimaz stores only setup completion plus the selected calculation method and madhab in the `com.danish.nimaz` UserDefaults domain. Invalid or partial completed preferences return to setup instead of being silently replaced.

Prayer schedules always use Islamabad (`33.6844, 73.0479`) and `Asia/Karachi`, independent of the Mac time zone. Sunrise is displayed as secondary information and is never selected as the next obligatory prayer. At or after Isha, the next prayer is tomorrow's Fajr.

## Launch at login

Launch at login is off by default and must be enabled in Nimaz after installing the app at `~/Applications/Nimaz.app` or `/Applications/Nimaz.app`. Nimaz writes the per-user LaunchAgent:

```
~/Library/LaunchAgents/com.danish.nimaz.launch-at-login.plist
```

It bootstraps the agent in the current `gui/<uid>` domain. The agent runs `/usr/bin/open -gj` for the installed app bundle at login, so enabling it while Nimaz is already running does not launch a raw duplicate executable. The UI reports disabled, enabled, misconfigured, and command-error states; it does not persist a separate login-item preference. Disable launch at login inside Nimaz before deleting an installed app. If recovery is necessary, boot out the LaunchAgent, remove that plist, then remove the app bundle.

## Development verification

```sh
swift test
make app
make verify-app
```

Interactive menu-bar behavior, sleep/wake refresh, and actual logout/login launching need manual verification. Automated checks should not enable the real login item.

## License notices

Nimaz uses [adhan-swift](https://github.com/batoulapps/adhan-swift) exactly at version 1.5.0. Its MIT license is retained in `ThirdPartyNotices/Adhan-LICENSE.txt` and copied into the app bundle.
