extends "res://scripts/comic_archive.gd"
## Each image is opened only for the duration of a page read. The provider
## controls the original paths. Their display names determine page order.

const MAX_MANIFEST_BYTES := 16 * 1024 * 1024

var _locations := {}
var _decoder := Decoder.new()

func open(path: String) -> String:
	close()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "Image list unavailable. Refresh or reselect the source."
	if file.get_length() > MAX_MANIFEST_BYTES:
		return "Image list exceeds 16 MiB."
	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not data is Dictionary or not data.get("names") is Array or not data.get("paths") is Array:
		return "Invalid image list."
	if data.names.size() != data.paths.size() or data.names.size() > MAX_ENTRIES:
		return "Invalid image list or over 20,000 pages."

	var names: Array[String] = []
	for i in data.names.size():
		var name: Variant = data.names[i]
		var location: Variant = data.paths[i]
		if not name is String or name.length() > 4096 or not location is String:
			return "Invalid image name or location."
		if not location.begins_with("content://") and not location.begins_with("/"):
			return "Expected an Android document or local image."
		if not _is_page(name) or _locations.has(name):
			continue
		names.append(name)
		_locations[name] = location
	if names.is_empty():
		return "No supported page images in this folder."
	names.sort_custom(_page_before)
	pages = PackedStringArray(names)
	return ""

func read(index: int) -> Image:
	if index < 0 or index >= pages.size():
		return null
	var file := FileAccess.open(_locations[pages[index]], FileAccess.READ)
	if file == null:
		return null
	var size := file.get_length()
	if size <= 0 or size > Decoder.MAX_FILE_BYTES:
		return null
	var data := file.get_buffer(size)
	file.close()
	return _decoder.decode_bytes(data) if data.size() == size else null

func close() -> void:
	_locations.clear()
	pages = PackedStringArray()
