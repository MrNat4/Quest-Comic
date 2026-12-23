extends RefCounted
## All disk data, including backups from outside the app, crosses this boundary.
const MODES := ["single", "double", "auto"]
const DEFAULTS := {
	"sort": "opened", "default_mode": "single", "default_rtl": false,
	"default_cover": false, "default_gap": 0.01
}

static func book(id: String, title: String, count: int, prefs: Dictionary) -> Dictionary:
	return {
		"id": id, "title": title.left(512), "count": count, "imported": 0,
		"opened": 0, "page": 0, "furthest": 0, "complete": false,
		"mode": prefs.default_mode, "rtl": prefs.default_rtl,
		"cover": prefs.default_cover, "gap": prefs.default_gap,
		"breaks": [], "landscapes": [], "view": {}
	}

static func _hex(value: Variant, length: int) -> bool:
	if not value is String or value.length() != length:
		return false
	for c in value:
		if not "0123456789abcdef".contains(c):
			return false
	return true

static func _number(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= low and value <= high

static func _integer(value: Variant, low: int, high: int) -> bool:
	return _number(value, low, high) and int(value) == value

static func _fields(data: Dictionary, keys: Array, limit: int) -> bool:
	for k in keys:
		if not data.get(k) is String or data[k].length() > limit:
			return false
	return true

static func _valid_book(record: Dictionary) -> bool:
	if not _fields(record, ["title"], 512) or not _integer(record.get("count"), 1, 20000):
		return false
	for k in ["imported", "opened"]:
		if not _integer(record.get(k), 0, 253402300799):
			return false
	for k in ["page", "furthest"]:
		if not _integer(record.get(k), 0, int(record.count) - 1):
			return false
	for k in ["complete", "rtl", "cover"]:
		if not record.get(k) is bool:
			return false
	if record.get("mode") not in MODES or not _number(record.get("gap"), 0.0, 0.15):
		return false
	for k in ["breaks", "landscapes"]:
		if not record.get(k) is Array or record[k].size() > record.count:
			return false
		var previous := -1
		for page in record[k]:
			if not _integer(page, previous + 1, int(record.count) - 1):
				return false
			previous = int(page)
	if not record.get("view") is Dictionary:
		return false
	for key in record.view:
		if key == "fit_width":
			if not record.view[key] is bool:
				return false
		elif not _number(record.view[key], -100.0, 100.0):
			return false
	return true

static func _valid_entry(entry: Dictionary) -> bool:
	return (
		_hex(entry.get("comic_id"), 64) and entry.get("kind") in ["bookmark", "note"]
		and _integer(entry.get("page"), 0, 19999)
		and _integer(entry.get("created"), 0, 253402300799)
		and _integer(entry.get("modified"), 0, 253402300799)
		and _fields(entry, ["title"], 120) and _fields(entry, ["text"], 4000)
		and _fields(entry, ["filename"], 4096) and _fields(entry, ["comic_title"], 512)
	)

static func valid(section: String, data: Variant) -> bool:
	if not data is Dictionary:
		return false
	match section:
		"prefs":
			return (
				data.get("sort") in ["title", "opened", "imported", "progress"]
				and data.get("default_mode") in MODES and data.get("default_rtl") is bool
				and data.get("default_cover") is bool and _number(data.get("default_gap"), 0, 0.15)
			)
		"books", "entries":
			var books := section == "books"
			for key in data:
				var item: Variant = data[key]
				if not _hex(key, 64 if books else 32) or not item is Dictionary:
					return false
				if not item.get("id") is String or item.id != key:
					return false
				if books and not _valid_book(item):
					return false
				if not books and not _valid_entry(item):
					return false
			return true
		"backup":
			return valid("books", data.get("books")) and valid("entries", data.get("entries"))
	return false

static func normalize(section: String, data: Dictionary) -> void:
	# JSON numbers are floats. Restore integer page identities before Array.find,
	# dictionary lookups, formatting, and sorting.
	if section == "backup":
		normalize("books", data.books)
		normalize("entries", data.entries)
	elif section == "books":
		for item in data.values():
			for k in ["page", "count", "opened", "imported", "furthest"]:
				item[k] = int(item[k])
			for k in ["breaks", "landscapes"]:
				for i in item[k].size():
					item[k][i] = int(item[k][i])
	elif section == "entries":
		for entry in data.values():
			for k in ["page", "created", "modified"]:
				entry[k] = int(entry[k])
