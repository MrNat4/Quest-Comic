extends "res://scripts/comic_archive.gd"

const Decoder = preload("res://scripts/image_decoder.gd")
const MAX_ENTRIES := 20000
const MAX_DIRECTORY := 8 * 1024 * 1024
const EXTENSIONS := ["jpg", "jpeg", "png", "webp", "bmp"]

var _zip: ZIPReader
var _lengths := {}
var _decoder := Decoder.new()

func open(path: String) -> String:
	close()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "Cannot open the comic file."
	var sizes := PackedInt32Array()
	var problem := _check_directory(file, sizes)
	file.close()
	if not problem.is_empty():
		return problem

	var reader := ZIPReader.new()
	if reader.open(path) != OK:
		return "Cannot read this ZIP archive."
	_zip = reader
	# Use ZIPReader's exact path strings, including case and separators. Duplicate
	# names always address the first occurrence in ZIPReader.read_file().
	var files := _zip.get_files()
	if files.size() != sizes.size():
		close()
		return "Inconsistent ZIP directory."
	var names: Array[String] = []
	var seen := {}
	for i in files.size():
		var path_in_book := files[i]
		if seen.has(path_in_book):
			continue
		seen[path_in_book] = true
		if sizes[i] < 0 or not _is_page(path_in_book):
			continue
		names.append(path_in_book)
		_lengths[path_in_book] = sizes[i]
	if names.is_empty():
		close()
		return "No supported page images in this comic."
	names.sort_custom(_page_before)
	pages = PackedStringArray(names)
	return ""

func close() -> void:
	if _zip != null:
		_zip.close()
		_zip = null
	pages = PackedStringArray()
	_lengths.clear()

func read(index: int) -> Image:
	if _zip == null or index < 0 or index >= pages.size():
		return null
	var path := pages[index]
	var expected: int = _lengths[path]
	if expected <= 0:
		return null
	var data := _zip.read_file(path, true)
	if data.size() != expected:
		return null
	return _decoder.decode_bytes(data)

static func _page_before(a: String, b: String) -> bool:
	var order := a.naturalnocasecmp_to(b)
	return a < b if order == 0 else order < 0

static func _is_page(path: String) -> bool:
	var normalized := path.replace("\\", "/").to_lower()
	if normalized.get_extension() not in EXTENSIONS:
		return false
	for part in normalized.split("/", false):
		if part == ".":
			continue
		if part.begins_with(".") or part in ["__macosx", "thumbs", "thumbnails", "@eadir", "metadata"]:
			return false
	var stem := normalized.get_file().get_basename()
	for tag in ["thumb", "thumbnail"]:
		if stem == tag:
			return false
		for separator in [".", "-", "_"]:
			if stem.begins_with(tag + separator) or stem.ends_with(separator + tag):
				return false
	return true

# Godot 4.6's ZIPReader allocates the entire advertised uncompressed member
# before read_file returns. Bound those sizes before any member is read.
# Only the directory and a small tail are inspected. No files are extracted.
static func _check_directory(file: FileAccess, sizes: PackedInt32Array) -> String:
	var length := file.get_length()
	if length < 22 or length >= 0x100000000:
		return "Expected a ZIP32 comic smaller than 4 GiB."
	var window := mini(65535, length)
	file.seek(length - window)
	var tail := file.get_buffer(window)
	var end_pos := -1
	# Mirror minizip's last-signature lookup. Refuse ambiguous ZIP64 locators
	# that could make the native reader select a different directory.
	for i in range(tail.size() - 4, -1, -1):
		if tail[i] != 0x50:
			continue
		var signature := tail.decode_u32(i)
		if signature == 0x07064b50 and i + 20 <= tail.size() and tail.decode_u32(i + 4) == 0 and tail.decode_u32(i + 16) == 1:
			return "ZIP64 comics are unsupported."
		if signature == 0x06054b50 and end_pos < 0:
			end_pos = i
	if end_pos < 0 or end_pos + 22 > tail.size() or end_pos + 22 + tail.decode_u16(end_pos + 20) != tail.size():
		return "Missing or invalid ZIP directory."
	var count := tail.decode_u16(end_pos + 10)
	var size := tail.decode_u32(end_pos + 12)
	var start := tail.decode_u32(end_pos + 16)
	if tail.decode_u32(end_pos + 4) != 0 or tail.decode_u16(end_pos + 8) != count:
		return "Multi-part ZIP archives are unsupported."
	if count == 0:
		return "This comic is empty."
	if count > MAX_ENTRIES or size > MAX_DIRECTORY:
		return "ZIP directory exceeds 20,000 entries or 8 MiB."
	if start + size != length - window + end_pos or size < count * 46:
		return "Invalid ZIP directory bounds."

	file.seek(start)
	var directory := file.get_buffer(size)
	var pos := 0
	for i in count:
		if pos + 46 > directory.size() or directory.decode_u32(pos) != 0x02014b50:
			return "Damaged ZIP directory record."
		var flags := directory.decode_u16(pos + 8)
		var method := directory.decode_u16(pos + 10)
		var compressed := directory.decode_u32(pos + 20)
		var expanded := directory.decode_u32(pos + 24)
		var name_size := directory.decode_u16(pos + 28)
		var attrs := directory.decode_u32(pos + 38)
		var local := directory.decode_u32(pos + 42)
		pos += 46 + name_size + directory.decode_u16(pos + 30) + directory.decode_u16(pos + 32)
		if pos > directory.size() or name_size > 4096:
			return "Invalid or oversized ZIP path."
		# Negative skips hidden/system/directory entries. Zero keeps a page's
		# index but forbids its read, so neighbours remain navigable.
		if (attrs & 0x16) != 0:
			sizes.append(-1)
		elif (flags & 1) != 0 or method not in [0, 8] or local + 30 + compressed > start:
			sizes.append(0)
		elif expanded > Decoder.MAX_FILE_BYTES or compressed > Decoder.MAX_FILE_BYTES + 65536:
			sizes.append(0)
		else:
			sizes.append(expanded)
	return ""
