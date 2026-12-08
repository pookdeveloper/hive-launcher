# Hive Launcher

A keyboard app switcher for macOS that lives in the menu bar. Every app has a fixed place in a grid (the *hive*), so you reach it from spatial memory instead of scanning a list like ⌘⇥.

## How it works

1. Hold **⌥** and press **⇥**: the hive appears with the cursor on the red dot (home).
2. Keep **⌥** held and move with the **arrows**.
3. Release **⌥** to open (or bring to front) the app under the cursor. **⌥Esc** cancels.

Pressing **⇥** again while the hive is open jumps back to the red dot.

## Features

- Two blocks of slots split by a central aisle, with the red dot at the centre or on any aisle row you choose.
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

## License

[MIT](LICENSE)
