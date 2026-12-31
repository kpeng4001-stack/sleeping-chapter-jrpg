class_name MorningRoute
extends RefCounted

const STAGES := ["attic", "letter", "breakfast", "delivery", "answer"]
const LEGACY_STAGES := ["compass"]
const ATTIC_CLUES := ["raine_window", "raine_map_poster", "raine_compass"]
const TARGETS := ["raine_window", "town_mailbox", "morning_hilda", "pickle_jar_01", "morning_hilda"]
const FRIEND := "morning_hilda"
const SEAL := "pickle_jar_01"

var _rules: Dictionary
var _id: String


func _init(rules: Dictionary, id: String) -> void:
	_rules = rules
	_id = id


static func valid(raw: Variant, rooms: Dictionary, objects: Dictionary, actors: Dictionary) -> bool:
	if not raw is Dictionary or not raw.get("steps") is Dictionary or not raw.get("asides") is Dictionary:
		return false
	var person: Variant = raw.get("friend")
	if not person is Dictionary or person.get("id") != FRIEND or person.get("actor") != "hilda" or not actors.has("hilda") or objects.has(FRIEND):
		return false
	var basket: Variant = person.get("basket")
	if not basket is Dictionary or not basket.get("path") is String or not basket.path.begins_with("res://assets/"):
		return false
	var offset: Variant = basket.get("offset")
	var size: Variant = basket.get("scale")
	if not offset is Array or offset.size() != 2 or not _pair_valid(offset, "offset", {}):
		return false
	if not (size is int or size is float) or not is_finite(size) or size <= 0 or size > 1:
		return false
	var town: Dictionary = rooms.get(GameConstants.TOWN_ROOM_ID, {})
	for key: String in ["pos", "trigger_size", "trigger_offset", "collider_size", "collider_offset"]:
		var pair: Variant = person.get(key)
		if not pair is Array or pair.size() != 2 or not _pair_valid(pair, key, town):
			return false
	for key: String in ["early", "waiting", "jar", "echo"]:
		if not _lines_valid(raw.get(key)):
			return false
	for key: String in raw.asides:
		if not objects.has(key) or not _lines_valid(raw.asides[key]):
			return false
	for clue: String in ATTIC_CLUES:
		if objects.get(clue, {}).get("room") != GameConstants.DEFAULT_ROOM_ID:
			return false
	for index: int in STAGES.size():
		var entry: Variant = raw.steps.get(STAGES[index])
		if not _step_valid(entry, TARGETS[index]):
			return false
		if entry.target != FRIEND and objects.get(entry.target, {}).get("room") != (GameConstants.DEFAULT_ROOM_ID if index == 0 else GameConstants.TOWN_ROOM_ID):
			return false
	return true


static func _pair_valid(pair: Array, key: String, town: Dictionary) -> bool:
	for axis: int in 2:
		var value: Variant = pair[axis]
		if not (value is int or value is float) or not is_finite(value) or not is_equal_approx(value, floorf(value)):
			return false
		if key == "pos":
			var limit: int = int(town.get("width_tiles" if axis == 0 else "height_tiles", 0)) * int(town.get("tile_size", 0))
			if value < 0 or value >= limit:
				return false
		elif absf(value) > 96 or (key.ends_with("size") and value <= 0):
			return false
	return true


static func _lines_valid(lines: Variant) -> bool:
	if not lines is Array or lines.is_empty():
		return false
	for line: Variant in lines:
		if not line is Dictionary or not line.get("text") is String or line.text.strip_edges().is_empty() or line.has("condition"):
			return false
		if line.has("sketch") and (line.sketch not in ["harbor", "ram", "buns", "home", "roll"] or line.has("paper") == (line.sketch in ["home", "roll"])):
			return false
		if line.has("paper") and (not line.paper is Array or line.paper.size() != 3):
			return false
	return true


static func _step_valid(entry: Variant, target: String) -> bool:
	if not entry is Dictionary or entry.get("target") != target or not _lines_valid(entry.get("lines")):
		return false
	for name: String in ["lesson", "goal", "title", "hint", "heading", "text", "near"]:
		if not entry.get(name) is String or entry[name].strip_edges().is_empty():
			return false
	var choices: Variant = entry.get("choices", [])
	if not choices is Array or choices.size() != (2 if target == FRIEND else 0):
		return false
	for option: Variant in choices:
		if not option is Dictionary or not option.get("label") is String or not _lines_valid(option.get("lines")) or option.has("actions"):
			return false
	return true


func stage() -> String:
	return _id


func step() -> Dictionary:
	return _rules.steps[_id]


func attic_done(counts: Dictionary) -> int:
	var count: int = 0
	for clue: String in ATTIC_CLUES:
		if int(counts.get(clue, 0)) > 0:
			count += 1
	return count


func attic_next(counts: Dictionary) -> String:
	for clue: String in ATTIC_CLUES:
		if int(counts.get(clue, 0)) <= 0:
			return clue
	return ATTIC_CLUES[0]


func attic_hint(counts: Dictionary) -> String:
	return "%s（%d/%d）" % [step().hint, attic_done(counts), ATTIC_CLUES.size()]


func attic_goal(counts: Dictionary) -> String:
	return "%s（%d/%d）" % [step().goal, attic_done(counts), ATTIC_CLUES.size()]


func here(room: String) -> bool:
	return room == (GameConstants.DEFAULT_ROOM_ID if _id == "attic" else GameConstants.TOWN_ROOM_ID)


func accepts(target: String, room: String) -> bool:
	if _id == "attic":
		return here(room) and target in ATTIC_CLUES
	return here(room) and (target == step().target or (_id == "delivery" and target == "npc_uncle_ba"))


func next_stage() -> String:
	var index: int = STAGES.find(_id) + 1
	return STAGES[index] if index < STAGES.size() else ""


func prompt(target: String, room: String) -> Dictionary:
	if _id == "attic":
		return {}
	if accepts(target, room):
		var beat: Dictionary = step()
		return {"id": target, "morning": _id, "chapter": beat.title, "stage_index": 0, "total_stages": 1,
			"entry": {"lines": beat.lines.duplicate(true), "choices": beat.get("choices", []).duplicate(true)}}
	if room != GameConstants.TOWN_ROOM_ID:
		return {}
	var aside: Array = []
	if target == FRIEND:
		aside = _rules.waiting if _id == "delivery" else _rules.early
	elif target == SEAL:
		aside = _rules.echo if _id == "answer" else _rules.jar
	if aside.is_empty():
		return {}
	return {"id": target, "morning": "", "stage_index": 0, "total_stages": 1, "entry": {"lines": aside.duplicate(true)}}


func alone(id: String, entry: Dictionary) -> Dictionary:
	if not _rules.asides.has(id):
		return entry
	for line: Dictionary in entry.get("lines", []):
		if line.get("portrait") == _rules.friend.actor:
			var result: Dictionary = entry.duplicate(true)
			result.lines = _rules.asides[id].duplicate(true)
			return result
	return entry


func lesson(room: Dictionary, counts: Dictionary = {}) -> Dictionary:
	var beat: Dictionary = step()
	var focus_target: String = attic_next(counts) if _id == "attic" else String(beat.target)
	var pos: Array = _rules.friend.pos
	if focus_target != FRIEND:
		for obj: Dictionary in room.interactables:
			if obj.id == focus_target:
				pos = obj.pos
				break
	var heading: String = "%s（%d/%d）" % [beat.heading, attic_done(counts), ATTIC_CLUES.size()] if _id == "attic" else String(beat.heading)
	var tip: Dictionary = {"target": focus_target, "heading": heading, "text": beat.text, "near": beat.near}
	if _id == "attic":
		tip["quiet"] = true
	return {"id": beat.lesson, "tip": tip, "position": Vector2(pos[0], pos[1])}
