extends RefCounted

const Schema = preload("res://scripts/reader_schema.gd")
const Store = preload("res://scripts/persistence_manager.gd")

var store: Store
var available := {}

func setup(database: Store) -> void:
	store = database
	refresh()

static func path(id: String) -> String:
	return "user://books/" + id + ".cbz"

static func manifest(id: String) -> String:
	return "user://books/" + id + ".images.json"

func source_path(id: String) -> String:
	if FileAccess.file_exists(path(id)):
		return path(id)
	var link: Dictionary = store.sources.get(id, {})
	if link.get("path", "").is_empty():
		return ""
	return manifest(id) if link.images else link.path

func refresh() -> void:
	available.clear()
	for id in store.books:
		if store.sources.has(id) or FileAccess.file_exists(path(id)):
			available[id] = store.books[id]

func register(id: String, title: String, count: int, source := {}) -> void:
	if not source.is_empty():
		# If an archive is replaced in place, its old anchors still belong to
		# the original digest. Do not silently open the new book under that ID.
		for key in store.sources:
			if key != id and store.sources[key].path == source.path:
				store.sources[key].path = ""
		store.sources[id] = source
		store.changed("sources")
	if not store.books.has(id):
		store.books[id] = Schema.book(id, title, count, store.prefs)
	var book: Dictionary = store.books[id]
	if not available.has(id):
		book.imported = int(Time.get_unix_time_from_system())
	available[id] = book
	resize(book, count)
	store.changed("books")

static func resize(book: Dictionary, count: int) -> void:
	if book.count != count:
		book.count = count
		book.page = mini(book.page, count - 1)
		book.furthest = mini(book.furthest, count - 1)
		book.complete = book.furthest == count - 1
		for key in ["front", "rear"]:
			if book.get(key, -1) >= count:
				book[key] = -1
		for key in ["breaks", "landscapes", "hidden"]:
			book[key] = book[key].filter(func(i): return i < count)

func remove(id: String) -> bool:
	if not available.has(id):
		return false
	var archive := path(id)
	if FileAccess.file_exists(archive) and DirAccess.remove_absolute(ProjectSettings.globalize_path(archive)) != OK:
		return false
	if store.sources.erase(id):
		store.changed("sources")
	if FileAccess.file_exists(manifest(id)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(manifest(id)))
	available.erase(id)
	# The record survives removal. The content digest will find it on reimport.
	return true

func merge(data: Dictionary) -> void:
	for id in data.books:
		var restored: Dictionary = data.books[id]
		if available.has(id):
			var local: Dictionary = available[id]
			resize(restored, local.count)
			restored.imported = local.imported
		store.books[id] = restored
	for key in data.entries:
		var item: Dictionary = data.entries[key]
		if not store.entries.has(key) or item.modified >= store.entries[key].modified:
			store.entries[key] = item
	refresh()
	store.changed("books")
	store.changed("entries")
