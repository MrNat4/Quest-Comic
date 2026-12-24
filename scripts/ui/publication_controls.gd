extends RefCounted

static func _row(ui, y: int, name: String, labels: Array, choices: Array, key: String, value: Variant, local := false) -> void:
	ui.line(Rect2(42, y, 452, 82), name, 30, ui.MINT)
	var width := 1060.0 / choices.size()
	for i in choices.size():
		var selected: bool = choices[i] == value
		ui.button(Rect2(510 + i * width, y, width - 12, 82), labels[i], "book_setting" if local else "prefs",
			{key: choices[i]}, selected)

static func draw(ui) -> void:
	var prefs: Dictionary = ui.state.prefs
	_row(ui, 137, "Reading surface", ["Flat", "Curved", "Physical"], ["flat", "curved", "physical"],
		"presentation", prefs.get("presentation", "flat"))
	for i in 2:
		var key := "fold" if i == 0 else "curve"
		_row(ui, 231 + 94 * i, "Center fold" if i == 0 else "Page curvature",
			["Off", "25%", "50%", "75%", "100%"], [0, 25, 50, 75, 100], key, int(prefs.get(key, 50)))
	_row(ui, 419, "Spread turn", ["Instant", "Fast", "Medium", "Slow"], [0, 240, 450, 750],
		"turn_ms", int(prefs.get("turn_ms", 0)))
	_row(ui, 513, "Page-turn sound", ["Off", "Use local WAV"], [false, true], "paper_sound", prefs.get("paper_sound", false))
	_row(ui, 607, "Open library books", ["Resume", "First page", "Closed"], ["resume", "first", "closed"],
		"opening", prefs.get("opening", "resume"))
	if ui.state.books.has(ui.state.id):
		var book: Dictionary = ui.state.books[ui.state.id]
		_row(ui, 713, "Open this book", ["Default", "Resume", "First page", "Closed"],
			["inherit", "resume", "first", "closed"], "opening", book.get("opening", "inherit"), true)
		var rear := "Last image" if book.get("rear", -1) < 0 else "Page %d" % (book.rear + 1)
		_row(ui, 807, "Rear of this book", [rear, "Plain board"], [false, true], "plain_rear",
			book.get("plain_rear", false), true)
		ui.button(Rect2(42, 921, 496, 94), "Front cover", "navigate", "front")
		ui.button(Rect2(552, 921, 496, 94), "Rear cover", "navigate", "back")
		ui.button(Rect2(1062, 921, 496, 94), "Read at page %d" % (book.page + 1), "navigate", "read", true)
	else:
		ui.line(Rect2(42, 757, 1516, 88), "Choose a book to override its opening behavior and inspect both covers.", 30, ui.QUIET)
		ui.line(Rect2(42, 845, 1516, 88), "Animated turns apply to full, unzoomed two-page spreads.", 30, ui.QUIET)

static func covers(ui) -> void:
	var book: Dictionary = ui.state.books[ui.state.id]
	ui.line(Rect2(42, 146, 1516, 72), "Cover inspection   ·   Reading position stays at page %d" % (book.page + 1), 34, ui.MINT)
	ui.button(Rect2(42, 263, 751, 112), "Face front", "navigate", "front")
	ui.button(Rect2(807, 263, 751, 112), "Face rear", "navigate", "back")
	ui.button(Rect2(42, 401, 1516, 112), "Open at page %d" % (book.page + 1), "navigate", "read", true)
	ui.button(Rect2(42, 543, 496, 90), "First page", "navigate", "first")
	ui.button(Rect2(552, 543, 496, 90), "Jump to page", "jump_input")
	ui.button(Rect2(1062, 543, 496, 90), "Last page", "navigate", "last")
	ui.button(Rect2(42, 668, 496, 90), "Book settings", "screen", "publication")
	ui.button(Rect2(552, 668, 496, 90), "Recenter", "recenter")
	ui.button(Rect2(1062, 668, 496, 90), "Library", "screen", "library")
	ui.line(Rect2(42, 816, 1516, 87), "Use either grip to inspect the book. Press X to flip it over and A to open.", 32, ui.QUIET, true)
