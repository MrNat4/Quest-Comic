extends RefCounted

const Archive = preload("res://scripts/comic_archive.gd")
const Images = preload("res://scripts/image_archive.gd")
const Zip = preload("res://scripts/cbz_archive.gd")

## An image source always has a private manifest, even for a single image.
## ZIP and CBZ share a reader and may have opaque content URIs without a suffix.
static func create(path: String) -> Archive:
	if path.ends_with(".images.json") and not path.begins_with("content://"):
		return Images.new()
	return Zip.new()
