extends SceneTree
## Linux probe output replaces the JNI transfer only. The real archive factory,
## binary index decoder, natural sort, ordinal lookup and image decoder run here.

const Factory = preload("res://scripts/archive_factory.gd")
const Native = preload("res://scripts/native_archive.gd")

class HostBridge:
	extends RefCounted

	func archive_item(path: String, ordinal: int, length: int) -> PackedByteArray:
		var result := FileAccess.get_file_as_bytes(path + "." + str(ordinal))
		assert(result.size() == length)
		return result

func _initialize() -> void:
	for path in ["res://image.cb7", "res://image.cbt"]:
		var book := Factory.create(path) as Native
		assert(book != null)
		book._bridge = HostBridge.new()
		book._location = path
		var index := FileAccess.get_file_as_bytes(path + ".index")
		assert(book._index(index).is_empty())
		assert(book.pages == PackedStringArray(["Chapter/1.PNG", "Chapter/2.PNG", "Chapter/10.PNG"]))
		for page in [2, 0, 1]:
			var image := book.read(page)
			assert(image != null and image.get_size() == Vector2i(8, 12))
			assert(image.get_pixel(0, 0).r8 == [1, 2, 10][page])
		book.close()
	print("PASS Godot CB7/CBT signature detection, natural ordering and page pixels")
	quit()
