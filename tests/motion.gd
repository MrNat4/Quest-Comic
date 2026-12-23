extends SceneTree
const ComicPanel = preload("res://scripts/page_renderer.gd")
const Display = preload("res://scripts/display_settings.gd")
const Schema = preload("res://scripts/reader_schema.gd")
const Inputs = preload("res://scripts/input_manager.gd")
class Pad extends Inputs:
	var buttons := {}
	var stick := Vector2.ZERO
	var actions := []
	func _init():
		left_grip = XRController3D.new()
		grip = XRController3D.new()
		right = XRController3D.new()
		command.connect(_record)
	func _record(action: String, _v: Variant):
		actions.push_back(action)
	func _axis(c: XRController3D) -> Vector2:
		return stick if c == right else Vector2.ZERO
	func _buttons() -> Dictionary:
		var result := {}
		for key in ["lg", "rg", "a", "b", "x", "y", "lt", "rt", "lc", "rc"]:
			result[key] = buttons.get(key, false)
		return result
	func step(keys: Dictionary, expected: Array, axis := Vector2.ZERO):
		actions.clear()
		buttons = keys
		stick = axis
		poll(false, .012)
		if actions != expected:
			printerr(keys, actions, expected)
			assert(false)
func _initialize():
	call_deferred("run")
func run():
	var p := Pad.new()
	root.add_child(p.left_grip)
	root.add_child(p.grip)
	root.add_child(p.right)
	p.step({}, [])
	p.step({"lg": true}, [])
	p.left_grip.position.x = .05
	p.step({"lg": true}, ["grab"])
	p.step({"lg": true, "rg": true}, ["release", "grab"])
	p.step({"lg": true}, ["release", "grab"])
	p.step({"lg": true, "a": true}, ["release", "toggle_bookmark"])
	p.step({"lg": true}, [])
	p.step({}, [])
	p.step({"rg": true}, ["grab"])
	p.step({"rg": true, "lg": true}, ["release", "grab"])
	p.step({"rg": true}, ["release", "grab"])
	p.step({}, ["release"])
	p.step({"lg": true}, ["distance"], Vector2.UP)
	p.step({"lg": true}, ["rotate"], Vector2.RIGHT)
	p.step({}, [], Vector2.RIGHT)
	p.step({}, [])
	p.step({"lt": true}, ["zoom"], Vector2.UP)
	p.step({}, [], Vector2.RIGHT)
	p.step({}, [])
	p.step({"a": true}, ["turn"])
	p._turn_after = 0
	p.step({"x": true}, ["turn"])
	p.step({}, [])
	p._turn_after = 0
	p.step({}, ["size"], Vector2.UP)
	p.step({}, ["size"], Vector2.RIGHT)
	p.step({}, [])
	p.step({}, ["flick"], Vector2.RIGHT)
	p.step({}, [], Vector2.RIGHT)
	for k in ["b","x","y"]:
		p.step({}, [])
		p.step({"lg": true,k: true}, [{"b": "reset_view", "y": "index", "x": "bookmarks"}[k]])
	p.step({}, [])
	p.step({"lg": true, "rt": true}, ["translate"])
	p.step({"rg": true, "rt": true}, ["release", "translate"])
	p.step({"rg": true}, ["release", "grab"])
	p.step({}, ["release"])
	_geometry()
	p.left_grip.free()
	p.grip.free()
	p.right.free()
	print("PASS simulated controller gestures")
	quit()

func _geometry() -> void:
	var panel := ComicPanel.new()
	root.add_child(panel)
	panel.place(Transform3D.IDENTITY)
	var original := panel.global_basis
	var start := panel.global_position
	var quality := {"smooth_ms": 0, "move_gain": 125, "msaa": 2}
	assert(Display.valid(JSON.parse_string(JSON.stringify(quality))))
	Display.apply(root, panel, quality)
	assert(root.msaa_3d == Viewport.MSAA_2X)
	panel.slide_to(Vector3.ZERO, Vector3.ZERO)
	panel.slide_to(Vector3(0.1, -0.2, 0.3), Vector3.ZERO)
	assert(panel.global_basis.is_equal_approx(original) and panel.view.size == 1.0)
	assert(panel.global_position.is_equal_approx(start + Vector3(0.125, -0.25, 0.375)))
	panel.release()
	panel.motion_smoothing = 0.024
	for hz in [60, 90, 120]:
		panel.place(Transform3D.IDENTITY)
		panel.motion_delta = 1.0 / hz
		panel.slide_to(Vector3.ZERO, Vector3.ZERO)
		for i in int(hz / 10.0):
			panel.slide_to(Vector3.RIGHT, Vector3.ZERO)
		assert(is_equal_approx(panel.position.x, 1.25 * (1.0 - exp(-0.1 / 0.024))))
		panel.release()
	var img := Image.create(103, 159, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(img)
	panel.display([tex, tex], 0.0)
	panel.view.zoom = 1.31
	panel.view.pan.x = 0.042
	panel.layout()
	var a = panel._surfaces[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var b = panel._surfaces[1].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert(a[1] == b[0] and a[2] == b[3])
	assert(Schema.DEFAULTS.default_gap == 0.0)
	var prefs = Schema.DEFAULTS.duplicate()
	prefs.default_gap = 0.01
	Schema.normalize("prefs", prefs)
	assert(prefs.default_gap == 0.01)
	print("PASS translation, time-based smoothing, MSAA selection, shared seam and legacy gap")
	panel.free()
