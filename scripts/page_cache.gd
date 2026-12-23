extends Node
## One archive job at a time. Only the main thread observes requests, updates
## cache state, emits signals and uploads textures. Thread.wait_to_finish()
## transfers exclusive archive access back before dispatching another job.

signal indexed(id: String, pages: PackedStringArray, error: String)
signal ready_pages(id: String, indices: Array, textures: Array)

const Archive = preload("res://scripts/comic_archive.gd")
const Factory = preload("res://scripts/archive_factory.gd")

# A 16 Mi-pixel RGBA8 image with mipmaps is <86 MiB. Reserve two pages
# here (including small PNGs), two more for the renderer during a swap,
# 96 MiB upload staging, and 256 MiB each for one page worker and one
# import worker (encoded buffers, decode, orientation, mipmaps or resize).
# This is a 960 MiB image working budget, excluding driver/engine overhead,
# UI, archive directories and library records. Typical pages use far less.
const MIB := 1024 * 1024
const CACHE_LIMIT := 176 * MIB
const MIN_PRELOAD_SPACE := 8 * MIB

var _thread := Thread.new()
var _epoch := 0
var _job_epoch := 0
var _job_page := -1
var _book := ""
var _path := ""
var _needs_index := false
var _archive: Archive
var _wanted := []
var _neighbors := []
var _neighbor_cursor := 0
var _waiting := false
var _entries := {}
var _displayed_pngs := {}

func open_book(id: String, path: String) -> void:
	close_book()
	_book = id
	_path = path
	_needs_index = true
	set_process(true)

func close_book() -> void:
	_epoch += 1
	_waiting = false
	_needs_index = false
	_book = ""
	_path = ""
	_wanted.clear()
	_neighbors.clear()
	_entries.clear()
	_displayed_pngs.clear()
	# An outstanding callable holds the last reference until its read finishes.
	if _archive != null and not _thread.is_started():
		_archive.close()
	_archive = null
	set_process(_thread.is_started())

func request(indices: Array, adjacent: Array = []) -> void:
	_wanted = indices.slice(0, 2)
	_neighbors = []
	_neighbor_cursor = 0
	for index in adjacent:
		if index >= 0 and index not in _wanted and index not in _neighbors:
			_neighbors.append(index)
		if _neighbors.size() == 4:
			break
	for index in _entries.keys():
		if index not in _wanted and index not in _neighbors:
			_entries.erase(index)
	_waiting = not _wanted.is_empty()
	set_process(true)

## Called for new or restored bookmarks. Use the worker-produced preview, never a
## GPU readback. Missing/damaged pages can fall back to the comic cover.
func save_thumbnail(index: int, front := false, default_cover := false) -> String:
	if not _displayed_pngs.has(index) or not _book.is_valid_filename():
		return ""
	var png: PackedByteArray = _displayed_pngs[index]
	if png.is_empty() or DirAccess.make_dir_recursive_absolute("user://thumbs") != OK:
		return ""
	var path := "user://thumbs/%s.png" % _book if default_cover else thumbnail_path(_book, index, front)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	var saved := file.store_buffer(png)
	file.close()
	return path if saved else ""

static func thumbnail_path(id: String, index: int, front := false) -> String:
	var suffix := "-front-" if front else "-"
	return "user://thumbs/%s%s%d.png" % [id, suffix, index]

func _process(_delta: float) -> void:
	if _thread.is_started():
		if _thread.is_alive():
			return
		var result: Variant = _thread.wait_to_finish()
		if _job_epoch == _epoch:
			_accept(result if result is Dictionary else {})
	if _needs_index:
		_needs_index = false
		_start(-1, _index_archive.bind(_path))
		return
	if _archive == null or _wanted.is_empty():
		set_process(false)
		return
	for index in _wanted:
		if not _entries.has(index):
			if index < 0 or index >= _archive.pages.size():
				_entries[index] = {"texture": null, "png": PackedByteArray(), "bytes": 0}
				continue
			_start(index, _decode_page.bind(_archive, index))
			return
	if _waiting:
		# Deliver a complete spread together, including nulls for damaged
		# pages. Receivers may synchronously request a different spread.
		_waiting = false
		_displayed_pngs.clear()
		var textures := []
		for index in _wanted:
			textures.append(_entries[index].texture)
			_displayed_pngs[index] = _entries[index].png
		ready_pages.emit(_book, _wanted.duplicate(), textures)
		return
	while _neighbor_cursor < _neighbors.size() and _usage() + MIN_PRELOAD_SPACE <= CACHE_LIMIT:
		var next_index: int = _neighbors[_neighbor_cursor]
		_neighbor_cursor += 1
		if next_index < _archive.pages.size() and not _entries.has(next_index):
			_start(next_index, _decode_page.bind(_archive, next_index))
			return
	set_process(false)

func _start(index: int, job: Callable) -> void:
	_job_page = index
	_job_epoch = _epoch
	if _thread.start(job, Thread.PRIORITY_LOW if not _waiting and index >= 0 else Thread.PRIORITY_NORMAL) != OK:
		_accept({})

func _usage() -> int:
	var used := 0
	for entry in _entries.values():
		used += int(entry.bytes)
	return used

func _accept(result: Dictionary) -> void:
	if _job_page == -1:
		_archive = result.get("archive")
		var pages := _archive.pages if _archive != null else PackedStringArray()
		indexed.emit(_book, pages, result.get("error", "Could not start archive reader."))
		return
	var required := _job_page in _wanted
	if not required and (_waiting or _job_page not in _neighbors):
		return
	var image := result.get("image") as Image
	var png: PackedByteArray = result.get("png", PackedByteArray())
	var cost := image.get_data_size() + png.size() if image != null else 0
	if required:
		# Drop speculative pages first. Both visible pages fit by construction.
		for key in _entries.keys():
			if _usage() + cost <= CACHE_LIMIT:
				break
			if key not in _wanted:
				_entries.erase(key)
	if _usage() + cost > CACHE_LIMIT:
		if not required:
			return
		image = null
		cost = 0
		png = PackedByteArray()
	var texture: ImageTexture = ImageTexture.create_from_image(image) if image != null else null
	_entries[_job_page] = {"texture": texture, "bytes": cost, "png": png}

func _exit_tree() -> void:
	close_book()
	if _thread.is_started():
		_thread.wait_to_finish()

# Worker entry points. Never touch a Node or a rendering resource here.
static func _index_archive(path: String) -> Dictionary:
	var archive := Factory.create(path)
	var error := archive.open(path)
	return {"archive": archive if error.is_empty() else null, "error": error}

static func _decode_page(archive: Archive, index: int) -> Dictionary:
	var image := archive.read(index)
	if image == null:
		return {}
	image.convert(Image.FORMAT_RGBA8)
	if image.generate_mipmaps() != OK:
		return {}
	return {"image": image, "png": _preview(image)}

static func _preview(image: Image) -> PackedByteArray:
	# Take a small prefiltered mip level instead of shrinking a full duplicate.
	var level := 0
	var width := image.get_width()
	var height := image.get_height()
	while maxi(width, height) > 256 and level < image.get_mipmap_count():
		level += 1
		width = maxi(1, width >> 1)
		height = maxi(1, height >> 1)
	var start := image.get_mipmap_offset(level)
	var pixels := image.get_data().slice(start, start + width * height * 4)
	var preview := Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, pixels)
	return preview.save_png_to_buffer()
