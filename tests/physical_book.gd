extends SceneTree
## godot --headless --xr-mode off --script res://tests/physical_book.gd
const Book = preload("res://scripts/physical_book.gd")

static func _cover(w: int, h: int) -> ImageTexture:
	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return ImageTexture.create_from_image(image)

# Clockwise when viewed from outside. Check both face orientation and UV
# direction so text is upright when the reader turns the whole object over.
static func _face(mesh: ArrayMesh, index: int, front: bool) -> bool:
	var data := mesh.surface_get_arrays(index)
	var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var normal := (v[1] - v[0]).cross(v[2] - v[0])
	return (normal.z < 0) == front and (v[2].x > v[0].x) == front and uv[2].x > uv[0].x and uv[0].y > uv[1].y

static func _triangles(mesh: ArrayMesh) -> int:
	var count := 0
	for index in mesh.get_surface_count():
		var data := mesh.surface_get_arrays(index)
		var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var a := v[indices[i]]
			var b := v[indices[i + 1]]
			var c := v[indices[i + 2]]
			if not a.is_finite() or (b - a).cross(c - a).is_zero_approx():
				return -1
			count += 1
	return count

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var book := Book.new()
	root.add_child(book)
	var mesh: ArrayMesh = book.get_child(0).mesh
	var a := StandardMaterial3D.new()
	var b := StandardMaterial3D.new()
	var cover := _cover(56, 80)
	var rear := _cover(128, 80)
	a.albedo_texture = cover
	b.albedo_texture = rear
	a.uv1_offset = Vector3(0.03, 0.05, 0)
	a.uv1_scale = Vector3(0.7, 0.9, 1)
	var left := Rect2(-0.7, -0.5, 0.7, 1)
	var right := Rect2(0, -0.5, 0.64, 1)
	var settings := {"front": cover, "rear": rear, "count": 240, "fraction": 0.1, "closed": true}
	book.rebuild([left], [], settings)
	assert(mesh.get_surface_count() == 3)
	assert(_face(mesh, 0, true) and _face(mesh, 1, false))
	assert(mesh.surface_get_material(0).albedo_texture == cover)
	assert(mesh.surface_get_material(1).albedo_texture == rear)
	var depth := Book.thickness(240, 1)
	assert(is_equal_approx(mesh.get_aabb().size.z, depth))
	assert(mesh.get_aabb().position.x < left.position.x)
	assert(_triangles(mesh) > 0)
	settings.rtl = true
	settings.rear = null
	book.rebuild([left], [], settings)
	assert(mesh.surface_get_material(1).albedo_texture == null)
	assert(mesh.get_aabb().end.x > left.end.x)
	assert(_triangles(mesh) > 0)
	settings.merge({"closed": false, "rtl": false, "rear": rear}, true)
	book.rebuild([left, right], [a, b], settings)
	assert(mesh.get_surface_count() == 5)
	assert(_face(mesh, 0, true) and _face(mesh, 1, false))
	assert(_face(mesh, 2, true) and _face(mesh, 3, false))
	assert(mesh.surface_get_material(0).uv1_scale == a.uv1_scale)
	assert(mesh.surface_get_material(0).uv1_offset == a.uv1_offset)
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var backs: PackedVector3Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	var opposite: PackedVector3Array = mesh.surface_get_arrays(2)[Mesh.ARRAY_VERTEX]
	assert(vertices[-1] == opposite[0] and vertices[-2] == opposite[1])
	assert(vertices[-1].z < vertices[0].z)
	var start := vertices[0].z - backs[3].z
	var triangles := _triangles(mesh)
	assert(triangles > 0 and triangles < 500)
	var large_left := Rect2(left.position * 2, left.size * 2)
	var large_right := Rect2(right.position * 2, right.size * 2)
	a.uv1_offset = Vector3(0.07, 0.04, 0)
	a.albedo_texture = _cover(28, 40)
	book.rebuild([large_left, large_right], [a, b], settings)
	assert(book.get_child(0).scale == Vector3.ONE * 2)
	assert(mesh.surface_get_material(0).uv1_offset == a.uv1_offset)
	assert(mesh.surface_get_material(0).albedo_texture == a.albedo_texture)
	settings.fraction = 0.9
	book.rebuild([left, right], [a, b], settings)
	backs = mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	assert(book.get_child(0).scale == Vector3.ONE)
	var finish := vertices[0].z - backs[3].z
	assert(start < finish and is_equal_approx(start + finish, depth))
	settings.rtl = true
	book.rebuild([left, right], [a, b], settings)
	backs = mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	assert(is_equal_approx(vertices[0].z - backs[3].z, start))
	settings.count = 32
	book.rebuild([left, right], [a, b], settings)
	assert(Book.thickness(32, 1) < depth)
	assert(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][-1].z > vertices[-1].z)
	settings.count = 20000
	book.rebuild([left, right], [a, b], settings)
	assert(_triangles(mesh) == triangles)
	right.position.x = 0.01
	book.rebuild([left, right], [a, b], settings)
	assert(_triangles(mesh) == triangles + 8)
	book.rebuild([left], [a], settings)
	assert(mesh.get_surface_count() == 3 and _triangles(mesh) > 0)
	settings.merge({"presentation": "curved", "curve": 0, "fold": 0}, true)
	book.rebuild([left, right], [a, b], settings)
	assert(mesh.get_surface_count() == 2 and is_zero_approx(mesh.get_aabb().size.z))
	book.clear()
	assert(mesh.get_surface_count() == 0)
	book.free()
	print("PASS physical book. %d triangles for a spread, independent of publication length." % triangles)
	quit()
