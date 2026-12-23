extends Control
## One pixel-space control holds only the controls visible on the current
## screen. The viewport and its text are refreshed on changes, not every frame.
signal repaint

const PAPER := Color("f0f5fb")
const QUIET := Color("aebed3")
const INK := Color("0b131e")
const PANEL := Color("142232")
const TILE := Color("223548")
const MINT := Color("7befd6")
const DANGER := Color("ffb599")
const FOCUS := Color("43617a")
const THUMB_LIMIT := 20

var _font: Font = ThemeDB.fallback_font
var _targets: Array[Dictionary] = []
var _hot: Array = []
var _pointers: Array = []
var _thumbs := {}
var _queue: Array[String] = []
var _decoder := Thread.new()
var _decoding := ""

func invalidate() -> void:
	queue_redraw()
	repaint.emit()

func begin() -> void:
	_targets.clear()
	_hot.clear()
	_queue.clear()
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_rect(Rect2(0, 0, size.x, 6), MINT)

func tile(rect: Rect2, color: Color, radius: int = 14) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)

func line(rect: Rect2, content: String, pixels: int = 30, color: Color = PAPER, center: bool = false) -> void:
	var label := content.replace("\n", " ").replace("\r", " ").replace("\t", " ")
	if _width(label, pixels) > rect.size.x:
		var low := 0
		var high := label.length()
		while high > low:
			var mid := (low + high + 1) >> 1
			if _width(label.left(mid) + "…", pixels) <= rect.size.x:
				low = mid
			else:
				high = mid - 1
		label = label.left(low) + "…"
	var baseline := rect.position + Vector2(0, (rect.size.y - _font.get_height(pixels)) * 0.5 + _font.get_ascent(pixels))
	var alignment := HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(_font, baseline.round(), label, alignment, rect.size.x, pixels, color)

func _width(content: String, pixels: int) -> float:
	return _font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x

func hover(points: Array) -> void:
	_pointers = points
	var current: Array = []
	for i in _targets.size():
		if _pointed(_targets[i].rect):
			current.append(i)
	if current != _hot:
		invalidate()

func _pointed(rect: Rect2) -> bool:
	for point in _pointers:
		if rect.has_point(point):
			return true
	return false

func target_at(point: Vector2) -> Dictionary:
	for item in _targets:
		if item.rect.has_point(point):
			return item
	return {}

func target(rect: Rect2, action: String, value: Variant = null) -> bool:
	var active := _pointed(rect)
	if active:
		_hot.append(_targets.size())
	_targets.append({"rect": rect, "action": action, "value": value})
	return active

func button(rect: Rect2, label: String, action: String, value: Variant = null, selected: bool = false, danger: bool = false, enabled: bool = true) -> void:
	var active := enabled and target(rect, action, value)
	var fg := DANGER if danger else PAPER
	var bg := TILE
	if not enabled:
		bg = PANEL
		fg = Color("7b91a6")
	elif selected:
		bg = MINT
		fg = INK
	if active:
		bg = Color.WHITE if selected else FOCUS
		tile(rect, MINT)
	tile(rect.grow(-4.0) if active else rect, bg)
	line(rect.grow(-10), label, 30, fg, true)

func thumb(rect: Rect2, key: String, fallback: String = "") -> void:
	tile(rect, INK, 6)
	# Only SHA-256 keys and optional numeric archive indices reach disk.
	if key.is_empty() or not key.is_valid_filename():
		return
	if not _thumbs.has(key):
		if key != _decoding and key not in _queue:
			_queue.append(key)
		return
	var texture: Texture2D = _thumbs[key]
	if texture == null:
		if not fallback.is_empty():
			thumb(rect, fallback)
		return
	var scale_factor := minf(rect.size.x / texture.get_width(), rect.size.y / texture.get_height())
	var extent := texture.get_size() * scale_factor
	draw_texture_rect(texture, Rect2(rect.get_center() - extent * 0.5, extent), false)

func reset_previews() -> void:
	_thumbs.clear()
	_queue.clear()
	_decoding = ""
	invalidate()

func retry_missing_thumbs() -> void:
	for key in _thumbs.keys():
		if _thumbs[key] == null:
			_thumbs.erase(key)

func _process(_delta: float) -> void:
	if _decoder.is_alive():
		return
	if _decoder.is_started():
		var decoded: Image = _decoder.wait_to_finish()
		if _thumbs.size() >= THUMB_LIMIT:
			_thumbs.erase(_thumbs.keys().front())
		if not _decoding.is_empty():
			_thumbs[_decoding] = ImageTexture.create_from_image(decoded) if decoded != null else null
		_decoding = ""
		invalidate()
	if not _queue.is_empty():
		_decoding = _queue.pop_front()
		if _decoder.start(_decode_thumb.bind(_decoding)) != OK:
			_thumbs[_decoding] = null
			_decoding = ""
			invalidate()

static func _decode_thumb(key: String) -> Image:
	var path := "user://thumbs/" + key + ".png"
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 24 or file.get_length() > 1024 * 1024:
		return null
	file.big_endian = true
	file.seek(16)
	var width := file.get_32()
	var height := file.get_32()
	if width < 1 or height < 1 or width > 256 or height > 256:
		return null
	file.seek(0)
	var img := Image.new()
	if img.load_png_from_buffer(file.get_buffer(file.get_length())) != OK:
		return null
	return img

func _exit_tree() -> void:
	if _decoder.is_started():
		_decoder.wait_to_finish()
