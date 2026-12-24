# Distribution and license inventory

Quest Comic v0.3.0 uses the Godot Android export stack and an ARM64 archive reader. The Android bridge and archive adapter are project code. No comics, logos, AI services or sample media are shipped. Keep [notices](notices/) with the source and preserve the export preset's text-file inclusion rule. The APK carries the notices under `assets/notices/`.

## Shipped components

| Component | Terms and attribution |
| --- | --- |
| [Godot Engine 4.6.3](https://github.com/godotengine/godot/tree/4.6.3-stable) | MIT. Keep [Godot's license](notices/Godot-LICENSE.txt) and [component copyrights and license texts](notices/Godot-COPYRIGHT.txt). These cover the engine's bundled third-party software, including its image and ZIP libraries and fonts. The upstream inventory also lists components outside this export. |
| AndroidX | Apache 2.0. Template dependencies include Fragment 1.8.6, Core Splashscreen 1.0.1, DocumentFile 1.1.0, Activity, annotations, architecture components, collections, concurrency, Core, CustomView, Lifecycle, Loader, ProfileInstaller, SavedState, Startup, Tracing, VersionedParcelable and ViewPager. |
| Kotlin runtime, kotlinx.coroutines 1.6.4, JetBrains annotations, JSpecify and Guava ListenableFuture | Apache 2.0. Retain the [Android acknowledgments](notices/Android.txt) and [Apache license](notices/Apache-2.0.txt). |
| [Khronos OpenXR Loader for Android](https://github.com/KhronosGroup/OpenXR-SDK-Source/tree/release-1.1.54) | The merged manifest and resolved AAR identify 1.1.54. Its POM specifies Apache 2.0. Keep the [loader dependencies' notices](notices/OpenXR-dependencies.txt) for JsonCpp (public domain or MIT), jnipp (MIT) and Collabora Android JNI wrappers (Boost Software License 1.0). |
| Android NDK C++ runtime | Apache 2.0 with LLVM exceptions. [LLVM text](notices/LLVM.txt) includes the libc++ and libc++abi notices from the NDK r29 toolchain. |
| [libarchive 3.8.12](https://github.com/libarchive/libarchive/tree/v3.8.12) | RAR, RAR5, 7-Zip and TAR readers plus supporting code. Keep the [archive notices](notices/Archive.txt) and the [Apache 2.0 text](notices/Apache-2.0.txt). |
| [XZ Utils 5.8.5](https://github.com/tukaani-project/xz/tree/v5.8.5) | Decoder-only liblzma is BSD Zero Clause (0BSD). The XZ Utils and XZ Embedded attributions and [0BSD text](notices/Archive.txt) are included. |
| Android platform libraries | The archive bridge links to Android's system zlib, math, dynamic loader and C libraries. No additional copies of these shared objects are bundled by the bridge. |

Apache 2.0 permits commercial redistribution. Retain the license, attribution and any applicable NOTICE text. Identify changes to upstream files when modifying them. MIT components require the applicable copyright and permission notices. The components above impose no application-wide source publication requirement. Build tools such as the JDK, SDK and Gradle are separate from the APK. Recheck the actual dependency graph and notices when changing templates or building a store release. Use a protected production signing key for commercial distribution. Plan migration separately from this debug-signed sideload channel.

## Native archive dependency review

The [archive build](ARCHIVES.md) checks upstream source digests before compiling. The ARM64 link map for this version shows selected libarchive and liblzma objects. The ELF dependency table lists only `libz.so`, `libm.so`, `libdl.so` and `libc.so`. Recheck the map, individual source notices and the final APK after any version, compiler or feature change.

- The libarchive project's [COPYING](https://github.com/libarchive/libarchive/blob/v3.8.12/COPYING) defers to individual files. The linked readers use two-clause BSD terms. Keep applicable copyrights, conditions and warranty disclaimers with binaries and retain the notices in redistributed source. Supporting code includes a University of California Regents non-endorsement condition.
- Retain Unicode License v3 and the Unicode copyright and permission notice for the character tables. The PPMdH implementation and portions of the 7-Zip reader carry public-domain dedications.
- Libarchive's BLAKE2 reference files offer multiple licenses. This distribution selects Apache 2.0, with Samuel Neves's attribution in the [archive notices](notices/Archive.txt).
- The 7-Zip filters use 0BSD XZ code. The [XZ licensing summary](https://github.com/tukaani-project/xz/blob/v5.8.5/COPYING) distinguishes liblzma from tools, scripts and build helpers with other terms. Only decoder library code enters the Android binary. The build omits the XZ utilities, GNU getopt implementation, shell helpers and upstream test suites.
- The reader does not ship UnRAR, a RAR writer or an external decompression service. The selected decoder dependencies require no licensing fees, royalties or proprietary application source disclosure. Their notices remain applicable to redistribution. A commercial release still needs review of its exact binaries, branding and distribution channel.
