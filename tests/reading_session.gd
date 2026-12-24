extends SceneTree
## Run with QC_TEST_ROOT and XDG_DATA_HOME set to the same fresh directory.
## The reader writes actual thumbnails, so never run against a personal library.
const Reader = preload("res://scripts/comic_reader.gd")
const Library = preload("res://scripts/library_manager.gd")
const Store = preload("res://scripts/persistence_manager.gd")
const Schema = preload("res://scripts/reader_schema.gd")
const Notes = preload("res://scripts/annotation_manager.gd")
const Task = preload("res://scripts/import_task.gd")
const Previews = preload("res://scripts/preview_cache.gd")
const Menu = preload("res://scripts/ui/menu_canvas.gd")

func _initialize() -> void:
	var folder := OS.get_environment("QC_TEST_ROOT")
	if folder.length() < 5 or not folder.is_absolute_path() or not ProjectSettings.globalize_path("user://").begins_with(folder + "/") or FileAccess.file_exists("user://books.json"):
		printerr("Use a fresh isolated XDG_DATA_HOME and set QC_TEST_ROOT to that directory.")
		quit(2)
		return
	run.call_deferred()

func _wait(reader) -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while reader.loading and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(not reader.loading and not reader.id.is_empty())

func run() -> void:
	DirAccess.make_dir_recursive_absolute("user://books")
	DirAccess.make_dir_recursive_absolute("user://thumbs")
	var path := ProjectSettings.globalize_path("user://sample.cbz")
	var zip := ZIPPacker.new()
	assert(zip.open(path) == OK)
	for i in [10, 5, 4, 8, 1, 7, 6, 9, 2, 3]:
		var img := Image.create(64, 92, false, Image.FORMAT_RGB8)
		img.fill(Color(float(i) / 10.0, 0.4, 0.8))
		zip.start_file("pages/%d.png" % i)
		zip.write_file(img.save_png_to_buffer())
		zip.close_file()
	zip.close()
	var id := FileAccess.get_sha256(path)
	var result := Task.new().validate({"id": id, "path": path, "images": false, "private": false}, -1)
	assert(result.count == 10 and result.cached)
	var db := Store.new()
	root.add_child(db)
	var library := Library.new()
	library.setup(db)
	db.prefs.default_gap = 0.01
	library.register(id, "My volume", 10, result.source)
	var book: Dictionary = db.books[id]
	assert(book.gap == 0.01 and not FileAccess.file_exists(Library.path(id)))
	book.mode = "double"
	book.page = 4
	book.furthest = 5
	book.front = 1
	book.rear = 8
	book.view = {"size": 1.34, "zoom": 1.2}
	var legacy := JSON.parse_string(JSON.stringify({"books": db.books, "entries": {}})) as Dictionary
	assert(Schema.valid("backup", legacy))
	Schema.normalize("backup", legacy)
	assert(legacy.books[id].page == 4 and legacy.books[id].gap == 0.01)
	db.prefs.merge({"opening": "closed", "presentation": "physical", "fold": 75, "curve": 25, "turn_ms": 450})
	db.changed("prefs")
	var reader := Reader.new()
	root.add_child(reader)
	var cam := XRCamera3D.new()
	root.add_child(cam)
	var world := Node3D.new()
	root.add_child(world)
	reader.setup(library, cam, world)
	var notes := Notes.new()
	notes.setup(db, reader)
	var saved := book.duplicate(true)
	reader.open(id)
	await _wait(reader)
	assert(reader.closed and reader.pages.is_empty() and reader._logical == [1, 8])
	assert(reader.filenames[9] == "pages/10.png")
	assert(reader.renderer._options.rear != null and reader.renderer._options.front != null)
	reader.turn(-1)
	assert(reader.renderer.global_basis.z.z < -0.99)
	reader.change_view("size", 0.5)
	reader.commit_view()
	assert(book == saved)
	reader.turn(1)
	await _wait(reader)
	assert(reader.pages == [4, 5] and book.page == 4)
	assert(is_equal_approx(reader.renderer.view.size, 1.34) and is_equal_approx(reader.renderer.view.zoom, 1.2))
	reader.change_view("fit_page")
	assert(notes.toggle().begins_with("Bookmark added"))
	assert(notes.save({"id": "", "kind": "note", "page": 5, "title": "Check", "text": "Page six"}).begins_with("Note added"))
	assert(db.entries.size() == 2)
	reader.turn(1)
	await _wait(reader)
	assert(reader.pages == [6, 7] and reader.renderer._turn.is_turning())
	reader.turn(-1)
	await _wait(reader)
	assert(reader.pages == [4, 5])
	reader.change_layout("offset", 1)
	await _wait(reader)
	assert(reader.pages == [5, 6])
	reader.page_option({"action": "hidden", "page": 5})
	await _wait(reader)
	assert(5 not in reader.pages and book.hidden == [5])
	assert(book.breaks == [5])
	var position := int(book.page)
	reader.navigate("back")
	await _wait(reader)
	reader.commit_view()
	assert(book.page == position and book.furthest == 7 and not book.complete)
	reader.navigate("read")
	await _wait(reader)
	assert(book.page == position and 5 not in reader.pages)
	reader.jump(5)
	await _wait(reader)
	assert(reader.reveal and 5 in reader.pages)
	for entry in db.entries.values():
		assert(reader.filenames[entry.page] == entry.filename)
	reader.navigate("last")
	await _wait(reader)
	assert(book.complete)
	reader.navigate("first")
	await _wait(reader)
	assert(book.page == 0)
	reader.navigate("resume")
	await _wait(reader)
	assert(book.page == 4)
	book.plain_rear = true
	reader.inspect(true)
	await _wait(reader)
	assert(reader.renderer._options.rear == null and reader._logical == [1])
	reader.close()
	book.opening = "first"
	reader.open(id)
	await _wait(reader)
	assert(book.page == 0 and not reader.closed and reader.resume_page == 4)
	reader.navigate("resume")
	await _wait(reader)
	assert(book.page == 4)
	reader.close()
	db.flush()
	var restore := Store.new()
	restore.load_state()
	assert(restore.warning.is_empty() and restore.books[id].page == 4)
	assert(restore.books[id].hidden == [5] and restore.books[id].breaks == [5])
	assert(restore.entries.size() == 2 and restore.prefs.presentation == "physical")
	assert(Previews.trim(0) and FileAccess.get_sha256(path) == id and restore.books.has(id))
	var ui := Menu.new()
	root.add_child(ui)
	var data := {"id": id, "books": library.available, "prefs": db.prefs, "entries": db.entries, "folders": {},
		"links": db.sources, "loading": false, "pages": [4], "busy": false, "history": false, "reveal": false, "closed": true}
	for screen in ["reader", "publication", "settings", "display", "licenses"]:
		ui.open(screen, data)
		await process_frame
		await process_frame
		assert(not ui._targets.is_empty())
	ui._handle("license", "Archive decoder and liblzma")
	await process_frame
	await process_frame
	assert(not ui._licenses._content.is_empty())
	ui._handle("license_move", 1)
	assert(ui._licenses._offsets.size() == 2)
	ui.back()
	ui.free()
	restore.free()
	print("PASS closed opening, covers, turns, annotations, offsets, hidden jump, view, resume, storage, cache and menus")
	quit()
