# GlassCommander

A keyboard-driven file browser for the Mac, with Finder's sidebar folders (your own shortcuts
included), a path bar with folder suggestions and letters on every item.

It browses and opens files. It does not copy, move, rename or delete yet.

## Keys

| Key | Action |
|---|---|
| ↑ / ↓ | Move |
| → or Return | Open a folder |
| Return on a file | Open it in its default app |
| ← | Up one folder |
| Type letters (file list focused) | Filter; Backspace deletes, then goes up |
| Space | Mark |
| ⌘Return | Open the marked items, or the highlighted or current folder |
| Tab | Switch to the side panel and back |
| / | Path bar: folders are suggested as you type; ↑ / ↓ choose, Tab completes, Return goes |
| F (file list not focused) | Show a letter on every folder and file; type it to open |
| Esc | Leave the path bar, letters, list or side panel, then hide the app |

## Use it as a library

The `GlassCommanderKit` product is the same browser as a file picker inside another app
(`PickerState` and `PickerView`). [GlassPlay](https://github.com/dplyrndas/GlassPlay) uses it.
It cannot replace the system's open dialog in apps that do not include it.

## Build

Needs macOS 14 or later and Xcode's Swift toolchain. No third-party packages.

```bash
./build_app.sh
```

The app is written to `dist/GlassCommander.app`. To test it:

```bash
dist/GlassCommander.app/Contents/MacOS/GlassCommander --selftest "$PWD/.selftest"
```

## License

[MIT](LICENSE)
