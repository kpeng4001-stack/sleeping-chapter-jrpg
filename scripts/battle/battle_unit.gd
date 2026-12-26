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


func _init(index: int, config: Dictionary, is_enemy: bool, initial_bp: int) -> void:
	slot = index
	enemy = is_enemy
	data = config
	stats = data if enemy else data.stats
	hp = int(stats.max_hp)
	sp = int(stats.get("max_sp", 0))
	if not enemy and data.has("vitals"):
		hp = clampi(int(data.vitals.hp), 1, hp)
		sp = clampi(int(data.vitals.sp), 0, sp)
	bp = 0 if enemy else initial_bp
	shield = int(stats.get("max_shield", 0))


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
		"sp": sp, "bp": bp, "shield": shield, "broken_until": broken_until,
		"defending": defending, "actions_taken": actions_taken,
	}
