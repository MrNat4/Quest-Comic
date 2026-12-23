extends Node
## One batch, one validation job at a time. The scene tree only sees results.
signal progress(message: String)
signal imported(id: String, title: String, count: int, source: Dictionary)
signal finished(message: String)
signal copy_prompt(item: Dictionary)

const Task = preload("res://scripts/import_task.gd")
const Library = preload("res://scripts/library_manager.gd")

var folders := {}
var _library: Library
var _bridge: Object
var _external := ""
var _busy := false
var _cancelled := false
var _next_poll := 0
var _last_status := ""
var _thread: Thread
var _task: Task
var _id := ""
var _title := ""
var _added := 0
var _duplicates := 0
var _skipped := 0
var _warning := ""
var _prompt := {}

func setup(library: Library) -> void:
	_library = library
	set_process(false)
	DirAccess.make_dir_recursive_absolute("user://books")
	DirAccess.make_dir_recursive_absolute("user://thumbs")
	Task.clear_stage()
	if Engine.has_singleton("QuestComic"):
		_bridge = Engine.get_singleton("QuestComic")
		_external = _bridge.external_path()
		_read_folders()
	elif OS.get_name() != "Android":
		_external = ProjectSettings.globalize_path("user://")
	if not _external.is_empty():
		DirAccess.make_dir_recursive_absolute(_external.path_join("Import"))
		exchange_dir()

func _read_folders() -> void:
	var data: Variant = JSON.parse_string(_bridge.library_folders())
	if data is Dictionary:
		folders = data

func exchange_dir() -> String:
	if _external.is_empty():
		return ""
	var path := _external.path_join("Exchange")
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		return ""
	return path

func is_busy() -> bool:
	return _busy

func cancel() -> void:
	if not _busy or _cancelled:
		return
	_cancelled = true
	if _task != null:
		_task.stop()
	_bridge.cancel_import()
	if not _prompt.is_empty():
		_prompt = {}
		_advance()
	progress.emit("Stopping import…")

func begin(operation: String, uri := "") -> void:
	if _busy:
		return
	if _bridge == null:
		finished.emit("Missing QuestComic Android plugin. See BUILD.md.")
		return
	_added = 0
	_duplicates = 0
	_skipped = 0
	_warning = ""
	_busy = true
	_cancelled = false
	_last_status = ""
	_next_poll = 0
	set_process(true)
	if operation == "forget":
		progress.emit("Releasing folder permission…")
		_bridge.forget_folder(uri)
	else:
		progress.emit("Scanning library…" if operation in ["scan", "refresh"] else "Choose a local folder or file…")
		_bridge.begin_import(ProjectSettings.globalize_path(Task.STAGE), operation)

func awaiting_copy() -> bool:
	return not _prompt.is_empty()

func answer_copy(accept: bool) -> void:
	if _prompt.is_empty():
		return
	var item := _prompt
	_prompt = {}
	if accept:
		_last_status = ""
		_bridge.copy_confirmed()
	elif item.requested:
		_advance()
	else:
		# A provider denied a persistent grant. Reading in this session
		# can still work without retaining a permanent archive copy.
		_validate(item)

func _process(_delta: float) -> void:
	if not _prompt.is_empty():
		return
	if _thread != null:
		if not _thread.is_alive():
			var result: Variant = _thread.wait_to_finish()
			_thread = null
			_task = null
			if result is Dictionary and result.has("count"):
				if _library.available.has(_id):
					_duplicates += 1
				else:
					_added += 1
				if not result.cached:
					_warning = "Cover cache write failed."
				imported.emit(_id, _title, result.count, result.source)
			elif not _cancelled:
				_skip(_title + " · " + (str(result.get("error", "Index failed.")) if result is Dictionary else "Index failed."))
			_advance()
		return
	var now := Time.get_ticks_msec()
	if now < _next_poll:
		return
	_next_poll = now + 80
	var status: String = _bridge.import_status()
	if status.is_empty() or status == _last_status:
		return
	_last_status = status
	var item: Variant = JSON.parse_string(status)
	if not item is Dictionary:
		_finish("Invalid Android import response.")
		return
	match item.state:
		"progress":
			if not _cancelled:
				progress.emit(item.message)
		"confirm", "staged":
			_id = item.id
			if _cancelled:
				_advance()
			elif _id.length() != 64 or not _id.is_valid_hex_number():
				_skip("Invalid comic identifier.")
				_advance()
			elif item.state == "confirm" and not FileAccess.file_exists(Library.path(_id)):
				_prompt = item
				copy_prompt.emit(item)
			else:
				_validate(item)
		"skip":
			if not _cancelled:
				_skip(item.message)
			_advance()
		"done":
			_finish(item.message)

func _validate(item: Dictionary) -> void:
	_title = str(item.name).get_file().strip_escapes().strip_edges().left(512)
	if not item.images or (item.paths.size() == 1 and item.paths[0] == item.path):
		_title = _title.get_basename()
	if _title.is_empty():
		_title = "Comic " + _id.left(8)
	progress.emit(item.message + " · " + _title.left(50))
	_task = Task.new()
	_thread = Thread.new()
	var front := int(_library.store.books.get(_id, {}).get("front", -1))
	if _thread.start(_task.validate.bind(item, front), Thread.PRIORITY_LOW) != OK:
		_thread = null
		_task = null
		_skip("Could not start archive worker.")
		_advance()

func _skip(message: String) -> void:
	_skipped += 1
	_warning = message.left(155)
	progress.emit(_warning)

func _advance() -> void:
	Task.clear_stage()
	_last_status = ""
	_bridge.next_import()

func _finish(message: String) -> void:
	_busy = false
	set_process(false)
	Task.clear_stage()
	_read_folders()
	if _cancelled:
		message = "Cancelled."
	if _added + _duplicates + _skipped > 0:
		message += " Added %d · Refreshed %d · Skipped %d" % [_added, _duplicates, _skipped]
	if not _warning.is_empty():
		message += " · " + _warning
	finished.emit(message.strip_edges())

func _exit_tree() -> void:
	cancel()
	if _thread != null:
		_thread.wait_to_finish()
