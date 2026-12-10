# Hive Launcher

A keyboard app switcher for macOS that lives in the menu bar. Every app has a fixed place in a grid (the *hive*), so you reach it from spatial memory instead of scanning a list like ⌘⇥.

<p align="center">
  <img src="docs/settings.png" width="300" alt="Settings: panel shape editor and the hive with the red dot between two rows of apps">
  <img src="docs/red-dot-menu.png" width="300" alt="Right-clicking a slot to put the red dot on it">
  <img src="docs/default-app.png" width="300" alt="The red dot on top of Vivaldi, making it the default app">
</p>
<p align="center"><sub>Red dot between the rows · right-click a slot to move it · red dot on an app makes it the default</sub></p>

## How it works

1. Hold **⌥** and press **⇥**: the hive appears with the cursor on the red dot (home).
2. Keep **⌥** held and move with the **arrows**.
3. Release **⌥** to open (or bring to front) the app under the cursor. **⌥Esc** cancels.

Pressing **⇥** again while the hive is open jumps back to the red dot, or, with *Pressing ⇥ again → Moves to the next item* in settings, cycles through the filled slots like **⌃⇥** (row by row, wrapping around).

While **⌥** is held you can also:

- Press a slot's **jump key** (⌥+letter or digit) to open it at once.
- Press **Space** to switch to the next grid.
- Press **→** on a group to enter it, **←** from its first item to leave.
- Use the **mouse**: hover moves the cursor, click opens.
- Open an app that is **already in front** to bring its next window forward.

## Features

- One grid of slots with the red dot anywhere you choose: a corner between four slots, between two slots, on an edge, or on top of an app, which makes that app the default (the cursor starts and returns there).
- Drag an item in settings to move it to another slot; dropping it on another item swaps them.
- Slots hold apps, websites, folders, scripts, Shortcuts or groups (a row of items entered with →).
- Several grids (work, play…), switched with ⌥Space or picked automatically by display.
- Jump keys: give a slot a letter or digit and open it with ⌥+key, no arrows needed.
- Running apps show their window count, and their Dock badge (unread count) with Accessibility allowed.
- Export and import every grid as JSON, to move them to another Mac or share them.
- Panel shape editor: set width and height, then click boxes to turn slots on or off (holes are skipped when moving).
- Start each time on the red dot or on the last opened app (remembered across restarts).
- Blind mode: navigate with no panel on screen.
- Focus apps while moving: running apps come to the front as the cursor passes them.
- Optionally move the mouse to the centre of the opened app.
- Return to the red dot after a configurable idle delay.
- Configurable shortcut.

No Accessibility or Screen Recording permission is required.

## Install

With [Homebrew](https://brew.sh) (Apple Silicon, macOS 13+):

```sh
brew tap pookdeveloper/tap
brew trust pookdeveloper/tap
brew install --cask hive-launcher
```

The app is not signed with an Apple Developer ID, so macOS blocks the first launch. Allow it in **System Settings → Privacy & Security → Open Anyway**, or run:

```sh
xattr -dr com.apple.quarantine /Applications/HiveLauncher.app
```

## Build

Requires macOS 13+ and Swift 5.9+ (Command Line Tools are enough).

```sh
./build.sh                 # builds build/HiveLauncher.app
open build/HiveLauncher.app
swift test                 # navigation tests
```

The app appears as a grid icon in the menu bar; open **Settings…** to place your apps.

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## License

[MIT](LICENSE)
