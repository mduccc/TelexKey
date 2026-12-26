<img src="Resources/icon.png" width="128" alt="TelexKey icon">

# TelexKey

A macOS menu bar app for typing Vietnamese with Telex. Requires macOS 14 or later, on Apple silicon or Intel.

- Telex only: `Tieengs Vieetj` → `Tiếng Việt`
- Restores English words: `google` stays `google`
- `⌥Z` switches between Vietnamese and English; you can also turn it off per app
- Works in ⌘Space search, where inline suggestions often break typing

<img src="Resources/menu.png" width="469" alt="TelexKey menu in the macOS menu bar: Vietnamese, Turn Off in Claude, Settings, Quit">

<img src="Resources/settings.png" width="460" alt="TelexKey settings: Vietnamese typing, switch shortcut, English word restore, tone placement and per-app exclusions">

## Install

1. Download the DMG from [Releases](https://github.com/mduccc/TelexKey/releases/latest) and drag TelexKey to Applications.
2. Open TelexKey and grant the permission described below. It opens at login by default; you can turn that off in Settings.

Grant the permission under System Settings → Privacy & Security. The section is called **System & App Protection Override** on macOS 27.3 and later (choose *Override System Protections*; *Choose Apps* is not enough), **Device Control and Data Access** on macOS 27.0 to 27.2, and **Accessibility** on earlier versions. The menu bar then shows `VI` or `EN`.

This is a broad permission: it lets an app see what you type and control other apps. TelexKey needs it to replace the characters you type. It does not store what you type and makes no network connections.

## Build from source

Only needed if you want to change the code.

    ./scripts/build-app.sh
    open build/TelexKey.app

## Test

    ./scripts/test.sh

## Structure

- `Vendor/TelexCore`: Telex engine from [VietTelex](https://github.com/ptrinh/VietTelex) (MIT, unmodified)
- `Sources/TelexKeyKit`: event tap, word handling, text output, settings
- `Sources/TelexKey`: menu bar and settings window
