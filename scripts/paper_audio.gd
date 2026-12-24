extends AudioStreamPlayer
## Optional local WAV supplied by the reader. Load only when the preference
## is enabled, never during page decoding or animation.
const MAX_FILE := 512 * 1024
const NAME := "page-turn.wav"

func load_effect(folder: String) -> bool:
	stop()
	stream = null
	if folder.is_empty():
		return false
	var file := FileAccess.open(folder.path_join(NAME), FileAccess.READ)
	if file == null or file.get_length() < 44 or file.get_length() > MAX_FILE:
		return false
	var effect := AudioStreamWAV.load_from_buffer(file.get_buffer(file.get_length()))
	if effect == null or effect.get_length() <= 0 or effect.get_length() > 3:
		return false
	effect.loop_mode = AudioStreamWAV.LOOP_DISABLED
	volume_db = -9.0
	stream = effect
	return true

func rustle() -> void:
	if stream != null:
		play()
