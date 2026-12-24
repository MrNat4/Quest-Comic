# Local build for Meta Quest 3

Use **Godot 4.6.3 Standard** with its matching export templates, Android Studio and **OpenJDK 17**. Build in the Quest Comic checkout. The project contains source and a plugin descriptor. You generate a small Android library (AAR) locally before exporting the app. No files from Quest Photo are needed.

## 1. Install the toolchain

1. Install OpenJDK 17. Set `JAVA_HOME` to the JDK directory. In Android Studio, select the same JDK for Gradle.
2. In Android Studio's SDK Manager, enable **Show Package Details**. Install Android SDK Platform 36, Build-Tools 36.1.0, Platform-Tools (including ADB), Command-line Tools (latest), and NDK (Side by side) 29.0.14206865. Accept the SDK licenses. The native archive reader uses that NDK (r29).
3. Set `ANDROID_HOME` to that SDK directory. Add its `platform-tools` directory to your PATH for ADB. Reopen terminals and Godot after editing environment variables.
4. In Godot, open **Editor → Editor Settings → Export → Android**. Point **Java SDK Path** and **Android SDK Path** at the same directories. Install the official 4.6.3 templates through **Editor → Manage Export Templates**.
5. Import the root `project.godot`. Use **Project → Install Android Build Template**. This generates `android/build/` with the Gradle wrapper and matching engine library in `android/build/libs/release/`. A first-open “Invalid plugin config file QuestComic.gdap” message is possible because the local AAR has yet to be built. Close the editor before generating it. Wait until step 3 to edit the export preset.

These versions follow the [4.6.3 Android template](https://github.com/godotengine/godot/blob/4.6.3-stable/platform/android/java/app/config.gradle). Use that version's wrapper (Gradle 8.11.1). The first build may download Gradle, Android build tools and the Khronos loader. The installed reader works offline.

## 2. Build the archive reader and storage plugin

Run these commands from the repository root on Linux x86-64. The archive build needs a POSIX shell, make, curl, tar with XZ support, sha256sum and the Linux NDK. The first command downloads and checks the pinned libarchive and XZ sources. See [native build and supported formats](ARCHIVES.md) and [distribution notices](LICENSES.md).

```sh
sh native/build-reader.sh
sh android/build/gradlew -p native installPlugin
```

The first command builds `native/build/reader-libs/arm64-v8a/libqcarchive.so`. The Gradle task compiles the Java bridge against the template's engine classes and bundles the ARM64 reader into `android/plugins/QuestComic.aar`. Keep `QuestComic.gdap` alongside that file. Repeat both steps after changing native code or cleaning the build directory. Rebuild the plugin after replacing the Android template.

For a Windows or macOS export, build the ARM64 library on Linux first. A Linux environment under WSL with the Linux NDK is another option. Copy the library to the same relative path in the export checkout if necessary. Then run the Gradle step there. On Windows use PowerShell.

```powershell
.\android\build\gradlew.bat -p native installPlugin
```

Before export, open the AAR as a ZIP and confirm it includes `jni/arm64-v8a/libqcarchive.so`. Verify the resulting APK contains `lib/arm64-v8a/libqcarchive.so` and `assets/notices/Archive.txt`. A missing library disables the new archive formats.

The storage plugin uses Godot's legacy Android plugin descriptor, still supported by 4.6.3. A v1 deprecation warning can appear. Godot's built-in OpenXR export support supplies the loader and immersive manifest entries. No vendor add-on is required for this preset.

## 3. Export locally

1. Restart Godot after building the plugin. Choose **Project → Export → Quest 3**, enable **Advanced Options**, and make sure **Plugins → QuestComic** is checked. Check **Use Gradle Build**, **XR Mode → OpenXR**, **ARM64-v8a** only, minimum SDK 26 and APK format. Leave the target SDK at the template default (36). Leave network, microphone and broad storage permissions disabled.
2. Keep package `com.mrnat.questcomic` so both readers can coexist. Create the local `build/` directory if needed. Configure signing in the editor with your own local debug or release keystore. Keep all credentials and keys private.
3. Choose **Export Project** and the matching debug or release mode. To install locally, use a Quest 3 set up for development, authorize USB debugging on the headset, and use your normal sideload tool. For subsequent updates keep the same package and signing key, increase the version code, and install as an update. Uninstalling or clearing app data can remove the private library, annotations, and app-specific transfer directories.

If the plugin checkbox is missing, verify both files in `android/plugins/`, then reopen Godot. If Gradle reports an empty template file collection, check for exactly one `godot-lib*.aar` under `android/build/libs/release/` and reinstall the matching Android build template if necessary.

## Upgrade and verify

The published v0.3.0 debug APK uses version code 4 and the same package and signing certificate as v0.2.0 and preview 1. It can be installed directly over either version. Back up your progress and original comics before updating. Compare your download with the adjacent SHA-256 file. From the download directory on Linux, run

```sh
sha256sum -c quest-comic-0.3.0-96102fc-debug.apk.sha256
adb install -r quest-comic-0.3.0-96102fc-debug.apk
```

On Windows use `Get-FileHash -Algorithm SHA256` and compare the result with the checksum file. A locally generated debug key normally differs. If Android reports a signature mismatch, stop and locate the matching build. Do not uninstall to work around it. Keep the production keystore separate from debug credentials.

## Host regression checks

Use a Linux Godot 4.6.3 Standard executable on your PATH as `godot` after importing the project. The integration test creates a book, saves data and generates thumbnails. Give it a new temporary data directory for each run.

```sh
godot --headless --xr-mode off --script res://tests/motion.gd
godot --headless --xr-mode off --script res://tests/physical_book.gd
godot --headless --xr-mode off --script res://tests/book_turn.gd
t=$(mktemp -d)
QC_TEST_ROOT="$t" XDG_DATA_HOME="$t" godot --headless --xr-mode off --script res://tests/reading_session.gd
```

See [archive regression tests](ARCHIVES.md#regression-tests) for the native fixtures. Use [the Quest checklist](MANUAL_TESTING.md) for live controller tracking, Android access, rendering and frame pacing.

## Add comics

1. Put local CBZ, ZIP, CBR, RAR, CB7, 7z, CBT, plain TAR or image files in **Comics** in shared internal storage. The app suggests this folder in the picker. Create it with your file manager if needed. Prefer one subfolder per unpacked book.
2. Open **Library → Add comics → Add folder** and select Comics or a different location. Approve the folder grant. Repeat for additional roots. **Choose file** or **Choose multiple** selects individual documents. File types are detected from names.
3. **Refresh folders** rescans persisted folders and the USB Import folder. It hashes file contents without copying, indexes pages and creates small previews. Cancel between chunks or pages. A blocked provider call must return before cancellation completes.
4. If a file provider only supports streaming, try **Offline copy** for a single archive. Confirm the required storage before copying. A digest check rejects changes between selection and copying. No archive copy is needed for a seekable source.

### Quest folder permission limits

The implementation uses [Android's directory tree API](https://developer.android.com/training/data-storage/shared/documents#grant-access-directory) with a read grant. It calls `takePersistableUriPermission` when offered and remembers successful folder grants. [Godot 4.6.3 SAFData](https://github.com/godotengine/godot/blob/4.6.3-stable/platform/android/java/lib/src/main/java/org/godotengine/godot/io/file/SAFData.kt) opens document URIs with file channels. ZIP access needs a seekable descriptor. Android 11+ restricts storage roots, the Download root and Android/data and Android/obb trees.

Quest firmware must provide an activity for `ACTION_OPEN_DOCUMENT_TREE` and a compatible document provider. Standard Android support alone cannot establish this for a given Horizon OS release. A missing activity, cancellation, denied grant or revoked path is handled separately from the saved reading records. The decisive check is to pick a folder, restart the headset, refresh, and read a newly added file. If a picker never returns, use Cancel import after returning to the app. No all-files permission is requested.

### USB fallback when the picker is unavailable

1. Start Quest Comic once. The storage plugin supplies the app's external files directory. Under the primary headset user, the drop folder is `/sdcard/Android/data/com.mrnat.questcomic/files/Import/`.
2. Use USB file transfer if the OS exposes that folder. Otherwise connect with authorized ADB and copy files there. For example, from a computer terminal with a local file named `Volume 01.cbz` run

   ```sh
   adb push "Volume 01.cbz" "/sdcard/Android/data/com.mrnat.questcomic/files/Import/Volume 01.cbz"
   ```

3. Wait for transfer to finish. In **Library → Add comics**, choose **Scan Import**. Subdirectories are scanned too. Leave the files there for direct reading. Repeated scans match the same book by digest.

This app-specific directory needs no root or all-files permission. Keep originals elsewhere since Android may erase this directory on uninstall.

## Back up and restore

In **Library → Settings**, select **Export JSON** and confirm **Export**. After success, copy the file off the headset.

```sh
adb pull /sdcard/Android/data/com.mrnat.questcomic/files/Exchange/quest-comic.json quest-comic.json
```

Back up your original books separately. Restore on an installation that has already run once. Preserve any existing export before replacing the exchange file. Transfer your backup with

```sh
adb push quest-comic.json /sdcard/Android/data/com.mrnat.questcomic/files/Exchange/quest-comic.json
```

Choose **Settings → Import JSON** and confirm **Import**. Relink the same comics to reconnect their records. Backups contain no local paths or Android access grants.

See [MANUAL_TESTING.md](MANUAL_TESTING.md) for headset checks.
