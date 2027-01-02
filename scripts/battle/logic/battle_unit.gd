class_name BattleUnit
extends RefCounted

var slot: int
var enemy: bool
var data: Dictionary
var stats: Dictionary
var combat: Dictionary = {}
var hp: int
var sp: int
var bp: int
var shield: int
var broken_until: int = 0
var spent_bp: bool = false
var defending: bool = false
var actions_taken: int = 0
var priority_round: int = 0
var resonance_uses: int = 0
var _resonance_counts: Dictionary = {}
var marked_by: int = -1
var triggers: Dictionary = {}
var feats: Array[String] = []
var follow_up: bool = false
var heat: int = 0
var cover: int = -1
var guards: int = 0
var discoveries: Array[String] = []
var ex_used: bool = false
var route: int = 0
var charged: bool = false
var path: bool = false
var promise: bool = false
var bulwark: bool = false
var barrier: int = 0
var banquet_until: int = 0
var counter: bool = false
var soup_turns: int = 0
var soup: int = 0
var burn_ticks: int = 0
var burn: int = 0
var song_until: int = 0
var asleep: bool = false
var price_tag: String = ""
var claimed: String = ""
var focus: int = -1
var ready: bool = false
var valve_cost: int = 0
var weakened: int = 0
var braced: int = 0
var beats: int = 0
var honey: int = 0
var mask_turns: int = 0
var mask_damage: int = 0
var herbs: Array[String] = []
var bids: Array[String] = []
var parcel: String = ""
var boss_phase: int = 1
var charging_skill: String = ""
var stance_index: int = 0
var stance_name: String = ""
var active_weaknesses: Array = []


func affix(id: String) -> int:
	return int(data.get("affixes", {}).get(id, 0))


func speed() -> int:
	return int(stats.spd) + (5 if song_until else 0) + (affix("haste") if hp * 10 < stats.max_hp * 3 else 0)


func talent(id: String) -> int:
	return int(data.get("bonuses", {}).get(id, 0))


func advanced(level: int) -> bool:
	return not enemy and int(stats.level) >= level


func record(feat: String) -> void:
	if data.has("trial_weapon") and feat not in feats:
		feats.append(feat)


func add_heat(amount: int, turn: int = 1) -> void:
	if data.get("trait") == GameConstants.TRAIT_EMBERS and hp > 0:
		var cap: int = 2 + int(advanced(25)) + affix("furnace")
		if heat < cap and heat + amount >= cap:
			record("full_heat")
			if affix("kiln") and triggers.get("kiln") != turn:
				triggers["kiln"] = turn
				barrier = maxi(barrier, floori(float(stats.max_hp) * 0.12))
		heat = mini(cap, heat + amount)


func awakened() -> bool:
	return discoveries.size() >= 3 or guards >= 2


func bonus(id: String, cycle: int = 0) -> int:
	if triggers.get(id, -1) == cycle:
		return 0
	var value: int = data.get("bonuses", {}).get(id, 0)
	if value > 0:
		triggers[id] = cycle
	return value


func _init(index: int, config: Dictionary, is_enemy: bool, initial_bp: int) -> void:
	slot = index
	enemy = is_enemy
	data = config
	stats = data if enemy else data.stats
	var swift: Dictionary = data.get("passives", {}).get(GameConstants.PASSIVE_SWIFT_START, {})
	if not swift.is_empty():
		stats.spd += int(swift.spd)
		priority_round = 1
	hp = int(stats.max_hp)
	sp = int(stats.get("max_sp", 0))
	if not enemy and data.has("vitals"):
		hp = clampi(int(data.vitals.hp), 1, hp)
		sp = clampi(int(data.vitals.sp), 0, sp)
	bp = 0 if enemy else initial_bp
	if not enemy and data.get("passives", {}).has(GameConstants.PASSIVE_SAND_GALE):
		bp += 1
	shield = int(stats.get("max_shield", 0))
	if enemy:
		active_weaknesses = data.get("weaknesses", []).duplicate()
		var stances: Array = data.get("boss_mechanics", {}).get("stances", [])
		if not stances.is_empty():
			stance_name = String(stances[0].name)
			active_weaknesses = stances[0].weaknesses.duplicate()
	add_heat(talent(GameConstants.TALENT_EMBER))
	if affix("masterwork"):
		if affix("furnace") or affix("refuge"):
			add_heat(1)
		else:
			path = true


func shift_stance() -> String:
	var stances: Array = data.get("boss_mechanics", {}).get("stances", [])
	if stances.size() < 2:
		return ""
	stance_index = (stance_index + 1) % stances.size()
	stance_name = String(stances[stance_index].name)
	active_weaknesses = stances[stance_index].weaknesses.duplicate()
	return stance_name


func available(turn: int) -> bool:
	return hp > 0 and broken_until < turn


func begin_round(turn: int, rules: Dictionary) -> void:
	if hp <= 0:
		return
	if enemy:
		if broken_until > 0 and broken_until < turn:
			price_tag = ""
			shield = int(stats.max_shield)
			broken_until = 0
	else:
		if turn > song_until:
			song_until = 0
		if turn > 1 and not spent_bp:
			bp = mini(int(rules.bp_cap), bp + int(rules.bp_recovery))
		spent_bp = false


func _consume_resonance(passive_type: String) -> Dictionary:
	var passive: Dictionary = data.get("passives", {}).get(passive_type, {})
	var used: int = int(_resonance_counts.get(passive_type, 0))
	if passive.is_empty() or used >= int(passive.limit):
		return {}
	_resonance_counts[passive_type] = used + 1
	resonance_uses += 1
	return passive


func on_break(turn: int, rules: Dictionary) -> bool:
	var passive: Dictionary = _consume_resonance(GameConstants.PASSIVE_BREAK_PRIORITY)
	if passive.is_empty():
		return false
	priority_round = turn + 1
	bp = mini(int(rules.bp_cap), bp + int(passive.bp))
	return true


func blaze_boost(bp_spent: int) -> Dictionary:
	var passive: Dictionary = data.get("passives", {}).get(GameConstants.PASSIVE_BOOST_BLAZE, {})
	if passive.is_empty() or bp_spent < int(passive.min_bp):
		return {}
	return passive


func frost_ward() -> Dictionary:
	return _consume_resonance(GameConstants.PASSIVE_FROST_WARD)


func tide_flow() -> Dictionary:
	return _consume_resonance(GameConstants.PASSIVE_TIDE_FLOW)


func forest_bloom() -> Dictionary:
	return _consume_resonance(GameConstants.PASSIVE_FOREST_BLOOM)


func sand_gale() -> Dictionary:
	return _consume_resonance(GameConstants.PASSIVE_SAND_GALE)


func restore(resource: String, amount: int) -> int:
	if resource == GameConstants.HEAL_SP:
		var gained_sp: int = mini(amount, int(stats.max_sp) - sp)
		sp += gained_sp
		return gained_sp
	var gained_hp: int = mini(amount, int(stats.max_hp) - hp)
	hp += gained_hp
	return gained_hp


func _signature() -> String:
	if hp <= 0:
		return ""
	match data.get("trait"):
		"valve_watch" when focus >= 0:
			return "泄压阀"
		"hound":
			return "追踪" if focus >= 0 else "雪团在侧"
		"duelist":
			return "还礼" if ready else ("挑战" if focus >= 0 else "")
		"bidding" when focus >= 0:
			return "跟价 ×%d" % bids.size()
		"patrol" when focus >= 0:
			return "示警" if ready else "点名"
		"bellsmith" when beats:
			return ("治疗铃" if focus < 0 else "回响") + " · %d 拍" % beats
		"apiary":
			return ("蜂群" if focus >= 0 else "归巢") + " · 蜜 ×%d" % honey
		"porcelain":
			return "灼烧 · %d 轮" % mask_turns if mask_turns else ("代受火伤" if focus >= 0 else "")
		"herbalist":
			return "、".join(herbs)
		"courier" when parcel:
			return "急件" if focus < 0 else "投递中"
		"catbell":
			return "藏铃" if ready else "露铃"
	return ""


func snapshot() -> Dictionary:
	var refund: int = 0 if triggers.has(GameConstants.TALENT_BANKED) else talent(GameConstants.TALENT_BANKED)
	return {
		"song_until": song_until, "asleep": asleep, "price_tag": price_tag,
		"signature": _signature(), "focus": focus, "parcel": parcel,
		"defend_sp": 0 if enemy else mini(int(stats.max_sp) - sp, int(combat.focus) + refund),
		"basic_element": data.get("basic_element", ""), "combat": combat.duplicate(),
		"slot": slot, "id": data.id, "enemy": enemy, "hp": hp, "max_hp": int(stats.max_hp),
		"skills": data.skills.duplicate(), "sp": sp, "max_sp": int(stats.get("max_sp", 0)), "marked": marked_by >= 0, "marked_by": marked_by, "bp": bp, "shield": shield, "max_shield": int(stats.get("max_shield", 0)), "broken_until": broken_until,
		"heat": heat, "guards": guards, "discoveries": discoveries.size(), "awakened": awakened(),
		"trial_weapon": data.get("trial_weapon", ""), "feats": feats.duplicate(), "follow_up": follow_up,
		"ex_used": ex_used, "barrier": barrier, "cover": cover, "route": route, "charged": charged, "path": path,
		"counter": counter, "promise": promise, "bulwark": bulwark, "soup_turns": soup_turns,
		"burn_ticks": burn_ticks, "banquet_until": banquet_until, "priority_round": priority_round, "resonance_uses": resonance_uses,
		"defending": defending, "actions_taken": actions_taken,
		"guard_round": triggers.get(GameConstants.FOE_GUARD, 0),
		"boss_phase": boss_phase, "charging": not charging_skill.is_empty(), "charging_skill": charging_skill,
		"stance_name": stance_name, "weaknesses": active_weaknesses.duplicate(),
	}
