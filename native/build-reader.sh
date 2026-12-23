#!/bin/sh
# Linux host. Build the ARM64 decoder before installPlugin. No compiler tools,
# source archives or upstream executables are included in the APK.
set -eu
NATIVE=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
ROOT=${QC_BUILD_DIR:-"$NATIVE/build/reader"}
TARGET=${1:-android}
case "$TARGET" in
    android)
        NDK=${ANDROID_NDK_HOME:-"${ANDROID_HOME:?Set ANDROID_HOME}/ndk/29.0.14206865"}
        BIN="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
        export CC="$BIN/aarch64-linux-android26-clang" AR="$BIN/llvm-ar" RANLIB="$BIN/llvm-ranlib" NM="$BIN/llvm-nm" STRIP="$BIN/llvm-strip"
        HOST=--host=aarch64-linux-android
        export PKG_CONFIG=/bin/false
        ;;
    host) HOST=''; export CC=${CC:-cc} ;;
    *) echo "Usage: $0 [android|host]" >&2; exit 2 ;;
esac
export CFLAGS="-Os -fPIC -ffunction-sections -fdata-sections -fvisibility=hidden"
export LC_ALL=C
JOBS=${JOBS:-2}
mkdir -p "$ROOT"
cd "$ROOT"
ROOT=$(pwd)
fetch() {
    name=${1##*/}
    if [ ! -f "$name" ]; then
        curl -fLsS --retry 2 "$1" -o "$name.part"
        mv "$name.part" "$name"
    fi
    printf '%s  %s\n' "$2" "$name" | sha256sum -c -
    if [ ! -d "${name%.tar.xz}" ]; then tar xf "$name"; fi
}
fetch https://www.libarchive.org/downloads/libarchive-3.8.12.tar.xz eee4c0cd98fd69ca77fa1d8aaca8fc5ecbb93551f3f577ab4fa81cee86faa950
fetch https://github.com/tukaani-project/xz/releases/download/v5.8.5/xz-5.8.5.tar.xz 753b33d20371fc0765e202763ef7771000b255fcb0b73951cf8c2baa86be47d2
# Keep the toolchain and version names in the build directories so that
# switching between the host tests and packaging never reuses the wrong ABI.
XZ="$ROOT/xz-5.8.5"
LA="$ROOT/libarchive-3.8.12"
ZOBJ="$ROOT/$TARGET-5.8.5"
AOBJ="$ROOT/$TARGET-3.8.12"
mkdir -p "$ZOBJ" "$AOBJ"
cd "$ZOBJ"
if [ ! -f Makefile ]; then
    "$XZ/configure" $HOST --disable-shared --enable-static --disable-encoders \
        --disable-xz --disable-xzdec --disable-lzmadec --disable-lzmainfo --disable-doc \
        --disable-scripts --disable-nls --disable-symbol-versions --disable-microlzma \
        --disable-lzip-decoder --disable-dependency-tracking --disable-threads
fi
make -s -j"$JOBS" -C src/liblzma
cd "$AOBJ"
if [ ! -f Makefile ]; then
    CPPFLAGS="-I$XZ/src/liblzma/api" LDFLAGS="-L$ZOBJ/src/liblzma/.libs" \
    "$LA/configure" $HOST --disable-shared --enable-static --disable-dependency-tracking \
        --disable-bsdtar --disable-bsdcat --disable-bsdcpio --disable-bsdunzip \
        --without-bz2lib --without-libb2 --without-lz4 --without-zstd --without-lzo2 \
        --without-openssl --without-md --without-xml2 --without-expat --disable-acl --disable-xattr
fi
grep -q '^#define HAVE_LZMA_H 1' config.h || { echo "Missing LZMA decoder" >&2; exit 1; }
make -s -j"$JOBS" libarchive.la CPPFLAGS="-I$XZ/src/liblzma/api -I$LA/contrib/android/include"
set -- "$NATIVE/src/main/c/reader.c" -I"$LA/libarchive" "$AOBJ/.libs/libarchive.a" \
    "$ZOBJ/src/liblzma/.libs/liblzma.a" -lz -lm -Wl,--gc-sections,-z,defs \
    -Wl,--wrap=malloc,--wrap=calloc,--wrap=realloc,-Map,"$AOBJ/reader.map"
if [ "$TARGET" = android ]; then
    OUT="$NATIVE/build/reader-libs/arm64-v8a"
    mkdir -p "$OUT"
    "$CC" $CFLAGS -shared "$@" -Wl,-soname,libqcarchive.so,-z,max-page-size=16384 \
        -Wl,--exclude-libs,ALL -o "$OUT/libqcarchive.so"
    "$STRIP" --strip-unneeded "$OUT/libqcarchive.so"
else
    "$CC" $CFLAGS "$@" -o "$ROOT/probe"
fi
