extends Node
## Only replaceable previews are eligible. Image lists, original archives,
## progress and annotation records are deliberately outside this directory.
signal cleared(ok: bool)

var _thread := Thread.new()
var _pending := false
var _clear := false
var _clearing := false
var _limit := 64
var _delay := 0.0

func schedule(limit_mib: int, clear := false) -> void:
	_limit = limit_mib
	_clear = _clear or clear
	if not _pending:
		_delay = 2.0
	if clear:
		_delay = 0
	_pending = true
	set_process(true)

func _process(delta: float) -> void:
	if _thread.is_alive():
		return
	if _thread.is_started():
		var ok: bool = _thread.wait_to_finish()
		if _clearing:
			cleared.emit(ok)
	if not _pending:
		set_process(false)
		return
	_delay -= delta
	if _delay > 0:
		return
	_clearing = _clear
	_pending = false
	_clear = false
	if _thread.start(trim.bind(0 if _clearing else _limit * 1024 * 1024), Thread.PRIORITY_LOW) != OK and _clearing:
		cleared.emit(false)

static func trim(limit: int) -> bool:
	var total := 0
	var files := []
	var dir := DirAccess.open("user://thumbs")
	if dir == null:
		return false
	for name in dir.get_files():
		if not name.ends_with(".png") or name.ends_with(".part.png"):
			continue
		var path := ProjectSettings.globalize_path("user://thumbs/" + name)
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var size := file.get_length()
		file.close()
		total += size
		files.append([FileAccess.get_modified_time(path), path, size])
	if total <= limit and limit > 0:
		return true
	files.sort_custom(func(a, b): return a[0] < b[0])
	var success := true
	for entry in files:
		if total <= limit and limit > 0:
			break
		if DirAccess.remove_absolute(entry[1]) == OK:
			total -= entry[2]
		else:
			success = false
	return success

func _exit_tree() -> void:
	if _thread.is_started():
		_thread.wait_to_finish()
