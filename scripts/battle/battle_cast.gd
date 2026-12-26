class_name BattleCast
extends Control

signal target_pointed(slot: int, confirmed: bool)

var _sprites: Array[Node2D] = []
var _cards: Dictionary = {}
var _shadows: Dictionary = {}
var _tags: Dictionary = {}
var _battle: BattleEngine
var _focus: Label
var _bounces: Array[Tween] = []


func _stop_bounces() -> void:
	for tween: Tween in _bounces:
		tween.kill()
	_bounces.clear()


func setup(engine: BattleEngine) -> void:
	_battle = engine
	_sprites.clear()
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
			var point: Vector2 = Vector2(292, 414) if solo else Vector2(150, 320) + Vector2(264, 112) * foe_index
			_spawn_foe(unit, point, solo)
			foe_index += 1
		else:
			var hero: AnimatedSprite2D = AnimatedSprite2D.new()
			BattlePoses.configure(hero, unit.id)
			hero.position = Vector2(763, 236) + Vector2(124, 153) * unit.slot
			add_child(hero)
			hero.play("idle_left")
			_sprites.append(hero)
	_focus = _label(self, "", 0, 0, 120, 48)
	_focus.theme_type_variation = &"BattleCallout"
	_focus.text = "▼"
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
		area.mouse_entered.connect(_point.bind(slot))
		area.gui_input.connect(_on_target_input.bind(slot))
		add_child(area)


func _point(slot: int) -> void:
	target_pointed.emit(slot, false)


func _on_target_input(event: InputEvent, slot: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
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


func _spawn_foe(unit: Dictionary, point: Vector2, solo: bool) -> void:
	var data: Dictionary = DataManager.get_enemy(unit.id)
	var foe: Sprite2D = Sprite2D.new()
	foe.texture = DataManager.load_texture(data.sprite_path)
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
	card.add_theme_stylebox_override("panel", get_theme_stylebox("panel", "SubPanel"))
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
	hp.theme_type_variation = &"HealthBar"
	hp.show_percentage = false
	hp.max_value = unit.max_hp
	hp.position = Vector2(20, 40)
	hp.size = Vector2(212, 7)
	card.add_child(hp)
	var shield: Label = _label(card, "", 8, 52, 104, 38)
	shield.name = "Shield"
	var labels: Array[Label] = []
	for i: int in range(data.weaknesses.size()):
		labels.append(_label(card, "?", 112 + i * 39, 52, 37, 38))
	_tags[unit.slot] = labels


func refresh(target: int, attack_tags: Array, hits: int) -> String:
	_stop_bounces()
	var report: Dictionary = _battle.result()
	var preview: String = ""
	for unit: Dictionary in report.units:
		var slot: int = unit.slot
		_sprites[slot].visible = unit.hp > 0
		BattlePoses.rest(_sprites[slot], unit, report.outcome)
		if not unit.enemy:
			continue
		var card: Panel = _cards[slot]
		card.visible = unit.hp > 0
		_shadows[slot].visible = card.visible
		var title: Label = card.get_node("Name") as Label
		title.text = "%s   %d/%d" % [display_name(slot), unit.hp, unit.max_hp]
		(card.get_node("HP") as ProgressBar).value = unit.hp
		var shield: Label = card.get_node("Shield") as Label
		shield.text = "护盾  %d" % unit.shield if unit.shield > 0 else "BREAK"
		shield.theme_type_variation = &"Label" if unit.shield > 0 else &"AccentLabel"
		var known: Array = report.known_weaknesses.get(unit.id, [])
		var tags: Array = DataManager.get_enemy(unit.id).weaknesses
		for index: int in range(tags.size()):
			var tag: String = tags[index]
			var label: Label = _tags[slot][index]
			var match_tag: bool = target == slot and tag in known and tag in attack_tags
			label.position.y = 52
			label.text = GameConstants.BATTLE_TAGS[tag] if tag in known else "?"
			label.theme_type_variation = &"AccentLabel" if match_tag else &"MutedLabel"
			if match_tag and unit.shield > 0:
				preview = "命中「%s」 · 预计削盾 %d" % [label.text, mini(unit.shield, hits)]
				if hits >= unit.shield:
					preview += "  ·  可破防！"
				var bounce: Tween = create_tween().set_loops()
				_bounces.append(bounce)
				bounce.tween_property(label, "position:y", 46.0, 0.28)
				bounce.tween_property(label, "position:y", 52.0, 0.28)
	_focus.visible = target >= 0
	if target >= 0:
		_focus.position = _sprites[target].position - Vector2(60, 126 if _sprites.size() > 3 or target < 2 else 162)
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
	_focus.hide()
	var actor: Node2D = _sprites[event.actor]
	BattlePoses.act(actor, _battle.unit(event.actor), event)
	var start: Vector2 = actor.position
	var step: Tween = create_tween()
	step.tween_property(actor, "position:x", start.x + (42 if _battle.unit(event.actor).enemy else -42), 0.13)
	step.tween_property(actor, "position", start, 0.21)
	var totals: Dictionary = {}
	var critical: Array[int] = []
	var breaks: Array[int] = []
	for effect: Dictionary in event.effects:
		var target: int = effect.target
		var delta: int = int(effect.get("heal_hp", effect.get("heal_sp", 0))) - int(effect.get("damage", 0))
		totals[target] = int(totals.get(target, 0)) + delta
		if effect.get("critical", false) and target not in critical:
			critical.append(target)
		if effect.get("break", false):
			breaks.append(target)
	for slot: int in totals:
		var sprite: Node2D = _sprites[slot]
		var text: String = "%+d" % totals[slot] if totals[slot] != 0 else "侦查" if _battle.unit(slot).enemy else "+0"
		if slot in critical:
			text = "暴击 " + text
		var callout: Label = _label(self, text + ("  BREAK!" if slot in breaks else ""), 0, 0, 252, 56)
		callout.theme_type_variation = &"BattleCallout"
		callout.position = sprite.position - Vector2(126, 30)
		var tw: Tween = create_tween()
		tw.tween_interval(0.12)
		if totals[slot] < 0 and sprite is AnimatedSprite2D:
			tw.tween_callback(BattlePoses.hurt.bind(sprite, _battle.unit(slot).defending))
		tw.tween_property(sprite, "modulate", Color(2.3, 2.3, 2.3), 0.08)
		tw.tween_property(sprite, "modulate", Color.WHITE, 0.1)
		tw.parallel().tween_property(callout, "position:y", callout.position.y - 52, 0.36)
		tw.tween_property(callout, "modulate:a", 0.0, 0.16)
		tw.tween_callback(callout.queue_free)
	if not breaks.is_empty():
		EventBus.sfx_requested.emit("shield_break", -3.0)
	elif not totals.is_empty():
		EventBus.sfx_requested.emit("shield_hit" if totals.values()[0] < 0 else "confirm", -5.0)
