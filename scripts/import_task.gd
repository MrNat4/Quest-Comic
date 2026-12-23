extends RefCounted
## One read-only archive per worker. The Android queue holds the next item
## until Godot accepts this result. The only staging writes are private.
const Factory = preload("res://scripts/archive_factory.gd")
const Library = preload("res://scripts/library_manager.gd")
const STAGE := "user://books/incoming.part"
const LIST := "user://books/incoming.images.json"

var _lock := Mutex.new()
var _cancelled := false

func stop() -> void:
	_lock.lock()
	_cancelled = true
	_lock.unlock()

func _stopped() -> bool:
	_lock.lock()
	var stopped := _cancelled
	_lock.unlock()
	return stopped

static func clear_stage() -> void:
	for path in [STAGE, LIST]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func _manifest(item: Dictionary) -> bool:
	var bytes := JSON.stringify({"names": item.names, "paths": item.paths}).to_utf8_buffer()
	if bytes.size() > 16 * 1024 * 1024:
		return false
	var file := FileAccess.open(LIST, FileAccess.WRITE)
	if file == null:
		return false
	var saved := file.store_buffer(bytes)
	file.close()
	return saved

func validate(item: Dictionary, front: int) -> Dictionary:
	var id: String = item.id
	var target := Library.path(id)
	var existing := FileAccess.file_exists(target)
	var source := {}
	var path := target
	if not existing:
		if item["private"]:
			path = STAGE
		else:
			source = {"path": item.path, "images": item.images}
			path = item.path
			if item.images:
				if not _manifest(item):
					return {"error": "Could not save image list (16 MiB maximum)."}
				path = LIST
	var archive := Factory.create(path)
	var problem := archive.open(path)
	if not problem.is_empty():
		if path.begins_with("content://"):
			problem += " Try Offline copy for a stream-only provider."
		return {"error": problem}
	var count := archive.pages.size()
	var cover: Image
	for page in count:
		if _stopped():
			archive.close()
			return {}
		cover = archive.read(page)
		if cover != null:
			break
	if cover == null:
		archive.close()
		return {"error": "No readable pages found."}
	var cached := _thumbnail(cover, id)
	cover = null
	if front >= 0 and front < count and not _stopped():
		cover = archive.read(front)
		if cover != null:
			cached = _thumbnail(cover, id + "-front-" + str(front)) and cached
	archive.close()
	if _stopped():
		return {}
	if path == STAGE and DirAccess.rename_absolute(STAGE, target) != OK:
		return {"error": "Cannot save private archive."}
	if path == LIST and DirAccess.rename_absolute(LIST, Library.manifest(id)) != OK:
		return {"error": "Cannot save image list."}
	return {"count": count, "source": source, "cached": cached}

static func _thumbnail(cover: Image, key: String) -> bool:
	var factor := minf(192.0 / cover.get_width(), 256.0 / cover.get_height())
	if factor < 1.0:
		cover.resize(maxi(1, roundi(cover.get_width() * factor)),
				maxi(1, roundi(cover.get_height() * factor)), Image.INTERPOLATE_BILINEAR)
	var thumb := "user://thumbs/%s.png" % key
	var temp := thumb + ".part.png"
	var cached := cover.save_png(temp) == OK and DirAccess.rename_absolute(temp, thumb) == OK
	if not cached and FileAccess.file_exists(temp):
		DirAccess.remove_absolute(temp)
	return cached
