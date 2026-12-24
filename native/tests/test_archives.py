"""Run with Python 3 after 'sh native/build-reader.sh host' on Linux.

Use upstream reference fixtures, plus locally generated image-only TAR and
7-Zip books. No file in a comic is ever extracted using its original path.
"""
import binascii
import ctypes as ct
import io
import os
from pathlib import Path
import shutil
import struct
import subprocess
import tarfile
import tempfile
import zlib

ROOT = Path(os.environ.get("QC_BUILD_DIR", Path(__file__).resolve().parents[1] / "build/reader"))
GODOT = os.environ.get("QC_GODOT")
FIXTURES = ROOT / "libarchive-3.8.12/libarchive/test"


def request(path, ordinal=-1, length=0, rejected=False):
    call = subprocess.run(
        [ROOT / "probe", path, str(ordinal), str(length)],
        stdout=subprocess.PIPE, timeout=10, check=False,
    )
    assert call.returncode == int(rejected), (path, ordinal, call.returncode)
    return call.stdout


def contents(path):
    data = request(path)
    if GODOT and path.suffix in (".cb7", ".cbt"):
        path.with_suffix(path.suffix + ".index").write_bytes(data)
    items = {}
    while data:
        i, size, count = struct.unpack_from("<III", data)
        name = data[12:12 + count].decode()
        items[name] = (i, size)
        data = data[12 + count:]
    # Force independent backwards access, including for the solid RAR5 fixture.
    pages = {}
    for name, (i, size) in reversed(items.items()):
        if size:
            pages[name] = request(path, i, size)
            if GODOT and path.suffix in (".cb7", ".cbt"):
                path.with_suffix(f"{path.suffix}.{i}").write_bytes(pages[name])
    return pages


def reference(dest, filename):
    src = FIXTURES / f"test_read_format_{filename}.uu"
    path = dest / filename
    path.write_bytes(b"".join(binascii.a2b_uu(line) for line in src.read_bytes().splitlines()
                              if not line.startswith((b"begin ", b"end"))))
    return path


def rar_data(n, count):
    # The upstream RAR5 fixtures use this deterministic integer sequence.
    return b"".join(struct.pack("<I", max(0, i*i - 3*i + 1 + n)) for i in range(1, count + 1))


def png(value):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 8, 12, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress((b"\0" + bytes([value])*24)*12)) + chunk(b"IEND", b""))


def seven_zip(path, pages):
    # Only the test fixture writer uses the Linux system's libarchive.
    api = ct.CDLL("libarchive.so.13")
    api.archive_write_new.restype = api.archive_entry_new.restype = ct.c_void_p
    writer = ct.c_void_p(api.archive_write_new())
    assert api.archive_write_set_format_7zip(writer) == 0
    assert api.archive_write_set_options(writer, b"compression=lzma2") == 0
    assert api.archive_write_open_filename(writer, os.fsencode(path)) == 0
    for name, image in pages.items():
        entry = ct.c_void_p(api.archive_entry_new())
        api.archive_entry_set_pathname(entry, name.encode())
        api.archive_entry_set_size(entry, ct.c_int64(len(image)))
        api.archive_entry_set_mode(entry, 0o100644)
        assert api.archive_write_header(writer, entry) == 0
        assert api.archive_write_data(writer, image, ct.c_size_t(len(image))) == len(image)
        api.archive_entry_free(entry)
    assert api.archive_write_close(writer) == api.archive_write_free(writer) == 0


def check_godot(work):
    tests = Path(__file__).resolve().parent
    (work / "project.godot").write_text('config_version=5\n[application]\nconfig/name="Archive Tests"\n')
    (work / "scripts").mkdir()
    for script in ("archive_factory", "native_archive", "comic_archive", "cbz_archive", "image_archive", "image_decoder"):
        shutil.copyfile(tests.parents[1] / "scripts" / f"{script}.gd", work / "scripts" / f"{script}.gd")
    shutil.copyfile(tests / "test_image_books.gd", work / "test_image_books.gd")
    result = subprocess.run(
        [GODOT, "--headless", "--xr-mode", "off", "--path", work, "--script", "res://test_image_books.gd"],
        env=dict(os.environ, XDG_DATA_HOME=str(work / "data"), XDG_CONFIG_HOME=str(work / "config"),
                 XDG_CACHE_HOME=str(work / "cache")), stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        text=True, timeout=15, check=True,
    )
    print(result.stdout.strip())
    assert "PASS Godot" in result.stdout and "ERROR:" not in result.stdout


def run(work):
    for filename in ["rar_compress_normal.rar", "rar_compress_best.rar"]:
        data = contents(reference(work, filename))
        assert data["testdir/test.txt"] == b"test text document\r\n"
        assert data["LibarchiveAddingTest.html"] == data["testdir/LibarchiveAddingTest.html"]
    assert contents(reference(work, "rar5_compressed.rar"))["test.bin"] == rar_data(0, 300)
    assert contents(reference(work, "rar5_multiple_files_solid.rar")) == {
        f"test{i}.bin": rar_data(i, 1024) for i in range(1, 5)}
    print("PASS compressed RAR, RAR5 and solid RAR5, including reverse seeks")
    for filename in ["rar5_solid_encrypted.rar", "rar5_bad_tables.rar", "7zip_encryption.7z"]:
        request(reference(work, filename), rejected=True)
    one = contents(reference(work, "7zip_lzma1.7z"))
    assert one and one == contents(reference(work, "7zip_lzma2.7z"))
    assert one == contents(reference(work, "7zip_deflate.7z"))
    print("PASS 7-Zip LZMA1, LZMA2, Deflate and rejected damaged/encrypted cases")
    pages = {f"Chapter/{n}.PNG": png(n) for n in [10, 1, 2]}
    path = work / "image.cbt"
    with tarfile.open(path, "w") as tar:
        for name, image in pages.items():
            info = tarfile.TarInfo(name)
            info.size = len(image)
            tar.addfile(info, io.BytesIO(image))
        link = tarfile.TarInfo("link.png")
        link.type = tarfile.SYMTYPE
        link.linkname = "../external.png"
        tar.addfile(link)
    assert contents(path) == pages
    request(path, 0, 33*1024*1024, rejected=True)
    path = work / "image.cb7"
    seven_zip(path, pages)
    assert contents(path) == pages
    request(path, 0, 1, rejected=True)
    if GODOT:
        check_godot(work)
    path.write_bytes(path.read_bytes()[:16])
    request(path, rejected=True)
    print("PASS image CBT and CB7, symlink exclusion, size guards and truncation")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir=ROOT) as temp:
        run(Path(temp))
