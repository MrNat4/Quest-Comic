extends Node
## Resolve logical pages here. Neither the renderer nor the input layer knows
## how a comic is stored, paired, cached, or resumed.
signal updated
signal notice(message: String)
signal page_number(message: String)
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
var reveal := false
var closed := false
var resume_page := 0
var _back := false
var _turn_step := 0
var _spread := Spread.new()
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
	renderer.configure(library.store.prefs)
	cache.indexed.connect(_indexed)
	cache.ready_pages.connect(_ready_pages)

func open(comic_id: String, target := -1) -> void:
	if not _library.available.has(comic_id):
		notice.emit("Refresh or reselect the source to resume reading.")
		return
	if id == comic_id and not filenames.is_empty():
		if target >= 0:
			jump(target)
		else:
			_begin_reading()
		return
	commit_view()
	renderer.stop_turn()
	renderer.end_inspection()
	closed = false
	_back = false
	_turn_step = 0
	id = comic_id
	book = _library.available[id]
	resume_page = int(book.page)
	_target = clampi(target if target >= 0 else resume_page, 0, book.count - 1)
	filenames = PackedStringArray()
	pages = []
	_logical = []
	reveal = false
	# Block view commits before any opening policy can request an inspection.
	_placing = true
	_spread.configure(book, reveal)
	if target >= 0:
		jump(_target)
	else:
		_begin_reading()
	loading = true
	_pending_placement = ""
	_pending_fit = ""
	cache.open_book(id, _library.source_path(id))
	updated.emit()

func _begin_reading() -> void:
	var mode: String = book.get("opening", "inherit")
	if mode == "inherit":
		mode = _library.store.prefs.get("opening", "resume")
	match mode:
		"closed": inspect(false)
		"first": jump(0, false)
		_: jump(book.page, false)

func close() -> void:
	commit_view()
	renderer.stop_turn()
	renderer.end_inspection()
	closed = false
	_turn_step = 0
	cache.close_book()
	renderer.display([], 0)
	renderer.release()
	id = ""
	book = {}
	filenames = PackedStringArray()
	pages = []
	_logical = []
	reveal = false
	_spread = Spread.new()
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
	if book.count != names.size():
		Library.resize(book, names.size())
		_spread.configure(book, reveal)
	if closed:
		inspect(_back)
	else:
		jump(_target, false)

# Cover requests share the two-page cache. They never travel through the
# reading-progress, pairing-discovery or annotation code paths.
func inspect(reverse: bool) -> void:
	if id.is_empty():
		return
	commit_view()
	renderer.stop_turn()
	closed = true
	_back = reverse
	_turn_step = 0
	pages = []
	if filenames.is_empty():
		return
	var front := maxi(0, int(book.get("front", -1)))
	var rear := int(book.get("rear", -1))
	if rear < 0:
		rear = book.count - 1
	_logical = [front]
	if rear != front and not book.get("plain_rear", false):
		_logical.append(rear)
	loading = true
	cache.request(_logical)
	updated.emit()

func navigate(where: String) -> void:
	if id.is_empty():
		return
	match where:
		"front", "back":
			if closed and not loading:
				_back = where == "back"
				renderer.face_cover(_back)
			else:
				inspect(where == "back")
		"read": jump(book.page, false)
		"resume": jump(resume_page)
		"first": jump(0, false)
		"last": jump(book.count - 1, false)

func jump(index: int, explicit := true, step := 0) -> void:
	if id.is_empty():
		return
	closed = false
	renderer.stop_turn()
	_turn_step = step
	_target = clampi(index, 0, book.count - 1)
	if explicit and not _spread.contains(_target):
		# A jump from an annotation or slider must reach even a hidden page.
		reveal = true
		_spread.configure(book, reveal)
	_target = _spread.nearest(_target)
	_logical = _spread.pair(book, _target)
	if filenames.is_empty():
		# The index worker will pick up the latest requested position.
		return
	var adjacent := []
	for distance in [1, 2]:
		var before := _spread.step(_logical.front(), -distance)
		var after := _spread.step(_logical.back(), distance)
		if after >= 0:
			adjacent.append(after)
		if before >= 0:
			adjacent.append(before)
	loading = true
	cache.request(_logical, adjacent)
	updated.emit()

func turn(step: int) -> void:
	if closed:
		navigate("read" if step > 0 else ("front" if _back else "back"))
		return
	if _logical.is_empty():
		return
	var next := _spread.step(_logical.back() if step > 0 else _logical.front(), step)
	if next < 0:
		notice.emit("End of comic" if step > 0 else "First page")
		return
	jump(next, false, step if not loading else 0)

func _place() -> void:
	if _placing:
		renderer.view.restore({} if _pending_placement == "reset_view" else book.view)
		if not _pending_fit.is_empty():
			renderer.view.fit(_pending_fit == "fit_width")
		renderer.place(_head.global_transform, _pending_placement.is_empty())
		_placing = false

func _ready_pages(comic_id: String, indices: Array, textures: Array) -> void:
	if comic_id != id or indices != _logical:
		return
	if closed:
		_place()
		renderer.progress(book.count, book.page, book.rtl)
		renderer.inspect(textures[0], textures[1] if textures.size() == 2 else null, _back)
		loading = false
		updated.emit()
		if textures[0] == null or (textures.size() == 2 and textures[1] == null):
			notice.emit("A cover is unreadable. Press A to resume.")
		else:
			notice.emit("A to open   ·   X to flip   ·   Grip to inspect")
		return
	_spread.observe(book, indices, textures)
	if _spread.pair(book, _target) != indices:
		# Discovery of a landscape image can split this proposed spread.
		# Keep the previous display intact while resolving its replacement.
		jump(_target)
		return
	pages = indices.duplicate()
	if book.rtl:
		pages.reverse()
		textures.reverse()
	renderer.end_inspection()
	_place()
	renderer.progress(book.count, _target, book.rtl)
	renderer.display(textures, book.gap, _turn_step)
	_turn_step = 0
	loading = false
	book.page = _target
	book.furthest = maxi(book.furthest, indices.back())
	book.complete = book.furthest >= _spread.last_page
	var front := int(book.get("front", -1))
	if 0 in pages and not FileAccess.file_exists("user://thumbs/%s.png" % id):
		cache.save_thumbnail(0, false, true)
	if front in pages and not FileAccess.file_exists(Cache.thumbnail_path(id, front, true)):
		cache.save_thumbnail(front, true)
	book.opened = int(Time.get_unix_time_from_system())
	commit_view()
	updated.emit()
	var label := "Page %d" % (indices.front() + 1)
	if indices.size() == 2:
		var separator := "–" if indices.back() == indices.front() + 1 else " + "
		label = "Pages %d%s%d" % [indices.front() + 1, separator, indices.back() + 1]
	page_number.emit("%s of %d" % [label, filenames.size()])

func change_layout(action: String, value: Variant) -> void:
	if id.is_empty() or closed:
		return
	match action:
		"mode", "rtl", "cover", "gap":
			book[action] = value
		"offset":
			if book.mode == "single" and value != 0:
				book.mode = "double"
			_target = _spread.align(book, _logical.front(), value)
	_library.store.changed("books")
	jump(_target)
	if filenames.is_empty():
		updated.emit()

func page_option(value: Dictionary) -> void:
	if id.is_empty() or loading or pages.is_empty():
		return
	var action: String = value.action
	var page := int(value.get("page", -1))
	var old_front := int(book.get("front", -1))
	var changes := book.duplicate()
	match action:
		"front", "rear", "hidden":
			if page not in pages:
				return
			if action == "hidden":
				var hidden: Array = book.get("hidden", []).duplicate()
				if hidden.has(page):
					hidden.erase(page)
				else:
					hidden.insert(hidden.bsearch(page), page)
				changes.hidden = hidden
			else:
				if action == "rear":
					changes.plain_rear = false
				changes[action] = -1 if book.get(action, -1) == page else page
				if changes[action] < 0:
					changes["skip_before" if action == "front" else "skip_after"] = false
		"skip_before", "skip_after":
			changes[action] = not book.get(action, false)
		"reveal":
			reveal = not reveal
		"restore":
			reveal = false
			changes.merge({"plain_rear": false, "front": -1, "rear": -1, "hidden": [], "skip_before": false, "skip_after": false}, true)
		_:
			return
	if action != "reveal":
		if Spread.visible_pages(changes).is_empty():
			notice.emit("Keep at least one page visible. Check cover order and hidden pages.")
			return
		book.merge(changes, true)
		_library.store.changed("books")
	_spread.configure(book, reveal)
	jump(_target, false)
	var front := int(book.get("front", -1))
	if old_front != front:
		if old_front >= 0:
			var stale := Cache.thumbnail_path(id, old_front, true)
			if FileAccess.file_exists(stale):
				DirAccess.remove_absolute(stale)
		if front >= 0 and cache.save_thumbnail(front, true).is_empty():
			notice.emit("Front cover set. The original thumbnail is still in use.")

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
		"translate":
			renderer.slide_to(value, _head.global_position)
		"grab":
			renderer.grab(value, _head.global_position)
		"release":
			renderer.release()
		_:
			renderer.adjust(action, value, _head.global_position)
	_save_in = 0.4

func commit_view() -> void:
	_save_in = -1.0
	if not id.is_empty() and not _placing and not closed and not renderer.inspecting():
		book.view = renderer.view.snapshot()
		_library.store.changed("books")

func _process(delta: float) -> void:
	if _save_in >= 0:
		_save_in -= delta
		if _save_in <= 0:
			commit_view()
