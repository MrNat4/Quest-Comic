extends Node
## Resolve logical pages here. Neither the renderer nor the input layer knows
## how a comic is stored, paired, cached, or resumed.
signal updated
signal notice(message: String)
signal failed(message: String)

const Library = preload("res://scripts/library_manager.gd")
const Spread = preload("res://scripts/spread_manager.gd")
const Cache = preload("res://scripts/page_cache.gd")
const Renderer = preload("res://scripts/page_renderer.gd")
const History = preload("res://scripts/navigation_history.gd")

var renderer := Renderer.new()
var cache := Cache.new()
var history := History.new()
var id := ""
var pages: Array = []
var filenames := PackedStringArray()
var loading := false
var book := {}
var _library: Library
var _head: XRCamera3D
var _target := 0
var _logical: Array = []
var _placing := false
var _pending_placement := ""
var _pending_fit := ""
var _save_in := -1.0

func setup(library: Library, head: XRCamera3D, world: Node3D) -> void:
	_library = library
	_head = head
	world.add_child(renderer)
	add_child(cache)
	cache.indexed.connect(_indexed)
	cache.ready_pages.connect(_ready_pages)

func open(comic_id: String, target := -1) -> void:
	if not _library.available.has(comic_id):
		notice.emit("Reimport this CBZ to resume reading.")
		return
	if id == comic_id and not filenames.is_empty():
		jump(target if target >= 0 else int(book.page))
		return
	commit_view()
	id = comic_id
	book = _library.available[id]
	_target = clampi(target if target >= 0 else int(book.page), 0, book.count - 1)
	filenames = PackedStringArray()
	pages = []
	_logical = Spread.pair(book, _target)
	loading = true
	_placing = true
	_pending_placement = ""
	_pending_fit = ""
	cache.open_book(id, Library.path(id))
	updated.emit()

func close() -> void:
	commit_view()
	cache.close_book()
	renderer.display([], 0)
	renderer.release()
	id = ""
	book = {}
	filenames = PackedStringArray()
	pages = []
	_logical = []
	_placing = false
	loading = false

func _indexed(comic_id: String, names: PackedStringArray, problem: String) -> void:
	if comic_id != id:
		return
	if not problem.is_empty() or names.is_empty():
		close()
		failed.emit(problem if not problem.is_empty() else "No pages found.")
		return
	filenames = names
	Library.resize(book, names.size())
	jump(_target)

func jump(index: int) -> void:
	if id.is_empty():
		return
	_target = clampi(index, 0, book.count - 1)
	_logical = Spread.pair(book, _target)
	if filenames.is_empty():
		# The index worker will pick up the latest requested position.
		return
	var adjacent := []
	for step in [1, 2]:
		var before: int = _logical.front() - step
		var after: int = _logical.back() + step
		if after < filenames.size():
			adjacent.append(after)
		if before >= 0:
			adjacent.append(before)
	loading = true
	cache.request(_logical, adjacent)
	updated.emit()

func turn(step: int) -> void:
	if _logical.is_empty():
		return
	var next: int = _logical.back() + 1 if step > 0 else _logical.front() - 1
	if next < 0 or next >= book.count:
		notice.emit("End of comic" if step > 0 else "First page")
		return
	jump(next)

func _ready_pages(comic_id: String, indices: Array, textures: Array) -> void:
	if comic_id != id or indices != _logical:
		return
	Spread.observe(book, indices, textures)
	if Spread.pair(book, _target) != indices:
		# Discovery of a landscape image can split this proposed spread.
		# Keep the previous display intact while resolving its replacement.
		jump(_target)
		return
	pages = indices.duplicate()
	if book.rtl:
		pages.reverse()
		textures.reverse()
	if _placing:
		renderer.view.restore({} if _pending_placement == "reset_view" else book.view)
		if not _pending_fit.is_empty():
			renderer.view.fit(_pending_fit == "fit_width")
		renderer.place(_head.global_transform, _pending_placement.is_empty())
		_placing = false
	renderer.display(textures, book.gap)
	loading = false
	book.page = _target
	book.furthest = maxi(book.furthest, indices.back())
	book.complete = book.furthest == book.count - 1
	book.opened = int(Time.get_unix_time_from_system())
	commit_view()
	updated.emit()
	var label := "Page %d" % (indices.front() + 1)
	if indices.size() == 2:
		label = "Pages %d–%d" % [indices.front() + 1, indices.back() + 1]
	notice.emit("%s of %d" % [label, filenames.size()])

func change_layout(action: String, value: Variant) -> void:
	if id.is_empty():
		return
	match action:
		"mode", "rtl", "cover", "gap":
			book[action] = value
		"offset":
			if book.mode == "single" and value != 0:
				book.mode = "double"
			_target = Spread.align(book, _logical.front(), value)
	_library.store.changed("books")
	jump(_target)
	if filenames.is_empty():
		updated.emit()

func change_view(action: String, value: Variant = null) -> void:
	if id.is_empty():
		return
	if _placing:
		# Leave the outgoing surface untouched while the new book loads.
		match action:
			"fit_width", "fit_page": _pending_fit = action
			"reset_view":
				_pending_placement = action
				_pending_fit = ""
			"recenter":
				if _pending_placement.is_empty():
					_pending_placement = action
		return
	match action:
		"recenter":
			renderer.place(_head.global_transform)
		"reset_view":
			renderer.view.restore({})
			renderer.place(_head.global_transform)
			renderer.layout()
		"fit_width", "fit_page":
			renderer.view.fit(action == "fit_width")
			renderer.layout()
		"grab":
			renderer.grab(value, _head.global_position)
		"release":
			renderer.release()
		_:
			renderer.adjust(action, value, _head.global_position)
	_save_in = 0.4

func commit_view() -> void:
	_save_in = -1.0
	if not id.is_empty() and not _placing:
		book.view = renderer.view.snapshot()
		_library.store.changed("books")

func _process(delta: float) -> void:
	if _save_in >= 0:
		_save_in -= delta
		if _save_in <= 0:
			commit_view()
