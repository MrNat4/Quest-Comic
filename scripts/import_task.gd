extends RefCounted
## One worker-owned archive and one decoded image at most. Only stop() shares
## state with the render thread. The Java copier waits until this task finishes.
const Archive = preload("res://scripts/cbz_archive.gd")
const STAGE := "user://books/incoming.part"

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

func validate(id: String) -> Dictionary:
	var archive := Archive.new()
	var problem := archive.open(STAGE)
	if not problem.is_empty():
		return {"error": problem}
	var count := archive.pages.size()
	var cover: Image
	for page in count:
		if _stopped():
			break
		cover = archive.read(page)
		if cover != null:
			break
	archive.close()
	if _stopped():
		return {}
	if cover == null:
		return {"error": "No readable pages found."}

	var factor := minf(192.0 / cover.get_width(), 256.0 / cover.get_height())
	if factor < 1.0:
		var width := maxi(1, roundi(cover.get_width() * factor))
		var height := maxi(1, roundi(cover.get_height() * factor))
		cover.resize(width, height, Image.INTERPOLATE_BILINEAR)
	var target := "user://books/%s.cbz" % id
	var duplicate := FileAccess.file_exists(target)
	if not duplicate and DirAccess.rename_absolute(STAGE, target) != OK:
		return {"error": "Cannot save the private archive."}
	# Thumbnail failure should never discard a readable comic. Reimporting
	# a duplicate can repair this derived file without resetting progress.
	var thumb := "user://thumbs/%s.png" % id
	var temp := thumb + ".part.png"
	var cached := cover.save_png(temp) == OK and DirAccess.rename_absolute(temp, thumb) == OK
	if not cached and FileAccess.file_exists(temp):
		DirAccess.remove_absolute(temp)
	return {"count": count, "duplicate": duplicate, "cached": cached}
