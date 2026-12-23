class_name ComicImageDecoder
extends RefCounted
## CPU decoder adapted from Quest Photo. Each worker owns its decoder and Image.
const MAX_FILE_BYTES := 32 * 1024 * 1024
const MAX_PIXELS := 16 * 1024 * 1024
const MAX_EDGE := 8192
var error_message := ""

func inspect(bytes: PackedByteArray) -> Dictionary:
	var info := {"format": "", "width": 0, "height": 0, "orientation": 1, "animated": false, "error": ""}
	if bytes.size() > MAX_FILE_BYTES:
		info.error = "Page exceeds the 32 MiB file limit. Resize before importing."
	elif bytes.size() >= 24 and bytes.slice(0,8) == PackedByteArray([137,80,78,71,13,10,26,10]):
		info.format = "png"
		if _u32(bytes,8,false) == 13 and bytes.slice(12,16).get_string_from_ascii() == "IHDR":
			info.width = _u32(bytes,16,false)
			info.height = _u32(bytes,20,false)
	elif bytes.size() >= 4 and bytes[0] == 255 and bytes[1] == 216:
		info.format = "jpeg"
		_jpeg(bytes,info)
	elif bytes.size() >= 12 and bytes.slice(0,4).get_string_from_ascii() == "RIFF" and bytes.slice(8,12).get_string_from_ascii() == "WEBP":
		info.format = "webp"
		_webp(bytes,info)
	elif bytes.size() >= 54 and bytes[0] == 66 and bytes[1] == 77:
		info.format = "bmp"
		_bmp(bytes, info)
	if info.animated:
		info.error = "Animated WebP is unsupported."
	elif info.error.is_empty() and (info.width <= 0 or info.height <= 0 or info.width > MAX_EDGE or info.height > MAX_EDGE or info.width * info.height > MAX_PIXELS):
		info.error = "Invalid page or image exceeds 16 Mi pixels or 8192 pixels on one side."
	error_message = info.error
	return info

func inspect_dimensions(bytes: PackedByteArray) -> Vector2i:
	var info := inspect(bytes)
	return Vector2i(info.width,info.height) if info.error.is_empty() else Vector2i.ZERO

func decode_bytes(bytes: PackedByteArray) -> Image:
	var info := inspect(bytes)
	if not info.error.is_empty():
		return null
	var decoded := Image.new()
	var result := ERR_FILE_UNRECOGNIZED
	match info.format:
		"png": result = decoded.load_png_from_buffer(bytes)
		"jpeg": result = decoded.load_jpg_from_buffer(bytes)
		"webp": result = decoded.load_webp_from_buffer(bytes)
		"bmp":
			# Godot 4.6.3's BMP loader requires positive height. Normalize top-down
			# DIB headers on a private byte copy, then restore the raster direction.
			var top_down := bytes.size() >= 54 and _u32(bytes,14,true) >= 40 and _signed32(_u32(bytes,22,true)) < 0
			var bmp_bytes := bytes.duplicate() if top_down else bytes
			if top_down:
				bmp_bytes.encode_s32(22, int(info.height))
			result = decoded.load_bmp_from_buffer(bmp_bytes)
			if top_down and result == OK:
				decoded.flip_y()
	if result != OK:
		error_message = "Image decode failed: " + error_string(result)
		return null
	# Reject inconsistency rather than treating a different decoded raster as safe.
	if decoded.get_width() != info.width or decoded.get_height() != info.height:
		error_message = "Image dimensions disagree with its header."
		return null
	match int(info.orientation):
		2: decoded.flip_x()
		3:
			decoded.flip_x()
			decoded.flip_y()
		4: decoded.flip_y()
		5:
			decoded.rotate_90(CLOCKWISE)
			decoded.flip_x()
		6: decoded.rotate_90(CLOCKWISE)
		7:
			decoded.rotate_90(CLOCKWISE)
			decoded.flip_y()
		8: decoded.rotate_90(COUNTERCLOCKWISE)
	return decoded

func _u16(bytes: PackedByteArray, at: int, little: bool) -> int:
	return int(bytes[at]) | (int(bytes[at+1]) << 8) if little else (int(bytes[at]) << 8) | int(bytes[at+1])

func _u32(bytes: PackedByteArray, at: int, little: bool) -> int:
	return _u16(bytes,at,little) | (_u16(bytes,at+2,little) << 16) if little else (_u16(bytes,at,little) << 16) | _u16(bytes,at+2,little)

func _u24(bytes: PackedByteArray, at: int) -> int:
	return int(bytes[at]) | (int(bytes[at+1]) << 8) | (int(bytes[at+2]) << 16)

func _signed32(value: int) -> int:
	return value - 4294967296 if value >= 2147483648 else value

func _bmp(bytes: PackedByteArray, info: Dictionary) -> void:
	# The native loader allocates file_size - offset. Never pass a wrapped
	# subtraction, an invented file size, or a truncated raster to it.
	var file_size := _u32(bytes, 2, true)
	var offset := _u32(bytes, 10, true)
	var dib := _u32(bytes, 14, true)
	var depth := _u16(bytes, 28, true)
	var compression := _u32(bytes, 30, true)
	if dib < 40 or offset < 14 + dib or file_size > bytes.size() or offset >= file_size:
		return
	if depth not in [1, 2, 4, 8, 16, 24, 32] or compression not in [0, 3]:
		return
	if compression == 3:
		if depth not in [16, 32] or offset < 66:
			return
		if depth == 16:
			var used := 0
			for at in [54, 58, 62]:
				var mask := _u32(bytes, at, true)
				if mask == 0 or mask > 0xffff or (used & mask) != 0:
					return
				used |= mask
	if depth <= 8 and 14 + dib + (4 << depth) > offset:
		return
	var width := _signed32(_u32(bytes, 18, true))
	var height := absi(_signed32(_u32(bytes, 22, true)))
	if width <= 0 or width > MAX_EDGE or height > MAX_EDGE:
		return
	var stride := ((depth * width + 31) >> 5) * 4
	if stride * height <= file_size - offset:
		info.width = width
		info.height = height

func _jpeg(bytes: PackedByteArray, info: Dictionary) -> void:
	var offset := 2
	var segments := 0
	while offset + 3 < bytes.size():
		segments += 1
		if segments > 4096:
			info.error = "Too many JPEG segments."
			return
		if bytes[offset] != 255:
			return
		var marker_start := offset
		while offset < bytes.size() and bytes[offset] == 255:
			offset += 1
			if offset - marker_start > 65536:
				info.error = "Excessive JPEG marker padding."
				return
		if offset >= bytes.size():
			return
		var marker := bytes[offset]
		offset += 1
		if marker == 217 or marker == 218:
			return
		if marker == 1 or (marker >= 208 and marker <= 215):
			continue
		if offset + 2 > bytes.size():
			return
		var length := _u16(bytes,offset,false)
		if length < 2 or offset + length > bytes.size():
			return
		if marker == 225 and length >= 8 and bytes.slice(offset+2,offset+8) == PackedByteArray([69,120,105,102,0,0]):
			info.orientation = _exif_orientation(bytes,offset+2,offset+length)
		if marker in [192,193,194,195,197,198,199,201,202,203,205,206,207] and length >= 8:
			var width := _u16(bytes,offset+5,false)
			var height := _u16(bytes,offset+3,false)
			if info.width != 0 and (info.width != width or info.height != height):
				info.error = "Inconsistent JPEG frame dimensions."
				return
			info.width = width
			info.height = height
		offset += length

func _exif_orientation(bytes: PackedByteArray, start: int, end: int) -> int:
	if end - start < 14 or bytes.slice(start,start+6) != PackedByteArray([69,120,105,102,0,0]):
		return 1
	var tiff := start + 6
	var little := bytes[tiff] == 73 and bytes[tiff+1] == 73
	if not little and not (bytes[tiff] == 77 and bytes[tiff+1] == 77):
		return 1
	if _u16(bytes,tiff+2,little) != 42:
		return 1
	var ifd := tiff + _u32(bytes,tiff+4,little)
	if ifd < tiff+8 or ifd+2 > end:
		return 1
	var count := _u16(bytes,ifd,little)
	if ifd+2+12*count > end:
		return 1
	for index in count:
		var tag := ifd+2+index*12
		if _u16(bytes,tag,little) == 274 and _u16(bytes,tag+2,little) == 3 and _u32(bytes,tag+4,little) == 1:
			var value := _u16(bytes,tag+8,little)
			return value if value >= 1 and value <= 8 else 1
	return 1

func _webp(bytes: PackedByteArray, info: Dictionary) -> void:
	var end := _u32(bytes,4,true) + 8
	if end > bytes.size() or end < 20:
		info.error = "Truncated WebP container."
		return
	var offset := 12
	var canvas := Vector2i.ZERO
	var raster := Vector2i.ZERO
	var chunks := 0
	while offset + 8 <= end:
		chunks += 1
		if chunks > 4096:
			info.error = "Too many WebP chunks."
			return
		var kind := bytes.slice(offset,offset+4).get_string_from_ascii()
		var length := _u32(bytes,offset+4,true)
		var data := offset+8
		if data+length > end:
			info.error = "Truncated WebP chunk."
			return
		if kind in ["ANIM","ANMF"]:
			info.animated = true
		elif kind == "VP8X" and length >= 10:
			info.animated = info.animated or (bytes[data] & 2) != 0
			canvas = Vector2i(_u24(bytes,data+4)+1,_u24(bytes,data+7)+1)
			if canvas.x > MAX_EDGE or canvas.y > MAX_EDGE or canvas.x * canvas.y > MAX_PIXELS:
				info.error = "WebP canvas exceeds the page budget."
				return
		elif kind == "VP8 " and length >= 10 and bytes.slice(data+3,data+6) == PackedByteArray([157,1,42]):
			raster = Vector2i(_u16(bytes,data+6,true) & 16383,_u16(bytes,data+8,true) & 16383)
		elif kind == "VP8L" and length >= 5 and bytes[data] == 47:
			var packed := _u32(bytes,data+1,true)
			raster = Vector2i((packed & 16383)+1,((packed >> 14) & 16383)+1)
		if raster.x * raster.y > MAX_PIXELS or raster.x > MAX_EDGE or raster.y > MAX_EDGE:
			info.error = "WebP raster exceeds the page budget."
			return
		offset = data+length+(length % 2)
	if raster == Vector2i.ZERO or (canvas != Vector2i.ZERO and canvas != raster):
		info.error = "Inconsistent WebP frame dimensions."
		return
	var dimensions := canvas if canvas != Vector2i.ZERO else raster
	info.width = dimensions.x
	info.height = dimensions.y
