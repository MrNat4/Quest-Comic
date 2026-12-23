extends RefCounted
## Session history stores exact targets, even for the second page of a spread.
var _positions: Array[Dictionary] = []

func remember(id: String, page: int) -> void:
	if id.is_empty():
		return
	var position := {"id": id, "page": page}
	if _positions.is_empty() or _positions.back() != position:
		_positions.append(position)
		if _positions.size() > 64:
			_positions.pop_front()

func has_previous() -> bool:
	return not _positions.is_empty()

func previous(books: Dictionary) -> Dictionary:
	while not _positions.is_empty():
		var position: Dictionary = _positions.pop_back()
		if books.has(position.id):
			return position
	return {}
