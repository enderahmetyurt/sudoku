<p align="center">
  <img src="icons/logo-1024.png" width="128" alt="Sudoku logo">
</p>

<h1 align="center">Sudoku</h1>

<p align="center">
  A desktop Sudoku game written in Ruby with the
  <a href="https://taylormadetech.dev/">Taylor</a> game engine (mruby + raylib).
</p>

![Sudoku gameplay](docs/screenshot.png)

## Features

- New puzzle every game, generated with a backtracking solver that
  guarantees exactly one solution
- Three difficulties: Easy, Medium, Hard
- Highlights the selected row, column and box, and every cell with the
  same number
- Conflicts and wrong numbers are shown in red, with a mistake counter
- Pencil notes that clear themselves when you place a number nearby
- Undo, hints, a timer, and a count of how many of each number are left
- Mouse and keyboard controls

## Controls

| Key | Action |
| --- | --- |
| Arrow keys / WASD | Move the selection |
| 1 – 9 | Place a number (or toggle a note in notes mode) |
| 0 / Backspace / Delete | Erase the cell |
| N | Toggle notes mode |
| H | Hint |
| U / Z | Undo |

Everything is also clickable in the side panel.

## Download

Grab the build for your platform from the
[latest release](https://github.com/enderahmetyurt/sudoku/releases/latest):

| Platform | Download |
| --- | --- |
| macOS (Apple Silicon) | [Sudoku-osx-apple-v0.0.1.zip](https://github.com/enderahmetyurt/sudoku/releases/download/v0.0.1/Sudoku-osx-apple-v0.0.1.zip) |
| macOS (Intel) | [Sudoku-osx-intel-v0.0.1.zip](https://github.com/enderahmetyurt/sudoku/releases/download/v0.0.1/Sudoku-osx-intel-v0.0.1.zip) |
| Windows (64-bit) | [Sudoku-windows-v0.0.1.zip](https://github.com/enderahmetyurt/sudoku/releases/download/v0.0.1/Sudoku-windows-v0.0.1.zip) |
| Linux (x86_64) | [Sudoku-linux-v0.0.1.zip](https://github.com/enderahmetyurt/sudoku/releases/download/v0.0.1/Sudoku-linux-v0.0.1.zip) |

Unzip and run. On Windows keep the two DLLs next to `Sudoku.exe`.

The builds are not signed with an Apple Developer ID or notarized, so
the first launch needs one extra step:

- **macOS:** open the app once and close the warning, then go to
  **System Settings → Privacy & Security** and click **Open Anyway**
  next to the Sudoku message. Or, in Terminal:
  `xattr -dr com.apple.quarantine Sudoku-apple.app`
- **Windows:** if SmartScreen warns, choose **More info → Run anyway**.

## Run from source

1. Download Taylor **v0.5.0** for your platform from the
   [Taylor releases](https://github.com/HellRok/Taylor/releases/tag/v0.5.0)
   and put the `taylor` binary on your `PATH`.
2. Clone this repo and run Taylor in it:

   ```sh
   git clone https://github.com/enderahmetyurt/sudoku.git
   cd sudoku
   taylor
   ```

## Build desktop apps

`build.sh` exports the game for macOS (Apple Silicon and Intel),
Windows and Linux using Taylor's Docker images, and adds the app icon
to the macOS bundles and the Windows `.exe`. It needs Docker running.

```sh
./build.sh
```

The zips land in `exports/`. On Apple Silicon Macs the images run
under amd64 emulation, so a full build can take a while.

`taylor export` isn't used directly because it breaks on project paths
that contain spaces and has no option for an app icon.

## Project layout

```
game.rb             the whole game
taylor-config.json  Taylor project settings
assets/icon.png     window icon loaded at runtime (Windows, Linux)
icons/              logo source, .icns, .ico and Windows resource file
build.sh            desktop export script
```

## License

[MIT](LICENSE). Taylor itself is also MIT licensed.
