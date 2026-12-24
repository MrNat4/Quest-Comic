extends Node3D

const Display = preload("res://scripts/display_settings.gd")
const XR = preload("res://scripts/xr_manager.gd")
const Inputs = preload("res://scripts/input_manager.gd")
const Backdrop = preload("res://scripts/environment_manager.gd")
const Database = preload("res://scripts/persistence_manager.gd")
const Library = preload("res://scripts/library_manager.gd")
const Importer = preload("res://scripts/import_manager.gd")
const Reader = preload("res://scripts/comic_reader.gd")
const Annotations = preload("res://scripts/annotation_manager.gd")
const Notice = preload("res://scripts/notifications.gd")
const Previews = preload("res://scripts/preview_cache.gd")
const Menu = preload("res://scripts/menu_manager.gd")

@onready var head: XRCamera3D = $Origin/Head
@onready var left: XRController3D = $Origin/Left
@onready var right: XRController3D = $Origin/Right

var xr := XR.new()
var inputs := Inputs.new()
var store: Database
var library := Library.new()
var importer: Importer
var reader: Reader
var annotations := Annotations.new()
var menu: Menu
var badge: Label3D
var previews: Previews
var _remaining := 0.0
var _loading_for := 0.0
var _started := false
var _awaiting_tracking := true
var _restoring := false

func _ready() -> void:
	add_child(Backdrop.new())
	xr.recentered.connect(_recenter)
	xr.focus_changed.connect(_focus)
	xr.start(get_viewport())
	if not xr.initialized:
		var error := Label.new()
		error.text = "Quest Comic needs OpenXR. Check the Quest 3 Android export settings in BUILD.md."
		add_child(error)
		return
	store = Database.new()
	importer = Importer.new()
	reader = Reader.new()
	menu = Menu.new()
	badge = Label3D.new()
	add_child(store)
	store.load_state()
	library.setup(store)
	add_child(importer)
	importer.setup(library)
	previews = Previews.new()
	add_child(previews)
	previews.cleared.connect(_previews_cleared)
	previews.schedule(store.prefs.cache_mib)
	add_child(reader)
	reader.setup(library, head, self)
	if store.prefs.get("paper_sound", false) and not reader.renderer.load_paper_sound(importer.exchange_dir()):
		store.prefs.paper_sound = false
	Display.apply(get_viewport(), reader.renderer, store.prefs)
	reader.renderer.set_preferred_tilt(float(store.prefs.get("tilt_deg", 0)))
	annotations.setup(store, reader)
	add_child(menu)
	menu.setup()
	inputs.setup(left, right, $Origin/Grip, $Origin/LeftGrip)
	inputs.command.connect(_command)
	inputs.pointer.connect(_pointer)
	menu.command.connect(_command)
	reader.updated.connect(_reader_updated)
	reader.failed.connect(_failed)
	reader.notice.connect(_notice)
	reader.page_number.connect(_notice.bind(true))
	importer.copy_prompt.connect(_copy_prompt)
	importer.progress.connect(_import_progress)
	importer.imported.connect(_imported)
	importer.finished.connect(_import_finished)
	store.status.connect(_storage_status)
	store.restored.connect(_restore)

	badge.font_size = 38
	badge.pixel_size = 0.00062
	badge.outline_size = 10
	badge.no_depth_test = true
	badge.render_priority = 10
	badge.visible = false
	head.add_child(badge)
	badge.position = Vector3(0, -0.34, -1.05)
	_started = true
	_show("library")
	if not store.warning.is_empty():
		_notice(store.warning)
	elif not Engine.has_singleton("QuestComic"):
		_notice("Import plugin unavailable. See BUILD.md.")

func _process(delta: float) -> void:
	if not _started:
		return
	if xr.has_pose():
		_awaiting_tracking = false
		if not _restoring:
			reader.renderer.motion_delta = minf(delta, 0.05)
			inputs.poll(menu.visible, reader.renderer.motion_delta)
	elif not _awaiting_tracking:
		_awaiting_tracking = true
		inputs.suspend()
	_remaining = maxf(0, _remaining - delta)
	if reader.loading and not menu.visible:
		_loading_for += delta
		if _loading_for > 0.65 and _remaining < 0.3:
			Notice.show_message(badge, "Loading…", store.prefs)
			_remaining = 0.5
	else:
		_loading_for = 0.0
	badge.visible = _remaining > 0 and not menu.visible
	if badge.visible:
		Notice.fade(badge, _remaining)

func _pointer(lt: bool, rt: bool, scroll: float, delta: float) -> void:
	menu.point(left, right, lt, rt, scroll, delta)

func _state() -> Dictionary:
	return {
		"books": library.available, "entries": store.entries, "prefs": store.prefs,
		"closed": reader.closed, "resume_page": reader.resume_page,
		"id": reader.id, "pages": reader.pages, "loading": reader.loading,
		"folders": importer.folders, "reveal": reader.reveal, "links": store.sources,
		"history": reader.history.has_previous(), "busy": importer.is_busy()
	}

func _show(screen: String) -> void:
	inputs.suspend()
	menu.place(head.global_transform)
	menu.show_screen(screen, _state())

func _hide() -> void:
	if menu.visible and not reader.id.is_empty():
		menu.visible = false
		inputs.suspend()

func _refresh() -> void:
	if menu.visible:
		menu.refresh(_state())

func _reader_updated() -> void:
	if not reader.loading:
		var restored := annotations.restore_previews()
		if restored or 0 in reader.pages or reader.book.get("front", -1) in reader.pages:
			previews.schedule(store.prefs.cache_mib)
	_refresh()

func _notice(message: String, page_number := false) -> void:
	if page_number and not store.prefs.get("show_page_numbers", true):
		return
	if menu.visible:
		menu.set_status(message)
	else:
		_remaining = Notice.show_message(badge, message, store.prefs, page_number)

func _failed(message: String) -> void:
	_show("library")
	_notice(message)

func _command(action: String, value: Variant = null) -> void:
	match action:
		"back":
			menu.back()
		"close":
			_hide()
		"library":
			if importer.awaiting_copy():
				menu.back()
			elif menu.visible and menu.in_library() and not reader.id.is_empty():
				_hide()
			else:
				_show("library")
		"reader", "bookmarks", "notes", "index":
			_show(action)
		"open":
			_open(value)
		"continue":
			if library.available.has(value):
				_open(value, library.available[value].page)
		"navigate":
			_hide()
			reader.navigate(value)
		"book_setting":
			if not reader.id.is_empty():
				reader.book.merge(value, true)
				store.changed("books")
				if reader.closed and value.has("plain_rear"):
					reader.inspect(true)
				_refresh()
		"turn", "flick":
			_hide()
			var reverse: bool = action == "flick" and reader.book.get("rtl", false)
			reader.turn(-int(value) if reverse else int(value))
		"jump":
			_hide()
			reader.jump(value)
		"page_option":
			reader.page_option(value)
			previews.schedule(store.prefs.cache_mib)
		"mode", "rtl", "cover", "gap", "offset":
			reader.change_layout(action, value)
		"fit_width", "fit_page", "reset_view", "recenter":
			_hide()
			reader.change_view(action)
		"grab", "translate", "release", "pan", "zoom", "distance", "size", "rotate":
			reader.change_view(action, value)
		"toggle_bookmark", "save_entry", "delete_entry":
			_annotate(action, value)
		"goto_entry":
			_follow_entry(value)
		"history":
			var position := reader.history.previous(library.available)
			if not position.is_empty():
				_open(position.id, position.page)
			else:
				_refresh()
				_notice("Previous comic unavailable.")
		"prefs":
			if value.get("paper_sound", false) and not reader.renderer.load_paper_sound(importer.exchange_dir()):
				_notice("Add Exchange/page-turn.wav first (up to 512 KiB and 3 seconds).")
				return
			store.prefs.merge(value, true)
			store.changed("prefs")
			Display.apply(get_viewport(), reader.renderer, store.prefs)
			if value.has("presentation") or value.has("curve") or value.has("fold") or value.has("turn_ms") or value.has("paper_sound"):
				reader.renderer.configure(store.prefs)
			if value.has("tilt_deg"):
				reader.renderer.set_preferred_tilt(float(store.prefs.tilt_deg))
			if value.has("cache_mib"):
				previews.schedule(store.prefs.cache_mib)
			_refresh()
		"import":
			if not store.transferring():
				importer.begin(value)
				_refresh()
		"forget":
			importer.begin("forget", value)
			_refresh()
		"copy_answer":
			importer.answer_copy(value)
			_refresh()
		"clear_cache":
			previews.schedule(store.prefs.cache_mib, true)
			_notice("Clearing cached previews…")
		"cancel_import":
			importer.cancel()
		"remove":
			_remove(value)
		"export_json", "import_json":
			if store.transferring():
				_notice("A backup operation is already active.")
			else:
				reader.commit_view()
				_restoring = action == "import_json"
				store.transfer(importer.exchange_dir(), not _restoring)
				_restoring = _restoring and store.transferring()
		"exit":
			_save()
			get_tree().quit()
		_:
			push_warning("Unknown reader command: " + action)

func _open(id: String, target := -1) -> void:
	if not library.available.has(id):
		_notice("Relink this comic to return to its pages.")
		return
	if library.source_path(id).is_empty():
		_notice("Source changed or unavailable. Refresh or reselect the original.")
		return
	reader.open(id, target)
	_hide()
	if reader.loading:
		_notice("Opening comic…")

func _follow_entry(key: String) -> void:
	if not store.entries.has(key):
		return
	var entry: Dictionary = store.entries[key]
	if not library.available.has(entry.comic_id):
		_notice("Relink this comic to open this entry.")
		return
	if not reader.id.is_empty():
		reader.history.remember(reader.id, reader.book.page)
	_open(entry.comic_id, entry.page)

func _annotate(action: String, value: Variant) -> void:
	var message := ""
	match action:
		"toggle_bookmark": message = annotations.toggle()
		"save_entry": message = annotations.save(value)
		"delete_entry": message = annotations.remove(value)
	previews.schedule(store.prefs.cache_mib)
	_refresh()
	_notice(message)

func _previews_cleared(ok: bool) -> void:
	menu.invalidate_previews()
	_notice("Previews cleared. Refresh folders to rebuild covers." if ok else "Could not clear all previews.")

func _copy_prompt(item: Dictionary) -> void:
	_show("import")
	menu.ask_copy(item)

func _import_progress(message: String) -> void:
	if menu.visible:
		_notice(message)

func _imported(id: String, title: String, count: int, source: Dictionary) -> void:
	library.register(id, title, count, source)
	previews.schedule(store.prefs.cache_mib)
	_refresh()

func _import_finished(message: String) -> void:
	menu.invalidate_previews()
	_refresh()
	_notice(message)

func _remove(id: String) -> void:
	if importer.is_busy():
		_notice("Finish the import before removing a comic.")
		return
	if id == reader.id:
		reader.close()
	if library.remove(id):
		_refresh()
		_notice("Removed from library. Notes, bookmarks and progress kept.")
	else:
		_refresh()
		_notice("Could not remove the private copy.")

func _storage_status(message: String) -> void:
	if not store.transferring():
		_restoring = false
	_notice(message)

func _restore(data: Dictionary) -> void:
	_restoring = false
	if not reader.is_inside_tree():
		# The store can finish a pending restore while the scene shuts down.
		library.merge(data)
		return
	reader.close()
	library.merge(data)
	annotations.reindex()
	_show("library")
	_notice("Backup merged. Reimport missing comics to read them.")

func _recenter() -> void:
	if _started:
		menu.place(head.global_transform)
		reader.change_view("recenter")

func _focus(active: bool) -> void:
	if _started:
		inputs.suspend()
		if not active:
			_save()

func _save() -> void:
	reader.commit_view()
	store.flush()

func _notification(what: int) -> void:
	if not _started:
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			inputs.suspend()
			_save()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if menu.visible:
				menu.back()
			else:
				_show("reader")

func _exit_tree() -> void:
	if _started:
		_save()
		_started = false
