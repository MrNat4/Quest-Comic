extends SceneTree
## godot --headless --xr-mode off --script res://tests/book_turn.gd
const Turn = preload("res://scripts/book_turn.gd")

static func _page() -> StandardMaterial3D:
	var page := StandardMaterial3D.new()
	page.albedo_texture = ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGB8))
	return page

# Evaluate the winding and UVs with the actual position stream at each end.
static func _upright(leaf: Turn, side: int) -> bool:
	var data := leaf._mesh.surface_get_arrays(side)
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var a := leaf._points[indices[0]]
	var b := leaf._points[indices[1]]
	var c := leaf._points[indices[2]]
	var left_to_right := (leaf._points[2].x - leaf._points[0].x) * (uv[2].x - uv[0].x)
	return (b - a).cross(c - a).z < 0 and left_to_right > 0 and uv[0].y > uv[1].y

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var leaf := Turn.new()
	root.add_child(leaf)
	var old := [Rect2(-0.72, -0.5, 0.72, 1), Rect2(0, -0.5, 0.72, 1)]
	var next := [Rect2(-0.7, -0.5, 0.68, 1), Rect2(-0.01, -0.5, 0.71, 1)]
	var pages := [_page(), _page()]
	var after := [_page(), _page()]
	for from_right in [false, true]:
		var moving := 1 if from_right else 0
		var landing := 1 - moving
		leaf.start(old, pages, next, after, from_right, 0.4, 0.27)
		assert(leaf.is_turning() and leaf._mesh.get_surface_count() == 2)
		assert(leaf._mesh.surface_get_material(0) == pages[moving])
		assert(leaf._mesh.surface_get_material(1) == after[landing])
		assert(leaf._stationary.material_override == pages[landing])
		assert(_upright(leaf, 0) and not _upright(leaf, 1))
		leaf._process(0.2)
		assert(leaf._points[-1].z > 0.2)
		for point in leaf._points:
			assert(point.z > leaf._stationary.position.z and point.z <= 0.2731)
		leaf._shape(1.0)
		assert(_upright(leaf, 1) and not _upright(leaf, 0))
		var x: float = next[landing].position.x if from_right else next[landing].end.x
		assert(is_equal_approx(leaf._points[-1].x, x))
		leaf._process(0.2)
		assert(not leaf.is_turning() and leaf._mesh.get_surface_count() == 0)
		assert(leaf._stationary.material_override == null)
	leaf.start(old, pages, next, after, true, 0.5)
	leaf.finish()
	assert(not leaf.visible and not leaf.is_turning())
	leaf.start(old, pages, next, after, true, 0.0)
	assert(not leaf.is_turning())
	leaf.start(old.slice(0, 1), pages, next, after, true, 0.5)
	assert(not leaf.is_turning())
	pages[0].albedo_texture = null
	leaf.start(old, pages, next, after, true, 0.5)
	assert(not leaf.is_turning())
	leaf.free()
	print("PASS forward/reverse sheet winding and UVs, material order, depth limit, interruption and fallbacks.")
	quit()
