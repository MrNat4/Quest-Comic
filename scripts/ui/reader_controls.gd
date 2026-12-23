extends RefCounted

const SLIDER := Rect2(42, 221, 1128, 84)
const TRACK_START := 74.0
const TRACK_END := 1138.0
const MODES := ["single", "double", "auto"]
const LABELS := ["Single page", "Two pages", "Automatic"]

static func slider_page(point: Vector2, count: int) -> int:
	var fraction := inverse_lerp(TRACK_START, TRACK_END, point.x)
	return roundi(clampf(fraction, 0.0, 1.0) * (count - 1))

static func _setting(ui, rect: Rect2, title: String, key: String, value: Variant, defaults: bool, selected: bool = false, enabled: bool = true) -> void:
	if defaults:
		var changes := {}
		changes["default_" + key] = value
		ui.button(rect, title, "prefs", changes, selected, false, enabled)
	else:
		ui.button(rect, title, key, value, selected, false, enabled)

static func _modes(ui, y: int, mode: String, rtl: bool, cover: bool, defaults: bool) -> void:
	for i in 3:
		_setting(ui, Rect2(42 + i * 266, y, 252, 83), LABELS[i], "mode", MODES[i], defaults, mode == MODES[i])
	var direction := "Right to left" if rtl else "Left to right"
	_setting(ui, Rect2(840, y, 306, 83), direction, "rtl", not rtl, defaults, rtl)
	var label := "Cover alone · On" if cover else "Cover alone · Off"
	_setting(ui, Rect2(1160, y, 398, 83), label, "cover", not cover, defaults, cover)

static func _gap(ui, x: int, y: int, value: float, defaults: bool) -> void:
	var mm := roundi(value * 1000)
	_setting(ui, Rect2(x, y, 104, 83), "−", "gap", maxf(0, mm - 5) / 1000.0, defaults, false, mm > 0)
	ui.line(Rect2(x + 114, y, 260, 83), "Gap   %d mm" % mm, 30, ui.QUIET, true)
	_setting(ui, Rect2(x + 384, y, 104, 83), "+", "gap", minf(150, mm + 5) / 1000.0, defaults, false, mm < 150)

static func reader(ui) -> void:
	var book: Dictionary = ui.state.books[ui.state.id]
	var available: bool = not ui.state.loading and not ui.state.pages.is_empty()
	ui.button(Rect2(42, 124, 335, 83), "Previous", "turn", -1)
	ui.button(Rect2(391, 124, 333, 83), "Next", "turn", 1)
	ui.button(Rect2(738, 124, 432, 83), "Jump to page", "jump_input")
	ui.button(Rect2(1184, 124, 374, 83), "Library", "screen", "library")
	var hover: bool = ui.target(SLIDER, "slider")
	ui.tile(SLIDER, ui.FOCUS if hover else ui.PANEL)
	var ratio: float = float(ui.slider) / maxi(book.count - 1, 1)
	var end := lerpf(TRACK_START, TRACK_END, ratio)
	ui.draw_line(Vector2(TRACK_START, 263), Vector2(TRACK_END, 263), ui.QUIET, 6)
	ui.draw_line(Vector2(TRACK_START, 263), Vector2(end, 263), ui.MINT, 8)
	ui.draw_circle(Vector2(end, 263), 20, ui.MINT)
	ui.button(Rect2(1184, 221, 374, 84), "Go to page %d" % [ui.slider + 1], "jump", ui.slider, true)
	_modes(ui, 340, book.mode, book.rtl, book.cover, false)
	var spread: bool = book.mode != "single" and available
	ui.button(Rect2(42, 437, 280, 83), "Offset −1", "offset", -1, false, false, spread)
	ui.button(Rect2(336, 437, 280, 83), "Offset +1", "offset", 1, false, false, spread)
	ui.button(Rect2(630, 437, 394, 83), "Reset alignment", "offset", 0)
	_gap(ui, 1070, 437, book.gap, false)
	ui.button(Rect2(42, 534, 368, 83), "Fit page", "fit_page")
	ui.button(Rect2(424, 534, 368, 83), "Fit width", "fit_width")
	ui.button(Rect2(806, 534, 368, 83), "Recenter", "recenter")
	ui.button(Rect2(1188, 534, 370, 83), "Reset view", "reset_view")
	ui.button(Rect2(42, 655, 368, 83), "Add bookmark", "new_entry", "bookmark", false, false, available)
	ui.button(Rect2(424, 655, 368, 83), "Add note", "new_entry", "note", false, false, available)
	ui.button(Rect2(806, 655, 368, 83), "Comic bookmarks", "comic_entries", "bookmark")
	ui.button(Rect2(1188, 655, 370, 83), "Comic notes", "comic_entries", "note")
	ui.button(Rect2(42, 752, 555, 83), "Master index", "all_entries", "")
	ui.button(Rect2(611, 752, 947, 83), "Back to previous reading position", "history", null, false, false, ui.state.history)
	ui.button(Rect2(42, 849, 750, 83), "Settings", "screen", "settings")
	ui.button(Rect2(806, 849, 752, 83), "Controls", "screen", "controls")
	var help := "Drag the slider, then choose Go to page."
	if book.mode != "single":
		help = "Offset moves the pair by one page. Reset alignment clears all offsets for this comic."
	ui.line(Rect2(42, 949, 1516, 80), help, 28, ui.QUIET, true)

static func settings(ui) -> void:
	var prefs: Dictionary = ui.state.prefs
	ui.line(Rect2(42, 130, 1516, 65), "Defaults for new comics", 34, ui.MINT)
	_modes(ui, 212, prefs.default_mode, prefs.default_rtl, prefs.default_cover, true)
	_gap(ui, 42, 321, prefs.default_gap, true)
	ui.line(Rect2(550, 321, 1008, 83), "Automatic shows landscape pages on their own.", 29, ui.QUIET)
	ui.line(Rect2(42, 450, 1516, 65), "Reading progress, bookmarks and notes", 34, ui.MINT)
	ui.line(Rect2(42, 522, 1516, 65), "JSON backups use Exchange/quest-comic.json. Copy this file off the headset for safekeeping.", 29, ui.PAPER)
	ui.button(Rect2(42, 614, 750, 93), "Export JSON", "confirm_export", null, false, false, not ui.state.busy)
	ui.button(Rect2(806, 614, 752, 93), "Import JSON", "confirm_restore", null, false, false, not ui.state.busy)
	ui.line(Rect2(42, 757, 1516, 65), "Use the reading menu to change settings for an existing comic.", 29, ui.QUIET)
	ui.button(Rect2(42, 856, 1516, 107), "Controls reference", "screen", "controls")

static func controls(ui) -> void:
	var rows := [
		["A  /  X", "Next  /  previous page or spread"],
		["B  /  Y", "Reading menu  /  library"],
		["Right stick", "Flick sideways to turn. Up or down changes size."],
		["Left stick", "Pan horizontally or vertically"],
		["Left  /  right stick click", "Recenter  /  reset zoom and pan"],
		["Right grip", "Hold to move and rotate the comic"],
		["Left grip + right stick", "Up or down for distance. Sideways to rotate."],
		["Left trigger + right stick", "Up or down to zoom"],
		["Left grip + A  /  X", "Toggle bookmark  /  comic bookmarks"],
		["Left grip + B  /  Y", "Reset view  /  master index"],
		["Menus", "Point and pull either trigger. Use either stick to scroll."],
		["B in menus", "Go back or return to reading"]
	]
	for i in rows.size():
		var y := 122 + i * 76
		if i % 2 == 0:
			ui.tile(Rect2(42, y, 1516, 73), ui.PANEL)
		ui.line(Rect2(64, y, 513, 73), rows[i][0], 31, ui.MINT)
		ui.line(Rect2(596, y, 938, 73), rows[i][1], 30)
