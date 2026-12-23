extends RefCounted

signal command(action: String, value: Variant)
signal pointer(lt: bool, rt: bool, scroll: float, delta: float)

var left: XRController3D
var right: XRController3D
var grip: XRController3D
var left_grip: XRController3D
var _last := {}
var _suppress := true
enum Motion { WAIT, NEUTRAL, RESIZE, HORIZONTAL }
var _motion := Motion.WAIT
var _turn_after := 0
enum Grab { NONE, RIGHT, LEFT, BOTH, SLIDE_R, SLIDE_L }
var _grabbing := Grab.NONE
var _left_start := Transform3D.IDENTITY
var _modifier := false
var _was_menu := false

func setup(l: XRController3D, r: XRController3D, g: XRController3D, lg: XRController3D) -> void:
	left = l
	right = r
	grip = g
	left_grip = lg

func suspend() -> void:
	_suppress = true
	_motion = Motion.WAIT
	_release()

func _release() -> void:
	if _grabbing != Grab.NONE:
		_grabbing = Grab.NONE
		command.emit("release", null)

func _grab(hands: Grab, pose: Variant) -> void:
	# Capture a fresh offset from the current panel pose on every handoff.
	if _grabbing != hands:
		_release()
		_grabbing = hands
	_motion = Motion.WAIT
	command.emit("translate" if hands in [Grab.SLIDE_R, Grab.SLIDE_L] else "grab", pose)

func _left_moved() -> bool:
	# Ignore normal tremor while waiting for a left-grip shortcut. Once the
	# gesture starts it follows the grip continuously without a dead zone.
	var pose := left_grip.global_transform
	return (
		pose.origin.distance_to(_left_start.origin) > 0.02
		or pose.basis.get_rotation_quaternion().angle_to(
			_left_start.basis.get_rotation_quaternion()) > deg_to_rad(4)
	)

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
		"lg": _analog(left_grip, "lg", "squeeze"),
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
		_suppress = held.lt or held.rt or held.rg or held.lg or r.length() > 0.25 or l.length() > 0.25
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

	if pressed.lg:
		_left_start = left_grip.global_transform
		_modifier = false
	if held.lg and (pressed.a or pressed.x or pressed.b or pressed.y or (not held.rg and r.length() >= 0.25)):
		# Reserve this squeeze for the shortcut, even after the stick returns.
		_modifier = true
		_release()
		_motion = Motion.WAIT
	if pressed.b:
		command.emit("reset_view" if held.lg else "reader", null)
		return
	if pressed.y:
		command.emit("index" if held.lg else "library", null)
		return
	if held.lg and (pressed.a or pressed.x):
		command.emit("toggle_bookmark" if pressed.a else "bookmarks", null)
		return
	if held.rg and held.lg:
		_modifier = false
		_grab(Grab.BOTH, [left_grip.global_position, grip.global_position])
		return
	if held.rg:
		if held.rt:
			_grab(Grab.SLIDE_R, grip.global_position)
		else:
			_grab(Grab.RIGHT, grip.global_transform)
		return
	if held.lg and held.rt and not _modifier:
		_grab(Grab.SLIDE_L, left_grip.global_position)
		return
	if held.lg and not _modifier and (_grabbing in [Grab.BOTH, Grab.LEFT, Grab.SLIDE_L] or _left_moved()):
		_grab(Grab.LEFT, left_grip.global_transform)
		return
	_release()
	if pressed.a or pressed.x:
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
