extends RefCounted
## The page buttons follow their physical left/right positions, including RTL.
static func draw(ui) -> void:
	var state: Dictionary = ui.state
	var book: Dictionary = state.books[state.id]
	var active: bool = not state.loading and not state.pages.is_empty()
	var front := int(book.get("front", -1))
	var rear := int(book.get("rear", -1))
	var hidden: Array = book.get("hidden", [])
	var first := "Automatic" if front < 0 else "Page %d" % (front + 1)
	var last := "Unset" if rear < 0 else "Page %d" % (rear + 1)
	ui.line(Rect2(42, 130, 1516, 66), "Front   ·   %s          Rear   ·   %s          Hidden   ·   %d" % [first, last, hidden.size()], 33, ui.MINT)
	for i in state.pages.size():
		var page: int = state.pages[i]
		var y: int = 213 + i * 105
		var side := ("Left  ·  " if i == 0 else "Right  ·  ") if state.pages.size() == 2 else ""
		ui.line(Rect2(42, y, 348, 90), "%sPage %d" % [side, page + 1], 31)
		ui.button(Rect2(394, y, 378, 90), "Clear front" if front == page else "Set front cover",
			"page_option", {"action": "front", "page": page}, front == page, false, active)
		ui.button(Rect2(787, y, 378, 90), "Clear rear" if rear == page else "Set rear cover",
			"page_option", {"action": "rear", "page": page}, rear == page, false, active)
		ui.button(Rect2(1180, y, 378, 90), "Unhide page" if page in hidden else "Hide page",
			"page_option", {"action": "hidden", "page": page}, page in hidden, false, active)
	ui.button(Rect2(42, 446, 751, 90), "Skip pages before front cover", "page_option",
		{"action": "skip_before"}, book.get("skip_before", false), false, active and front >= 0)
	ui.button(Rect2(807, 446, 751, 90), "Skip pages after rear cover", "page_option",
		{"action": "skip_after"}, book.get("skip_after", false), false, active and rear >= 0)
	ui.button(Rect2(42, 557, 751, 90), "Resume skipping" if state.reveal else "Show all pages temporarily",
		"page_option", {"action": "reveal"}, state.reveal, false, active)
	ui.button(Rect2(807, 557, 751, 90), "Restore original pages and covers", "page_option",
		{"action": "restore"}, false, false, active)
	ui.line(Rect2(42, 687, 1516, 69), "Jumping to a hidden page shows all pages until you resume skipping or switch comics.", 29, ui.QUIET)
	ui.line(Rect2(42, 760, 1516, 69), "The front cover supplies the library thumbnail. Cover alone applies to both designated covers.", 29, ui.QUIET)
	ui.line(Rect2(42, 833, 1516, 69), "Restoring pages keeps your offsets, bookmarks and notes. The original files stay untouched.", 29, ui.QUIET)
	ui.button(Rect2(42, 928, 1516, 87), "Jump to original page number", "jump_input", null, false, false, active)
