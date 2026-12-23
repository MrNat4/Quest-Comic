extends RefCounted
## Only this class deals in positions within the visible sequence. All external
## page numbers, offsets and annotations continue to use archive indices.
var _order: Array = []
var _wide: Array = []
var last_page := 0

static func visible_pages(book: Dictionary) -> Array:
	var first := 0
	var last := int(book.count) - 1
	if book.get("skip_before", false) and book.get("front", -1) >= 0:
		first = book.front
	if book.get("skip_after", false) and book.get("rear", -1) >= 0:
		last = book.rear
	var hidden: Array = book.get("hidden", [])
	var result := range(first, last + 1)
	if hidden.is_empty():
		return result
	var pages := []
	var pos := hidden.bsearch(first)
	for page in result:
		if pos < hidden.size() and hidden[pos] == page:
			pos += 1
		else:
			pages.append(page)
	return pages

func configure(book: Dictionary, reveal: bool) -> void:
	var visible := visible_pages(book)
	last_page = int(book.count) - 1 if visible.is_empty() else visible.back()
	_order = range(book.count) if reveal or visible.is_empty() else visible
	_wide = []
	for page in book.landscapes:
		if contains(page):
			_wide.append(page)

func contains(page: int) -> bool:
	var i := _order.bsearch(page)
	return i < _order.size() and _order[i] == page

func nearest(page: int) -> int:
	return _order[mini(_order.bsearch(page), _order.size() - 1)]

func step(page: int, delta: int) -> int:
	var at := _order.bsearch(page) + delta
	return _order[at] if at >= 0 and at < _order.size() else -1

func pair(book: Dictionary, page: int) -> Array:
	if book.mode == "single":
		return [page]
	# Each breakpoint starts a pairing run. Hidden cuts still divide sections
	# at the next visible page, so restoring them never loses the correction.
	var first := 0
	var stop := _order.size()
	var cuts: Array = book.breaks
	var next := cuts.bsearch(page, false)
	if next > 0:
		first = _order.bsearch(cuts[next - 1])
	if next < cuts.size():
		stop = _order.bsearch(cuts[next])
	if book.cover:
		var front := int(book.get("front", -1))
		for cover in [front if front >= 0 else _order.front(), book.get("rear", -1)]:
			if not contains(cover):
				continue
			if page == cover:
				return [page]
			if page > cover:
				first = maxi(first, _order.bsearch(cover) + 1)
			else:
				stop = mini(stop, _order.bsearch(cover))
	if book.mode == "auto":
		var pos := _wide.bsearch(page)
		if pos < _wide.size():
			if _wide[pos] == page:
				return [page]
			stop = mini(stop, _order.bsearch(_wide[pos]))
		if pos > 0:
			first = maxi(first, _order.bsearch(_wide[pos - 1]) + 1)
	var at := _order.bsearch(page)
	var start := at - (at - first) % 2
	return [_order[start], _order[start + 1]] if start + 1 < stop else [_order[start]]

func align(book: Dictionary, current: int, delta: int) -> int:
	var cuts: Array = book.breaks
	if delta == 0:
		cuts.clear()
		return current
	var at := step(current, delta)
	if at < 0:
		return current
	# Move an existing boundary instead of leaving a trail of singletons
	# when the reader nudges a misaligned pair back and forth.
	cuts.erase(current)
	if at > 0 and not cuts.has(at):
		cuts.insert(cuts.bsearch(at), at)
	return at

func observe(book: Dictionary, indices: Array, textures: Array) -> void:
	for i in indices.size():
		var texture: Texture2D = textures[i]
		if texture != null and texture.get_width() > texture.get_height():
			for wide in [book.landscapes, _wide]:
				var slot: int = wide.bsearch(indices[i])
				if slot == wide.size() or wide[slot] != indices[i]:
					wide.insert(slot, indices[i])
