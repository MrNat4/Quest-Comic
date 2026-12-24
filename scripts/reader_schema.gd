extends RefCounted
## All disk data, including backups from outside the app, crosses this boundary.
const Display = preload("res://scripts/display_settings.gd")
const Notice = preload("res://scripts/notifications.gd")
const MODES := ["single", "double", "auto"]
const DEFAULTS := {
	"sort": "opened", "default_mode": "single", "default_rtl": false,
	"default_cover": false, "default_gap": 0.0, "cache_mib": 64
}

static func book(id: String, title: String, count: int, prefs: Dictionary) -> Dictionary:
	return {
		"id": id, "title": title.left(512), "count": count, "imported": 0,
		"opened": 0, "page": 0, "furthest": 0, "complete": false,
		"mode": prefs.default_mode, "rtl": prefs.default_rtl,
		"cover": prefs.default_cover, "gap": prefs.default_gap,
		"breaks": [], "landscapes": [], "view": {},
		"front": -1, "rear": -1, "hidden": [], "skip_before": false, "skip_after": false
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
	if record.get("opening", "inherit") not in ["inherit", "first", "resume", "closed"] or not record.get("plain_rear", false) is bool:
		return false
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
	for key in ["front", "rear"]:
		if not _integer(record.get(key, -1), -1, int(record.count) - 1):
			return false
	for key in ["skip_before", "skip_after"]:
		if not record.get(key, false) is bool:
			return false
	for k in ["breaks", "landscapes", "hidden"]:
		if k == "hidden" and not record.has(k):
			continue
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
			if data.get("presentation", "flat") not in ["flat", "curved", "physical"]:
				return false
			if data.get("opening", "resume") not in ["first", "resume", "closed"]:
				return false
			for key in ["curve", "fold"]:
				if not _integer(data.get(key, 50), 0, 100):
					return false
			if not _integer(data.get("turn_ms", 0), 0, 1200) or not data.get("paper_sound", false) is bool:
				return false
			return (
				Display.valid(data) and Notice.valid(data) and _integer(data.get("cache_mib", 64), 16, 256)
				and int(data.get("cache_mib", 64)) in [16, 32, 64, 128, 256]
				and data.get("sort") in ["title", "opened", "imported", "progress"]
				and data.get("default_mode") in MODES and data.get("default_rtl") is bool
				and data.get("default_cover") is bool and _number(data.get("default_gap"), 0, 0.15)
			)
		"sources":
			for key in data:
				var source: Variant = data[key]
				if not _hex(key, 64) or not source is Dictionary:
					return false
				if not _fields(source, ["path"], 16384) or not source.get("images") is bool:
					return false
				if not source.path.is_empty() and not (source.path.begins_with("/") or source.path.begins_with("content://")):
					return false
			return true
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
	elif section == "prefs":
		data.merge(DEFAULTS)
		data.cache_mib = int(data.cache_mib)
	elif section == "books":
		for item in data.values():
			for k in ["page", "count", "opened", "imported", "furthest"]:
				item[k] = int(item[k])
			for k in ["front", "rear"]:
				item[k] = int(item.get(k, -1))
			item.merge({"hidden": [], "skip_before": false, "skip_after": false})
			for k in ["breaks", "landscapes", "hidden"]:
				for i in item[k].size():
					item[k][i] = int(item[k][i])
	elif section == "entries":
		for entry in data.values():
			for k in ["page", "created", "modified"]:
				entry[k] = int(entry[k])
