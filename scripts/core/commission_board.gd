class_name CommissionBoard
extends RefCounted

const INSPECT := "inspect"
const HUNT := "hunt"
const CRAFT := "craft"
const DELIVERY := "delivery"
const MENU_ID := "commission_board"
const MENU_NAME := "麦穗镇委托"

var _rules: Dictionary
var _active: Dictionary = {}
var _claimed: Dictionary = {}


func _init(rules: Dictionary) -> void:
	_rules = rules


func _offers(day: int) -> Array[String]:
	var offers: Array[String] = []
	for i: int in _rules.rotations.size():
		var pool: Array = _rules.rotations[i]
		var week: int = floori(float(day) / pool.size())
		offers.append(pool[(day + week * i) % pool.size()])
	for id: String in _rules.chain:
		if not _claimed.has(id):
			offers.append(id)
			break
	return offers


func accept(id: String, day: int) -> bool:
	if id not in _offers(day) or _active.has(id) or _claimed.get(id) == day:
		return false
	_active[id] = 0
	return true


func record(kind: String, target: String) -> void:
	for id: String in _active:
		var job: Dictionary = _rules.jobs[id]
		if job.kind == kind and job.target == target:
			_active[id] = mini(int(job.qty), _active[id] + 1)


func _count(id: String, inventory: Dictionary) -> int:
	var job: Dictionary = _rules.jobs[id]
	if job.kind == DELIVERY:
		return mini(int(job.qty), inventory.get(job.target, 0))
	return _active.get(id, 0)


func claim(id: String, day: int, inventory: Dictionary, take: Callable) -> int:
	if not _active.has(id):
		return 0
	var job: Dictionary = _rules.jobs[id]
	if _count(id, inventory) < job.qty:
		return 0
	if job.kind == DELIVERY and not take.call(job.target, int(job.qty)):
		return 0
	_active.erase(id)
	_claimed[id] = day
	return int(job.gold)


func inspection_job(target: String) -> String:
	for id: String in _active:
		var job: Dictionary = _rules.jobs[id]
		if job.kind == INSPECT and job.target == target and _active[id] < job.qty:
			return id
	return ""


func followups(issuer: String, day: int) -> Array[String]:
	var messages: Array[String] = []
	for id: String in _claimed:
		var job: Dictionary = _rules.jobs[id]
		if _claimed[id] == day and job.issuer == issuer:
			messages.append(job.after)
	return messages


func entries(day: int, inventory: Dictionary, board: bool) -> Dictionary:
	var result: Dictionary = {}
	var ids: Array[String] = []
	if board:
		ids = _offers(day)
	for id: String in _active:
		if id not in ids:
			ids.append(id)
	for id: String in _claimed:
		if id not in ids and (_claimed[id] == day or (not board and id in _rules.chain)):
			ids.append(id)
	for id: String in ids:
		var job: Dictionary = _rules.jobs[id]
		var done: bool = _claimed.get(id) == day or (id in _rules.chain and _claimed.has(id))
		var offered: bool = not done and not _active.has(id)
		var count: int = int(job.qty) if done else _count(id, inventory)
		var ready: bool = not done and not offered and count >= job.qty
		var goal: String = job.goal + (" × %d" % job.qty if job.qty > 1 else "")
		if done:
			goal = ""
		elif job.kind == DELIVERY:
			goal = ("交付" if ready else "备好") + "%s × %d" % [job.goal, job.qty]
		elif ready:
			goal = "" if board else "到告示牌、驿站或乔那里领取报酬"
		result[id] = {
			"title": job.title, "kind": "连续委托" if id in _rules.chain else "日常委托",
			"goal": goal, "note": job.note, "done": done, "offered": offered, "ready": ready,
			"progress": "%d / %d" % [count, job.qty], "reward": "%d G" % job.gold, "reward_icons": ["gold"],
			"issuer": job.issuer, "reply": job.reply if done else "",
			"delivery": job.kind == DELIVERY
		}
	return result


func snapshot(day: int) -> Dictionary:
	var claimed: Dictionary = {}
	for id: String in _claimed:
		if id in _rules.chain or _claimed[id] == day:
			claimed[id] = _claimed[id]
	return {"active": _active.duplicate(), "claimed": claimed}


static func valid(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for key: String in ["active", "claimed"]:
		if not data.get(key) is Dictionary:
			return false
		for id: Variant in data[key]:
			var n: Variant = data[key][id]
			if not id is String or not (n is int or n is float) or not is_finite(n) or n < 0 or floor(n) != n:
				return false
	return true


func restore(data: Variant, day: int) -> void:
	_active.clear()
	_claimed.clear()
	if not valid(data):
		return
	for id: String in _rules.chain:
		if not data.claimed.has(id) or data.claimed[id] > day:
			break
		_claimed[id] = int(data.claimed[id])
	for id: String in data.claimed:
		if id in _rules.jobs and id not in _rules.chain and data.claimed[id] == day:
			_claimed[id] = day
	var offers: Array[String] = _offers(day)
	for id: String in data.active:
		if not _rules.jobs.has(id) or _claimed.has(id) or (id in _rules.chain and id not in offers):
			continue
		if data.active[id] <= _rules.jobs[id].qty:
			_active[id] = int(data.active[id])
