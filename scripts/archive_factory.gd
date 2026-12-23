extends RefCounted

const Archive = preload("res://scripts/comic_archive.gd")
const Images = preload("res://scripts/image_archive.gd")
const Native = preload("res://scripts/native_archive.gd")
const Zip = preload("res://scripts/cbz_archive.gd")

## An image source always has a private manifest, even for a single image.
## ZIP and CBZ share a reader and may have opaque content URIs without a suffix.
static func create(path: String) -> Archive:
	if path.ends_with(".images.json") and not path.begins_with("content://"):
		return Images.new()
	# Content URIs may lack an extension. Existing offline stores use
	# SHA-256.cbz and the temporary import path ends in .part for all formats.
	# Select by magic without ever letting libarchive decode the ZIP path.
	var file := FileAccess.open(path, FileAccess.READ)
	if file != null:
		var prefix := file.get_buffer(mini(512, file.get_length()))
		file.close()
		if Native.recognized(prefix):
			return Native.new()
	return Zip.new()
