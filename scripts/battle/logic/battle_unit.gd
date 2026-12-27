class_name BattleUnit
extends RefCounted

var slot: int
var enemy: bool
var data: Dictionary
var stats: Dictionary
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


func affix(id: String) -> int:
	return int(data.get("affixes", {}).get(id, 0))


func speed() -> int:
	return int(stats.spd) + (affix("haste") if hp * 10 < stats.max_hp * 3 else 0)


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
	shield = int(stats.get("max_shield", 0))
	add_heat(talent(GameConstants.TALENT_EMBER))
	if affix("masterwork"):
		if affix("furnace") or affix("refuge"):
			add_heat(1)
		else:
			path = true


func available(turn: int) -> bool:
	return hp > 0 and broken_until < turn


func begin_round(turn: int, rules: Dictionary) -> void:
	if hp <= 0:
		return
	if enemy:
		if broken_until > 0 and broken_until < turn:
			shield = int(stats.max_shield)
			broken_until = 0
	else:
		if turn > 1 and not spent_bp:
			bp = mini(int(rules.bp_cap), bp + int(rules.bp_recovery))
		spent_bp = false


func on_break(turn: int, rules: Dictionary) -> bool:
	var passive: Dictionary = data.get("passives", {}).get(GameConstants.PASSIVE_BREAK_PRIORITY, {})
	if passive.is_empty() or resonance_uses >= int(passive.limit):
		return false
	resonance_uses += 1
	priority_round = turn + 1
	bp = mini(int(rules.bp_cap), bp + int(passive.bp))
	return true


func restore(resource: String, amount: int) -> int:
	if resource == GameConstants.HEAL_SP:
		var gained_sp: int = mini(amount, int(stats.max_sp) - sp)
		sp += gained_sp
		return gained_sp
	var gained_hp: int = mini(amount, int(stats.max_hp) - hp)
	hp += gained_hp
	return gained_hp


func snapshot() -> Dictionary:
	return {
		"slot": slot, "id": data.id, "enemy": enemy, "hp": hp, "max_hp": int(stats.max_hp),
		"skills": data.skills.duplicate(), "sp": sp, "max_sp": int(stats.get("max_sp", 0)), "marked": marked_by >= 0, "marked_by": marked_by, "bp": bp, "shield": shield, "broken_until": broken_until,
		"simmer": talent(GameConstants.TALENT_SIMMER) + affix("broth"), "heat": heat, "guards": guards, "discoveries": discoveries.size(), "awakened": awakened(),
		"trial_weapon": data.get("trial_weapon", ""), "feats": feats.duplicate(), "follow_up": follow_up,
		"ex_used": ex_used, "barrier": barrier, "cover": cover, "route": route, "path": path,
		"counter": counter, "promise": promise, "bulwark": bulwark, "soup_turns": soup_turns,
		"burn_ticks": burn_ticks, "banquet_until": banquet_until, "priority_round": priority_round, "resonance_uses": resonance_uses,
		"defending": defending, "actions_taken": actions_taken,
	}
