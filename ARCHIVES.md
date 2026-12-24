# Archive readers in v0.3.0

The existing CBZ and ZIP path still uses Godot ZIPReader. The Android storage plugin now also reads these local formats through libarchive.

| Publication | Supported cases and limits |
| --- | --- |
| CBR / RAR | Single-volume unencrypted RAR and RAR5. Some solid RAR5 files work. Support varies by method and archive structure. |
| CB7 / 7z | Single-volume unencrypted 7-Zip. The tested reader handles LZMA, LZMA2 and Deflate examples. Methods requiring optional codecs such as bzip2 are outside this build. |
| CBT / TAR | Plain TAR with regular file members, including nested folders. Compressed outer containers such as tar.gz are outside this build. |

Use **Add comics** for these formats. File selection uses the displayed extension. The archive factory then examines the signature because Android document URIs and older private storage filenames can hide the original extension. A shared image decoder and natural path sort keep page numbering consistent. Seekable Android documents and local files can be read directly. For a stream-only provider try **Offline copy** with consent.

## Memory and random access

- The native reader borrows a read-only descriptor for one index or member request. It never writes archive members to disk. Symlinks, hard links, sparse entries and nonregular members are excluded.
- Each indexed page keeps its original entry ordinal. Every cache miss reopens the archive and skips preceding entries until the requested ordinal. The page cache retains visible and nearby results. A solid archive can require decompression of earlier pages during a seek, especially near the end. Large solid books may open or turn slowly. A separate ordinary CBZ is a practical fallback.
- The native limits are a nonempty archive smaller than 4 GiB, at most 20,000 entries, 2 GiB cumulative declared member sizes, 8 MiB for the index, 4,096 bytes per name and 32 MiB per requested image. The existing decoder also enforces 16,777,216 pixels and 8,192 pixels per side. Oversized members cannot be read as pages.
- Each native request budgets 144 MiB of cumulative calls through the linked decoder's wrapped malloc, calloc and realloc. This is separate from Java transfer arrays, Godot image decoding, page textures and allocator overhead. The limits can reject otherwise valid large files. Cancellation and stale-result handling occur between requests. They cannot interrupt a running native read.
- Encrypted, split and some damaged or unsupported archives can fail as a whole. After indexing, an unreadable page can display an error while other pages remain accessible.

## Local build

Use the existing [Android toolchain](BUILD.md) and a Linux x86-64 build host with a POSIX shell, make, curl, tar with XZ support and sha256sum. Set `ANDROID_HOME` to the Android SDK with NDK r29 (29.0.14206865) or set `ANDROID_NDK_HOME` to the NDK directory. From the repository root, run

```sh
sh native/build-reader.sh
sh android/build/gradlew -p native installPlugin
```

The first command downloads published sources for libarchive 3.8.12 and XZ Utils 5.8.5, verifies their pinned SHA-256 digests, and builds a read-only ARM64 library under `native/build/reader-libs/arm64-v8a/`. The script reuses source packages and build directories in `native/build/reader/`. Set `QC_BUILD_DIR` to choose another scratch location. Use a fresh location after changing compilers or flags. Upstream tools and test fixtures stay outside the application.

The second command packages `jni/arm64-v8a/libqcarchive.so` in the Android plugin. Confirm that the final APK contains `lib/arm64-v8a/libqcarchive.so` and the [archive notices](notices/Archive.txt). A plugin built without the ARM64 library leaves the added formats unavailable.

## Regression tests

On Linux, use a C compiler, zlib development headers, Python 3, and system `libarchive.so.13` for generating the 7-Zip fixture. The decoder under test is the project's pinned host build. To run the tests including the optional Godot bridge simulation, set `QC_GODOT` to the local Godot 4.6.3 Standard executable.

```sh
sh native/build-reader.sh host
QC_GODOT=/path/to/godot python3 native/tests/test_archives.py
```

The v0.3.0 host run passed compressed RAR, compressed and solid RAR5 including reverse access, 7-Zip LZMA1/LZMA2/Deflate fixtures, image-only CBT and CB7, symlink exclusion, length limits, truncation and selected encrypted or damaged fixtures. The RAR fixtures contain known text and binary payloads. The CBT and CB7 tests compare PNG bytes and use Godot to verify natural page order and pixel values with a test bridge substituting for JNI.

Headset validation is still required. Try each format through the Android picker and USB, then turn backward through a large solid book. Check loading times, cancellation, suspended access, original file hashes and saved bookmarks. The host checks do not exercise the live Android JNI bridge or Quest storage grants.
