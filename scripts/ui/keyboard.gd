extends RefCounted
## Local input only. The working copy is published on Save and discarded on Back.
const LETTERS := ["1234567890", "qwertyuiop", "asdfghjkl'", "zxcvbnm,.?"]
const SYMBOLS := ["!@#$%^&*()", "+-=_/:;~|\\", "[]{}<>\"'`?", "…–—¿¡€£¥°•"]
const COLUMNS := 44
const VISIBLE_LINES := 4

var mode := ""
var draft := {}
var field := "title"
var _cursor := 0
var _caps := false
var _symbols := false
var _limit := 1

func start(purpose: String, initial: Dictionary, count: int = 1) -> void:
	mode = purpose
	draft = initial.duplicate()
	_limit = count
	_caps = false
	_symbols = false
	_select("title")

func _select(key: String) -> void:
	field = key
	_cursor = draft[key].length()

func _max_chars() -> int:
	if mode == "jump":
		return str(_limit).length()
	return 4000 if field == "text" else 120

func _insert(characters: String) -> void:
	var current: String = draft[field]
	if current.length() + characters.length() <= _max_chars():
		draft[field] = current.insert(_cursor, characters)
		_cursor += characters.length()

func _lines() -> Array[int]:
	# Text page boundaries in source character positions, including empty lines.
	var offsets: Array[int] = [0]
	var content: String = draft.text
	var i := 0
	while i < content.length():
		var next := i + COLUMNS
		var end_of_line := content.find("\n", i)
		if end_of_line >= 0 and end_of_line <= next:
			next = end_of_line + 1
		elif next >= content.length():
			break
		else:
			var space := content.rfind(" ", next - 1)
			if space > i:
				next = space + 1
		offsets.append(next)
		i = next
	return offsets

func _line_at(offsets: Array[int]) -> int:
	var number := 0
	while number + 1 < offsets.size() and offsets[number + 1] <= _cursor:
		number += 1
	return number

func key(token: String) -> void:
	var value: String = draft[field]
	match token:
		"title", "text": _select(token)
		"left": _cursor = maxi(0, _cursor - 1)
		"right": _cursor = mini(value.length(), _cursor + 1)
		"first": _cursor = 0
		"last": _cursor = value.length()
		"earlier", "later":
			if field == "text":
				var offsets := _lines()
				var index := _line_at(offsets) + (-3 if token == "earlier" else 3)
				_cursor = offsets[clampi(index, 0, offsets.size() - 1)]
		"delete":
			if _cursor > 0:
				_cursor -= 1
				draft[field] = value.erase(_cursor, 1)
		"clear":
			draft[field] = ""
			_cursor = 0
		"caps": _caps = not _caps
		"symbols": _symbols = not _symbols
		_: _insert(token)

func _title() -> String:
	var value: String = draft.title
	if field != "title":
		return value
	var start := maxi(0, _cursor - 32)
	var text := value.insert(_cursor, "|").substr(start)
	return text if start == 0 else "…" + text

func draw(ui) -> void:
	if mode == "jump":
		_numbers(ui)
		return
	if mode == "entry":
		_entry(ui)
	else:
		ui.line(Rect2(42, 162, 1516, 76), "Search", 36, ui.MINT)
		ui.tile(Rect2(42, 247, 1516, 129), ui.PANEL)
		ui.line(Rect2(72, 247, 1456, 129), _title(), 35)
	var rows: Array = SYMBOLS if _symbols else LETTERS
	for row in rows.size():
		var chars: String = rows[row]
		if _caps and not _symbols:
			chars = chars.to_upper()
		for col in chars.length():
			ui.button(Rect2(42 + col * 153, 494 + row * 90, 139, 78), chars[col], "key", chars[col])
	ui.button(Rect2(42, 854, 164, 78), "Caps", "key", "caps", _caps)
	ui.button(Rect2(220, 854, 176, 78), "ABC" if _symbols else "#+=", "key", "symbols", _symbols)
	ui.button(Rect2(410, 854, 480, 78), "Space", "key", " ")
	ui.button(Rect2(904, 854, 186, 78), "Return", "key", "\n", false, false, field == "text")
	ui.button(Rect2(1104, 854, 221, 78), "Backspace", "key", "delete")
	ui.button(Rect2(1339, 854, 219, 78), "Clear", "key", "clear", false, true)
	ui.button(Rect2(42, 944, 148, 86), "Start", "key", "first")
	ui.button(Rect2(204, 944, 142, 86), "Left", "key", "left")
	ui.button(Rect2(360, 944, 142, 86), "Right", "key", "right")
	ui.button(Rect2(516, 944, 148, 86), "End", "key", "last")
	ui.line(Rect2(678, 944, 400, 86), "%d / %d" % [draft[field].length(), _max_chars()], 28, ui.QUIET, true)
	var valid: bool = mode == "search" or draft.kind == "bookmark" or not draft.text.strip_edges().is_empty()
	ui.button(Rect2(1092, 944, 466, 86), "Search" if mode == "search" else "Save", "submit", null, true, false, valid)

func _entry(ui) -> void:
	ui.button(Rect2(42, 128, 237, 78), "Title", "key", "title", field == "title")
	ui.button(Rect2(293, 128, 1265, 78), _title() if not _title().is_empty() else "Optional title", "key", "title")
	ui.button(Rect2(42, 220, 237, 78), "Note text" if draft.kind == "note" else "Description", "key", "text", field == "text")
	ui.button(Rect2(42, 310, 237, 78), "Earlier", "key", "earlier", false, false, field == "text")
	ui.button(Rect2(42, 400, 237, 78), "Later", "key", "later", false, false, field == "text")
	var body := Rect2(293, 220, 1265, 258)
	var active: bool = ui.target(body, "key", "text")
	ui.tile(body, ui.FOCUS if active else ui.PANEL)
	var offsets := _lines()
	var current := _line_at(offsets) if field == "text" else 0
	var first := maxi(0, current - VISIBLE_LINES + 1)
	var content: String = draft.text
	if content.is_empty() and field != "text":
		var hint := "Select here to write a note" if draft.kind == "note" else "Optional description"
		ui.line(Rect2(323, 233, 1206, 56), hint, 30, ui.QUIET)
		return
	for i in range(first, mini(offsets.size(), first + VISIBLE_LINES)):
		var end := offsets[i + 1] if i + 1 < offsets.size() else content.length()
		var part := content.substr(offsets[i], end - offsets[i])
		if field == "text" and i == current:
			part = part.insert(_cursor - offsets[i], "|")
		ui.line(Rect2(323, 233 + (i - first) * 56, 1206, 56), part, 28)

func _numbers(ui) -> void:
	var number := int(draft.title)
	var valid := number >= 1 and number <= _limit
	ui.line(Rect2(42, 134, 1516, 96), "Page number    ·    1 – %d" % _limit, 39, ui.QUIET, true)
	ui.tile(Rect2(430, 248, 740, 102), ui.PANEL)
	ui.line(Rect2(430, 248, 740, 102), _title(), 47, ui.PAPER, true)
	for row in 3:
		for col in 3:
			var digit := str(row * 3 + col + 1)
			ui.button(Rect2(430 + col * 252, 370 + row * 129, 236, 112), digit, "key", digit)
	ui.button(Rect2(430, 757, 236, 112), "Clear", "key", "clear")
	ui.button(Rect2(682, 757, 236, 112), "0", "key", "0")
	ui.button(Rect2(934, 757, 236, 112), "Backspace", "key", "delete")
	ui.button(Rect2(430, 886, 740, 115), "Go to page", "submit", null, true, false, valid)
