extends Node
## SAF and folder imports share one staged-file pipeline. Only this node sends
## UI signals. Neither the activity nor the worker calls into the scene tree.
signal progress(message: String)
signal imported(id: String, title: String, count: int)
signal finished(message: String)

const Task = preload("res://scripts/import_task.gd")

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

func setup() -> void:
	set_process(false)
	DirAccess.make_dir_recursive_absolute("user://books")
	DirAccess.make_dir_recursive_absolute("user://thumbs")
	_clear_stage()
	if Engine.has_singleton("QuestComic"):
		_bridge = Engine.get_singleton("QuestComic")
		_external = _bridge.external_path()
	elif OS.get_name() != "Android":
		_external = ProjectSettings.globalize_path("user://")
	if not _external.is_empty():
		DirAccess.make_dir_recursive_absolute(_external.path_join("Import"))
		exchange_dir()

func exchange_dir() -> String:
	if _external.is_empty():
		return ""
	var path := _external.path_join("Exchange")
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		return ""
	return path

func is_busy() -> bool:
	return _busy

func pick(multiple: bool) -> void:
	_begin(false, multiple)

func scan() -> void:
	_begin(true, true)

func cancel() -> void:
	if not _busy or _cancelled:
		return
	_cancelled = true
	if _task != null:
		_task.stop()
	_bridge.cancel_import()
	progress.emit("Stopping import…")

func _begin(folder: bool, multiple: bool) -> void:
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
	progress.emit("Scanning Import…" if folder else "Choose local CBZ files…")
	_bridge.begin_import(ProjectSettings.globalize_path(Task.STAGE), folder, multiple)

func _process(_delta: float) -> void:
	if _thread != null:
		if not _thread.is_alive():
			var result: Variant = _thread.wait_to_finish()
			_thread = null
			_task = null
			if result is Dictionary and result.has("count"):
				if result.duplicate:
					_duplicates += 1
				else:
					_added += 1
				if not result.cached:
					_warning = "Cover cache write failed."
				imported.emit(_id, _title, result.count)
			elif not _cancelled:
				var error := "Index failed."
				if result is Dictionary:
					error = result.get("error", error)
				_skip(_title + " • " + error)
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
		"copy":
			if not _cancelled:
				progress.emit(item.message)
		"staged":
			if _cancelled:
				_advance()
				return
			_validate(item)
		"skip":
			if not _cancelled:
				_skip(item.message)
			_advance()
		"done":
			_finish(item.message)

func _validate(item: Dictionary) -> void:
	_id = item.id
	if _id.length() != 64 or not _id.is_valid_hex_number():
		_skip("Invalid archive identifier.")
		_advance()
		return
	_title = str(item.name).get_file().get_basename().strip_escapes().strip_edges().left(512)
	if _title.is_empty():
		_title = "Comic " + _id.left(8)
	progress.emit(item.message + " • " + _title.left(50))
	_task = Task.new()
	_thread = Thread.new()
	if _thread.start(_task.validate.bind(_id), Thread.PRIORITY_LOW) != OK:
		_thread = null
		_task = null
		_skip("Could not start archive worker.")
		_advance()

func _skip(message: String) -> void:
	_skipped += 1
	_warning = message.left(130)
	progress.emit(_warning)

func _advance() -> void:
	_clear_stage()
	_last_status = ""
	_bridge.next_import()

func _finish(message: String) -> void:
	_busy = false
	set_process(false)
	_clear_stage()
	if _cancelled:
		message = "Cancelled."
	if _added + _duplicates + _skipped > 0:
		message += " Added %d • Already stored %d • Skipped %d" % [_added, _duplicates, _skipped]
	if not _warning.is_empty():
		message += " • " + _warning
	finished.emit(message.strip_edges())

func _clear_stage() -> void:
	if FileAccess.file_exists(Task.STAGE):
		DirAccess.remove_absolute(Task.STAGE)

func _exit_tree() -> void:
	cancel()
	if _thread != null:
		_thread.wait_to_finish()
