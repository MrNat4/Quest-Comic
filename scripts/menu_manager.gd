extends Node3D
## The panel is placed once, including head pitch and roll. Aim poses and the
## rendered quad share one local coordinate system, independent of physics.
signal command(action: String, value: Variant)

const Canvas = preload("res://scripts/ui/menu_canvas.gd")
const PIXELS := Vector2i(1600, 1120)
const METRES := Vector2(1.60, 1.12)
const INVALID := Vector2(-10000, -10000)

var _viewport: SubViewport
var _canvas: Canvas
var _beams: Array[MeshInstance3D] = []
var _dots: Array[MeshInstance3D] = []
var _held := [true, true]
var _drag_hand := -1

func setup() -> void:
	_viewport = SubViewport.new()
	_viewport.size = PIXELS
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_canvas = Canvas.new()
	_canvas.size = Vector2(PIXELS)
	_canvas.command.connect(_relay)
	_canvas.repaint.connect(_render_once)
	_viewport.add_child(_canvas)

	var panel := QuadMesh.new()
	panel.size = METRES
	var surface := _mesh(panel, Color.WHITE, 1)
	var material := surface.material_override as StandardMaterial3D
	material.albedo_texture = _viewport.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	for tint in [Color("ffc489"), Color("7cfff1")]:
		_beams.append(_mesh(BoxMesh.new(), Color(tint, 0.62), 2))
		var tip := SphereMesh.new()
		tip.radius = 0.007
		tip.height = 0.014
		tip.radial_segments = 12
		tip.rings = 6
		_dots.append(_mesh(tip, tint, 3))
	visible = false

func _mesh(shape: Mesh, tint: Color, priority: int) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.render_priority = priority
	material.albedo_color = tint
	instance.mesh = shape
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance

func _relay(action: String, value: Variant) -> void:
	command.emit(action, value)

func _render_once() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func place(head: Transform3D) -> void:
	global_transform = head.translated_local(Vector3(0, 0, -1.40))

func show_screen(screen: String, state: Dictionary) -> void:
	visible = true
	_drag_hand = -1
	_held = [true, true] # Require a release after switching out of zoom.
	for hand in 2:
		_beams[hand].hide()
		_dots[hand].hide()
	_canvas.open(screen, state)

func refresh(state: Dictionary) -> void:
	_canvas.refresh(state)

func ask_copy(item: Dictionary) -> void:
	_canvas.ask_copy(item)

func invalidate_previews() -> void:
	_canvas.reset_previews()

func set_status(message: String) -> void:
	_canvas.set_status(message)

func back() -> void:
	_canvas.back()

func in_library() -> bool:
	return _canvas.screen == "library"

func point(left: XRController3D, right: XRController3D, lt: bool, rt: bool, scroll: float, delta: float) -> void:
	if not visible:
		return
	var points := [_aim(left, 0), _aim(right, 1)]
	_canvas.hover(points)
	_canvas.scroll(scroll, delta)
	var levels := [lt, rt]
	var handled := false
	for hand in 2:
		if _drag_hand == hand:
			if levels[hand]:
				_canvas.drag_slider(points[hand])
			else:
				_drag_hand = -1
		elif levels[hand] and not _held[hand] and not handled and _drag_hand == -1:
			handled = true
			if _canvas.press(points[hand]):
				_drag_hand = hand
	_held = levels

func _aim(controller: XRController3D, hand: int) -> Vector2:
	var beam := _beams[hand]
	var dot := _dots[hand]
	dot.hide()
	beam.visible = controller.get_has_tracking_data()
	if not beam.visible:
		return INVALID
	var pose := global_transform.affine_inverse() * controller.global_transform
	var direction := -pose.basis.z
	var distance := 0.85
	var pixel := INVALID
	if direction.z < -0.01 and pose.origin.z > 0.0:
		var length_m := -pose.origin.z / direction.z
		var hit := pose.origin + length_m * direction
		var uv := Vector2(hit.x, -hit.y) / METRES + Vector2(0.5, 0.5)
		if Rect2(0, 0, 1, 1).has_point(uv):
			distance = length_m
			dot.position = hit
			dot.show()
			pixel = uv * Vector2(PIXELS)
	beam.transform = pose.translated_local(Vector3(0, 0, -distance * 0.5))
	beam.scale = Vector3(0.0016, 0.0016, distance)
	return pixel
