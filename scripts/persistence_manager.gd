extends Node
## Only deep copies cross into the writer. Coalesce view adjustments while
## saving page and annotation changes on the next idle frame.
signal status(message: String)
signal restored(data: Dictionary)

const Schema = preload("res://scripts/reader_schema.gd")
const VERSION := 1
const LIMIT := 32 * 1024 * 1024
var books := {}
# Device-specific grants and paths never cross the JSON backup boundary.
var sources := {}
var prefs := Schema.DEFAULTS.duplicate()
var entries := {}
var warning := ""
var _pending := {}
var _retry := {}
var _protected := {}
var _writer := Thread.new()
var _backup := Thread.new()

func load_state() -> void:
	for key in ["books", "prefs", "entries", "sources"]:
		var path := _path(key)
		for suffix in ["", ".new", ".bak"]:
			if not FileAccess.file_exists(path + suffix):
				continue
			var snapshot := _read(path + suffix, key)
			if snapshot.has("data"):
				set(key, snapshot.data)
				if not suffix.is_empty():
					warning = "Recovered %s from the last valid copy." % key
					_protected[key] = "recover"
					if suffix == ".new" and DirAccess.rename_absolute(path + suffix, path) == OK:
						_protected.erase(key)
					else:
						changed(key)
				break
			warning = "Unreadable %s data. Check your backup." % key
			_protected[key] = "recover"
			if snapshot.has("newer"):
				_protected[key] = "newer"
				warning = "Newer %s data. Update Quest Comic before saving." % key
				break

func changed(section: String) -> void:
	if _protected.get(section, "") != "newer":
		_pending[section] = true

func _process(_delta: float) -> void:
	if _backup.is_started() and not _backup.is_alive():
		_finish_backup()
	if _writer.is_alive():
		return
	if _writer.is_started():
		_finish_write()
	if not _pending.is_empty():
		var batch := _snapshot()
		if _writer.start(_write_batch.bind(batch)) != OK:
			_report(_write_batch(batch))

func _snapshot() -> Dictionary:
	var batch := {}
	for key in _pending:
		var current: Dictionary = get(key)
		batch[key] = {"data": current.duplicate(true), "protect": _protected.has(key)}
	_pending.clear()
	return batch

func _finish_write() -> void:
	_report(_writer.wait_to_finish())

func _report(results: Dictionary) -> void:
	for key in results:
		if results[key]:
			_protected.erase(key)
			_retry.erase(key)
		else:
			_retry[key] = true
			status.emit("Could not save %s. Check available storage." % key)

func flush() -> void:
	if _writer.is_started():
		_finish_write()
	_pending.merge(_retry)
	if not _pending.is_empty():
		_report(_write_batch(_snapshot()))

static func _write_batch(batch: Dictionary) -> Dictionary:
	var results := {}
	for key in batch:
		results[key] = _write(_path(key), key, batch[key].data, batch[key].protect)
	return results

static func _path(section: String) -> String:
	return ProjectSettings.globalize_path("user://" + section + ".json")

static func _read(path: String, section: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > LIMIT:
		return {}
	var root: Variant = JSON.parse_string(file.get_as_text())
	if not root is Dictionary or not root.get("section") is String or root.section != section:
		return {}
	var version: Variant = root.get("version")
	if not (version is float or version is int) or not is_finite(version) or floorf(version) != version:
		return {}
	if version > VERSION:
		return {"newer": true}
	if version != VERSION or not Schema.valid(section, root.get("data")):
		return {}
	Schema.normalize(section, root.data)
	return {"data": root.data}

static func _write(path: String, section: String, data: Dictionary, protect: bool) -> bool:
	if not Schema.valid(section, data):
		return false
	var payload := JSON.stringify({"version": VERSION, "section": section, "data": data}, "", false).to_utf8_buffer()
	if payload.size() > LIMIT:
		return false
	var temp := path + (".recover" if protect else ".new")
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_buffer(payload)
	file.flush()
	var success := stored and file.get_error() == OK and file.get_position() == payload.size()
	file.close()
	if not success:
		return false
	# A recovery write must never replace a good .bak with a damaged primary.
	if not protect and FileAccess.file_exists(path):
		if DirAccess.rename_absolute(path, path + ".bak") != OK:
			return false
	return DirAccess.rename_absolute(temp, path) == OK

func transferring() -> bool:
	return _backup.is_started()

func transfer(folder: String, exporting: bool) -> void:
	if transferring():
		status.emit("A backup operation is already active.")
		return
	if folder.is_empty():
		status.emit("No exchange folder available.")
		return
	var path := folder.path_join("quest-comic.json")
	var job := _read.bind(path, "backup")
	if exporting:
		var data := {"books": books.duplicate(true), "entries": entries.duplicate(true)}
		job = _write.bind(path, "backup", data, false)
	if _backup.start(job) != OK:
		status.emit("Could not start the backup worker.")
	else:
		status.emit("Writing backup…" if exporting else "Checking backup…")

func _finish_backup() -> void:
	var result: Variant = _backup.wait_to_finish()
	if result is Dictionary:
		if result.has("data"):
			restored.emit(result.data)
		else:
			status.emit("Missing, damaged or incompatible Exchange/quest-comic.json.")
	elif result == true:
		status.emit("Saved Exchange/quest-comic.json. Copy it off the headset.")
	else:
		status.emit("Could not write the backup. Check available space.")

func _exit_tree() -> void:
	if transferring():
		_finish_backup()
	flush()
