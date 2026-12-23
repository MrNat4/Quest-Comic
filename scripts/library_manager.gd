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

func refresh() -> void:
	available.clear()
	for id in store.books:
		if FileAccess.file_exists(path(id)):
			available[id] = store.books[id]

func register(id: String, title: String, count: int) -> void:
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
		for key in ["breaks", "landscapes"]:
			book[key] = book[key].filter(func(i): return i < count)

func remove(id: String) -> bool:
	if not available.has(id):
		return false
	var archive := path(id)
	if FileAccess.file_exists(archive) and DirAccess.remove_absolute(ProjectSettings.globalize_path(archive)) != OK:
		return false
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
