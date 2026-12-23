extends "res://scripts/comic_archive.gd"
## The Android bridge borrows read-only handles one at a time. No extraction to
## disk. Keep page naming, ordering and image limits identical to the ZIP path.
const MAX_INDEX_BYTES := 8 * 1024 * 1024
var _decoder := Decoder.new()
var _location := ""
var _entries := {}
var _bridge: Object

static func recognized(prefix: PackedByteArray) -> bool:
	if prefix.size() >= 6 and prefix.slice(0, 6).hex_encode() in ["526172211a07", "377abcaf271c"]:
		return true
	if prefix.size() < 512 or prefix.decode_u16(0) == 0x4b50:
		return false
	if prefix.slice(257, 262) == "ustar".to_ascii_buffer():
		return true
	# A classic TAR header predates the ustar marker.
	var expected := 0
	for i in range(148, 156):
		if prefix[i] in [0, 32]:
			continue
		if prefix[i] < 48 or prefix[i] > 55:
			return false
		expected = (expected << 3) + prefix[i] - 48
	var total := 0
	for i in 512:
		total += 32 if i >= 148 and i < 156 else prefix[i]
	return expected == total

func open(path: String) -> String:
	close()
	if not Engine.has_singleton("QuestComic"):
		return "This format needs the Android archive plugin."
	_bridge = Engine.get_singleton("QuestComic")
	if not _bridge.has_java_method("archive_item"):
		return "Update the QuestComic Android plugin for this format."
	_location = ProjectSettings.globalize_path(path) if path.begins_with("user://") else path
	var data: PackedByteArray = _bridge.archive_item(_location, -1, 0)
	return _index(data)

func _index(data: PackedByteArray) -> String:
	if data.is_empty() or data.size() > MAX_INDEX_BYTES:
		return "Unreadable, encrypted or unsupported archive, or decoder limit reached."
	var pos := 0
	var names: Array[String] = []
	while pos < data.size():
		if data.size() - pos < 12:
			return "Damaged archive entry list."
		var ordinal := data.decode_u32(pos)
		var size := data.decode_u32(pos + 4)
		var length := data.decode_u32(pos + 8)
		pos += 12
		if ordinal >= MAX_ENTRIES or length > 4096 or pos + length > data.size():
			return "Invalid archive name or entry count."
		var filename := data.slice(pos, pos + length).get_string_from_utf8()
		pos += length
		if not _is_page(filename) or _entries.has(filename):
			continue
		_entries[filename] = Vector2i(ordinal, size)
		names.append(filename)
	if names.is_empty():
		return "No supported page images in this comic."
	names.sort_custom(_page_before)
	pages = PackedStringArray(names)
	return ""

func read(index: int) -> Image:
	if index < 0 or index >= pages.size() or _bridge == null:
		return null
	var entry: Vector2i = _entries[pages[index]]
	if entry.y < 1 or entry.y > Decoder.MAX_FILE_BYTES:
		return null
	var data: PackedByteArray = _bridge.archive_item(_location, entry.x, entry.y)
	return _decoder.decode_bytes(data) if data.size() == entry.y else null

func close() -> void:
	pages = PackedStringArray()
	_entries.clear()
	_location = ""
	_bridge = null
