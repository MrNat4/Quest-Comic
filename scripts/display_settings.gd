extends RefCounted
## 3D multisampling operates on geometry coverage. Leave the OpenXR-recommended
## eye resolution, foveation policy and original page texture filtering alone.
const SAMPLES := [0, 2, 4, 8]
const SMOOTHING := [0, 12, 24, 40]
const GAINS := [50, 75, 100, 125, 150]
const DEFAULTS := {"msaa": 4, "smooth_ms": 12, "move_gain": 100}

static func valid(data: Dictionary) -> bool:
	for key in DEFAULTS:
		var value: Variant = data.get(key, DEFAULTS[key])
		if not (value is float or value is int) or not is_finite(value) or int(value) != value:
			return false
		var choices := SAMPLES if key == "msaa" else (SMOOTHING if key == "smooth_ms" else GAINS)
		if int(value) not in choices:
			return false
	return true

static func apply(viewport: Viewport, renderer, data: Dictionary) -> void:
	var samples := int(data.get("msaa", DEFAULTS.msaa))
	match samples:
		2: viewport.msaa_3d = Viewport.MSAA_2X
		4: viewport.msaa_3d = Viewport.MSAA_4X
		8: viewport.msaa_3d = Viewport.MSAA_8X
		_: viewport.msaa_3d = Viewport.MSAA_DISABLED
	renderer.motion_smoothing = float(data.get("smooth_ms", DEFAULTS.smooth_ms)) / 1000.0
	renderer.move_gain = float(data.get("move_gain", DEFAULTS.move_gain)) / 100.0

static func _row(ui, y: int, key: String, title: String, choices: Array, unit: String) -> void:
	ui.line(Rect2(42, y, 482, 90), title, 32, ui.MINT)
	var width := 1030.0 / choices.size()
	for i in choices.size():
		var value: int = choices[i]
		ui.button(Rect2(540 + i * width, y, width - 12, 90), "Off" if value == 0 else str(value) + unit,
			"prefs", {key: value}, int(ui.state.prefs.get(key, DEFAULTS[key])) == value)

static func draw(ui) -> void:
	_row(ui, 150, "msaa", "Edge antialiasing", SAMPLES, "×")
	ui.line(Rect2(42, 254, 1516, 61), "Requested MSAA depends on your headset. Try 2× if 4× or 8× reduces frame rate.", 29, ui.QUIET)
	_row(ui, 351, "smooth_ms", "Grip smoothing", SMOOTHING, " ms")
	_row(ui, 475, "move_gain", "Movement sensitivity", GAINS, "%")
	ui.line(Rect2(42, 592, 1516, 70), "Smoothing reduces hand jitter. Use Off for the fastest response.", 30, ui.QUIET)
	ui.line(Rect2(42, 679, 1516, 70), "Hold the right trigger with either grip to move without rotating or resizing.", 31)
	ui.line(Rect2(42, 760, 1516, 70), "Sensitivity affects one-hand movement. Two grips still resize around their midpoint.", 29, ui.QUIET)
	ui.button(Rect2(42, 893, 1516, 93), "Reset display and movement", "prefs", DEFAULTS)
