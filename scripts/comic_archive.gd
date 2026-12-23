@abstract
extends RefCounted
## One instance per worker. The page order and indices are independent of
## presentation mode. A damaged page returns null and still occupies its slot.

const Decoder = preload("res://scripts/image_decoder.gd")
const MAX_ENTRIES := 20000
const EXTENSIONS := ["jpg", "jpeg", "png", "webp", "bmp"]

var pages := PackedStringArray()

## Empty string on success, otherwise a message suitable for the library.
@abstract func open(path: String) -> String

@abstract func read(index: int) -> Image

@abstract func close() -> void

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
