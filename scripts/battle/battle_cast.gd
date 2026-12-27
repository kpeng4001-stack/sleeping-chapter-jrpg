class_name BattleCast
extends Control

signal impact(hits: Array)
signal target_pointed(slot: int, confirmed: bool)

var motion: BattleMotion
var _shown: Dictionary = {}

var _sprites: Array[Node2D] = []
var _areas: Array[Control] = []
var _arrows: Array[TextureRect] = []
var _cards: Dictionary = {}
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
	_shown.clear()
	_battle = engine
	_sprites.clear()
	_areas.clear()
	_arrows.clear()
	_cards.clear()
	_shadows.clear()
	_tags.clear()
	_stop_bounces()
	for child: Node in get_children():
		child.queue_free()
	var units: Array = engine.result().units
	var solo: bool = units.size() == GameState.party_ids.size() + 1
	var foe_index: int = 0
	for unit: Dictionary in units:
		if unit.enemy:
			var point: Vector2 = Vector2(788, 414) if solo else Vector2(666, 320) + Vector2(264, 90) * foe_index
			_spawn_foe(unit, point, solo)
			foe_index += 1
		else:
			var hero: AnimatedSprite2D = AnimatedSprite2D.new()
			BattlePoses.configure(hero, unit.id)
			hero.flip_h = true
			hero.position = Vector2(193, 236) + Vector2(124, 153) * unit.slot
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
		if _cards.has(slot):
			var card: Panel = _cards[slot]
			area.position = Vector2(card.position.x, sprite.position.y * 2 - card.position.y)
			area.size = Vector2(card.size.x, card.position.y + card.size.y - area.position.y)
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
	motion.configure(_sprites, _shadows)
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


func _symbol_label(card: Panel, x: int, width: int) -> Label:
	var label: Label = _label(card, "", x, 52, width, 38)
	label.add_theme_font_size_override("font_size", 18)
	var symbol := TextureRect.new()
	symbol.name = "Symbol"
	symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	symbol.size = Vector2(24, 24)
	symbol.position = Vector2(-24, 7)
	symbol.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_child(symbol)
	return label


func _weakness(label: Label, tag: String, known: bool) -> void:
	label.text = GameConstants.BATTLE_TAGS[tag] if known else "?"
	var symbol: TextureRect = label.get_node("Symbol")
	var key: String = tag if known else "unknown"
	symbol.texture = get_theme_icon(key, &"Combat") if has_theme_icon(key, &"Combat") else null


func _spawn_foe(unit: Dictionary, point: Vector2, solo: bool) -> void:
	var data: Dictionary = DataManager.get_enemy(unit.id)
	var foe: Sprite2D = Sprite2D.new()
	foe.texture = DataManager.load_texture(data.sprite_path)
	foe.flip_h = not data.get("faces_left", false)
	foe.scale = Vector2.ONE * (0.82 if solo else 0.66)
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
	card.position = point - Vector2(126, 0)
	card.size = Vector2(252, 102)
	add_child(card)
	_cards[unit.slot] = card
	_shadows[unit.slot] = shadow
	var title: Label = _label(card, "", 8, 7, 236, 28)
	title.name = "Name"
	title.theme_type_variation = &"AccentLabel"
	title.add_theme_font_size_override("font_size", 18)
	var hp: ProgressBar = ProgressBar.new()
	hp.name = "HP"
	hp.theme_type_variation = &"EnemyBar"
	hp.show_percentage = false
	hp.max_value = unit.max_hp
	hp.position = Vector2(20, 40)
	hp.size = Vector2(212, 7)
	card.add_child(hp)
	var shield: Label = _symbol_label(card, 30, 73)
	shield.name = "Shield"
	var mark: AnimatedSprite2D = AnimatedSprite2D.new()
	mark.name = "Mark"
	mark.sprite_frames = preload("res://assets/sprites/windbell/battle/party_signals.tres")
	mark.position = Vector2(22, -21)
	mark.visible = false
	card.add_child(mark)
	var labels: Array[Label] = []
	for i: int in range(data.weaknesses.size()):
		labels.append(_symbol_label(card, 130 + i * 47, 20))
	_tags[unit.slot] = labels
	var banner: TextureRect = TextureRect.new()
	banner.name = "Intent"
	banner.position = Vector2(0, 98)
	banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.size = Vector2(252, 37)
	banner.texture = preload("res://assets/sprites/ui/atlas_ribbon.svg")
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(banner)
	var medal := TextureRect.new()
	medal.name = "Medal"
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	medal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	medal.position = Vector2(17, 3)
	medal.size = Vector2(30, 30)
	banner.add_child(medal)
	var line: Label = _label(banner, "", 48, 0, 169, 35)
	line.name = "Move"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.theme_type_variation = &"AccentLabel"
	line.add_theme_font_size_override("font_size", 17)


func _show_intent(card: Panel, slot: int) -> void:
	var banner: TextureRect = card.get_node("Intent")
	var id: String = _battle.enemy_intent(slot)
	banner.visible = not id.is_empty()
	banner.get_node("Medal").texture = get_theme_icon(id, &"Technique") if banner.visible and has_theme_icon(id, &"Technique") else null
	if banner.visible:
		var move: Dictionary = _battle.skill_info(id)
		var scope: String = "全体" if move.target == GameConstants.TARGET_ALL_ALLIES else "单体"
		var hits: String = " ×%d" % move.hits if move.hits > 1 else ""
		(banner.get_node("Move") as Label).text = "%s   ·   %s%s" % [scope, move.name, hits]


func _update_card(unit: Dictionary) -> void:
	var slot: int = unit.slot
	var card: Panel = _cards[slot]
	var title: Label = card.get_node("Name") as Label
	title.text = "%s   %d/%d" % [display_name(slot), unit.hp, unit.max_hp]
	(card.get_node("HP") as ProgressBar).value = unit.hp
	var shield: Label = card.get_node("Shield") as Label
	var mark: AnimatedSprite2D = card.get_node("Mark") as AnimatedSprite2D
	if unit.marked and not mark.visible:
		mark.play(&"mark_draw")
	mark.visible = unit.marked
	shield.get_node("Symbol").texture = get_theme_icon(&"guard" if unit.shield > 0 else &"broken", &"Combat")
	shield.text = "护盾  %d" % unit.shield if unit.shield > 0 else "BREAK"
	shield.theme_type_variation = &"Label" if unit.shield > 0 else &"AccentLabel"


func _impact(hits: Array) -> void:
	for hit: Dictionary in hits:
		if hit.has("damage"):
			_shown[hit.target] = hit
	var report: Dictionary = _battle.result()
	for slot: int in _cards:
		var unit: Dictionary = displayed_unit(slot)
		_update_card(unit)
		var tags: Array = DataManager.get_enemy(unit.id).weaknesses
		for i: int in tags.size():
			if tags[i] in report.known_weaknesses.get(unit.id, []):
				_weakness(_tags[slot][i], tags[i], true)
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
	var report: Dictionary = _battle.result()
	var preview: String = ""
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
		card.add_theme_stylebox_override("panel", get_theme_stylebox("panel", "BattleTarget" if highlighted else "EnemyPlaque"))
		_update_card(unit)
		var known: Array = report.known_weaknesses.get(unit.id, [])
		var details: PackedStringArray = []
		var tags: Array = DataManager.get_enemy(unit.id).weaknesses
		for index: int in range(tags.size()):
			var tag: String = tags[index]
			var label: Label = _tags[slot][index]
			var match_tag: bool = highlighted and tag in known and tag in attack_tags
			label.position.y = 52
			_weakness(label, tag, tag in known)
			label.theme_type_variation = &"AccentLabel" if match_tag else &"MutedLabel"
			if match_tag and unit.shield > 0:
				details.append(String(GameConstants.BATTLE_TAGS[tag]))
				var bounce: Tween = create_tween().set_loops()
				_bounces.append(bounce)
				bounce.tween_property(label, "position:y", 46.0, 0.28)
				bounce.tween_property(label, "position:y", 52.0, 0.28)
		if not highlighted or hits <= 0 or unit.shield == 0 or not group.is_empty():
			continue
		var forecast: Dictionary = _battle.shield_preview(slot, move, boost)
		if forecast.is_empty() or forecast.points == 0:
			continue
		if forecast.path:
			details.append("借道")
		if forecast.route:
			details.append("归途")
		if forecast.mastery:
			details.append("破甲")
		if forecast.rivet or forecast.mark:
			details.append("铆钉" if forecast.rivet else "红记")
		preview = "%s · 预计削盾 %d" % [" + ".join(details), forecast.points]
		if forecast.points >= unit.shield:
			preview += "  ·  可破防！"
	return preview


func display_name(slot: int) -> String:
	var unit: Dictionary = _battle.unit(slot)
	if not unit.enemy:
		return DataManager.get_character(unit.id).name
	var name_text: String = DataManager.get_enemy(unit.id).name
	if _sprites.size() > GameState.party_ids.size() + 1:
		name_text += " " + String.chr(65 + slot - GameState.party_ids.size())
	return name_text


func animate_action(event: Dictionary) -> void:
	_hide_pins()
	_stop_bounces()
	_shown.clear()
	for slot: int in _cards:
		_cards[slot].get_node("Intent").hide()
	motion.begin(_battle, event)
	EventBus.sfx_requested.emit(_action_sound(event), -6.0)


func _action_sound(event: Dictionary) -> String:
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
