extends RefCounted

const Notice = preload("res://scripts/notifications.gd")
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
	ui.button(Rect2(42, 849, 496, 83), "Page options", "screen", "pages", false, false, available)
	ui.button(Rect2(552, 849, 496, 83), "Settings", "screen", "settings")
	ui.button(Rect2(1062, 849, 496, 83), "Controls", "screen", "controls")
	ui.button(Rect2(42, 946, 408, 83), "Book and covers", "screen", "publication")
	ui.button(Rect2(464, 946, 290, 83), "First page", "navigate", "first")
	ui.button(Rect2(768, 946, 290, 83), "Last page", "navigate", "last")
	ui.button(Rect2(1072, 946, 486, 83), "Resume saved · %d" % (ui.state.get("resume_page", book.page) + 1), "navigate", "resume")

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
	ui.button(Rect2(42, 735, 496, 93), "Display and movement", "screen", "display")
	ui.button(Rect2(552, 735, 496, 93), "Book and covers", "screen", "publication")
	ui.button(Rect2(1062, 735, 496, 93), "Third-party licenses", "screen", "licenses")
	ui.button(Rect2(42, 856, 496, 107), "Library storage", "screen", "storage")
	ui.button(Rect2(552, 856, 496, 107), "Reading comfort", "screen", "comfort")
	ui.button(Rect2(1062, 856, 496, 107), "Controls reference", "screen", "controls")

static func _step(ui, y: int, name: String, key: String, format: String) -> void:
	var limits: Array = Notice.LIMITS[key]
	var value := int(ui.state.prefs.get(key, Notice.DEFAULTS[key]))
	var lower := maxi(limits[0], value - limits[2])
	var upper := mini(limits[1], value + limits[2])
	var label := format % (value / 10.0 if key == "badge_duration" else value)
	ui.line(Rect2(42, y, 585, 83), name, 31, ui.MINT)
	ui.button(Rect2(645, y, 199, 83), "−", "prefs", {key: lower}, false, false, lower < value)
	ui.line(Rect2(858, y, 487, 83), label, 31, ui.PAPER, true)
	ui.button(Rect2(1359, y, 199, 83), "+", "prefs", {key: upper}, false, false, upper > value)

static func _choices(ui, y: int, name: String, key: String, options: Array) -> void:
	var selected: String = ui.state.prefs.get(key, Notice.DEFAULTS[key])
	var width := 927.0 / options.size()
	ui.line(Rect2(42, y, 585, 83), name, 31, ui.MINT)
	for i in options.size():
		ui.button(Rect2(645 + i * width, y, width - 14, 83), options[i], "prefs", {key: options[i]}, options[i] == selected)

static func comfort(ui) -> void:
	var show: bool = ui.state.prefs.get("show_page_numbers", true)
	_step(ui, 128, "Reading tilt · lower edge closer", "tilt_deg", "%d°")
	ui.line(Rect2(42, 227, 585, 83), "Page numbers", 31, ui.MINT)
	ui.button(Rect2(645, 227, 199, 83), "On" if show else "Off", "prefs", {"show_page_numbers": not show}, show)
	ui.line(Rect2(871, 227, 687, 83), "Warnings stay visible.", 29, ui.QUIET)
	_step(ui, 326, "Position below center", "badge_angle", "%d°")
	_step(ui, 425, "Text size", "badge_size", "%d%%")
	_step(ui, 524, "Opacity", "badge_alpha", "%d%%")
	_step(ui, 623, "Duration", "badge_duration", "%.1f seconds")
	_choices(ui, 722, "Text color", "badge_color", Notice.COLORS.keys())
	_choices(ui, 821, "Font style", "badge_font", Notice.FONTS)
	ui.button(Rect2(42, 920, 1516, 83), "Reset reading comfort", "prefs", Notice.DEFAULTS)

static func controls(ui) -> void:
	var rows := [
		["A  /  X", "Next  /  previous page or spread"],
		["B  /  Y", "Reading menu  /  library"],
		["Right stick", "Flick sideways to turn. Up or down changes size."],
		["Left stick", "Pan horizontally or vertically"],
		["Left  /  right stick click", "Recenter  /  reset zoom and pan"],
		["Either grip", "Hold to move and rotate. Add right trigger for movement only."],
		["Both grips", "Spread hands apart to enlarge. Bring together to shrink."],
		["Left grip + right stick", "Up or down for distance. Sideways to rotate."],
		["Left trigger + right stick", "Up or down to zoom"],
		["Left grip + A  /  X", "Toggle bookmark  /  comic bookmarks"],
		["Left grip + B  /  Y", "Reset view  /  master index"],
		["Menus", "Point and pull either trigger. Use either stick to scroll."],
		["B in menus", "Go back or return to reading"]
	]
	for i in rows.size():
		var y := 122 + i * 70
		if i % 2 == 0:
			ui.tile(Rect2(42, y, 1516, 67), ui.PANEL)
		ui.line(Rect2(64, y, 513, 67), rows[i][0], 31, ui.MINT)
		ui.line(Rect2(596, y, 938, 67), rows[i][1], 30)
