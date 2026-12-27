class_name RoomAssets
extends RefCounted

const MAX_EXITS := 4
const REPLAN_DISTANCE := 192.0

var _plans: Dictionary = {}
var _anchor: Vector2
var _branch: String
var _schedule: TownSchedule


func discard() -> void:
	_branch = ""
	if _schedule != null:
		DataManager.prepare_visuals(PackedStringArray())


func advance(feet: Vector2) -> void:
	if not _branch.is_empty() and _anchor.distance_squared_to(feet) > REPLAN_DISTANCE * REPLAN_DISTANCE:
		approach(_branch, feet)


func approach(room: String, feet: Vector2) -> void:
	if _schedule != DataManager.town:
		_schedule = DataManager.town
		_plans.clear()
		_branch = ""
	if not DataManager.rooms.has(room):
		return
	var doors: Array = DataManager.rooms[room].portals
	_branch = room if doors.size() > MAX_EXITS else ""
	_anchor = feet
	var next: Array[String] = []
	if not _branch.is_empty():
		doors = doors.duplicate()
		doors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _cost(a) < _cost(b))
	for door: Dictionary in doors:
		if door.target_room not in next:
			next.append(door.target_room)
		if next.size() == MAX_EXITS:
			break
	if next.size() == 1:
		var near: Array = DataManager.rooms[next[0]].portals
		if near.size() <= MAX_EXITS:
			for exit: Dictionary in near:
				if exit.target_room != room and exit.target_room not in next:
					next.append(exit.target_room)
				if next.size() == MAX_EXITS:
					break
	var paths: Dictionary = {}
	for id: String in next:
		if not _plans.has(id):
			_plans[id] = _paths(DataManager.rooms[id])
		paths.merge(_plans[id])
	DataManager.prepare_visuals(PackedStringArray(paths.keys()))


func _cost(door: Dictionary) -> float:
	var target: Dictionary = DataManager.rooms[door.target_room]
	return _anchor.distance_squared_to(MapGeometry.vector(door.pos)) if target.get("encounters", []).is_empty() else -1.0


func _paths(room: Dictionary) -> Dictionary:
	var paths: Dictionary = {}
	paths[room.get("tileset", "")] = true
	paths[room.get("backdrop_path", "")] = true
	for spawn: Dictionary in room.get("encounters", []):
		var pack: Dictionary = DataManager.encounters[spawn.id]
		for enemy: String in pack.enemies:
			var art: Dictionary = DataManager.enemies[enemy]
			paths[art.sprite_path] = true
			paths[art.get("field_walk", {}).get("sheet", "")] = true
	for group: Array in [room.get("npcs", []), DataManager.town.visitors(room.id)]:
		for resident: Dictionary in group:
			paths[DataManager.npcs[resident.npc_id].sprite_frames] = true
	for item: Dictionary in room.get("interactables", []):
		if not item.get("hotspot_only", false):
			var prop: Dictionary = DataManager.interactables[item.id]
			paths[item.get("sprite_path", prop.get("sprite_path", ""))] = true
			paths[prop.get("sprite_variant", {}).get("path", "")] = true
	for group: Array in [room.get("decorations", []), room.portals]:
		for entry: Dictionary in group:
			paths[entry.get("sprite_path", "")] = true
	paths.erase("")
	return paths
