extends RefCounted
## Page indicators use the reader's styling. Warnings, loading and action
## confirmations always have a separate, fully visible presentation.

const DEFAULTS := {
	"tilt_deg": 0, "show_page_numbers": true,
	"badge_angle": 26, "badge_size": 100, "badge_alpha": 100,
	"badge_duration": 20, "badge_color": "White", "badge_font": "Regular"
}
# Integer units avoid roundoff at the limits. Duration is in tenths of a second.
const LIMITS := {
	"tilt_deg": [0, 45, 5], "badge_angle": [10, 36, 2],
	"badge_size": [70, 150, 10], "badge_alpha": [30, 100, 10],
	"badge_duration": [5, 50, 5]
}
const COLORS := {
	"White": Color.WHITE, "Mint": Color("76ffd0"),
	"Sky": Color("87d7ff"), "Amber": Color("ffd07e")
}
const FONTS := ["Regular", "Bold", "Italic"]

static func valid(prefs: Dictionary) -> bool:
	for key in LIMITS:
		var number: Variant = prefs.get(key, DEFAULTS[key])
		if not (number is int or number is float) or not is_finite(number):
			return false
		if number < LIMITS[key][0] or number > LIMITS[key][1] or int(number) != number:
			return false
	return (
		prefs.get("show_page_numbers", true) is bool
		and prefs.get("badge_color", DEFAULTS.badge_color) in COLORS
		and prefs.get("badge_font", DEFAULTS.badge_font) in FONTS
	)

static func _style(badge: Label3D, style: String) -> void:
	if badge.get_meta("font_style", "") == style:
		return
	badge.set_meta("font_style", style)
	if style == "Regular":
		badge.font = null
		return
	# Use Godot's bundled fallback, including on headsets without system fonts.
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	if style == "Bold":
		font.variation_embolden = 0.65
	else:
		font.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.2, 1), Vector2.ZERO)
	badge.font = font

static func show_message(badge: Label3D, message: String, prefs: Dictionary, page_number := false) -> float:
	var data := prefs if page_number else DEFAULTS
	var angle := deg_to_rad(data.get("badge_angle", DEFAULTS.badge_angle) if page_number else 18)
	badge.rotation = Vector3(-angle, 0, 0)
	badge.position = badge.basis * Vector3(0, 0, -1.1)
	badge.font_size = roundi(38.0 * data.get("badge_size", DEFAULTS.badge_size) / 100.0)
	_style(badge, data.get("badge_font", DEFAULTS.badge_font))
	badge.modulate = COLORS[data.get("badge_color", DEFAULTS.badge_color)]
	badge.set_meta("opacity", data.get("badge_alpha", DEFAULTS.badge_alpha) / 100.0)
	badge.text = message.left(84)
	fade(badge, 1.0)
	return data.get("badge_duration", DEFAULTS.badge_duration) / 10.0 if page_number else 1.7

static func fade(badge: Label3D, remaining: float) -> void:
	var alpha := clampf(remaining * 3, 0, 1) * float(badge.get_meta("opacity", 1.0))
	badge.modulate.a = alpha
	badge.outline_modulate.a = alpha
