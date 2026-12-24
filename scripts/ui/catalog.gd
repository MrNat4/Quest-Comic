extends RefCounted
## Build filtered order once per data/filter change. Drawing and hit testing
## use a small window over that order, even for a large imported library.
const BOOK_SORTS := {"opened": "Last opened", "imported": "Last import", "title": "Title", "progress": "Progress"}
const INDEX_SORTS := {"modified": "Modified", "created": "Created", "comic_title": "Comic", "page": "Page"}
const ROWS := 4

var query := ""
var kind := ""
var comic := ""
var order := "modified"
var recent := false
var offset := 0
var continuation := ""
var _rows: Array[Dictionary] = []
var _titles := {}
var _screen := ""
var _book_sort := ""

func _matches(value: String) -> bool:
	return query.is_empty() or value.containsn(query)

func rebuild(screen: String, data: Dictionary, reset: bool = false) -> void:
	_screen = screen
	_book_sort = data.prefs["sort"]
	_rows.clear()
	_titles.clear()
	continuation = ""
	var latest := 0
	for item in data.books.values():
		_titles[item.id] = item.title
		if item.opened > latest or (latest > 0 and item.opened == latest and item.id == data.id):
			latest = item.opened
			continuation = item.id
		if screen == "library" and _matches(item.title) and (not recent or item.opened > 0):
			_rows.append(item)
	if screen == "library":
		_rows.sort_custom(_book_before)
	else:
		for item in data.entries.values():
			if not _titles.has(item.comic_id):
				_titles[item.comic_id] = item.comic_title
			if screen == "comics":
				continue
			if not kind.is_empty() and kind != item.kind:
				continue
			if not comic.is_empty() and comic != item.comic_id:
				continue
			if _matches(item.comic_title) or _matches(item.title) or _matches(item.text):
				_rows.append(item)
		if screen == "comics":
			for id in _titles:
				if _matches(_titles[id]):
					_rows.append({"id": id, "title": _titles[id]})
			_book_sort = "title"
			_rows.sort_custom(_book_before)
		else:
			_rows.sort_custom(_entry_before)
	offset = 0 if reset else clampi(offset, 0, _max_offset())

func _progress(book: Dictionary) -> float:
	if book.opened == 0:
		return 0.0
	if book.complete:
		return 1.0
	return clampf(float(book.furthest + 1) / maxi(book.count, 1), 0.0, 1.0)

func _book_before(a: Dictionary, b: Dictionary) -> bool:
	if _book_sort == "progress":
		if _progress(a) != _progress(b):
			return _progress(a) > _progress(b)
	elif _book_sort != "title" and a[_book_sort] != b[_book_sort]:
		return a[_book_sort] > b[_book_sort]
	var result: int = a.title.naturalnocasecmp_to(b.title)
	return result < 0 if result != 0 else a.id < b.id

func _entry_before(a: Dictionary, b: Dictionary) -> bool:
	if order == "comic_title":
		var result: int = a.comic_title.naturalnocasecmp_to(b.comic_title)
		if result != 0:
			return result < 0
		if a.page != b.page:
			return a.page < b.page
	elif a[order] != b[order]:
		return a[order] < b[order] if order == "page" else a[order] > b[order]
	return a.id < b.id

func _max_offset() -> int:
	return maxi(0, _rows.size() - ROWS)

func move(amount: int) -> void:
	offset = clampi(offset + amount, 0, _max_offset())

func _next(options: Dictionary, current: String) -> String:
	var keys := options.keys()
	return keys[(keys.find(current) + 1) % keys.size()]

func _date(timestamp: int) -> String:
	return Time.get_datetime_string_from_unix_time(timestamp, true).left(16) + " UTC"

func draw(ui) -> void:
	match _screen:
		"library": _draw_library(ui)
		"index": _draw_index(ui)
		"comics":
			ui.button(Rect2(42, 142, 1516, 76), "All comics", "choose_comic", "", true)
			_draw_search(ui, 1516)
	var last := mini(offset + ROWS, _rows.size())
	if _rows.is_empty():
		var empty := "No matching items"
		if _screen == "library" and ui.state.books.is_empty():
			empty = "Add a folder or file to start reading"
		elif _screen == "index" and ui.state.entries.is_empty():
			empty = "Add a bookmark or note from the reading menu"
		ui.line(Rect2(42, 510, 1516, 72), empty, 38, ui.QUIET, true)
	for i in range(offset, last):
		var y := 318 + (i - offset) * 164
		match _screen:
			"library": _book_row(ui, _rows[i], y)
			"index": _entry_row(ui, _rows[i], y)
			"comics":
				var row := _rows[i]
				ui.button(Rect2(42, y, 1516, 150), row.title, "choose_comic", row.id)
	ui.button(Rect2(42, 973, 220, 64), "Previous", "move", -ROWS, false, false, offset > 0)
	ui.button(Rect2(1338, 973, 220, 64), "Next", "move", ROWS, false, false, offset < _max_offset())
	if last > 0:
		var caption := "%d – %d   of   %d     ·     Thumbstick to scroll" % [offset + 1, last, _rows.size()]
		ui.line(Rect2(270, 973, 1060, 64), caption, 27, ui.QUIET, true)

func _draw_library(ui) -> void:
	var active := not continuation.is_empty()
	var resume_label := "Continue reading"
	if active:
		resume_label += "   ·   " + str(_titles[continuation])
	ui.button(Rect2(42, 124, 543, 86), resume_label, "continue", continuation, true, false, active)
	ui.button(Rect2(599, 124, 229, 86), "Recent only", "recent", null, recent)
	ui.button(Rect2(842, 124, 292, 86), "Add comics", "screen", "import", not active)
	ui.button(Rect2(1148, 124, 212, 86), "Settings", "screen", "settings")
	ui.button(Rect2(1374, 124, 184, 86), "Exit", "confirm_exit", null, false, true)
	_draw_search(ui, 420)
	ui.button(Rect2(476, 224, 330, 78), "Sort · " + str(BOOK_SORTS[_book_sort]), "book_sort", _next(BOOK_SORTS, _book_sort))
	ui.button(Rect2(820, 224, 254, 78), "Bookmarks", "all_entries", "bookmark")
	ui.button(Rect2(1088, 224, 178, 78), "Notes", "all_entries", "note")
	ui.button(Rect2(1280, 224, 278, 78), "Master index", "all_entries", "")

func _draw_search(ui, width: int) -> void:
	var prompt := "Search titles" if _screen != "index" else "Search comics, bookmarks and notes"
	if not query.is_empty():
		prompt = query
		ui.button(Rect2(42 + width - 84, 224, 84, 78), "×", "clear_search")
		width -= 96
	ui.button(Rect2(42, 224, width, 78), prompt, "search")

func _draw_index(ui) -> void:
	ui.button(Rect2(42, 124, 145, 84), "All", "kind", "", kind == "")
	ui.button(Rect2(201, 124, 255, 84), "Bookmarks", "kind", "bookmark", kind == "bookmark")
	ui.button(Rect2(470, 124, 161, 84), "Notes", "kind", "note", kind == "note")
	ui.button(Rect2(645, 124, 538, 84), _titles.get(comic, "All comics"), "screen", "comics")
	ui.button(Rect2(1197, 124, 361, 84), "Sort · " + str(INDEX_SORTS[order]), "entry_sort", _next(INDEX_SORTS, order))
	_draw_search(ui, 942)
	ui.button(Rect2(998, 224, 560, 78), "Back to previous reading position", "history", null, false, false, ui.state.history)

func _book_row(ui, book: Dictionary, y: int) -> void:
	var area := Rect2(42, y, 1320, 150)
	var pointed: bool = ui.target(area, "open", book.id)
	ui.tile(area, ui.FOCUS if pointed else ui.PANEL)
	var front := int(book.get("front", -1))
	var key: String = book.id if front < 0 else book.id + "-front-" + str(front)
	ui.thumb(Rect2(58, y + 9, 100, 132), key, book.id if front >= 0 else "")
	ui.line(Rect2(184, y + 9, 1148, 48), book.title, 35)
	var fraction := _progress(book)
	var progress := "Page %d of %d    ·    %d%%" % [book.page + 1, book.count, int(fraction * 100)]
	if book.complete:
		progress += "    ·    Complete"
	ui.line(Rect2(184, y + 59, 558, 46), progress, 27, ui.MINT)
	var stamp := "Imported " + _date(book.imported)
	if book.opened > 0 and _book_sort != "imported":
		stamp = "Opened " + _date(book.opened)
	ui.line(Rect2(768, y + 59, 570, 46), stamp, 26, ui.QUIET)
	ui.tile(Rect2(184, y + 116, 1148, 10), ui.INK, 5)
	if fraction > 0.0:
		ui.tile(Rect2(184, y + 116, 1148 * fraction, 10), ui.MINT, 5)
	ui.button(Rect2(1376, y, 182, 150), "Remove", "remove_book", book.id, false, true, not ui.state.busy)

func _entry_row(ui, item: Dictionary, y: int) -> void:
	var area := Rect2(42, y, 1188, 150)
	var available: bool = ui.state.books.has(item.comic_id)
	var pointed: bool = ui.target(area, "goto_entry", item.id)
	ui.tile(area, ui.FOCUS if pointed else ui.PANEL)
	var key: String = item.comic_id
	if item.kind == "bookmark":
		key += "-" + str(item.page)
	ui.thumb(Rect2(58, y + 9, 100, 132), key, item.comic_id if item.kind == "bookmark" else "")
	var stamp := "Modified " + _date(item.modified)
	if order == "created":
		stamp = "Created " + _date(item.created)
	ui.line(Rect2(184, y + 3, 553, 45), item.comic_title, 29, ui.MINT)
	ui.line(Rect2(749, y + 3, 461, 45), stamp, 25, ui.QUIET)
	var label := "%s   ·   Page %d" % [item.kind.capitalize(), item.page + 1]
	if not item.title.is_empty():
		label += "   ·   " + str(item.title)
	ui.line(Rect2(184, y + 47, 1022, 47), label, 31)
	var preview: String = item.text if not item.text.is_empty() else item.filename
	if not available:
		preview = "Reimport to read   ·   " + preview
	ui.line(Rect2(184, y + 95, 1022, 43), preview.left(120), 26, ui.QUIET if available else ui.DANGER)
	ui.button(Rect2(1244, y, 140, 150), "Edit", "edit_entry", item.id)
	ui.button(Rect2(1398, y, 160, 150), "Delete", "remove_entry", item.id, false, true)
