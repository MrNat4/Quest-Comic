extends RefCounted

signal command(action: String, value: Variant)
signal pointer(lt: bool, rt: bool, scroll: float, delta: float)

var left: XRController3D
var right: XRController3D
var grip: XRController3D
var _last := {}
var _suppress := true
enum Motion { WAIT, NEUTRAL, RESIZE, HORIZONTAL }
var _motion := Motion.WAIT
var _turn_after := 0
var _grabbing := false
var _was_menu := false

func setup(l: XRController3D, r: XRController3D, g: XRController3D) -> void:
	left = l
	right = r
	grip = g

func suspend() -> void:
	_suppress = true
	_motion = Motion.WAIT
	_release()

func _release() -> void:
	if _grabbing:
		command.emit("release", null)
		_grabbing = false

func _analog(c: XRController3D, key: String, name: String) -> bool:
	var threshold := 0.4 if _last.get(key, false) else 0.65
	return c.get_has_tracking_data() and c.get_float(name) >= threshold

func _buttons() -> Dictionary:
	var l := left.get_has_tracking_data()
	var r := right.get_has_tracking_data()
	return {
		"a": r and right.is_button_pressed("primary"),
		"b": r and right.is_button_pressed("secondary"),
		"x": l and left.is_button_pressed("primary"),
		"y": l and left.is_button_pressed("secondary"),
		"lc": l and left.is_button_pressed("thumbstick_click"),
		"rc": r and right.is_button_pressed("thumbstick_click"),
		"lg": _analog(left, "lg", "squeeze"),
		"rg": _analog(grip, "rg", "squeeze"),
		"lt": _analog(left, "lt", "trigger"),
		"rt": _analog(right, "rt", "trigger")
	}

func _axis(controller: XRController3D) -> Vector2:
	if not controller.get_has_tracking_data():
		return Vector2.ZERO
	var v := controller.get_vector2("thumbstick")
	return Vector2(v.x if absf(v.x) > 0.18 else 0.0, v.y if absf(v.y) > 0.18 else 0.0)

func _turn(step: int, action := "turn") -> void:
	if Time.get_ticks_msec() >= _turn_after:
		_turn_after = Time.get_ticks_msec() + 175
		command.emit(action, step)

func poll(menu: bool, delta: float) -> void:
	var held := _buttons()
	var l := _axis(left)
	var r := _axis(right)
	var pressed := {}
	for key in held:
		pressed[key] = held[key] and not _last.get(key, false)
	_last = held
	if _was_menu != menu:
		_was_menu = menu
		suspend()
	if _suppress:
		# Prevent triggers and scrolling from leaking between screens or sessions.
		_suppress = held.lt or held.rt or held.rg or r.length() > 0.25 or l.length() > 0.25
		return
	if menu:
		if pressed.b:
			command.emit("back", null)
		elif pressed.y:
			command.emit("library", null)
		else:
			var scroll := l.y if absf(l.y) > absf(r.y) else r.y
			pointer.emit(held.lt, held.rt, scroll, delta)
		return

	if pressed.b:
		command.emit("reset_view" if held.lg else "reader", null)
		return
	if pressed.y:
		command.emit("index" if held.lg else "library", null)
		return
	if held.rg:
		_grabbing = true
		_motion = Motion.WAIT
		command.emit("grab", grip.global_transform)
		return
	_release()
	if pressed.a or pressed.x:
		if held.lg:
			command.emit("toggle_bookmark" if pressed.a else "bookmarks", null)
		else:
			_turn(1 if pressed.a else -1)
		return
	if pressed.lc or pressed.rc:
		command.emit("recenter" if pressed.lc else "fit_page", null)
		return
	if l != Vector2.ZERO:
		command.emit("pan", l * delta)
	if r.length() < 0.25:
		_motion = Motion.NEUTRAL
		return
	if held.lg or held.lt:
		_motion = Motion.WAIT
		if r.y != 0:
			command.emit("distance" if held.lg else "zoom", r.y * delta)
		if held.lg and r.x != 0:
			command.emit("rotate", r.x * delta)
		return
	# Lock to one gesture until the stick is centred. A curved resize or
	# releasing a modifier mid-stroke must never produce a page turn.
	if _motion == Motion.NEUTRAL:
		_motion = Motion.RESIZE if absf(r.y) > absf(r.x) else Motion.HORIZONTAL
	if _motion == Motion.RESIZE:
		command.emit("size", r.y * delta)
	elif _motion == Motion.HORIZONTAL and absf(r.x) >= 0.72 and absf(r.y) < 0.4:
		_motion = Motion.WAIT
		_turn(1 if r.x > 0 else -1, "flick")
