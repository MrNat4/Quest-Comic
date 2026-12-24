extends "res://scripts/ui/menu_surface.gd"

signal command(action: String, value: Variant)

const PageOptions = preload("res://scripts/ui/page_options.gd")
const Display = preload("res://scripts/display_settings.gd")
const Publication = preload("res://scripts/ui/publication_controls.gd")
const Licenses = preload("res://scripts/ui/license_browser.gd")
const Catalog = preload("res://scripts/ui/catalog.gd")
const Keyboard = preload("res://scripts/ui/keyboard.gd")
const Controls = preload("res://scripts/ui/reader_controls.gd")
const LISTS := ["library", "index", "comics"]

var state := {}
var slider := 0
var screen := ""
var _stack: Array[Dictionary] = []
var _catalog := Catalog.new()
var _licenses := Licenses.new()
var _keyboard := Keyboard.new()
var _confirmation := {}
var _new_kind := ""
var _status := ""
var _expires := 0
var _scroll_delay := 0.0
var _scroll_direction := 0
var _folder_offset := 0

func open(section: String, data: Dictionary) -> void:
	_stack.clear()
	_pointers = []
	retry_missing_thumbs()
	state = data
	if not state.busy:
		_status = ""
		_expires = 0
	if section == "reader" and not state.books.has(state.id):
		section = "library"
	if section in ["bookmarks", "notes"]:
		_enter("index", "bookmark" if section == "bookmarks" else "note", data.id)
	else:
		_enter(section)

func refresh(data: Dictionary) -> void:
	state = data
	retry_missing_thumbs()
	if screen.is_empty():
		return
	if screen in ["reader", "page", "pages"] and not state.books.has(state.id):
		open("library", state)
		return
	if screen in LISTS:
		_catalog.rebuild(screen, state)
	if screen == "reader":
		slider = state.books[state.id].page
	invalidate()

func set_status(message: String) -> void:
	_status = message
	_expires = 0
	if message.begins_with("Bookmark ") or message.begins_with("Note "):
		_expires = Time.get_ticks_msec() + 2500
	invalidate()

func _process(delta: float) -> void:
	super._process(delta)
	if _expires > 0 and Time.get_ticks_msec() >= _expires:
		set_status("")

func _enter(section: String, kind: String = "", comic: String = "") -> void:
	screen = section
	if screen == "import" and not state.busy:
		_status = ""
	if screen in LISTS:
		_catalog = Catalog.new()
		_catalog.kind = kind
		_catalog.comic = comic
		_catalog.rebuild(screen, state)
	if screen == "reader":
		slider = state.books[state.id].page
	_targets.clear()
	invalidate()

func _push(section: String, kind: String = "", comic: String = "") -> void:
	_stack.append({"screen": screen, "catalog": _catalog})
	_enter(section, kind, comic)

func ask_copy(item: Dictionary) -> void:
	var size := "%.2f MiB" % (float(item.size) / 1048576.0)
	var reason := "Keep offline access even when the source is unavailable." if item.requested else "Android granted temporary access only. Cancel to read in place for now."
	_confirm("copy_answer", true, "Save a permanent private copy?", size + " required   ·   " + str(item.name),
		reason, "Save copy")

func back() -> void:
	if screen == "confirm" and _confirmation.action == "copy_answer":
		command.emit("copy_answer", false)
	if _stack.is_empty():
		if not state.id.is_empty():
			command.emit("close", null)
		return
	var previous: Dictionary = _stack.pop_back()
	screen = previous.screen
	_catalog = previous.catalog
	_targets.clear()
	refresh(state)

func scroll(amount: float, delta: float) -> void:
	if (screen not in LISTS and screen != "license") or absf(amount) < 0.32:
		_scroll_delay = 0
		_scroll_direction = 0
		return
	var direction := 1 if amount < 0 else -1
	_scroll_delay -= delta
	if direction != _scroll_direction or _scroll_delay <= 0:
		if screen == "license":
			_licenses.move(direction)
		else:
			_catalog.move(direction)
		_scroll_delay = 0.36 if direction != _scroll_direction else lerpf(0.29, 0.11, absf(amount))
		_scroll_direction = direction
		invalidate()

func drag_slider(point: Vector2) -> void:
	if screen == "reader" and not state.get("closed", false) and point.x >= 0:
		var next := Controls.slider_page(point, state.books[state.id].count)
		if next != slider:
			slider = next
			invalidate()

func press(point: Vector2) -> bool:
	var item := target_at(point)
	if item.is_empty():
		return false
	if item.action == "slider":
		drag_slider(point)
		return true
	_handle(item.action, item.value)
	return false

func _handle(action: String, value: Variant) -> void:
	match action:
		"back": back()
		"screen": _push(value)
		"license":
			_licenses.open(value)
			_push("license")
		"license_move":
			_licenses.move(value)
			invalidate()
		"comic_entries": _push("index", value, state.id)
		"all_entries": _push("index", value)
		"move":
			_catalog.move(value)
			invalidate()
		"kind", "entry_sort", "recent", "choose_comic", "clear_search", "book_sort":
			_filter(action, value)
		"jump_input":
			_keyboard.start("jump", {"title": ""}, state.books[state.id].count)
			_push("keyboard")
		"search":
			_keyboard.start("search", {"title": _catalog.query})
			_push("keyboard")
		"new_entry":
			if state.loading or state.pages.is_empty():
				return
			_new_kind = value
			if state.pages.size() == 1:
				_add_on(state.pages[0])
			else:
				_push("page")
		"select_page":
			back()
			_add_on(value)
		"edit_entry":
			_keyboard.start("entry", state.entries[value])
			_push("keyboard")
		"key":
			_keyboard.key(value)
			invalidate()
		"submit": _submit()
		"remove_book":
			_confirm("remove", value, "Remove this comic?", state.books[value].title,
				"Removes the link and any private copy. Originals and reading data stay intact.", "Remove")
		"folder_move":
			_folder_offset += int(value)
			invalidate()
		"forget_folder":
			_confirm("forget", value, "Release folder permission?", state.folders[value],
				"To read linked books again you may need to add this folder again.", "Release")
		"confirm_clear":
			_confirm("clear_cache", null, "Clear preview cache?", "Removes locally generated thumbnails only.",
				"Books, progress, notes and bookmarks are kept.", "Clear")
		"remove_entry":
			var entry: Dictionary = state.entries[value]
			_confirm("delete_entry", value, "Delete this %s?" % entry.kind, entry.comic_title,
				"Page %d   ·   This cannot be undone." % [entry.page + 1], "Delete")
		"confirm_exit":
			_confirm("exit", null, "Exit Quest Comic?", "Your reading progress will be saved.", "", "Exit")
		"confirm_restore":
			_confirm("import_json", null, "Import Exchange/quest-comic.json?",
				"Matching progress is overwritten. Other comics are kept.",
				"The newest version of each bookmark and note wins.", "Import")
		"confirm_export":
			_confirm("export_json", null, "Export to Exchange/quest-comic.json?",
				"This replaces any previous backup in that location.",
				"Transfer the file to a computer before uninstalling.", "Export")
		"accept":
			var confirmed: String = _confirmation.action
			_confirmation.action = ""
			back()
			command.emit(confirmed, _confirmation.value)
		_:
			command.emit(action, value)

func _filter(action: String, value: Variant) -> void:
	match action:
		"kind": _catalog.kind = value
		"entry_sort": _catalog.order = value
		"recent":
			_catalog.recent = not _catalog.recent
			if _catalog.recent:
				command.emit("prefs", {"sort": "opened"})
		"choose_comic":
			back()
			_catalog.comic = value
		"clear_search": _catalog.query = ""
		"book_sort": command.emit("prefs", {"sort": value})
	_catalog.rebuild(screen, state, true)
	invalidate()

func _add_on(index: int) -> void:
	var draft := {"id": "", "kind": _new_kind, "page": index, "title": "", "text": ""}
	_keyboard.start("entry", draft)
	_push("keyboard")

func _submit() -> void:
	var draft := _keyboard.draft
	back()
	match _keyboard.mode:
		"jump":
			command.emit("jump", int(draft.title) - 1)
		"search":
			_catalog.query = draft.title.strip_edges()
			_catalog.rebuild(screen, state, true)
			invalidate()
		"entry":
			command.emit("save_entry", draft)

func _confirm(action: String, value: Variant, prompt: String, subject: String, detail: String, accept: String) -> void:
	_confirmation = {
		"action": action, "value": value, "prompt": prompt, "subject": subject,
		"detail": detail, "accept": accept
	}
	_push("confirm")

func _draw() -> void:
	if screen.is_empty():
		return
	begin()
	var title := ""
	match screen:
		"library": title = "Quest Comic    /    Library"
		"reader":
			var book: Dictionary = state.books[state.id]
			title = "Page %d of %d    ·    %s" % [book.page + 1, book.count, book.title]
			if state.pages.size() == 2:
				var low: int = state.pages.min()
				var high: int = state.pages.max()
				var separator := "–" if high == low + 1 else " + "
				title = "Pages %d%s%d of %d    ·    %s" % [low + 1, separator, high + 1, book.count, book.title]
		"index": title = "Bookmarks and notes"
		"comics": title = "Filter by comic"
		"page": title = "Select a page"
		"settings": title = "Settings"
		"licenses": title = "Third-party licenses"
		"license": title = _licenses.title
		"controls": title = "Controls"
		"publication": title = "Book settings and covers"
		"pages": title = "Page options"
		"display": title = "Display and movement"
		"comfort": title = "Reading comfort"
		"storage": title = "Library storage"
		"import": title = "Add comics"
		"keyboard":
			if _keyboard.mode == "entry":
				var draft := _keyboard.draft
				title = "%s    ·    Page %d" % [draft.kind.capitalize(), draft.page + 1]
			else:
				title = "Search" if _keyboard.mode == "search" else "Jump to page"
		"confirm": title = "Confirm"
	line(Rect2(42, 21, 1240, 82), title, 42)
	if not _stack.is_empty() or not state.id.is_empty():
		button(Rect2(1316, 25, 242, 78), "B   Back" if not _stack.is_empty() else "B   Read", "back")
	match screen:
		"library", "index", "comics": _catalog.draw(self)
		"reader":
			if state.get("closed", false):
				Publication.covers(self)
			else:
				Controls.reader(self)
		"publication": Publication.draw(self)
		"settings": Controls.settings(self)
		"licenses", "license": _licenses.draw(self, screen == "license")
		"controls": Controls.controls(self)
		"keyboard": _keyboard.draw(self)
		"confirm": _draw_confirmation()
		"page": _draw_selection()
		"pages": PageOptions.draw(self)
		"display": Display.draw(self)
		"comfort": Controls.comfort(self)
		"storage": _draw_storage()
		"import": _draw_import()
	var footer := _status if not _status.is_empty() else "Point and pull either trigger to select"
	if screen == "import" and not state.busy and not _status.is_empty():
		footer = "B   Back to library"
	line(Rect2(42, 1043, 1516, 70), footer, 27, MINT if not _status.is_empty() else QUIET, true)

func _draw_selection() -> void:
	line(Rect2(42, 245, 1516, 80), "Add %s to" % _new_kind, 40, MINT, true)
	for i in state.pages.size():
		var side := "Left" if i == 0 else "Right"
		var page: int = state.pages[i]
		var label := "%s   ·   Page %d" % [side, page + 1]
		button(Rect2(42 + i * 765, 395, 751, 202), label, "select_page", page)

func _draw_confirmation() -> void:
	line(Rect2(42, 185, 1516, 95), _confirmation.prompt, 43, MINT, true)
	tile(Rect2(42, 330, 1516, 282), PANEL)
	line(Rect2(78, 371, 1444, 83), _confirmation.subject, 36, PAPER, true)
	line(Rect2(78, 478, 1444, 83), _confirmation.detail, 31, QUIET, true)
	button(Rect2(158, 718, 626, 111), "Cancel", "back")
	button(Rect2(816, 718, 626, 111), _confirmation.accept, "accept", null, false, true)

func _draw_import() -> void:
	var idle := not bool(state.busy)
	line(Rect2(42, 123, 1516, 66), "Read directly from shared storage", 35, MINT)
	line(Rect2(42, 189, 1516, 64), "Choose Comics or another local folder. Each folder of loose images becomes one book.", 28)
	button(Rect2(42, 264, 495, 93), "Add folder", "import", "folder", true, false, idle)
	button(Rect2(550, 264, 495, 93), "Refresh folders", "import", "refresh", false, false, idle)
	button(Rect2(1058, 264, 500, 93), "Manage storage", "screen", "storage")
	line(Rect2(42, 375, 1516, 58), "CBZ / ZIP, CBR / RAR, CB7 / 7Z, CBT / TAR and individual images", 29, QUIET)
	button(Rect2(42, 444, 495, 93), "Choose file", "import", "single", false, false, idle)
	button(Rect2(550, 444, 495, 93), "Choose multiple", "import", "multiple", false, false, idle)
	button(Rect2(1058, 444, 500, 93), "Offline copy…", "import", "offline", false, false, idle)
	line(Rect2(42, 573, 1516, 58), "USB fallback if the Android picker is unavailable", 33, MINT)
	line(Rect2(42, 639, 1516, 61), "Android/data/com.mrnat.questcomic/files/Import", 30)
	button(Rect2(42, 714, 1516, 92), "Scan Import", "import", "scan", false, false, idle)
	if not idle:
		button(Rect2(42, 849, 1516, 105), "Cancel import", "cancel_import", null, false, true)
	elif not _status.is_empty():
		draw_multiline_string(_font, Vector2(55, 853), _status, HORIZONTAL_ALIGNMENT_LEFT, 1490, 28, 4, MINT)
	else:
		line(Rect2(42, 849, 1516, 105), "Source files stay in place. Keep them available for reading.", 30, QUIET, true)

func _draw_storage() -> void:
	var idle := not bool(state.busy)
	var keys: Array = state.folders.keys()
	var last := maxi(0, keys.size() - 3)
	_folder_offset = clampi(_folder_offset, 0, last)
	line(Rect2(42, 140, 900, 80), "Remembered folders   ·   %d" % keys.size(), 33, MINT)
	button(Rect2(1010, 140, 266, 80), "Previous", "folder_move", -3, false, false, _folder_offset > 0)
	button(Rect2(1290, 140, 268, 80), "Next", "folder_move", 3, false, false, _folder_offset < last)
	if keys.is_empty():
		line(Rect2(42, 290, 1516, 84), "Add a folder in the Android picker to request lasting access.", 30, QUIET, true)
	for i in mini(3, keys.size()):
		var uri: String = keys[_folder_offset + i]
		line(Rect2(42, 238 + i * 98, 1134, 84), state.folders[uri], 30)
		button(Rect2(1190, 238 + i * 98, 368, 84), "Release access", "forget_folder", uri, false, true, idle)
	button(Rect2(42, 554, 750, 94), "Add folder", "import", "folder", false, false, idle)
	if idle:
		button(Rect2(806, 554, 752, 94), "Refresh folders and USB", "import", "refresh", true)
	else:
		button(Rect2(806, 554, 752, 94), "Stop scanning", "cancel_import", null, false, true)
	line(Rect2(42, 685, 1516, 62), "Disk space for cover and bookmark previews", 33, MINT)
	var limit := int(state.prefs.get("cache_mib", 64))
	button(Rect2(42, 766, 160, 90), "−", "prefs", {"cache_mib": limit >> 1}, false, false, limit > 16)
	line(Rect2(216, 766, 398, 90), "%d MiB" % limit, 32, PAPER, true)
	button(Rect2(628, 766, 164, 90), "+", "prefs", {"cache_mib": limit * 2}, false, false, limit < 256)
	button(Rect2(806, 766, 752, 90), "Clear preview cache", "confirm_clear", null, false, false, idle)
	line(Rect2(42, 881, 1516, 65), "Oldest previews are removed first. Reading data and source files are always kept.", 28, QUIET)
