# Quest Comic changes

## v0.3.0 · Android version code 4

[Download v0.3.0 for Quest 3](https://raw.githubusercontent.com/MrNat4/Quest-Comic/apk-downloads/quest-comic-0.3.0-96102fc-debug.apk) · [SHA-256](https://raw.githubusercontent.com/MrNat4/Quest-Comic/apk-downloads/quest-comic-0.3.0-96102fc-debug.apk.sha256) · [Build source](https://github.com/MrNat4/Quest-Comic/tree/96102fc)

- Added optional curved and physical reading surfaces alongside the default flat view. The physical book has a rounded spine, paper edges and two stacks that change thickness as you read.
- Added closed-book inspection with front, rear and plain rear cover choices. Inspecting a cover keeps the reading position. Global opening behavior and individual book overrides support resume, first visible page and closed front cover.
- Added first and last visible page shortcuts and a command to return to the saved position from the start of a reading session.
- Added optional two-sided animated turns for comparable full spreads, three speeds and instant fallback. An optional local WAV can supply the page-turn sound.
- Added Android ARM64 readers for supported CBR/RAR, RAR5, CB7/7z and CBT/TAR through libarchive. CBZ and ZIP retain Godot ZIPReader. See [format limits](ARCHIVES.md) and [third-party licenses](LICENSES.md).
- Included the preview’s display and movement controls. Compare edge quality, controller responsiveness, native archive access and sustained performance on a [physical Quest 3](MANUAL_TESTING.md).

## v0.3.0-preview1 · Android version code 3

[Rendering checkpoint APK](https://raw.githubusercontent.com/MrNat4/Quest-Comic/apk-downloads/quest-comic-0.3.0-preview1-cb53488-debug.apk) · [SHA-256](https://raw.githubusercontent.com/MrNat4/Quest-Comic/apk-downloads/quest-comic-0.3.0-preview1-cb53488-debug.apk.sha256)

- Added selectable 3D MSAA with a 4× default request. Flat pages share seam coordinates at zero gap. Fresh preferences start at 0 mm. Saved gaps are retained.
- Added right-trigger translation lock with either grip, adjustable one-hand sensitivity and time-based smoothing.

## v0.2.0 · Android version code 2

[Previous APK](https://raw.githubusercontent.com/MrNat4/Quest-Comic/apk-downloads/quest-comic-0.2.0-c84f6bc-debug.apk) · [SHA-256](https://raw.githubusercontent.com/MrNat4/Quest-Comic/apk-downloads/quest-comic-0.2.0-c84f6bc-debug.apk.sha256)

- Added linked folders, direct reading, ZIP and loose images, optional private copies, two-hand resizing, comfort controls, cover assignments and page hiding.

## v0.1.0 · Android version code 1

- Introduced standalone Quest 3 CBZ reading, spreads and section-specific pairing, bookmarks, notes and saved progress.
