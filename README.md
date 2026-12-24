# Quest Comic

An offline, standalone comic reader for **Meta Quest 3**, written for **Godot 4.6.3 Standard** and OpenXR. The Android application ID is `com.mrnat.questcomic`. It has its own library and can coexist with Quest Photo.

**v0.3.0** adds curved and physical books, cover inspection, optional animated spread turns, adjustable edge antialiasing and translation-only movement. Android also gains readers for selected RAR, 7-Zip and TAR archives.

[Download v0.3.0 for Quest 3](https://raw.githubusercontent.com/MrNat4/Quest-Comic/apk-downloads/quest-comic-0.3.0-96102fc-debug.apk) · [SHA-256](https://raw.githubusercontent.com/MrNat4/Quest-Comic/apk-downloads/quest-comic-0.3.0-96102fc-debug.apk.sha256) · [Build source](https://github.com/MrNat4/Quest-Comic/tree/96102fc)

**Upgrading from v0.2.0 or preview 1?** [Back up reading data](BUILD.md#back-up-and-restore) and keep original comics separately. Use the matching debug APK and SHA-256 file on the [downloads branch](https://github.com/MrNat4/Quest-Comic/tree/apk-downloads). Install in place with the same package and signing key. Uninstalling can erase your private books and annotations. Android generally blocks installing an older version over a newer one.

[Changes](CHANGELOG.md) · [Future plans](ROADMAP.md) · [Third-party notices and distribution](LICENSES.md)

[Local build and USB import](BUILD.md) · [Controls and reading tips](CONTROLS.md) · [Manual headset checks](MANUAL_TESTING.md)

## First book

1. Install the signed debug APK as an update or follow [BUILD.md](BUILD.md) for a local build. Place comics in a shared **Comics** folder on the headset.
2. In **Library → Add comics**, choose **Add folder**, select Comics or another local directory, and approve the Android read grant. Repeat for other locations. **Choose file** and **Choose multiple** open individual documents. If the picker is unavailable, use the [USB fallback](BUILD.md#usb-fallback-when-the-picker-is-unavailable).
3. Select a cover or title. **A** advances, **X** goes back, **B** opens the reading menu and **Y** opens the library. To read while reclining, look where you want the page and click the left stick.
4. Choose **Continue reading** after restarting. The library has title search, recent items, four sort orders and a combined bookmark and notes index.

## Storage and library refresh

**Refresh folders** scans remembered folders and the USB Import directory for new books. Each directory of loose images forms one book. Nested directories form separate books. Picking individual image files creates separate single-page books. Archives and images are read in place. No extraction or network access is required. Refresh rechecks content on a worker and can take time for large collections.

Android grants vary by firmware and provider. If access is lost, reselect the same directory or file. Reading data survives missing files and released permissions. **Settings → Library storage** lists remembered folders and lets you release permission. A released folder stops participating in refresh. Existing rows remain until removed. Removing a row also deletes a private copy if present, after confirmation. A file still inside a selected folder can reappear on refresh.

**Offline copy** lets you keep a private archive when the original will be unavailable or the provider cannot seek. Review the file size and confirm before copying. A temporary individual archive grant also offers a copy. Dismiss it to try direct reading for the session. Existing v0.1.0 private books are preferred over new links and remain usable without folder access.

Archives and single images retain their SHA-256 content ID after renaming. Identical books share one row and one active link. Multi-image folders use a digest of page names and contents. Renaming those pages, changing membership, or repacking an archive can create a new ID. Refresh after external changes before reading. Reopen the original contents to recover their progress.

## Reading

The book stays where you place it against a black background. Pages use unlit surfaces, mipmaps and anisotropic filtering. Each page keeps its own aspect ratio. Start with single pages, choose consecutive pairs or enable automatic layout for landscape artwork. **Cover alone**, a 0–150 mm gutter, reading direction and section-specific pairing adjustments are per book. Settings also lets you choose defaults for new imports.

Use either grip to move and rotate a book. Hold the right trigger with one grip to move it without changing orientation or size. Hold both grips and spread your hands to enlarge it. **Settings → Reading comfort** controls reading tilt and the lower page indicator. Hiding it keeps important warnings visible.

**Settings → Display and movement** offers Off, 2×, 4× and 8× multisample antialiasing (MSAA). The default request is 4×. Godot may reduce the sample count or disable MSAA on unsupported hardware. Flat pages meet at shared coordinates at 0 mm, the default for fresh preferences. Upgrades keep saved defaults and per-book gaps. These changes target edge shimmer while preserving artwork sampling. Compare them on your headset, especially during small movements. A physical Quest 3 is needed to evaluate shimmer and frame pacing.

**B → Book and covers** offers three reading surfaces. **Flat** is the default. **Curved** adds an adjustable center fold and page bow. **Physical** adds a spine, bound edges and paper stacks. Their thickness varies with the page count and shifts between the sides of a spread as you read. Select **Front cover** or **Rear cover** to close the book and inspect it. Rotate with a grip or press **X** to flip it. **A** reopens the book at your reading position. A plain rear board is available when the final image is a story page. See [book controls](CONTROLS.md#book-and-covers) for opening preferences and page-turn options.

**Reading menu → Page options** assigns front and rear covers, skips leading or trailing material and hides individual pages. Jumping to a hidden page temporarily reveals the full book. **Resume skipping** reapplies the filters. **Restore original pages and covers** keeps offsets and annotations. Designating a front cover also changes the library preview.

Automatic layout learns which pages are wider than tall as they are decoded. A wide page opens by itself. Jumping into unexplored sections can cause nearby pairings to change when a previously unseen wide page is encountered. Every page still has its original sorted index. The reader keeps the old surface visible until the next page or pair is ready. An unreadable image gets a labeled slot you can turn past.

Bookmark either side of a spread, or add multiple text notes to a page. In the master index, filter by type and comic, search titles and text, or sort by comic, page and dates. Selecting an entry opens its page. **Back to previous reading position** retraces index jumps during the session, including jumps across books. Removed books retain editable entries.

## Data and backups

| Location | Contents |
| --- | --- |
| `user://books/` | Existing or explicitly requested private archives, image path lists and temporary staging files |
| `user://sources.json` | Local links, excluded from portable backups. Android stores persisted tree grants separately |
| `user://books.json` | Book metadata, progress, completion, layout, known landscape pages, view and timestamps |
| `user://entries.json` | Notes and bookmarks with persistent IDs, archive page indices and original filenames |
| `user://prefs.json` | Global defaults, presentation, display, movement and library order |
| `user://thumbs/` | Replaceable cover and bookmark PNGs |
| App external files folder, `Exchange/quest-comic.json` | User-initiated JSON backup of progress and entries |
| App external files folder, `Exchange/page-turn.wav` | Optional user-supplied sound, excluded from backups |

Page indices in storage start at zero. The interface counts from one. Progress uses the furthest page displayed, including the second page of a spread. Reaching the last included page marks the book complete. The app restores size, distance, orientation, zoom, fit and pan relative to the opening view. Physical room coordinates and the session's return history are transient.

The versioned JSON files use temporary writes, replacement by rename and previous-copy recovery. The app queues a save on a page change and flushes on pause, loss of focus or exit. A sudden power loss can still lose the latest pending change. Reimport a file if an interruption occurred after the private copy was saved but before the library recorded it.

Use **Settings → Export JSON** and copy the file off the headset. Importing a backup replaces matching book progress, merges entries by ID and modification date, and preserves unrelated records. Keep original comics separately. Backups exclude source files, global defaults and thumbnail pixels. A missing bookmark thumbnail falls back to the cover until you revisit the page. See [backup instructions](BUILD.md#back-up-and-restore) before uninstalling or clearing app data. Android updates should use the same package and key.

## Supported input and limits

- Single-volume ZIP32 CBZ and ZIP archives under 4 GiB. Stored and deflated members are supported. ZIP64, encrypted pages and split archives are unsupported. A directory may contain up to 20,000 entries, 8 MiB of central records and 4,096 bytes per filename.
- Android ARM64 can open single-volume CBR/RAR (including RAR5), CB7/7z and CBT/plain TAR using libarchive. Codec support varies. Password-protected and split archives are unsupported. Solid archives can take longer to seek because earlier data may need decoding again. The native reader limits the total declared expanded size to 2 GiB and the index to 8 MiB. See [archive compatibility](ARCHIVES.md).
- JPG/JPEG, PNG, static WebP and Godot-compatible BMP. Natural case-insensitive sorting uses the entire path. Nested folders work. Hidden/system entries, common thumbnail names and metadata are filtered. Exact duplicate ZIP paths use the first entry.
- Each page is limited to 32 MiB of image file data after decompression, 16,777,216 pixels and 8,192 pixels per side. Out-of-budget or damaged pages remain navigable as error slots. A book with no readable image is skipped.
- Image lists are limited to 16 MiB and 20,000 pages. Scans cover 24 levels and 50,000 entries per batch. Split larger libraries into smaller folder selections.
- File selection and multi-select depend on the installed Android picker. Transfers can be cancelled between chunks or pages. A blocked provider or a decode already in progress must finish first.
- The in-app keyboard provides Latin letters, numbers and punctuation. Titles and searches allow 120 characters. Note bodies and bookmark descriptions allow 4,000. A JSON file is limited to 32 MiB.

## Source map and memory

`scenes/main.tscn` supplies the tracking origin, camera and controller poses. `scripts/main.gd` connects the following components.

| Responsibility | Scripts under `scripts/` |
| --- | --- |
| XR lifecycle and input commands | `xr_manager.gd`, `input_manager.gd` |
| World, unlit page geometry and saved view | `environment_manager.gd`, `page_renderer.gd`, `physical_book.gd`, `book_turn.gd`, `view_state.gd`, `display_settings.gd` |
| Archive interface, CBZ preflight and image decoding | `archive_factory.gd`, `comic_archive.gd`, `cbz_archive.gd`, `native_archive.gd`, `image_archive.gd`, `image_decoder.gd` |
| Async loading and page navigation | `page_cache.gd`, `comic_reader.gd`, `spread_manager.gd` |
| Library and imports | `library_manager.gd`, `import_manager.gd`, `import_task.gd`, Android Java and C bridge under `native/` |
| Annotations and return stack | `annotation_manager.gd`, `navigation_history.gd` |
| Storage and backup schema | `persistence_manager.gd`, `reader_schema.gd` |
| Floating viewport, pointer handling and menu screens | `menu_manager.gd`, `ui/` |

**Settings → Library storage** lets you set a 16–256 MiB disk budget for preview PNGs (64 MiB default). Background cleanup removes oldest previews first after startup and writes. Clearing the preview cache leaves progress, notes, bookmarks, page lists and books intact. Refresh folders to rebuild linked covers or revisit the first page and bookmarked pages to recreate previews.

A serial page worker owns the open archive during a job. Godot ZIPReader handles CBZ and ZIP. The Android bridge opens a read-only descriptor for each native archive request and returns index data or a single member in memory. The cache gives priority to the visible spread and considers up to four adjacent pages. Obsolete results are discarded before GPU upload. A separate import worker decodes one cover at a time. Scene changes and texture creation stay on the main thread.

The image budget reserves 176 MiB for cached mipmapped pages and small previews, 176 MiB for an outgoing spread, 96 MiB for upload staging, and 256 MiB each for page and import decoding including temporary buffers. The 960 MiB image planning budget excludes engine and driver overhead, MSAA buffers, native decoder allocations, archive directories, saved records and the menu. The native decoder separately budgets 144 MiB of cumulative wrapped allocations per request. The menu uses a 1600 × 1120 viewport and up to 20 cached thumbnails. Actual memory use and frame timing require headset measurement.

### Rendering and motion tradeoffs

The v0.2.0 viewport left 3D MSAA disabled. At oblique angles, tiny head movements can change which pixels a triangle edge covers. A zero gap removes the two exposed inner edges on a flat spread. The two page meshes now share the same seam coordinates without an overlapping strip that could cause depth conflicts. MSAA samples edge coverage, with higher sample counts requiring more bandwidth and memory. [Godot’s GLES3 renderer](https://github.com/godotengine/godot/blob/4.6.3-stable/drivers/gles3/storage/render_scene_buffers_gles3.cpp) can clamp the count or disable unsupported multiview MSAA. The reader keeps the runtime eye resolution and foveation policy, with no forced supersampling or image blur.

Grip motion uses elapsed time with a 50 ms cap per update and an optional exponential response. The default 12 ms setting is a compromise between jitter and input lag. Try Off to compare direct tracking with smoothing. Tracking quality and missed frames can both affect movement. The cause of the reported jerkiness remains unconfirmed.

The Touch action map and CPU image decoder are adapted from [Quest Photo](https://github.com/MrNat4/Quest-Photo), along with its OpenXR, controller-grab and view-state patterns. This project has no runtime dependency on that repository.
