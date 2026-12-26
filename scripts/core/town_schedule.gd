class_name TownSchedule
extends RefCounted

var start_minute: int
var rate: float
var indoor_tint: float
var night_light_gain: float
var wake_times: Array[int] = []
var _sky: Array
var _indoors: Array
var _plans: Dictionary
var _placements: Dictionary = {}
var _visitors: Dictionary = {}
var _counters: Dictionary = {}
var _families: Dictionary = {}
var _address: Dictionary = {}
var _by_room: Dictionary = {}


func _init(config: Dictionary, rooms: Dictionary, shops: Dictionary) -> void:
	start_minute = int(config.start_minute)
	rate = float(config.minutes_per_second)
	indoor_tint = float(config.indoor_tint)
	night_light_gain = float(config.night_light_gain)
	wake_times.assign(config.wake_times)
	_sky = config.sky
	_indoors = config.indoors
	_plans = config.residents
	_families = config.households
	for door: String in _families:
		var family: Dictionary = _families[door]
		for id: String in family.members:
			_address[id] = door
		if family.has("room"):
			_by_room[family.room] = door
	for rid: String in rooms:
		for npc: Dictionary in rooms[rid].get("npcs", []):
			var id: String = npc.npc_id
			if not _plans.has(id):
				continue
			_placements[id] = npc.duplicate(true)
			if shops.has(id) and rid != GameConstants.TOWN_ROOM_ID:
				_counters[rid] = id
			for shift: Dictionary in _plans[id].periods:
				if shift.room == rid:
					continue
				if not _visitors.has(shift.room):
					_visitors[shift.room] = []
				if not _visitors[shift.room].has(id):
					_visitors[shift.room].append(id)


func visitors(room: String) -> Array[Dictionary]:
	var extra: Array[Dictionary] = []
	for id: String in _visitors.get(room, []):
		extra.append(_placements[id].duplicate(true))
	return extra


func residents() -> Array:
	return _placements.keys()


func placement(id: String) -> Dictionary:
	return _placements[id].duplicate(true)


func applies(room: String) -> bool:
	return room == GameConstants.TOWN_ROOM_ID or room in _indoors


func keeper(room: String) -> String:
	return _counters.get(room, "")


func speed(id: String) -> float:
	return float(_plans.get(id, {}).get("speed", 0))


func periods(id: String) -> Array:
	return _plans[id].periods.duplicate(true)


func period(id: String, minute: int) -> Dictionary:
	for shift: Dictionary in _plans.get(id, {}).get("periods", []):
		if minute >= shift.start and minute < shift.end:
			return shift.duplicate(true)
	return {}


func hours(id: String) -> String:
	if not _plans.has(id):
		return ""
	var shifts: Array = []
	for shift: Dictionary in _plans[id].periods:
		if not shift.get("home", false):
			shifts.append(shift)
	if shifts.is_empty():
		return ""
	if shifts.front().start == 0 and shifts.back().end == GameConstants.DAY_MINUTES:
		return "全天"
	return "%s–%s" % [clock(int(shifts.front().start)), clock(int(shifts.back().end))]


func households() -> Dictionary:
	return _families.duplicate(true)


func address(id: String) -> String:
	return _address.get(id, "")


func visit(door_or_room: String, minute: int) -> Dictionary:
	var door: String = _by_room.get(door_or_room, door_or_room)
	var family: Dictionary = _families.get(door, {})
	if not family.has("room"):
		return {}
	var hosts: Array[String] = []
	var wait_minutes: int = GameConstants.DAY_MINUTES
	for id: String in family.members:
		for shift: Dictionary in _plans[id].periods:
			if shift.room != family.room:
				continue
			if shift.start <= minute and minute < shift.end:
				hosts.append(id)
			wait_minutes = mini(wait_minutes, posmod(int(shift.start) - minute, GameConstants.DAY_MINUTES))
	var next_time: int = minute + wait_minutes
	return {"hosts": hosts, "next": next_time % GameConstants.DAY_MINUTES, "tomorrow": next_time >= GameConstants.DAY_MINUTES}


static func clock(minute: int) -> String:
	return "%02d:%02d" % [minute / 60, minute % 60]


func sky(minute: int) -> Dictionary:
	for i: int in range(_sky.size() - 1, -1, -1):
		var a: Dictionary = _sky[i]
		if minute < a.at:
			continue
		var b: Dictionary = _sky[(i + 1) % _sky.size()]
		var end: float = b.at if i + 1 < _sky.size() else GameConstants.DAY_MINUTES
		var progress: float = inverse_lerp(a.at, end, minute)
		return {"label": a.label, "color": Color(a.tint).lerp(Color(b.tint), progress)}
	return {}
