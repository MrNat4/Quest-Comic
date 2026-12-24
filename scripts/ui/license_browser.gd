extends RefCounted
## The files are bundled in the APK. Wrap just the requested screenful so
## opening a long attribution file does not lay out hundreds of pages at once.
const FILES := {
	"Godot Engine": "Godot-LICENSE",
	"Godot components and fonts": "Godot-COPYRIGHT",
	"Archive decoder and liblzma": "Archive",
	"Android components": "Android",
	"OpenXR loader dependencies": "OpenXR-dependencies",
	"Apache License 2.0": "Apache-2.0",
	"LLVM and the C++ runtime": "LLVM"
}
const ROWS := 19
const SIZE := 26
var title := ""
var _content := ""
var _offsets := [0]
var _lines := PackedStringArray()
var _next := 0

func open(name: String) -> void:
	if not FILES.has(name):
		return
	title = name
	_content = FileAccess.get_file_as_string("res://notices/%s.txt" % FILES[name])
	_content = _content.replace("\t", "    ").replace("\r", "")
	_offsets = [0]
	_lines.clear()
	_next = 0

func move(delta: int) -> void:
	if delta > 0 and _next > _offsets.back() and _next < _content.length():
		_offsets.append(_next)
	elif delta < 0 and _offsets.size() > 1:
		_offsets.pop_back()
	else:
		return
	_lines.clear()
	_next = _offsets.back()

func _wrap(ui) -> void:
	for row in ROWS:
		if _next >= _content.length():
			break
		var segment := _content.substr(_next, 125)
		var newline := segment.find("\n")
		var count := segment.length() if newline < 0 else newline
		var shortened := false
		while count > 1 and ui._width(segment.left(count), SIZE) > 1500:
			shortened = true
			count -= 1
		if shortened:
			var space := segment.left(count).rfind(" ")
			if space > 0:
				count = space + 1
		_lines.append(segment.left(count))
		_next += count + (1 if count == newline else 0)

func draw(ui, reading: bool) -> void:
	if not reading:
		var i := 0
		for name in FILES:
			ui.button(Rect2(42, 144 + 119 * i, 1516, 103), name, "license", name)
			i += 1
		return
	if _lines.is_empty():
		_wrap(ui)
	for i in _lines.size():
		ui.line(Rect2(46, 130 + i * 42, 1508, 42), _lines[i], SIZE)
	ui.button(Rect2(42, 948, 340, 84), "Previous", "license_move", -1, false, false, _offsets.size() > 1)
	ui.line(Rect2(398, 948, 804, 84), "Page %d   ·   Thumbstick to scroll" % _offsets.size(), 28, ui.QUIET, true)
	ui.button(Rect2(1218, 948, 340, 84), "Next", "license_move", 1, false, false, _next < _content.length())
