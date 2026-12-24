extends Node3D

const ViewState = preload("res://scripts/view_state.gd")
const Turn = preload("res://scripts/book_turn.gd")
const Rustle = preload("res://scripts/paper_audio.gd")
const PhysicalBook = preload("res://scripts/physical_book.gd")
const MAX_WIDTH := 1.7

var view := ViewState.new()
var gap := 0.0
var _volume := PhysicalBook.new()
var _options := {"presentation": "flat", "closed": false}
var _rects := []
var _materials := []
var _reading_pose := {}
var _turn_seconds := 0.0
var _turn := Turn.new()
var _sound := Rustle.new()
var _audible := false
var _surfaces: Array[MeshInstance3D] = []
var _errors: Array[Label3D] = []
var _aspects: Array[float] = []
var _frame := Basis.IDENTITY
var _incline := Basis.IDENTITY
var _grab_offset := Transform3D.IDENTITY
var _start_span := 0.0
var _start_size := 1.0
var _start_offset := Vector3.ZERO
var _dragging := false
var motion_delta := 1.0 / 90.0
var motion_smoothing := 0.012
var move_gain := 1.0
var _hand_origin := Vector3.ZERO
var _panel_origin := Vector3.ZERO

func _ready() -> void:
	add_child(_volume)
	add_child(_turn)
	add_child(_sound)
	for i in 2:
		var face := MeshInstance3D.new()
		var surface := StandardMaterial3D.new()
		surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		surface.texture_repeat = false
		face.material_override = surface
		face.mesh = ArrayMesh.new()
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		face.visible = false
		add_child(face)
		_surfaces.append(face)
		var message := Label3D.new()
		message.font_size = 42
		message.pixel_size = 0.001
		message.text = "Unreadable page\nUse A or X to turn"
		message.shaded = false
		message.visible = false
		add_child(message)
		_errors.append(message)

func load_paper_sound(folder: String) -> bool:
	return _sound.load_effect(folder)

func configure(prefs: Dictionary) -> void:
	_options.presentation = prefs.get("presentation", "flat")
	_options.fold = float(prefs.get("fold", 50)) / 100.0
	_options.curve = float(prefs.get("curve", 50)) / 100.0
	_audible = prefs.get("paper_sound", false)
	if not _audible:
		_sound.stop()
		_sound.stream = null
	_turn_seconds = float(prefs.get("turn_ms", 0)) / 1000.0
	layout()

func progress(count: int, current: int, rtl: bool) -> void:
	_options.count = count
	_options.fraction = float(current) / maxi(1, count - 1)
	_options.rtl = rtl

func inspecting() -> bool:
	return not _reading_pose.is_empty()

func inspect(front: Texture2D, rear: Texture2D, reverse: bool) -> void:
	if not inspecting():
		_reading_pose = {"view": view.snapshot(), "pose": global_transform, "frame": _frame}
		view.fit(false)
	_options.closed = true
	_options.front = front
	_options.rear = rear
	display([front], 0)
	face_cover(reverse)

func face_cover(reverse: bool) -> void:
	release()
	view.roll = 0
	var flip := Basis(Vector3.UP, PI if reverse else 0.0)
	view.tilt = (_incline * flip * _incline.inverse()).get_rotation_quaternion()
	_rotate_panel()

func end_inspection() -> void:
	if not inspecting():
		return
	release()
	_frame = _reading_pose.frame
	global_transform = _reading_pose.pose
	view.restore(_reading_pose.view)
	_reading_pose.clear()
	_options.closed = false
	_options.erase("front")
	_options.erase("rear")

func display(textures: Array, new_gap: float, step := 0) -> void:
	var animate := step != 0 and _turn_seconds > 0 and _rects.size() == 2 and textures.size() == 2
	animate = animate and not view.fit_width and is_equal_approx(view.zoom, 1.0) and not inspecting()
	var old_rects := _rects
	var old_mats := []
	if animate:
		for mat in _materials:
			old_mats.append(mat.duplicate())
	gap = new_gap
	_aspects.clear()
	for i in 2:
		var surface := _surfaces[i].material_override as StandardMaterial3D
		surface.albedo_texture = null
		_surfaces[i].visible = false
		_errors[i].visible = false
		if i < textures.size():
			var texture: Texture2D = textures[i]
			surface.albedo_texture = texture
			surface.albedo_color = Color.WHITE if texture else Color("211d28")
			_aspects.append(float(texture.get_width()) / texture.get_height() if texture else 0.7)
	layout()
	if step != 0 and _audible:
		_sound.rustle()
	if animate and _rects.size() == 2:
		for i in 2:
			var scale_change: Vector2 = _rects[i].size / old_rects[i].size
			if scale_change.x < 0.80 or scale_change.x > 1.25 or scale_change.y < 0.80 or scale_change.y > 1.25:
				return
		_turn.start(old_rects, old_mats, _rects, _materials, (step > 0) != _options.rtl,
				_turn_seconds, view.distance * 0.65)

func stop_turn() -> void:
	if _turn.is_turning():
		_turn.finish()

# Clip both rectangles against the same window. Zooming across a seam never
# scales either page differently, and texture coordinates never wrap.
func layout() -> void:
	stop_turn()
	_rects = []
	_materials = []
	var flat: bool = not _options.closed and _options.presentation == "flat"
	if flat or _aspects.is_empty():
		_volume.clear()
	if _aspects.is_empty():
		return
	view.constrain()
	var ratio := _aspects[0]
	var gutter := 0.0
	if _aspects.size() == 2:
		ratio += _aspects[1]
		gutter = gap
	var width := MAX_WIDTH * view.size
	var height := (width - gutter) / ratio
	if not view.fit_width:
		height = minf(view.size, height)
	var window := Vector2(height * ratio + gutter, minf(height, view.size))
	var artwork := Vector2(height * ratio * view.zoom + gutter, height * view.zoom)
	var limit := (Vector2.ONE - window / artwork) * 0.5
	view.pan = view.pan.clamp(-limit, limit)
	var origin := -artwork * (view.pan + Vector2(0.5, 0.5))
	var bounds := Rect2(-window * 0.5, window)
	var seam := 0.0
	for i in _aspects.size():
		var page := Rect2(origin, Vector2(artwork.y * _aspects[i], artwork.y))
		origin.x += page.size.x + gutter
		var cropped := page.intersection(bounds)
		# Both halves use one exact local X coordinate at the spine. Avoid
		# independent center/scale transforms and the resulting rounding gap.
		if i == 0:
			seam = minf(page.end.x, bounds.end.x)
		elif gutter == 0.0 and cropped.has_area() and not _rects.is_empty():
			var end := cropped.end.x
			cropped.position.x = seam
			cropped.size.x = end - seam
		var face := _surfaces[i]
		var surface := face.material_override as StandardMaterial3D
		face.visible = flat and cropped.has_area()
		_errors[i].visible = cropped.has_area() and surface.albedo_texture == null
		if not cropped.has_area():
			continue
		var center := cropped.get_center()
		var right := seam if i == 0 else cropped.end.x
		if flat:
			_flat_rect(face.mesh, cropped.position.x, right, -cropped.position.y, -cropped.end.y)
		_rects.append(Rect2(cropped.position.x, -cropped.end.y, right - cropped.position.x, cropped.size.y))
		_materials.append(surface)
		var fraction := cropped.size / page.size
		var offset := (cropped.position - page.position) / page.size
		surface.uv1_scale = Vector3(fraction.x, fraction.y, 1)
		surface.uv1_offset = Vector3(offset.x, offset.y, 0)
		_errors[i].position = Vector3(center.x, -center.y, 0.002)
		_errors[i].scale = Vector3.ONE * minf(cropped.size.x / 0.52, cropped.size.y / 0.18)

	if not flat:
		_volume.rebuild(_rects, _materials, _options)

static func _flat_rect(mesh: ArrayMesh, x0: float, x1: float, top: float, bottom: float) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(x0, top, 0), Vector3(x1, top, 0),
		Vector3(x1, bottom, 0), Vector3(x0, bottom, 0)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

func place(head: Transform3D, restore_tilt := false) -> void:
	_dragging = false
	_frame = head.basis.orthonormalized()
	if not restore_tilt:
		view.tilt = Quaternion.IDENTITY
	global_position = head.origin - _frame.z * view.distance
	_rotate_panel()

func set_preferred_tilt(degrees: float) -> void:
	# A negative local X rotation brings the bottom edge towards the reader.
	# Keep this global preference out of the saved per-comic grip rotation.
	_incline = Basis(Vector3.RIGHT, -deg_to_rad(clampf(degrees, 0, 45)))
	_rotate_panel()

func _rotate_panel() -> void:
	global_basis = _frame * Basis(view.tilt) * _incline * Basis(Vector3.BACK, view.roll)

func grab(pose: Variant, head: Vector3) -> void:
	if pose is Array:
		_resize(pose[0], pose[1], head)
	else:
		_move(pose, head)

func _blend() -> float:
	return 1.0 if motion_smoothing <= 0.0 else 1.0 - exp(-motion_delta / motion_smoothing)

func slide_to(hand: Vector3, head: Vector3) -> void:
	if not _dragging:
		_hand_origin = hand
		_panel_origin = global_position
		_dragging = true
		return
	var target := _panel_origin + (hand - _hand_origin) * move_gain
	var proposed := global_position.lerp(target, _blend())
	var distance := proposed.distance_to(head)
	if distance >= 0.45 and distance <= 6.0:
		global_position = proposed
		view.distance = distance

func _move(pose: Transform3D, head: Vector3) -> void:
	if not _dragging:
		_hand_origin = pose.origin
		_grab_offset = pose.affine_inverse() * global_transform
		_dragging = true
		return
	var desired := pose * _grab_offset
	desired.origin += (pose.origin - _hand_origin) * (move_gain - 1.0)
	var proposed := global_transform.interpolate_with(desired.orthonormalized(), _blend())
	var distance := proposed.origin.distance_to(head)
	if distance >= 0.45 and distance <= 6.0:
		global_transform = proposed.orthonormalized()
		view.distance = distance
		var rotation := _frame.inverse() * global_basis * Basis(Vector3.BACK, -view.roll)
		view.tilt = (rotation * _incline.inverse()).get_rotation_quaternion()

func _resize(left: Vector3, right: Vector3, head: Vector3) -> void:
	var midpoint := (left + right) * 0.5
	var span := maxf(left.distance_to(right), 0.06)
	if not _dragging:
		_start_span = span
		_start_size = view.size
		_start_offset = global_position - midpoint
		_dragging = true
		return
	var size := clampf(_start_size * span / _start_span, 0.25, 3.0)
	# Scale about the midpoint projected onto the page plane. Scaling depth
	# too would push the comic away as it grows, cancelling much of the zoom.
	var lateral := _start_offset.slide(global_basis.z)
	var proposed := midpoint + _start_offset + lateral * (size / _start_size - 1.0)
	var weight := _blend()
	proposed = global_position.lerp(proposed, weight)
	var distance := proposed.distance_to(head)
	if distance >= 0.45 and distance <= 6.0:
		global_position = proposed
		view.distance = distance
		var adjusted := lerpf(view.size, size, weight)
		if absf(view.size - adjusted) > 0.0001:
			view.size = adjusted
			layout()

func release() -> void:
	_dragging = false

func adjust(action: String, amount: Variant, head: Vector3) -> void:
	match action:
		"pan":
			view.pan += Vector2(amount.x, -amount.y) * 0.42 / view.zoom
		"size":
			view.size *= exp(amount * 0.58)
		"zoom":
			view.zoom *= exp(amount)
		"distance":
			var ray := global_position - head
			view.distance = clampf(ray.length() + amount, 0.45, 6.0)
			global_position = head + ray.normalized() * view.distance
		"rotate":
			view.roll = wrapf(view.roll - amount, -PI, PI)
			_rotate_panel()
	if action in ["rotate", "distance"]:
		return
	layout()
