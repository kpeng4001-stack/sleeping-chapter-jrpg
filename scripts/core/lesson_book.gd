class_name LessonBook
extends RefCounted

const CHAPTERS := ["基本操作", "地图与探索", "任务与剧情", "战斗基础", "战斗进阶", "角色与成长", "装备与武器", "物品与经济", "图鉴与收藏", "系统与其他"]
const EVENTS := ["start", "map", "town", "road", "battle", "ruin", "signed", "rework", "book", "skit", "codex", "company", "exchange", "smith", "rest", "board", "delivery", "gear", "market", "alchemy", "growth"]

var _catalog: Dictionary
var _seen: Dictionary = {}
var _pages: Dictionary = {}
var _read: Dictionary = {}
var _notified: Dictionary = {}
var _guided: Dictionary = {}
var _trails: Dictionary = {}
var _extra_guides: Array[String] = []
var _last: String = ""


func _init(catalog: Dictionary, steps: Dictionary = {}) -> void:
	for step: Dictionary in steps.values():
		_extra_guides.append(step.lesson)
	_catalog = catalog
	for id: String in _catalog:
		if _catalog[id].has("trail"):
			_trails.get_or_add(_catalog[id].trail.room, []).append(id)


static func valid(id: String, entry: Variant) -> bool:
	if not entry is Dictionary or id.is_empty() or not entry.get("id") is String or entry.id != id or entry.get("chapter") not in CHAPTERS or entry.get("event") not in EVENTS:
		return false
	if not entry.get("title") is String or entry.title.is_empty() or not entry.get("pages") is Array or entry.pages.is_empty():
		return false
	if entry.has("trail") and not _valid_trail(entry.trail):
		return false
	if entry.has("cue"):
		if not entry.cue is Array or entry.cue.size() != 2:
			return false
		for i: int in 2:
			var line: Variant = entry.cue[i]
			if not line is String or line.is_empty() or line != line.strip_edges() or line.length() > (12 if i == 0 else 14):
				return false
			if "\n" in line or "\r" in line or "\t" in line:
				return false
	for page: Variant in entry.pages:
		if not page is Dictionary or not page.get("text") is String or page.text.is_empty() or not page.get("image") is String:
			return false
		if not page.image.begins_with("res://assets/tutorials/") or not page.image.ends_with(".png") or ".." in page.image:
			return false
	return true


static func _valid_trail(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	for key: String in ["room", "target", "heading", "text", "near"]:
		if key == "near" and not raw.has(key):
			continue
		if not raw.get(key) is String or raw[key].strip_edges().is_empty() or "\n" in raw[key]:
			return false
	if raw.heading.length() > 12 or raw.text.length() > 28 or raw.get("near", "").length() > 28:
		return false
	if raw.has("via"):
		if raw.has("near") or not raw.via is Array or raw.via.size() != 2:
			return false
		for axis: Variant in raw.via:
			if not (axis is int or axis is float) or not is_finite(axis) or axis < 0:
				return false
	return true


func available_tip(id: String) -> bool:
	return _catalog.has(id) and _seen.has(_catalog[id].event) and not _guided.has(id) and not _read.has(id)


func trails(room: String) -> Array[String]:
	var ids: Array[String] = []
	for id: String in _trails.get(room, []):
		if available_tip(id):
			ids.append(id)
	return ids


func fold(id: String) -> void:
	if available_tip(id):
		_guided[id] = true
		_notified[id] = true


func discover(event: String) -> void:
	if event not in EVENTS or _seen.has(event):
		return
	_seen[event] = true
	if _seen.has("company") and _seen.has("gear"):
		_seen["exchange"] = true


func entries() -> Array[String]:
	var result: Array[String] = []
	for id: String in _catalog:
		if _seen.has(_catalog[id].event):
			result.append(id)
	return result


func first_notice() -> String:
	var first: String = ""
	for id: String in entries():
		if not _notified.has(id) and not _read.has(id):
			if first.is_empty():
				first = id
			_notified[id] = true
	return first


func visit(id: String, page: int) -> bool:
	if not _catalog.has(id) or not _seen.has(_catalog[id].event) or page < 0 or page >= _catalog[id].pages.size():
		return false
	_last = id
	_pages[id] = page
	_notified[id] = true
	if page == _catalog[id].pages.size() - 1:
		_read[id] = true
	return true


func _ids(values: Dictionary) -> Array:
	var ids: Array = values.keys()
	ids.sort()
	return ids


func snapshot() -> Dictionary:
	return {"events": _ids(_seen), "last": _last, "pages": _pages.duplicate(), "read": _ids(_read), "notified": _ids(_notified), "guided": _ids(_guided)}


func restore(raw: Variant) -> void:
	var guided: Variant = raw.get("guided") if raw is Dictionary else null
	for id: String in _catalog:
		if (_catalog[id].has("trail") or id in _extra_guides or id == "commands") and (not guided is Array or id in guided):
			_guided[id] = true
	if not raw is Dictionary:
		first_notice()
		return
	if raw.get("events") is Array:
		for event: Variant in raw.events:
			if event is String:
				discover(event)
	var pages: Dictionary = raw.pages if raw.get("pages") is Dictionary else {}
	for id: String in _catalog:
		if (raw.get("read") is Array and id in raw.read) or (pages.has(id) and raw.get("last") is String and raw.last == id):
			discover(_catalog[id].event)
	for id: String in entries():
		if raw.get("last") is String and raw.last == id:
			_last = id
		if pages.has(id):
			_pages[id] = clampi(SaveRecord.integer(pages[id]), 0, _catalog[id].pages.size() - 1)
		if raw.get("read") is Array and id in raw.read:
			_read[id] = true
		if raw.get("notified") is Array and id in raw.notified:
			_notified[id] = true
