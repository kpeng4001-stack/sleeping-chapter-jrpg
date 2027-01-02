class_name BattleMotion
extends Node2D

signal contact(hits: Array)

const DURATION: float = 0.82

var _sprites: Array[Node2D]
var _shadows: Dictionary
var _home: Array[Vector2] = []
var _feet: Array[Vector2] = []
var _opacity: Array[float] = []
var _size: Array[Vector2] = []
var _shade: Array[Vector2] = []
var _idle: Dictionary[int, Texture2D] = {}
var _fliers: Dictionary[int, bool] = {}
var _clock: float
var _breathing: Array[float] = []
var _beats: Array[Array] = []
var _ink: Array[BattleInk] = []
var _numbers: Dictionary = {}
var _reactions: Dictionary = {}
var _actor: int
var _path: BattleFootwork
var _warning: BattleWarning
var _next: int
var _time: float
var _boost: int
var _enemy: bool


func configure(sprites: Array[Node2D], shadows: Dictionary, units: Array) -> void:
	_sprites = sprites
	_shadows = shadows
	for slot: int in sprites.size():
		_home.append(sprites[slot].position)
		_feet.append(shadows[slot].position)
		_opacity.append(shadows[slot].modulate.a)
		_size.append(sprites[slot].scale)
		_shade.append(shadows[slot].scale)
		_breathing.append(0.0)
		if sprites[slot] is Sprite2D:
			_idle[slot] = sprites[slot].texture
			if DataManager.enemies[units[slot].id].field_walk.gait == "fly":
				_fliers[slot] = true


func breathe(delta: float) -> void:
	_clock = fposmod(_clock + delta, 20.0)
	for slot: int in _sprites.size():
		var sprite: Node2D = _sprites[slot]
		if not sprite.visible:
			continue
		var active: bool = not _beats.is_empty() and (slot == _actor or _reactions.has(slot))
		var mix: float = move_toward(_breathing[slot], 0.0 if active else 1.0, delta / (0.06 if active else 0.18))
		_breathing[slot] = mix
		if is_zero_approx(mix):
			continue
		var phase: float = _clock * TAU * (8 + slot % 4) / 20.0 + slot * 2.4
		var broken: bool = sprite is Sprite2D and sprite.hframes == 3 and sprite.frame == 2
		var breath: float = (1.0 - cos(phase)) * (0.005 if broken else 0.014)
		var rise: float = (_feet[slot].y - _home[slot].y) * breath
		if not broken and _fliers.has(slot):
			rise += 6.0 + sin(phase * 2.0) * 5.0
			_shadows[slot].scale = _shade[slot] * (1.0 - rise * 0.012 * mix)
		var size: Vector2 = sprite.scale if active else _size[slot]
		var origin: Vector2 = sprite.position if active else _home[slot]
		sprite.scale = size * Vector2(1.0 - 0.4 * breath * mix, 1.0 + breath * mix)
		sprite.position = origin + Vector2.UP * rise * mix


func begin(engine: BattleEngine, event: Dictionary) -> void:
	reset()
	_actor = event.actor
	_boost = event.boost
	var unit: Dictionary = engine.unit(_actor)
	_enemy = unit.enemy
	var skill: Dictionary = engine.skill_info(event.id)
	var weapon: String = skill.get("weapon_type", "")
	if event.action == GameConstants.BattleAction.ATTACK:
		weapon = DataManager.get_character(unit.id).weapon_type
	var element: String = skill.get("element", "")
	_plan(event.effects)
	BattlePoses.act(_sprites[_actor], unit, event)
	var style: String = event.id if _enemy else weapon
	if weapon == "staff" and element != "fire" and DataManager.get_character(unit.id).element == "leaf":
		style = "leaf"
		element = "leaf"
	var distance: Vector2 = _distance()
	_path = BattleFootwork.new(_sprites[_actor], _shadows[_actor], style, distance, _beats.size(), _boost)
	if event.action == GameConstants.BattleAction.ATTACK and unit.basic_element:
		element = unit.basic_element
	if _enemy and not distance.is_zero_approx():
		_warning = BattleWarning.new()
		_warning.prepare(_sprites[_actor], _path.first, element == "wind")
		for effect: Dictionary in _beats[0]:
			if effect.has("damage"):
				_warning.targets.append(_feet[effect.target])
		add_child(_warning)
	for i: int in _beats.size():
		for hit: Dictionary in _beats[i]:
			var slot: int = hit.target
			var stroke: BattleInk = BattleInk.new()
			add_child(stroke)
			_ink.append(stroke)
			var guard: bool = engine.unit(slot).defending and hit.has("damage")
			var origin: Vector2 = _home[_actor] + _path.reach
			if i == 0 and weapon == "shield" and not _enemy:
				stroke.rush_from = _home[_actor]
			var hit_element: String = element
			if skill.get("technique") == "polar_stars":
				hit_element = "ice" if i % 2 == 0 else "lightning"
			stroke.prepare(origin, _home[slot], hit, weapon, hit_element, _boost, guard, i, _path.beat(i), _path.flight(i))
	if event.action == GameConstants.BattleAction.DEFEND:
		var ward: BattleInk = BattleInk.new()
		add_child(ward)
		_ink.append(ward)
		ward.prepare(_home[_actor], _home[_actor], {}, "", "", 0, true, 0, _path.first)


func _plan(effects: Array) -> void:
	_beats.append([])
	var counts: Dictionary = {}
	for hit: Dictionary in effects:
		if not hit.has("damage"):
			continue
		var index: int = counts.get(hit.target, 0)
		if index == _beats.size():
			_beats.append([])
		_beats[index].append(hit)
		counts[hit.target] = index + 1
	for hit: Dictionary in effects:
		if not hit.has("damage"):
			_beats.back().append(hit)


func _distance() -> Vector2:
	var center: Vector2 = Vector2.ZERO
	var count: int = 0
	for hit: Dictionary in _beats[0]:
		if hit.has("damage"):
			center += _home[hit.target]
			count += 1
	return center / count - _home[_actor] if count > 0 else Vector2.ZERO


func advance(delta: float) -> bool:
	if _beats.is_empty():
		return true
	_time += delta
	_path.sample(_time)
	if _enemy and _time >= _path.beat(_beats.size() - 1) + 0.21:
		var foe := _sprites[_actor] as Sprite2D
		if foe.hframes != 1:
			foe.hframes = 1
			foe.texture = _idle[_actor]
	if _warning:
		_warning.sample(_time)
	while _next < _beats.size() and _time >= _path.beat(_next):
		_strike(_beats[_next], _path.beat(_next))
		_next += 1
	for slot: int in _reactions:
		_recoil(slot, _reactions[slot])
	breathe(delta)
	for stroke: BattleInk in _ink:
		stroke.sample(_time)
	for key: String in _numbers:
		_float_number(_numbers[key])
	if _time < DURATION:
		return false
	reset()
	breathe(0.0)
	return true


func _strike(hits: Array, at: float) -> void:
	var broken: bool = false
	var weak: bool = false
	var damage: bool = false
	var guarded: bool = false
	for hit: Dictionary in hits:
		var slot: int = hit.target
		if hit.has("damage"):
			damage = true
			var sprite: Node2D = _sprites[slot]
			var guard: bool = sprite is AnimatedSprite2D and sprite.animation == &"guard"
			guarded = guarded or guard
			weak = weak or hit.weak
			broken = broken or hit["break"]
			_reactions[slot] = {"at": at, "heavy": hit["break"] or hit.critical, "guard": guard, "defeated": hit.hp == 0}
			if sprite is AnimatedSprite2D:
				BattlePoses.hurt(sprite, guard)
			_number(hit, at, guard)
		else:
			_number(hit, at, false)
	if broken:
		EventBus.sfx_requested.emit("shield_break", -5.0)
	elif weak:
		EventBus.sfx_requested.emit("shield_hit", -7.0)
	elif damage:
		EventBus.sfx_requested.emit("guard" if guarded else "impact", -10.0 if _boost else -12.0)
	contact.emit(hits)


func _recoil(slot: int, reaction: Dictionary) -> void:
	var sprite: Node2D = _sprites[slot]
	var age: float = _time - reaction.at
	var force: float = 4.0 if reaction.guard else (21.0 if reaction.heavy else 10.0 + _boost * 2)
	if not reaction.guard:
		force *= _path.weight
	var release: float = 0.088 if reaction.heavy else 0.048 * _path.weight
	var kick: float = smoothstep(0, 0.038, age) * (1.0 - smoothstep(release, release + 0.14, age))
	var settle: float = sin(PI * smoothstep(release + 0.07, release + 0.24, age))
	var direction: float = -1.0 if _enemy else 1.0
	var shift := Vector2(direction * force * (kick - settle * 0.12), force * (0.08 * settle - 0.25 * kick))
	sprite.rotation = direction * minf(0.17, force * 0.006) * (kick - 0.24 * settle)
	sprite.scale = _size[slot] * Vector2(1.0 - 0.025 * kick, 1.0 + 0.016 * kick - 0.022 * settle)
	sprite.position = _home[slot] + shift
	_shadows[slot].position = _feet[slot] + Vector2(shift.x, 0)
	_shadows[slot].scale = _shade[slot]
	var flash: Color = Color(2.05, 1.64, 1.24) if not reaction.guard else Color(1.35, 1.38, 1.16)
	sprite.modulate = flash.lerp(Color.WHITE, smoothstep(0.024, 0.125, age))
	if reaction.defeated:
		var fade: float = 1 - smoothstep(0.12, 0.38, age)
		sprite.modulate.a = fade
		_shadows[slot].modulate.a = _opacity[slot] * fade


func _callout_color(kind: String, hit: Dictionary, guarded: bool) -> Color:
	if kind == GameConstants.HEAL_HP:
		return Color("c8ff9c")
	if kind == GameConstants.HEAL_SP:
		return Color("9de8ff")
	if kind == "revealed":
		return Color("ffdf88")
	if kind != "damage":
		return Color("fff4d6")
	if hit.get("critical", false):
		return Color("ffb85c")
	if hit.get("break", false) or hit.get("weak", false):
		return Color("ffe678")
	if guarded:
		return Color("b8d0e4")
	return Color("fff7e3")


func _number(hit: Dictionary, at: float, guarded: bool = false) -> void:
	var kind: String = GameConstants.HEAL_SP if hit.has(GameConstants.HEAL_SP) else GameConstants.HEAL_HP
	if hit.has("damage"):
		kind = "damage"
	elif hit.has("revealed"):
		kind = "revealed"
	elif hit.has("status"):
		kind = "status"
	var key: String = "%d/%s" % [hit.target, kind]
	var point: Vector2 = _home[hit.target]
	var heal: bool = kind in [GameConstants.HEAL_SP, GameConstants.HEAL_HP]
	if not _numbers.has(key):
		var label: Label = Label.new()
		label.theme = preload("res://assets/themes/jrpg_theme.tres")
		label.theme_type_variation = &"BattleCallout"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size = Vector2(286, 60)
		label.pivot_offset = label.size / 2
		add_child(label)
		if kind == GameConstants.HEAL_SP:
			point.y += 40
		point.y = maxf(149, point.y - 85)
		_numbers[key] = {"label": label, "point": point, "total": 0, "count": 0, "punch": 0.33}
	var info: Dictionary = _numbers[key]
	info.at = at
	info.count += 1
	info.total += int(hit.get(kind, 0)) if kind not in ["revealed", "status"] else 0
	var emphasis: float = 0.48 if hit.get("critical", false) or hit.get("break", false) else (0.40 if hit.get("weak", false) else (0.18 if guarded else 0.33))
	info.punch = maxf(float(info.punch), emphasis)
	info.label.add_theme_color_override("font_color", _callout_color(kind, hit, guarded))
	var text: String = "-%d" % info.total
	if heal:
		text = "+%d %s" % [info.total, "SP" if kind == GameConstants.HEAL_SP else "HP"]
	elif kind == "revealed":
		text = "侦查"
	elif kind == "status":
		text = hit.status
	if hit.get("critical", false):
		text = "暴击 " + text
	elif hit.get("weak", false):
		text = "弱点 " + text
	if info.count > 1 and not heal:
		text += "  · %d击" % info.count
	info.label.text = text


func _float_number(info: Dictionary) -> void:
	var age: float = _time - info.at
	var label: Label = info.label
	label.scale = Vector2.ONE * (1.0 + float(info.punch) * (1 - smoothstep(0.012, 0.15, age)))
	label.position = info.point - label.pivot_offset - Vector2(0, 35 * (1 - pow(1 - minf(1, age / 0.48), 2)))
	label.modulate.a = 1 - smoothstep(0.31, 0.53, age)


func reset() -> void:
	for i: int in _sprites.size():
		_sprites[i].position = _home[i]
		_sprites[i].rotation = 0.0
		_sprites[i].scale = _size[i]
		_sprites[i].modulate = Color.WHITE
		_shadows[i].position = _feet[i]
		_shadows[i].scale = _shade[i]
		_shadows[i].modulate.a = _opacity[i]
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_warning = null
	_path = null
	_ink.clear()
	_numbers.clear()
	_beats.clear()
	_reactions.clear()
	_time = 0
	_next = 0
