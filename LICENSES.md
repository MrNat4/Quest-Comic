# Distribution and license inventory

Quest Comic v0.2.0 uses the existing Godot Android export stack. The storage plugin is project code written against Android and Godot APIs. It adds no runtime library. No comics, logos, AI services or sample media are shipped. Keep [notices](notices/) with the source and preserve the export preset's text-file inclusion rule. The APK carries the notices under `assets/notices/`.

## Shipped components

| Component | Terms and attribution |
| --- | --- |
| [Godot Engine 4.6.3](https://github.com/godotengine/godot/tree/4.6.3-stable) | MIT. Keep [Godot's license](notices/Godot-LICENSE.txt) and [component copyrights and license texts](notices/Godot-COPYRIGHT.txt). These cover the engine's bundled third-party software, including its image and ZIP libraries and fonts. The upstream inventory also lists components outside this export. |
| AndroidX | Apache 2.0. Template dependencies include Fragment 1.8.6, Core Splashscreen 1.0.1, DocumentFile 1.1.0, Activity, annotations, architecture components, collections, concurrency, Core, CustomView, Lifecycle, Loader, ProfileInstaller, SavedState, Startup, Tracing, VersionedParcelable and ViewPager. |
| Kotlin runtime, kotlinx.coroutines 1.6.4, JetBrains annotations, JSpecify and Guava ListenableFuture | Apache 2.0. Retain the [Android acknowledgments](notices/Android.txt) and [Apache license](notices/Apache-2.0.txt). |
| [Khronos OpenXR Loader for Android](https://github.com/KhronosGroup/OpenXR-SDK-Source/tree/release-1.1.54) | The merged manifest and resolved AAR identify 1.1.54. Its POM specifies Apache 2.0. Keep the [loader dependencies' notices](notices/OpenXR-dependencies.txt) for JsonCpp (public domain or MIT), jnipp (MIT) and Collabora Android JNI wrappers (Boost Software License 1.0). |
| Android NDK C++ runtime | Apache 2.0 with LLVM exceptions. [LLVM text](notices/LLVM.txt) includes the libc++ and libc++abi notices from the NDK r29 toolchain. |

Apache 2.0 permits commercial redistribution. Retain the license, attribution and any applicable NOTICE text. Identify changes to upstream files when modifying them. MIT components require the applicable copyright and permission notices. The components above impose no application-wide source publication requirement. Build tools such as the JDK, SDK and Gradle are separate from the APK. Recheck the actual dependency graph and notices when changing templates or building a store release. Use a protected production signing key for commercial distribution. Plan migration separately from this debug-signed sideload channel.

## RAR investigation

Neither RAR implementation is distributed or linked in this release.

- [RARLAB's official UnRAR source](https://www.rarlab.com/rar_add.htm), version 7.3.3, contains `unrar/license.txt`. Alexander Roshal permits free RAR handling and redistribution as part of other software. The license prohibits developing a compatible archiver or recreating the RAR compression algorithm. If modified source is redistributed separately or in another package, retain paragraph 2 verbatim as the license specifies in the license or documentation and in the resulting source comments. Review the exact version's license again before integration. This is a restricted decompression license.
- [libarchive](https://github.com/libarchive/libarchive/blob/master/COPYING) has permissive BSD terms. Its [RAR](https://github.com/libarchive/libarchive/blob/master/libarchive/archive_read_support_format_rar.c) and [RAR5](https://github.com/libarchive/libarchive/blob/master/libarchive/archive_read_support_format_rar5.c) readers carry two-clause BSD notices. Preserve copyright, conditions and disclaimers in source and in the documentation or other materials for binaries. Check individual files, BLAKE2 code and any enabled filters and dependencies for separate terms. Its RAR coverage has limitations.
- Godot ZIPReader cannot decode RAR. Either route needs an Android ARM64 bridge with resource limits, cancellation and handling of solid archives and non-seekable sources. CBR and RAR are deferred until those paths and redistribution notices can be validated. The current reader can use a separate ZIP/CBZ or loose image folder prepared by the reader.
