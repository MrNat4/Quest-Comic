# Local build for Meta Quest 3

Use **Godot 4.6.3 Standard** with its matching export templates, Android Studio and **OpenJDK 17**. Build in the Quest Comic checkout. The project contains source and a plugin descriptor. You generate a small Android library (AAR) locally before exporting the app. No files from Quest Photo are needed.

## 1. Install the toolchain

1. Install OpenJDK 17. Set `JAVA_HOME` to the JDK directory. In Android Studio, select the same JDK for Gradle.
2. In Android Studio's SDK Manager, enable **Show Package Details**. Install Android SDK Platform 36, Build-Tools 36.1.0, Platform-Tools (including ADB), Command-line Tools (latest), and NDK (Side by side) 29.0.14206865. Accept the SDK licenses. The plugin uses Java only. No additional native compiler project is required.
3. Set `ANDROID_HOME` to that SDK directory. Add its `platform-tools` directory to your PATH for ADB. Reopen terminals and Godot after editing environment variables.
4. In Godot, open **Editor → Editor Settings → Export → Android**. Point **Java SDK Path** and **Android SDK Path** at the same directories. Install the official 4.6.3 templates through **Editor → Manage Export Templates**.
5. Import the root `project.godot`. Use **Project → Install Android Build Template**. This generates `android/build/` with the Gradle wrapper and matching engine library in `android/build/libs/release/`. A first-open “Invalid plugin config file QuestComic.gdap” message is possible because the local AAR has yet to be built. Close the editor before generating it. Wait until step 3 to edit the export preset.

These versions follow the [4.6.3 Android template](https://github.com/godotengine/godot/blob/4.6.3-stable/platform/android/java/app/config.gradle). Use that version's wrapper (Gradle 8.11.1). The first build may download Gradle, Android build tools and the Khronos loader. The installed reader works offline.

## 2. Build the storage plugin

Run one command from the repository root. On Windows in PowerShell use

```powershell
.\android\build\gradlew.bat -p native installPlugin
```

On macOS or Linux use

```sh
sh android/build/gradlew -p native installPlugin
```

The `-p native` argument selects the Java library project. Its `installPlugin` task extracts compile-only Godot classes from the release template AAR and copies the library to `android/plugins/QuestComic.aar`. This task only writes local build products. Repeat after changing the plugin or replacing the template. Keep `QuestComic.gdap` alongside the generated AAR.

The storage plugin uses Godot's legacy Android plugin descriptor, still supported by 4.6.3. A v1 deprecation warning can appear. Godot's built-in OpenXR export support supplies the loader and immersive manifest entries. No vendor add-on is required for this preset.

## 3. Export locally

1. Restart Godot after building the plugin. Choose **Project → Export → Quest 3**, enable **Advanced Options**, and make sure **Plugins → QuestComic** is checked. Check **Use Gradle Build**, **XR Mode → OpenXR**, **ARM64-v8a** only, minimum SDK 26 and APK format. Leave the target SDK at the template default (36). Leave network, microphone and broad storage permissions disabled.
2. Keep package `com.mrnat.questcomic` so both readers can coexist. Create the local `build/` directory if needed. Configure signing in the editor with your own local debug or release keystore. Keep all credentials and keys private.
3. Choose **Export Project** and the matching debug or release mode. To install locally, use a Quest 3 set up for development, authorize USB debugging on the headset, and use your normal sideload tool. For subsequent updates keep the same package and signing key, increase the version code, and install as an update. Uninstalling or clearing app data can remove the private library, annotations, and app-specific transfer directories.

If the plugin checkbox is missing, verify both files in `android/plugins/`, then reopen Godot. If Gradle reports an empty template file collection, check for exactly one `godot-lib*.aar` under `android/build/libs/release/` and reinstall the matching Android build template if necessary.

## Import comics

**Library → Import comics → Choose one CBZ** or **Choose multiple** opens Android's Storage Access Framework picker. Choose local documents ending in `.cbz`. Multiple selection depends on the system picker. Cancel in the picker or use the import panel's cancel action during transfer. Cancellation takes effect between chunks or page reads. A blocked provider call must return first. Previously completed imports remain available.

The app reads each source once per import into a private staging file, hashes its bytes, then indexes pages and saves a small cover from the first readable page. Identical bytes share one library ID even when renamed. Repackaging a ZIP changes its ID. Keep room for one full staging copy, including for duplicate checks. The importer never writes to the source.

### USB fallback when the picker is unavailable

1. Start Quest Comic once. The storage plugin supplies the app's external files directory. Under the primary headset user, the drop folder is `/sdcard/Android/data/com.mrnat.questcomic/files/Import/`.
2. Use USB file transfer if the OS exposes that folder. Otherwise connect with authorized ADB and copy files there. For example, from a computer terminal with a local file named `Volume 01.cbz` run

   ```sh
   adb push "Volume 01.cbz" "/sdcard/Android/data/com.mrnat.questcomic/files/Import/Volume 01.cbz"
   ```

3. Wait for transfer to finish. In **Library → Import comics**, choose **Scan Import folder**. Place files directly in that directory. Subdirectories are ignored. The reader leaves the transfer copies in place. Repeated scans recheck them and skip duplicate library copies.

This app-specific directory needs no root or all-files permission. Keep originals elsewhere since Android may erase this directory on uninstall.

## Back up and restore

In **Library → Settings**, select **Export JSON** and confirm **Export**. After success, copy the file off the headset.

```sh
adb pull /sdcard/Android/data/com.mrnat.questcomic/files/Exchange/quest-comic.json quest-comic.json
```

Back up the original CBZ files separately. Restore on an installation that has already run once. Preserve any existing export before replacing the exchange file. Transfer your backup with

```sh
adb push quest-comic.json /sdcard/Android/data/com.mrnat.questcomic/files/Exchange/quest-comic.json
```

Choose **Settings → Import JSON** and confirm **Import**. Reimport byte-identical CBZ files to reconnect their records.

See [MANUAL_TESTING.md](MANUAL_TESTING.md) for headset checks. No APK build or runtime tests were performed as part of this source delivery.
