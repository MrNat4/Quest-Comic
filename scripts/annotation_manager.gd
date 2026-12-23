extends RefCounted
## Both record kinds use an immutable archive page anchor. Additional annotation
## kinds can store region or vector data beside their textual content.
const Store = preload("res://scripts/persistence_manager.gd")
const Reader = preload("res://scripts/comic_reader.gd")

var store: Store
var reader: Reader
var _random := Crypto.new()
var _bookmark_ids := {}

func setup(database: Store, comic: Reader) -> void:
	store = database
	reader = comic
	reindex()

func reindex() -> void:
	_bookmark_ids.clear()
	for entry in store.entries.values():
		if entry.kind == "bookmark":
			_index(entry)

func _index(entry: Dictionary) -> void:
	if not _bookmark_ids.has(entry.comic_id):
		_bookmark_ids[entry.comic_id] = {}
	_bookmark_ids[entry.comic_id][entry.page] = entry.id

func bookmark_at(comic_id: String, page: int) -> String:
	if _bookmark_ids.has(comic_id):
		return _bookmark_ids[comic_id].get(page, "")
	return ""

func restore_previews() -> bool:
	var restored := false
	# Backups carry anchors, not images. Reuse the worker's small PNG when
	# a restored page is next displayed without loading any extra pages.
	for page in reader.pages:
		if not bookmark_at(reader.id, page).is_empty():
			var path := "user://thumbs/%s-%d.png" % [reader.id, page]
			if not FileAccess.file_exists(path):
				restored = not reader.cache.save_thumbnail(page).is_empty() or restored
	return restored

func toggle() -> String:
	if reader.loading or reader.pages.is_empty():
		return "Wait for the page to load."
	var page: int = reader.book.page
	var existing := bookmark_at(reader.id, page)
	if not existing.is_empty():
		return remove(existing)
	return save({"id": "", "page": page, "kind": "bookmark", "title": "", "text": ""})

func save(form: Dictionary) -> String:
	var entry_id: String = form.id
	var entry: Dictionary
	var now := int(Time.get_unix_time_from_system())
	var creating := entry_id.is_empty()
	if creating:
		var page: int = form.page
		if reader.loading or page not in reader.pages or page >= reader.filenames.size():
			return "Wait for the selected page to load."
		if form.kind == "bookmark" and not bookmark_at(reader.id, page).is_empty():
			return "Already bookmarked. Edit it in Bookmarks."
		entry_id = _random.generate_random_bytes(16).hex_encode()
		entry = {
			"id": entry_id, "comic_id": reader.id, "comic_title": reader.book.title,
			"kind": form.kind, "page": page, "filename": reader.filenames[page],
			"created": now
		}
		if form.kind == "bookmark":
			reader.cache.save_thumbnail(page)
			_index(entry)
	elif store.entries.has(entry_id):
		entry = store.entries[entry_id]
	else:
		return "This entry is no longer available."
	entry.title = str(form.title).strip_edges().left(120)
	entry.text = str(form.text).left(4000)
	entry.modified = now
	store.entries[entry_id] = entry
	store.changed("entries")
	var name := "Bookmark" if entry.kind == "bookmark" else "Note"
	return "%s %s · Page %d" % [name, "added" if creating else "saved", entry.page + 1]

func remove(entry_id: String) -> String:
	if not store.entries.has(entry_id):
		return "This entry is no longer available."
	var entry: Dictionary = store.entries[entry_id]
	store.entries.erase(entry_id)
	store.changed("entries")
	if entry.kind == "bookmark":
		reindex()
	if entry.kind == "bookmark" and bookmark_at(entry.comic_id, entry.page).is_empty():
		var path := "user://thumbs/%s-%d.png" % [entry.comic_id, entry.page]
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return "Bookmark removed" if entry.kind == "bookmark" else "Note removed"
