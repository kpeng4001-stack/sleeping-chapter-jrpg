class_name BattleCast
extends Control

const WEAKNESS_Y := 77

signal impact(hits: Array)
signal target_pointed(slot: int, confirmed: bool)

var motion: BattleMotion
var shield_losses: Dictionary[int, int] = {}
var _shown: Dictionary = {}

var _sprites: Array[Node2D] = []
var _areas: Array[Control] = []
var _arrows: Array[TextureRect] = []
var _cards: Dictionary = {}
var _card_home: Dictionary[int, Vector2] = {}
var _hp_trails: Dictionary[int, Dictionary] = {}
var _card_hits: Dictionary[int, Dictionary] = {}
var _shadows: Dictionary = {}
var _tags: Dictionary = {}
var _battle: BattleEngine
var _bounces: Array[Tween] = []
var _pins: Dictionary[int, Tween] = {}


func _stop_bounces() -> void:
	for tween: Tween in _bounces:
		tween.kill()
	_bounces.clear()


func setup(engine: BattleEngine) -> void:
	_hide_pins()
	shield_losses.clear()
	_shown.clear()
	_battle = engine
	_sprites.clear()
	_areas.clear()
	_arrows.clear()
	_cards.clear()
	_card_home.clear()
	_hp_trails.clear()
	_card_hits.clear()
	_shadows.clear()
	_tags.clear()
	_stop_bounces()
	for child: Node in get_children():
		child.queue_free()
	var units: Array = engine.result().units
	var count: int = _foe_count(units)
	var hero_total: int = units.size() - count
	var foe_index: int = 0
	for unit: Dictionary in units:
		if unit.enemy:
			var point: Vector2 = Vector2(788, 394) if count == 1 else Vector2(666, 304) + Vector2(264, 90) * foe_index
			if count == 3:
				point = [Vector2(526, 391), Vector2(745, 296), Vector2(964, 387)][foe_index]
			_spawn_foe(unit, point, count)
			foe_index += 1
		else:
			var hero: AnimatedSprite2D = AnimatedSprite2D.new()
			BattlePoses.configure(hero, unit.id)
			hero.flip_h = true
			hero.position = _hero_position(unit.slot, hero_total)
			var ground: Sprite2D = Sprite2D.new()
			ground.texture = preload("res://assets/sprites/effects/light_radial_soft.png")
			ground.position = hero.position + Vector2(0, 72)
			ground.scale = Vector2(1.35, 0.2)
			ground.modulate = Color(0.09, 0.11, 0.14, 0.7)
			_shadows[unit.slot] = ground
			add_child(ground)
			add_child(hero)
			hero.play("idle_left")
			_sprites.append(hero)
	for slot: int in range(_sprites.size()):
		var area: Control = Control.new()
		var sprite: Node2D = _sprites[slot]
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.material = preload("res://assets/shaders/field_sprite.tres")
		if _cards.has(slot):
			var card: Panel = _cards[slot]
			area.position = Vector2(card.position.x, sprite.position.y * 2 - card.position.y)
			area.size = Vector2(card.size.x * card.scale.x, card.position.y + card.size.y - area.position.y)
		else:
			area.position = sprite.position - Vector2(64, 80)
			area.size = Vector2(128, 174)
		var arrow: TextureRect = TextureRect.new()
		arrow.texture = preload("res://assets/sprites/ui/atlas_pin.svg")
		arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		arrow.size = Vector2(40, 48)
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arrow.hide()
		arrow.pivot_offset = Vector2(20, 48)
		arrow.position = Vector2(sprite.position.x - 20, maxf(98, area.position.y - 50))
		add_child(arrow)
		_arrows.append(arrow)
		_areas.append(area)
		area.name = "Target%d" % slot
		area.gui_input.connect(_on_target_input.bind(slot))
		add_child(area)
	motion = BattleMotion.new()
	add_child(motion)
	motion.configure(_sprites, _shadows, units)
	motion.contact.connect(_impact)


func _on_target_input(event: InputEvent, slot: int) -> void:
	if event is InputEventMouseMotion and not event.relative.is_zero_approx():
		target_pointed.emit(slot, false)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		target_pointed.emit(slot, true)


func _label(parent: Control, caption: String, x: int, y: int, w: int, h: int) -> Label:
	var label: Label = Label.new()
	parent.add_child(label)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector2(x, y)
	label.size = Vector2(w, h)
	label.text = caption
	return label


func _shield_row(card: Panel, slot: int, layers: int, width: int, compact: bool) -> void:
	var count: Label = _label(card, "", 38 if compact else 45, 46, 24 if compact else 26, 28)
	count.name = "Shield"
	count.add_theme_font_size_override("font_size", 17 if compact else 18)
	var icon := TextureRect.new()
	icon.name = "Symbol"
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size = Vector2(22, 22) if compact else Vector2(24, 24)
	icon.position = Vector2(-24, 3) if compact else Vector2(-27, 2)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count.add_child(icon)
	var gauge := ProgressBar.new()
	gauge.name = "ShieldBar"
	gauge.theme_type_variation = &"ShieldBar"
	gauge.show_percentage = false
	gauge.max_value = layers
	gauge.position = Vector2(64 if compact else 76, 54)
	gauge.size = Vector2(width - (78 if compact else 96), 12)
	card.add_child(gauge)
	gauge.draw.connect(_draw_loss.bind(gauge, slot))
	for i: int in range(1, layers):
		var divider := ColorRect.new()
		divider.color = Color("321c10")
		divider.position.x = roundf(gauge.size.x * i / layers) - 2
		divider.size = Vector2(4, gauge.size.y)
		divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gauge.add_child(divider)
	var broken: Label = _label(card, "破防 1.5×" if compact else "◆ 破防 1.5×", int(gauge.position.x), 46, int(gauge.size.x), 26)
	broken.name = "BrokenTag"
	broken.theme_type_variation = &"TurnLabel"
	broken.add_theme_font_size_override("font_size", 15 if compact else 16)
	broken.mouse_filter = Control.MOUSE_FILTER_IGNORE
	broken.visible = false


func _draw_loss(gauge: ProgressBar, slot: int) -> void:
	var loss: int = shield_losses.get(slot, 0)
	if loss <= 0:
		return
	var step: float = gauge.size.x / gauge.max_value
	var end: float = roundf(step * gauge.value)
	var start: float = roundf(step * (gauge.value - loss))
	var bottom: float = gauge.size.y - 1
	var amber: Color = get_theme_color("font_color", "TurnLabel")
	var hatch: Color = get_theme_color("font_color", "InkNote")
	gauge.draw_rect(Rect2(start, 1, end - start, bottom - 1), amber)
	for x: int in range(int(start), int(end) - 5, 9):
		gauge.draw_line(Vector2(x, bottom), Vector2(x + 5, 1), hatch, 2)


func _weakness(icon: TextureRect, tag: String, known: bool) -> void:
	icon.texture = get_theme_icon(tag if known else "unknown", &"Combat")
	icon.accessibility_name = GameConstants.BATTLE_TAGS[tag] if known else "未知弱点"


func _foe_count(units: Array) -> int:
	var count: int = 0
	for unit: Dictionary in units:
		count += int(unit.enemy)
	return count


func _hero_position(slot: int, total: int) -> Vector2:
	if total <= 2:
		return Vector2(193, 236) + Vector2(124, 153) * slot
	if total == 3:
		return [Vector2(168, 224), Vector2(260, 314), Vector2(344, 404)][clampi(slot, 0, 2)]
	return [Vector2(148, 210), Vector2(222, 276), Vector2(292, 344), Vector2(360, 412)][clampi(slot, 0, 3)]


func _spawn_foe(unit: Dictionary, point: Vector2, count: int) -> void:
	var solo: bool = count == 1
	var compact: bool = count == 3
	var data: Dictionary = DataManager.get_enemy(unit.id)
	var width: int = 216 if compact else (296 if solo and data.has("boss_mechanics") else 252)
	var foe: Sprite2D = Sprite2D.new()
	foe.texture = DataManager.load_texture(data.sprite_path)
	foe.flip_h = not data.get("faces_left", false)
	foe.scale = Vector2.ONE * (0.82 if solo else (0.58 if compact else 0.66))
	foe.position = point - Vector2(0, foe.texture.get_height() * foe.scale.y * 0.5)
	var shadow: Sprite2D = Sprite2D.new()
	shadow.texture = preload("res://assets/sprites/effects/light_radial_soft.png")
	shadow.modulate = Color(0.07, 0.06, 0.12, 0.75)
	shadow.scale = Vector2(1.7 if solo else 1.3, 0.21)
	shadow.position = point - Vector2(0, 10)
	add_child(shadow)
	add_child(foe)
	_sprites.append(foe)
	var card: Panel = Panel.new()
	card.add_theme_stylebox_override("panel", get_theme_stylebox("panel", "EnemyPlaque"))
	card.position = point - Vector2(width * 0.5, 0)
	card.size = Vector2(width, 116)
	add_child(card)
	_cards[unit.slot] = card
	_card_home[unit.slot] = card.position
	_hp_trails[unit.slot] = {"value": float(unit.hp), "hold": 0.0}
	_shadows[unit.slot] = shadow
	var title: Label = _label(card, "", 8, 4, width - 16, 28)
	title.name = "Name"
	title.clip_text = true
	title.theme_type_variation = &"AccentLabel"
	title.add_theme_font_size_override("font_size", 16 if compact else 18)
	var hp: ProgressBar = ProgressBar.new()
	hp.name = "HP"
	hp.theme_type_variation = &"EnemyBar"
	hp.show_percentage = false
	hp.max_value = unit.max_hp
	hp.position = Vector2(14 if compact else 20, 35)
	hp.size = Vector2(width - (28 if compact else 40), 10)
	card.add_child(hp)
	hp.draw.connect(_draw_hp_trail.bind(hp, unit.slot))
	_shield_row(card, unit.slot, unit.shield if unit.shield > 0 else data.max_shield, width, compact)
	var mark: AnimatedSprite2D = AnimatedSprite2D.new()
	mark.name = "Mark"
	mark.sprite_frames = preload("res://assets/sprites/windbell/battle/party_signals.tres")
	mark.position = Vector2(22, -21)
	mark.visible = false
	card.add_child(mark)
	var icons: Array[TextureRect] = []
	var weakness: Label = _label(card, "弱点", 10 if compact else 16, WEAKNESS_Y, 36 if compact else 44, 32)
	weakness.theme_type_variation = &"MutedLabel"
	weakness.add_theme_font_size_override("font_size", 16 if compact else 18)
	var icon_side: int = 28 if compact else 32
	var icon_x: int = 50 if compact else 68
	var icon_step: int = 34 if compact else 40
	var icon_y: int = WEAKNESS_Y + (2 if compact else 0)
	for i: int in data.weaknesses.size():
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2(icon_x + icon_step * i, icon_y)
		icon.size = Vector2(icon_side, icon_side)
		card.add_child(icon)
		icons.append(icon)
	_tags[unit.slot] = icons
	if data.has("assist"):
		var assist_label: Label = _label(card, GameConstants.FOE_ASSISTS[data.assist.type], width - (56 if compact else 59), WEAKNESS_Y, 48, 32)
		assist_label.name = "Assist"
		assist_label.theme_type_variation = &"AccentLabel"
		assist_label.add_theme_font_size_override("font_size", 16 if compact else 18)
	if data.has("boss_mechanics"):
		var stance_label: Label = _label(card, "", width - 104, WEAKNESS_Y, 92, 32)
		stance_label.name = "Stance"
		stance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		stance_label.theme_type_variation = &"TurnLabel"
		stance_label.add_theme_font_size_override("font_size", 15)
	var banner: TextureRect = TextureRect.new()
	banner.name = "Intent"
	banner.position = Vector2(0, 114)
	banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.size = Vector2(width, 37)
	banner.texture = preload("res://assets/sprites/ui/atlas_ribbon.svg")
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(banner)
	var medal := TextureRect.new()
	medal.name = "Medal"
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	medal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	medal.position = Vector2(14 if compact else 17, 4 if compact else 3)
	medal.size = Vector2(28, 28) if compact else Vector2(30, 30)
	banner.add_child(medal)
	var line: Label = _label(banner, "", 42 if compact else 48, 0, width - (74 if compact else 83), 35)
	line.name = "Move"
	line.clip_text = true
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.theme_type_variation = &"AccentLabel"
	line.add_theme_font_size_override("font_size", 15 if compact else 17)


func _show_intent(card: Panel, slot: int) -> void:
	var banner: TextureRect = card.get_node("Intent")
	var unit: Dictionary = _battle.unit(slot)
	if unit.asleep:
		banner.visible = true
		banner.self_modulate = Color.WHITE
		banner.get_node("Medal").texture = get_theme_icon(&"skill_lullaby_spore", &"Technique")
		(banner.get_node("Move") as Label).text = "睡眠　·　受击惊醒"
		return
	var id: String = _battle.enemy_intent(slot)
	if id.is_empty() and unit.hp > 0 and unit.shield > 0:
		id = String(unit.get("charging_skill", ""))
	banner.visible = not id.is_empty()
	banner.self_modulate = Color(1.28, 0.78, 0.62) if unit.get("charging", false) else Color.WHITE
	banner.get_node("Medal").texture = get_theme_icon(id, &"Technique") if banner.visible and has_theme_icon(id, &"Technique") else null
	if banner.visible:
		var move: Dictionary = _battle.skill_info(id)
		var scope: String = "全体" if move.target == GameConstants.TARGET_ALL_ALLIES else "单体"
		var compact: bool = _cards.size() == 3
		var hits: String = ("×%d" if compact else " ×%d") % move.hits if move.hits > 1 else ""
		if unit.get("charging", false):
			(banner.get_node("Move") as Label).text = "⚡ 蓄力 · %s" % move.name
		else:
			(banner.get_node("Move") as Label).text = ("%s·%s%s" if compact else "%s   ·   %s%s") % [scope, move.name, hits]


func _update_card(unit: Dictionary) -> void:
	var slot: int = unit.slot
	var card: Panel = _cards[slot]
	var title: Label = card.get_node("Name") as Label
	if card.has_node("Assist"):
		card.get_node("Assist").visible = unit.shield > 0 and unit.guard_round != _battle.round_number and _has_companion(slot)
	var heading: String = display_name(slot)
	var hp_text: String = "%d/%d" % [unit.hp, unit.max_hp]
	if int(unit.get("barrier", 0)) > 0:
		hp_text += " 罩%d" % int(unit.barrier)
	title.text = "%s  %s" % [heading, hp_text]
	var title_size: int = 14 if title.text.length() > 21 else (15 if title.text.length() > 17 else (16 if _cards.size() == 3 else 18))
	title.add_theme_font_size_override("font_size", title_size)
	if card.has_node("Stance"):
		var stance_label: Label = card.get_node("Stance") as Label
		var stance: String = String(unit.get("stance_name", ""))
		var phase_tag: String = "Ⅱ " if int(unit.get("boss_phase", 1)) >= 2 else ""
		stance_label.text = phase_tag + stance if not stance.is_empty() else ("◆ 二阶段" if not phase_tag.is_empty() else "")
		stance_label.visible = not stance_label.text.is_empty()
	var bar: ProgressBar = card.get_node("HP") as ProgressBar
	var hp_now: float = float(unit.hp)
	var state: Dictionary = _hp_trails.get(slot, {"value": hp_now, "hold": 0.0})
	if hp_now < bar.value:
		state.value = maxf(float(state.value), bar.value)
		state.hold = 0.14
	elif hp_now > float(state.value):
		state.value = hp_now
		state.hold = 0.0
	_hp_trails[slot] = state
	bar.value = unit.hp
	bar.queue_redraw()
	var shield: Label = card.get_node("Shield") as Label
	var mark: AnimatedSprite2D = card.get_node("Mark") as AnimatedSprite2D
	if unit.marked and not mark.visible:
		mark.play(&"mark_draw")
	mark.visible = unit.marked
	shield.get_node("Symbol").texture = get_theme_icon(&"guard" if unit.shield > 0 else &"broken", &"Combat")
	shield.text = str(unit.shield)
	var broken_state: bool = unit.shield == 0 and unit.hp > 0
	var shield_bar: ProgressBar = card.get_node("ShieldBar") as ProgressBar
	var max_layers: int = int(unit.get("max_shield", int(shield_bar.max_value)))
	if max_layers > 0 and int(shield_bar.max_value) != max_layers:
		shield_bar.max_value = max_layers
	shield_bar.value = unit.shield
	shield_bar.visible = not broken_state
	card.get_node("BrokenTag").visible = broken_state
	shield.theme_type_variation = &"Label" if unit.shield > 0 else &"AccentLabel"


func _has_companion(slot: int) -> bool:
	for other: int in _cards:
		if other != slot and displayed_unit(other).hp > 0:
			return true
	return false


func _draw_hp_trail(bar: ProgressBar, slot: int) -> void:
	var state: Dictionary = _hp_trails.get(slot, {})
	if state.is_empty() or bar.max_value <= 0.0:
		return
	var trail: float = float(state.value)
	if trail <= bar.value + 0.01:
		return
	var left: float = roundf(bar.size.x * clampf(bar.value / bar.max_value, 0.0, 1.0))
	var right: float = roundf(bar.size.x * clampf(trail / bar.max_value, 0.0, 1.0))
	if right - left < 1.0:
		return
	bar.draw_rect(Rect2(left, 1.0, right - left, maxf(1.0, bar.size.y - 2.0)), Color("ffd97d", 0.92))
	bar.draw_rect(Rect2(right - 1.0, 1.0, 1.0, maxf(1.0, bar.size.y - 2.0)), Color("fff7db", 0.95))


func tick_feedback(delta: float) -> void:
	for slot: int in _cards:
		var card: Panel = _cards[slot]
		var bar: ProgressBar = card.get_node("HP") as ProgressBar
		var state: Dictionary = _hp_trails.get(slot, {})
		if not state.is_empty() and float(state.value) > bar.value:
			var wait: float = minf(float(state.hold), delta)
			state.hold = float(state.hold) - wait
			var drain: float = delta - wait
			if drain > 0.0:
				var rate: float = maxf(bar.max_value * 0.95, (float(state.value) - bar.value) * 5.2)
				state.value = move_toward(float(state.value), bar.value, rate * drain)
				bar.queue_redraw()
		if _card_hits.has(slot):
			var info: Dictionary = _card_hits[slot]
			info.time = float(info.time) + delta
			var duration: float = 0.22 if info.broken else 0.16
			if float(info.time) >= duration:
				card.position = _card_home[slot]
				card.modulate = Color.WHITE
				_card_hits.erase(slot)
			else:
				var decay: float = 1.0 - float(info.time) / duration
				var phase: float = float(info.time) * 86.0
				var power: float = float(info.power) * decay
				card.position = _card_home[slot] + Vector2(roundf(sin(phase) * power), roundf(cos(phase * 1.2) * power * 0.45))
				if info.broken:
					card.modulate = Color(1.48, 1.26, 0.96).lerp(Color.WHITE, 1.0 - decay)


func _impact(hits: Array) -> void:
	for hit: Dictionary in hits:
		if hit.has("damage"):
			_shown[hit.target] = hit
			if _cards.has(hit.target):
				var power: float = 7.0 if hit["break"] else (5.0 if hit.critical else (3.5 if hit.weak else 2.2))
				_card_hits[hit.target] = {"time": 0.0, "power": power, "broken": hit["break"]}
			if hit["break"] and _cards.has(hit.target):
				BattlePoses.rest(_sprites[hit.target], displayed_unit(hit.target), GameConstants.BattleOutcome.ACTIVE)
	var report: Dictionary = _battle.result()
	for slot: int in _cards:
		var unit: Dictionary = displayed_unit(slot)
		_update_card(unit)
		var tags: Array = unit.get("weaknesses", DataManager.get_enemy(unit.id).weaknesses)
		for i: int in mini(tags.size(), _tags[slot].size()):
			var tag: String = tags[i]
			_weakness(_tags[slot][i], tag, tag in report.known_weaknesses.get(unit.id, []))
	impact.emit(hits)


func displayed_unit(slot: int) -> Dictionary:
	var unit: Dictionary = _battle.unit(slot)
	if _shown.has(slot):
		unit.hp = _shown[slot].hp
		unit.shield = _shown[slot].shield
	return unit


func advance(delta: float) -> bool:
	if not motion.advance(delta):
		return false
	_shown.clear()
	return true


func feet(slot: int) -> Vector2:
	return _shadows[slot].global_position


func _pin(slot: int, active: bool) -> void:
	var arrow: TextureRect = _arrows[slot]
	if arrow.visible == active:
		return
	if _pins.has(slot):
		_pins[slot].kill()
		_pins.erase(slot)
	arrow.visible = active
	arrow.scale = Vector2.ONE
	if active:
		var settle: Tween = arrow.create_tween()
		_pins[slot] = settle
		settle.tween_property(arrow, "scale", Vector2.ONE, 0.16).from(Vector2.ONE * 1.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hide_pins() -> void:
	for slot: int in _arrows.size():
		_pin(slot, false)


func refresh(target: int, attack_tags: Array, hits: int, group: String = "", move: String = "", boost: int = 0) -> String:
	_stop_bounces()
	_clear_losses()
	var report: Dictionary = _battle.result()
	var preview: String = ""
	var forecast: Dictionary = {}
	if group.is_empty() and hits > 0:
		forecast = _battle.shield_preview(target, move, boost)
	var recipient: int = forecast.get("guard", target)
	if recipient != target:
		preview = "%s 代挡" % display_name(recipient)
	for unit: Dictionary in report.units:
		var slot: int = unit.slot
		var highlighted: bool = target == slot or (not group.is_empty() and unit.enemy == (group == GameConstants.TARGET_ALL_ENEMIES))
		_shadows[slot].visible = unit.hp > 0
		_areas[slot].visible = unit.hp > 0
		_pin(slot, highlighted and unit.hp > 0)
		_sprites[slot].visible = unit.hp > 0
		BattlePoses.rest(_sprites[slot], unit, report.outcome)
		if not unit.enemy:
			continue
		var card: Panel = _cards[slot]
		card.visible = unit.hp > 0
		_show_intent(card, slot)
		var receiving: bool = highlighted if recipient == target else slot == recipient
		card.add_theme_stylebox_override("panel", get_theme_stylebox("panel", "BattleTarget" if receiving else "EnemyPlaque"))
		_update_card(unit)
		if receiving and unit.hp > 0 and hits > 0:
			var estimate: Dictionary = forecast if group.is_empty() else _battle.shield_preview(slot, move, boost)
			shield_losses[slot] = estimate.get("points", 0)
			card.get_node("ShieldBar").queue_redraw()
		var known: Array = report.known_weaknesses.get(unit.id, [])
		var details: PackedStringArray = []
		var tags: Array = unit.get("weaknesses", DataManager.get_enemy(unit.id).weaknesses)
		for index: int in range(mini(tags.size(), _tags[slot].size())):
			var tag: String = tags[index]
			var icon: TextureRect = _tags[slot][index]
			var match_tag: bool = receiving and tag in known and tag in attack_tags
			var base_y: float = WEAKNESS_Y + (2.0 if _cards.size() == 3 else 0.0)
			icon.position.y = base_y
			_weakness(icon, tag, tag in known)
			if match_tag and unit.shield > 0:
				details.append(String(GameConstants.BATTLE_TAGS[tag]))
				var bounce: Tween = create_tween().set_loops()
				_bounces.append(bounce)
				bounce.tween_property(icon, "position:y", base_y - 5.0, 0.28)
				bounce.tween_property(icon, "position:y", base_y, 0.28)
		if slot != recipient or hits <= 0 or unit.shield == 0 or not group.is_empty():
			continue
		if forecast.is_empty() or forecast.points == 0:
			continue
		if forecast.path:
			details.append("借道")
		if forecast.route:
			details.append("归途")
		if forecast.charged:
			details.append("蓄雷")
		if forecast.mastery:
			details.append("破甲")
		if forecast.rivet or forecast.mark:
			details.append("铆钉" if forecast.rivet else "红记")
		if recipient != target:
			details.insert(0, preview)
		preview = "%s · 预计削盾 %d" % [" + ".join(details), forecast.points]
		if forecast.points >= unit.shield:
			preview += "  ·  可破防！"
	return preview


func display_name(slot: int) -> String:
	var unit: Dictionary = _battle.unit(slot)
	if not unit.enemy:
		return DataManager.get_character(unit.id).name
	var name_text: String = DataManager.get_enemy(unit.id).name
	if _cards.size() > 1:
		name_text += " " + String.chr(65 + slot - (_sprites.size() - _cards.size()))
	return name_text


func _clear_losses() -> void:
	for slot: int in shield_losses:
		_cards[slot].get_node("ShieldBar").queue_redraw()
	shield_losses.clear()


func clear_targets() -> void:
	_hide_pins()
	_stop_bounces()
	_clear_losses()


func _reset_card_hits() -> void:
	for slot: int in _card_hits:
		if _cards.has(slot):
			var card: Panel = _cards[slot]
			card.position = _card_home[slot]
			card.modulate = Color.WHITE
	_card_hits.clear()


func animate_action(event: Dictionary) -> void:
	clear_targets()
	_reset_card_hits()
	_shown.clear()
	for slot: int in _cards:
		_cards[slot].get_node("Intent").hide()
	motion.begin(_battle, event)
	EventBus.sfx_requested.emit(_action_sound(event), -6.0)


func _action_sound(event: Dictionary) -> String:
	if event.get("charging_prep", false):
		return "boost_up"
	match event.action:
		GameConstants.BattleAction.ATTACK:
			var actor: Dictionary = DataManager.get_character(_battle.unit(event.actor).id)
			return DataManager.audio.weapons.get(actor.get("weapon_type", ""), "swing")
		GameConstants.BattleAction.SKILL:
			return DataManager.audio.skills.get(event.id, "impact")
		GameConstants.BattleAction.DEFEND:
			return "guard"
		GameConstants.BattleAction.ITEM:
			return "heal"
	return "step_grass"
