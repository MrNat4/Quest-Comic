extends Node3D
## A transient leaf over an already loaded two-page spread. No archive reads,
## timers or progress callbacks. Interrupting a turn reveals its destination.
const STEPS := 32
const STILL_Z := 0.001
const SHEET_Z := 0.003
var _stationary := MeshInstance3D.new()
var _moving := MeshInstance3D.new()
var _mesh := ArrayMesh.new()
var _points := PackedVector3Array()
var _start_rect: Rect2
var _old_base: Rect2
var _end_rect: Rect2
var _from_right := true
var _seconds := 0.0
var _elapsed := 0.0
var _max_depth := 0.32

func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_stationary.mesh = quad
	_moving.mesh = _mesh
	for instance in [_stationary, _moving]:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
	_points.resize((STEPS + 1) * 2)
	finish()

func is_turning() -> bool:
	return _seconds > 0.0

func finish() -> void:
	_seconds = 0.0
	set_process(false)
	hide()
	_stationary.material_override = null
	_mesh.clear_surfaces()

## Supply two full visible pages in physical left-to-right order. Materials
## are snapshots of the old and new layout. The next spread remains beneath.
func start(old_rects: Array, old_mats: Array, new_rects: Array, new_mats: Array,
		from_right: bool, seconds: float, max_depth := 0.32) -> void:
	finish()
	if seconds <= 0 or old_rects.size() != 2 or new_rects.size() != 2:
		return
	if old_mats.size() != 2 or new_mats.size() != 2:
		return
	for mat in old_mats + new_mats:
		if not mat is StandardMaterial3D or mat.albedo_texture == null:
			return
	var moving := 1 if from_right else 0
	var landing := 1 - moving
	_start_rect = old_rects[moving]
	_old_base = old_rects[landing]
	_end_rect = new_rects[landing]
	_from_right = from_right
	_seconds = seconds
	_elapsed = 0.0
	_max_depth = maxf(0.01, max_depth)
	_stationary.material_override = old_mats[landing]
	_shape(0.0)
	# Equal vertices but opposite winding and UV direction. Back-face culling
	# exposes just the correct side on every section of the bent leaf.
	_side(old_mats[moving], false)
	_side(new_mats[landing], true)
	var bounds := _start_rect.merge(_end_rect)
	var reach := maxf(_start_rect.size.x, _end_rect.size.x)
	_moving.custom_aabb = AABB(Vector3(bounds.position.x - reach, bounds.position.y, 0),
			Vector3(bounds.size.x + 2.0 * reach, bounds.size.y, _max_depth + SHEET_Z))
	show()
	set_process(true)

func _side(material: StandardMaterial3D, reverse: bool) -> void:
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in STEPS + 1:
		var u := float(i) / STEPS
		# Vertex strips are stored from spine to outer edge on either hand.
		if _from_right == reverse:
			u = 1.0 - u
		uvs.append(Vector2(u, 1))
		uvs.append(Vector2(u, 0))
		if i == STEPS:
			break
		var j := i * 2
		if _from_right != reverse:
			indices.append_array(PackedInt32Array([j, j + 1, j + 3, j, j + 3, j + 2]))
		else:
			indices.append_array(PackedInt32Array([j, j + 3, j + 1, j, j + 2, j + 3]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _points
	data[Mesh.ARRAY_INDEX] = indices
	data[Mesh.ARRAY_TEX_UV] = uvs
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	_mesh.surface_set_material(_mesh.get_surface_count() - 1, material)

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _seconds:
		finish()
		return
	_shape(smoothstep(0.0, 1.0, _elapsed / _seconds))
	# Positions are the only changing stream. Keep the topology and UVs on
	# the GPU throughout the turn. Both surfaces share the same 792 bytes.
	var packed := _points.to_byte_array()
	_mesh.surface_update_vertex_region(0, 0, packed)
	_mesh.surface_update_vertex_region(1, 0, packed)

func _shape(fraction: float) -> void:
	var base_center := _old_base.get_center().lerp(_end_rect.get_center(), fraction)
	var base_size := _old_base.size.lerp(_end_rect.size, fraction)
	_stationary.position = Vector3(base_center.x, base_center.y, STILL_Z)
	_stationary.scale = Vector3(base_size.x, base_size.y, 1)
	var size := _start_rect.size.lerp(_end_rect.size, fraction)
	var from := _start_rect.position.x if _from_right else _start_rect.end.x
	var to := _end_rect.end.x if _from_right else _end_rect.position.x
	var spine := lerpf(from, to, fraction)
	var bottom := lerpf(_start_rect.position.y, _end_rect.position.y, fraction)
	# Integrate a tangent that turns progressively faster toward the free
	# edge. The arc straightens at each endpoint. Constrain its reach toward
	# the camera when the reader has moved a large publication very close.
	var bend := 1.48 * sin(PI * fraction)
	var angle := PI * fraction - bend * 0.5
	var direction := 1.0 if _from_right else -1.0
	var depth := minf(size.x, _max_depth)
	for i in STEPS + 1:
		var u := float(i) / STEPS
		var dx := u * cos(PI * fraction)
		var dz := 0.0
		if bend > 0.00001:
			dx = (sin(angle + u * bend) - sin(angle)) / bend
			dz = (cos(angle) - cos(angle + u * bend)) / bend
		var p := Vector3(spine + direction * size.x * dx, bottom, SHEET_Z + depth * dz)
		_points[i * 2] = p
		_points[i * 2 + 1] = p + Vector3.UP * size.y
