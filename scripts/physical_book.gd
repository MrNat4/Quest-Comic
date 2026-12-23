extends Node3D
## Local book geometry. The caller owns page selection, textures and the pose.
## Pages run left to right in +X, up is +Y and the front faces the reader (+Z).
## All surfaces share one transform so zero-gap edges use identical coordinates.

const STEPS := 18
const PAPER := Color("dddbd1")
const BOARD := Color("263146")
const BINDING := Color("162338")
const GROOVE := Color("344256")

# One opaque, clockwise triangle batch per material. The unlit vertex colors
# soften the binding without changing any sampled glyphs or creating shadows.
class Batch:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3,
			left: Color, right: Color, lo := 0.0, hi := 1.0) -> void:
		var index := vertices.size()
		vertices.append_array(PackedVector3Array([a, b, c, d]))
		uvs.append_array(PackedVector2Array([Vector2(lo, 1), Vector2(lo, 0), Vector2(hi, 0), Vector2(hi, 1)]))
		colors.append_array(PackedColorArray([left, left, right, right]))
		indices.append_array(PackedInt32Array([index, index + 1, index + 2, index, index + 2, index + 3]))

	func cap(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
		var index := vertices.size()
		vertices.append_array(PackedVector3Array([a, b, c]))
		uvs.resize(index + 3)
		colors.append_array(PackedColorArray([color, color, color]))
		indices.append_array(PackedInt32Array([index, index + 1, index + 2]))

	func submit(mesh: ArrayMesh, material: StandardMaterial3D) -> void:
		if indices.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)

var _body := MeshInstance3D.new()
var _mesh := ArrayMesh.new()
var _base_rects := []
var _base_options := {}
var _paper := _material()
var _outside := [_material(), _material()]
var _inside := [_material(), _material()]

static func _material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.texture_repeat = false
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	return mat

func _init() -> void:
	_body.mesh = _mesh
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_body)

func clear() -> void:
	_mesh.clear_surfaces()
	_base_rects.clear()
	_base_options.clear()
	_body.scale = Vector3.ONE
	for i in 2:
		_inside[i].albedo_texture = null
		_outside[i].albedo_texture = null

# Approximate 0.09 mm per leaf plus covers at a reference height of 25 cm.
# Scale the whole publication together and cap extreme digital collections.
static func thickness(count: int, height: float) -> float:
	return height * minf(0.14, 0.0035 + 0.00036 * ceilf(maxi(1, count) * 0.5))

static func _update_ink(face: StandardMaterial3D, src: StandardMaterial3D) -> void:
	face.albedo_texture = src.albedo_texture
	face.albedo_color = src.albedo_color
	face.uv1_scale = src.uv1_scale
	face.uv1_offset = src.uv1_offset

# Grip resizing with zero gap uniformly scales the paper and covers. Reuse
# the original mesh, including its exact seam, rather than uploading every
# vertex on each tracking sample. Panning within a fixed window only needs UVs.
func _reuse(rects: Array, materials: Array, options: Dictionary) -> bool:
	if _base_rects.is_empty() or _base_rects.size() != rects.size() or options != _base_options:
		return false
	var factor: float = rects[0].size.y / _base_rects[0].size.y
	if factor <= 0.0 or rects.size() != materials.size():
		return false
	for i in rects.size():
		var base: Rect2 = _base_rects[i]
		if not Rect2(base.position * factor, base.size * factor).is_equal_approx(rects[i]):
			return false
	for i in materials.size():
		_update_ink(_inside[i], materials[i])
	_body.scale = Vector3.ONE * factor
	return true

## Call after changes to content, fit or layout. Rigid movement needs no rebuild.
## Rectangles are local min-XY and width/height. Materials carry viewport crops.
## options contains presentation, count, fraction, rtl, curve, fold, closed,
## front and rear. Covers can be omitted, e.g. for an unillustrated rear board.
func rebuild(rects: Array, materials: Array, options: Dictionary) -> void:
	if _reuse(rects, materials, options):
		return
	clear()
	if rects.is_empty():
		return
	var first: Rect2 = rects[0]
	if not first.has_area():
		return
	var height := first.size.y
	var thickness_m := thickness(int(options.get("count", 1)), height)
	var rtl := bool(options.get("rtl", false))
	var solid: bool = options.get("presentation", "physical") == "physical"
	var edges := Batch.new()
	if options.get("closed", false):
		_closed(first, materials, options, edges, thickness_m, rtl)
		edges.submit(_mesh, _paper)
		return
	_base_rects = rects.duplicate()
	_base_options = options.duplicate()
	var spread := rects.size() == 2
	var seam := first.end.x
	var right: Rect2 = rects[1] if spread else first
	if spread and absf(right.position.x - seam) < 0.000001:
		right = Rect2(seam, first.position.y, right.end.x - seam, height)
	var progress := clampf(float(options.get("fraction", 0.0)), 0, 1)
	var left_fraction := 1.0 - progress if rtl else progress
	var weight := smoothstep(0.0035, 0.09, thickness_m / height)
	# Reduce the bend when panning nearly all of one side out of view.
	var bend := minf(height, 1.65 * minf(first.size.x, right.size.x))
	var fold := clampf(float(options.get("fold", 0.5)), 0, 1)
	var curve := clampf(float(options.get("curve", 0.5)), 0, 1)
	var valley := bend * fold * lerpf(0.008, 0.038, weight)
	var bow := bend * curve * lerpf(0.010, 0.040, weight)
	var shade := fold * lerpf(0.05, 0.14, weight)
	var joint := thickness_m * 0.5
	for i in rects.size():
		var area: Rect2 = first if i == 0 else right
		var face: StandardMaterial3D = _inside[i]
		_update_ink(face, materials[i])
		var back: StandardMaterial3D = _outside[i]
		var front_outside := spread and ((i == 0) != rtl)
		_set_cover(back, options.get("front" if front_outside else "rear"))
		var part := left_fraction if i == 0 else 1.0 - left_fraction
		# Reserve a thin board on both sides even at the first and last pages.
		var depth := thickness_m * (0.09 + 0.82 * part) if spread else thickness_m
		var spine_left := i == 1 if spread else not rtl
		_leaf(area, face, back, edges, solid, spine_left, spread, depth,
				joint if spread else depth, valley, bow, shade)
	if solid and spread and right.position.x > seam:
		# The gutter is a recessed binding with no coplanar page underneath.
		var bridge := Rect2(seam, first.position.y, right.position.x - seam, height)
		_flat_face(edges, bridge, -valley - bow, false, GROOVE)
		_flat_face(edges, bridge, -valley - bow - joint, true, BINDING)
		_rims(edges, bridge, seam, right.position.x, -valley - bow, -valley - bow,
				-valley - bow - joint, -valley - bow - joint, BINDING)
	edges.submit(_mesh, _paper)

func _leaf(area: Rect2, face: StandardMaterial3D, back: StandardMaterial3D,
		edges: Batch, solid: bool, spine_left: bool, spread: bool, depth: float,
		joint: float, valley: float, bow: float, shade: float) -> void:
	var top := Batch.new()
	var underside := Batch.new()
	var bottom := area.position.y
	var up := Vector3.UP * area.size.y
	var prev := Vector3.ZERO
	var prev_back := Vector3.ZERO
	var prev_tint := Color.WHITE
	for i in STEPS + 1:
		var u := float(i) / STEPS
		var d := u if spine_left else 1.0 - u
		var x := area.end.x if i == STEPS else area.position.x + u * area.size.x
		var near_spine := 1.0 - smoothstep(0.0, 0.24, d)
		var z := -valley * near_spine - bow * (2.0 * d - 1.0) * (2.0 * d - 1.0)
		var tint := Color.WHITE.darkened(shade * near_spine)
		var p := Vector3(x, bottom, z)
		var local_depth := joint if d == 0.0 else lerpf(depth, joint, near_spine)
		var q := Vector3(x, bottom, z - local_depth)
		if i > 0:
			var u0 := float(i - 1) / STEPS
			top.quad(prev, prev + up, p + up, p, prev_tint, tint, u0, u)
			if solid:
				underside.quad(q, q + up, prev_back + up, prev_back, Color.WHITE, Color.WHITE, 1.0 - u, 1.0 - u0)
				_rims(edges, area, prev.x, x, prev.z, p.z, prev_back.z, q.z, PAPER)
		if solid and (i == 0 or i == STEPS):
			if d > 0.0:
				_edge(edges, p, q, up, i == 0, false)
			elif not spread:
				_edge(edges, p, q, up, i == 0, true)
		prev = p
		prev_back = q
		prev_tint = tint
	top.submit(_mesh, face)
	underside.submit(_mesh, back)

static func _set_cover(mat: StandardMaterial3D, texture: Texture2D) -> void:
	mat.albedo_texture = texture
	mat.albedo_color = Color.WHITE if texture != null else BOARD
	mat.uv1_scale = Vector3.ONE
	mat.uv1_offset = Vector3.ZERO

func _closed(area: Rect2, materials: Array, options: Dictionary, edges: Batch, depth: float, rtl: bool) -> void:
	for side in 2:
		var reverse := side == 1
		var z := -depth if reverse else 0.0
		var mat: StandardMaterial3D = _outside[side]
		var texture: Texture2D = options.get("rear" if reverse else "front")
		_set_cover(mat, texture)
		var ink := area
		if not materials.is_empty():
			mat.uv1_scale = materials[0].uv1_scale
			mat.uv1_offset = materials[0].uv1_offset
		if texture != null:
			# A landscape rear illustration can differ from the front. Center
			# it on its board and tile only the uncovered margins.
			var aspect := float(texture.get_width()) * mat.uv1_scale.x / (texture.get_height() * mat.uv1_scale.y)
			var axis := 0 if area.size.aspect() > aspect else 1
			var fitted := area.size.y * aspect if axis == 0 else area.size.x / aspect
			var pad := (area.size[axis] - fitted) * 0.5
			if pad > 0.000001:
				ink.position[axis] += pad
				ink.size[axis] = fitted
				var margin := area
				margin.size[axis] = pad
				_flat_face(edges, margin, z, reverse, BOARD)
				margin.position[axis] = ink.end[axis]
				_flat_face(edges, margin, z, reverse, BOARD)
		var artwork := Batch.new()
		_flat_face(artwork, ink, z, reverse, Color.WHITE)
		artwork.submit(_mesh, mat)
	_rims(edges, area, area.position.x, area.end.x, 0.0, 0.0, -depth, -depth, PAPER)
	for left in [true, false]:
		var p := Vector3(area.position.x if left else area.end.x, area.position.y, 0)
		_edge(edges, p, p + Vector3.FORWARD * depth, Vector3.UP * area.size.y, left, left != rtl)

static func _flat_face(batch: Batch, area: Rect2, z: float, reverse: bool, color: Color) -> void:
	var a := Vector3(area.end.x if reverse else area.position.x, area.position.y, z)
	var b := Vector3(area.position.x if reverse else area.end.x, area.position.y, z)
	var up := Vector3.UP * area.size.y
	batch.quad(a, a + up, b + up, b, color, color)

static func _rims(batch: Batch, area: Rect2, x0: float, x1: float, z0: float, z1: float,
		b0: float, b1: float, tint: Color) -> void:
	var y := area.position.y
	var top := area.end.y
	batch.quad(Vector3(x0, top, z0), Vector3(x0, top, b0), Vector3(x1, top, b1),
			Vector3(x1, top, z1), tint, tint)
	var shadow := tint.darkened(0.21)
	batch.quad(Vector3(x0, y, b0), Vector3(x0, y, z0), Vector3(x1, y, z1),
			Vector3(x1, y, b1), shadow, shadow)

static func _edge(batch: Batch, front: Vector3, rear: Vector3, up: Vector3, left: bool, spine: bool) -> void:
	# A small rounded spine and a handful of graduated paper bands stand in
	# for all the individual leaves, regardless of the size of the archive.
	var center := (front + rear) * 0.5
	var radius := minf((front.z - rear.z) * 0.32, up.y * 0.017)
	var prev := front
	var previous := BINDING if spine else PAPER.darkened(0.19)
	for i in range(1, 9):
		var t := i / 8.0
		var next := front.lerp(rear, t) if i < 8 else rear
		var tint := PAPER.darkened(0.08 + 0.05 * (i % 2) + 0.08 * t)
		if spine:
			var wave := sin(t * PI) if i < 8 else 0.0
			next.x += (-radius if left else radius) * wave
			tint = BINDING.lerp(GROOVE, wave)
		var a := next if left else prev
		var b := prev if left else next
		batch.quad(a, a + up, b + up, b, tint if left else previous, previous if left else tint)
		if spine:
			batch.cap(center + up, b + up, a + up, GROOVE)
			batch.cap(center, a, b, BINDING)
		prev = next
		previous = tint
