extends RefCounted
## All values are archive indices in logical reading order. Each breakpoint
## begins a new pairing run. The previous run ends with a singleton if needed.

static func pair(book: Dictionary, page: int) -> Array:
	if book.mode == "single":
		return [page]
	var first := 1 if book.cover else 0
	if page < first:
		return [page]
	var stop: int = book.count
	var cuts: Array = book.breaks
	var next := cuts.bsearch(page, false)
	if next > 0:
		first = maxi(first, cuts[next - 1])
	if next < cuts.size():
		stop = mini(stop, cuts[next])
	if book.mode == "auto":
		var wide: Array = book.landscapes
		var pos := wide.bsearch(page)
		if pos < wide.size():
			if wide[pos] == page:
				return [page]
			stop = mini(stop, wide[pos])
		if pos > 0:
			first = maxi(first, wide[pos - 1] + 1)
	var start := page - (page - first) % 2
	return [start, start + 1] if start + 1 < stop else [start]

static func align(book: Dictionary, current: int, delta: int) -> int:
	var cuts: Array = book.breaks
	if delta == 0:
		cuts.clear()
		return current
	var at := clampi(current + delta, 0, book.count - 1)
	if at == current:
		return current
	# Move an existing boundary instead of leaving a trail of singletons
	# when the reader nudges a misaligned pair back and forth.
	cuts.erase(current)
	if at > 0 and not cuts.has(at):
		cuts.insert(cuts.bsearch(at), at)
	return at

static func observe(book: Dictionary, indices: Array, textures: Array) -> void:
	var wide: Array = book.landscapes
	for i in indices.size():
		var texture: Texture2D = textures[i]
		if texture != null and texture.get_width() > texture.get_height():
			var slot := wide.bsearch(indices[i])
			if slot == wide.size() or wide[slot] != indices[i]:
				wide.insert(slot, indices[i])
