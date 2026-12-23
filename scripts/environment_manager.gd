extends WorldEnvironment

func _ready() -> void:
	var backdrop := Environment.new()
	backdrop.background_mode = Environment.BG_COLOR
	backdrop.background_color = Color.BLACK
	backdrop.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	backdrop.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment = backdrop
