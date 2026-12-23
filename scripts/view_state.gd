extends RefCounted

# Panel dimensions and distance are metres. Pan is a fraction of the artwork.
var size := 1.0
var distance := 1.65
var zoom := 1.0
var pan := Vector2.ZERO
var roll := 0.0
var tilt := Quaternion.IDENTITY
var fit_width := false

func constrain() -> void:
	size = clampf(size, 0.25, 3.0)
	distance = clampf(distance, 0.45, 6.0)
	zoom = clampf(zoom, 1.0, 8.0)
	pan = pan.clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	roll = wrapf(roll, -PI, PI)

func fit(width: bool) -> void:
	fit_width = width
	zoom = 1.0
	pan = Vector2(0, -0.5) if width else Vector2.ZERO

func snapshot() -> Dictionary:
	constrain()
	return {
		"size": size, "distance": distance, "zoom": zoom,
		"x": pan.x, "y": pan.y, "roll": roll, "fit_width": fit_width,
		"qx": tilt.x, "qy": tilt.y, "qz": tilt.z, "qw": tilt.w
	}

func restore(data: Dictionary) -> void:
	size = data.get("size", 1.0)
	distance = data.get("distance", 1.65)
	zoom = data.get("zoom", 1.0)
	pan = Vector2(data.get("x", 0.0), data.get("y", 0.0))
	roll = data.get("roll", 0.0)
	fit_width = data.get("fit_width", false)
	tilt = Quaternion(data.get("qx", 0.0), data.get("qy", 0.0), data.get("qz", 0.0), data.get("qw", 1.0))
	tilt = tilt.normalized() if tilt.length_squared() > 0.01 else Quaternion.IDENTITY
	constrain()
