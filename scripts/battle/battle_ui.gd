class_name BattleUI
extends Control

signal pressure_changed(health: float, broken: bool)

class PartyRow:
	var portrait: TextureRect
	var name: Label
	var hp: Label
	var sp: Label
	var bp: Label
	var health: ProgressBar
	var spirit: ProgressBar
	var pips: Label
	var controls: Array[Control]
	var trail: float = 0.0
	var hold: float = 0.0

	func _init(panel: Panel, index: int) -> void:
		portrait = panel.get_node("Portrait%d" % index)
		name = panel.get_node("Name%d" % index)
		hp = panel.get_node("HP%d" % index)
		sp = panel.get_node("SP%d" % index)
		bp = panel.get_node("BP%d" % index)
		health = panel.get_node("Health%d" % index)
		spirit = panel.get_node("Spirit%d" % index)
		pips = panel.get_node("Pips%d" % index)
		controls = [portrait, name, hp, sp, bp, health, spirit, pips]


@onready var _primer: BattlePrimer = $Primer
@onready var _rare: PanelContainer = $Finish/Rare
@onready var _forecast := BattleForecast.new()
@onready var _continue_caption: String = $Finish/Panel/Close.text
@onready var _field: TextureRect = $Field/View/Greenfield
@onready var _default_field: Texture2D = _field.texture
@onready var feedback: CommandFeedback = $Feedback
@onready var cast: BattleCast = $Actors
@onready var log_text: Label = $Log/Text
@onready var status: Panel = $Status
@onready var plus: Button = $Status/Plus
@onready var minus: Button = $Status/Minus
@onready var _proceed: Button = $Status/Proceed
@onready var back: Button = $Status/Back
@onready var hint: Label = $Status/Hint

var battle: BattleEngine
var menu: GameConstants.BattleMenu
var shake_enabled: bool = true
var fast_forward: bool = false
var _party_rows: Array[PartyRow] = []
var _buttons: Array[Button] = []
var _options: Array[Dictionary] = []
var _click_menu: GameConstants.BattleMenu
var _revision: int = 0
var _pending: Dictionary[Button, int] = {}
var _index: int = 0
var _entry_index: int = 0
var _offset: int = 0
var _boost: int = 0
var _action: GameConstants.BattleAction
var _id: String = ""
var _last_action: String = ""
var _break_note: String
var _damage: Dictionary = {}
var _cut_in: Control
var _boss_banner: Control
var _boss_banner_time: float = 0.0
var _ex_event: Dictionary = {}
var _ex_time: float = 0.0
var _shine: float = 1.0
var _shake_time: float = 0.0
var _shake_duration: float = 0.0
var _shake_power: float = 0.0
var _finish_tween: Tween


func _ready() -> void:
	_forecast.name = "Forecast"
	$Commands.add_child(_forecast)
	for i: int in GameConstants.MAX_ACTIVE_PARTY:
		var row: PartyRow = PartyRow.new(status, i)
		row.health.draw.connect(_draw_party_trail.bind(row))
		_party_rows.append(row)
	$Finish/Panel/Rewards/Currency/Coin.texture = get_theme_icon(&"gold", &"Reward")
	$Finish/Panel/Rewards/Experience/Book.texture = get_theme_icon(&"exp", &"Reward")
	cast.impact.connect(_on_impact)
	cast.target_pointed.connect(_on_target_pointed)
	for i: int in range(GameConstants.BATTLE_COMMANDS.size()):
		var button: Button = $Commands.get_node("Option%d" % i) as Button
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		button.gui_input.connect(_hover.bind(i))
		_bind_command(button, _click.bind(i))
		var value := Label.new()
		value.name = "Value"
		value.add_theme_font_size_override("font_size", 18)
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		button.add_child(value)
		value.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		value.offset_right = -button.get_theme_stylebox("normal", "IconOrder").get_margin(SIDE_RIGHT)
		_buttons.append(button)
	for i: int in GameConstants.MAX_ACTIVE_PARTY:
		status.get_node("BP%d/Symbol" % i).texture = get_theme_icon(&"bp", &"Combat")
	$Status/Boost/Symbol.texture = get_theme_icon(&"boost", &"Combat")
	_bind_command(plus, _change_boost.bind(1))
	_bind_command(minus, _change_boost.bind(-1))
	_bind_command(back, _cancel)
	_bind_command(_proceed, _confirm)
	_bind_command($Commands/Prev, _page.bind(-1))
	_bind_command($Commands/Next, _page.bind(1))
	$Finish/Panel/Close.pressed.connect(_close)
	_rare.draw.connect(_draw_shine)
	EventBus.input_device_changed.connect(_refresh_prompts.unbind(1))
	_refresh_prompts()
	set_process(false)


func _refresh_prompts() -> void:
	var gp: bool = GameState.gamepad_mode
	minus.text = "%s  −" % InputPrompts.key(GameConstants.ACTION_BOOST_DEC, gp)
	plus.text = "%s  +" % InputPrompts.key(GameConstants.ACTION_BOOST_INC, gp)
	back.text = "返回 " + InputPrompts.bracket(GameConstants.ACTION_CANCEL, gp)
	$Primer/Fold.text = "收起\n" + InputPrompts.key(GameConstants.ACTION_PATH_ACTION, gp)
	if not visible or battle == null:
		return
	if menu < GameConstants.BattleMenu.RESOLVING and not _options.is_empty():
		_preview()
	elif menu == GameConstants.BattleMenu.RESULT:
		_update_finish_close_label()


func _update_finish_close_label() -> void:
	var key: String = InputPrompts.key(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)
	if battle != null and battle.outcome == GameConstants.BattleOutcome.DEFEAT:
		var destination: String = DataManager.get_room(DataManager.battle_rules.defeat.room).name
		$Finish/Panel/Close.text = "%s   返回%s" % [key, destination]
	else:
		$Finish/Panel/Close.text = "%s   继续旅程" % key if GameState.gamepad_mode else _continue_caption


func _bind_command(button: Button, action: Callable) -> void:
	button.button_down.connect(_start_press.bind(button))
	button.pressed.connect(_finish_press.bind(button, action))


func _start_press(button: Button) -> void:
	_pending[button] = _revision


func _finish_press(button: Button, action: Callable) -> void:
	var current: bool = _pending.get(button, _revision) == _revision
	_pending.erase(button)
	if current and not button.disabled and button.is_visible_in_tree() and menu < GameConstants.BattleMenu.RESOLVING:
		action.call()


func handle_pointer(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if event.double_click and _click_menu != menu:
			get_viewport().set_input_as_handled()
			return
		_click_menu = menu
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			_cancel()
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if menu < GameConstants.BattleMenu.RESOLVING:
				_select(posmod(_index + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), _options.size()))
		_:
			return
	get_viewport().set_input_as_handled()


func _battlefield(encounter_id: String) -> Texture2D:
	for room: Dictionary in DataManager.rooms.values():
		if not has_theme_icon(room.id, &"Battlefield"):
			continue
		for marker: Dictionary in room.get("encounters", []):
			if marker.id == encounter_id:
				return get_theme_icon(room.id, &"Battlefield")
	return _default_field


func open(engine: BattleEngine) -> void:
	if is_instance_valid(_cut_in):
		_cut_in.queue_free()
	if is_instance_valid(_boss_banner):
		_boss_banner.queue_free()
	_boss_banner_time = 0.0
	if _finish_tween != null and _finish_tween.is_valid():
		_finish_tween.kill()
	_reset_shake()
	_ex_event.clear()
	battle = engine
	_primer.begin(GameState.take_battle_lessons(battle))
	var encounter_id: String = battle.result().encounter_id
	_field.texture = _battlefield(encounter_id)
	_break_note = DataManager.get_encounter(encounter_id).get("story", {}).get("first_break", "")
	feedback.reset()
	_rare.hide()
	$Finish.hide()
	$Finish/Panel.scale = Vector2.ONE
	$Finish/Panel.modulate = Color.WHITE
	show()
	_layout_party_rows(GameState.party_ids.size())
	cast.setup(battle)
	for i: int in _party_rows.size():
		if i < GameState.party_ids.size():
			var initial_unit: Dictionary = battle.unit(i)
			_party_rows[i].health.max_value = initial_unit.max_hp
			_party_rows[i].health.value = initial_unit.hp
			_party_rows[i].trail = float(initial_unit.hp)
			_party_rows[i].hold = 0.0
	log_text.text = "%s 先手" % cast.display_name(battle.current_actor())
	if not battle.opening_reveal.is_empty():
		log_text.text = "制图师护目镜　·　看破弱点「%s」" % GameConstants.BATTLE_TAGS.get(battle.opening_reveal, battle.opening_reveal)
	_last_action = log_text.text
	set_process(true)
	_next_turn()


func _playback_scale() -> float:
	if fast_forward or Input.is_action_pressed(GameConstants.ACTION_SPRINT):
		return 1.75
	return 1.0


func _process(delta: float) -> void:
	_tick_shake(delta)
	_tick_party_trails(delta)
	cast.tick_feedback(delta)
	if is_instance_valid(_boss_banner):
		_boss_banner_time += delta
		_boss_banner.modulate.a = clampf(minf(_boss_banner_time * 6.5, (1.65 - _boss_banner_time) * 4.5), 0.0, 1.0)
		if _boss_banner_time >= 1.65:
			_boss_banner.queue_free()
			_boss_banner = null
	if _rare.visible and _shine < 1.0:
		_shine = minf(1.0, _shine + delta / 0.65)
		_rare.queue_redraw()
	var speed: float = _playback_scale()
	if not _ex_event.is_empty():
		_ex_time += delta * speed
		var banner: Control = _cut_in.get_node("Banner") as Control
		banner.position.x = 24.0 - 110.0 * pow(1.0 - minf(1.0, _ex_time * 5.2), 3)
		_cut_in.modulate.a = clampf(minf(_ex_time * 8.0, (1.3 - _ex_time) * 6.0), 0.0, 1.0)
		if _ex_time >= 1.3:
			_cut_in.queue_free()
			cast.animate_action(_ex_event)
			_ex_event = {}
		return
	if menu != GameConstants.BattleMenu.RESOLVING:
		cast.motion.breathe(delta)
	else:
		if speed > 1.0 and hint.text.is_empty():
			hint.text = "▶▶ 加速中"
		elif is_equal_approx(speed, 1.0) and hint.text == "▶▶ 加速中":
			hint.text = ""
		if cast.advance(delta * speed):
			_next_turn()


func _draw_party_trail(row: PartyRow) -> void:
	if row.health.max_value <= 0.0 or row.trail <= row.health.value + 0.01:
		return
	var left: float = roundf(row.health.size.x * clampf(row.health.value / row.health.max_value, 0.0, 1.0))
	var right: float = roundf(row.health.size.x * clampf(row.trail / row.health.max_value, 0.0, 1.0))
	if right - left < 1.0:
		return
	row.health.draw_rect(Rect2(left, 1.0, right - left, maxf(1.0, row.health.size.y - 2.0)), Color("ffd97d", 0.92))
	row.health.draw_rect(Rect2(right - 1.0, 1.0, 1.0, maxf(1.0, row.health.size.y - 2.0)), Color("fff7db", 0.95))


func _tick_party_trails(delta: float) -> void:
	for row: PartyRow in _party_rows:
		if not row.health.visible or row.trail <= row.health.value:
			continue
		var wait: float = minf(row.hold, delta)
		row.hold -= wait
		var drain: float = delta - wait
		if drain > 0.0:
			var rate: float = maxf(row.health.max_value * 0.95, (row.trail - row.health.value) * 5.2)
			row.trail = move_toward(row.trail, row.health.value, rate * drain)
			row.health.queue_redraw()


func _trigger_shake(power: float, duration: float) -> void:
	if not shake_enabled or power <= 0.0:
		return
	if power >= _shake_power or _shake_time <= 0.0:
		_shake_power = power
		_shake_duration = duration
		_shake_time = duration


func _tick_shake(delta: float) -> void:
	if _shake_time <= 0.0:
		return
	_shake_time = maxf(0.0, _shake_time - delta)
	if _shake_time <= 0.0:
		_reset_shake()
		return
	var decay: float = _shake_time / maxf(0.001, _shake_duration)
	var phase: float = _shake_time * 92.0
	var shift := Vector2(roundf(sin(phase) * _shake_power * decay), roundf(cos(phase * 1.27) * _shake_power * 0.65 * decay))
	$Field.position = shift
	cast.position = shift


func _reset_shake() -> void:
	_shake_time = 0.0
	_shake_duration = 0.0
	_shake_power = 0.0
	$Field.position = Vector2.ZERO
	cast.position = Vector2.ZERO


func _next_turn() -> void:
	_update_status()
	if battle.outcome != GameConstants.BattleOutcome.ACTIVE:
		_finish()
		return
	_boost = 0
	_id = ""
	var slot: int = battle.current_actor()
	if battle.unit(slot).enemy:
		cast.refresh(slot, [], 0)
		_resolve(battle.enemy_step())
	else:
		_primer.prepare(battle)
		_build_menu(GameConstants.BattleMenu.COMMAND)


func _order_text(order: Array[int], current_round: bool) -> String:
	var parts: PackedStringArray = []
	var trio: bool = battle.result().units.size() == GameState.party_ids.size() + 3
	for i: int in order.size():
		var slot: int = order[i]
		var enemy: bool = battle.unit(slot).enemy
		var title: String = cast.display_name(slot)
		if trio and enemy:
			title = title.right(1)
		if current_round and i == 0:
			var lead_color: String = "#ffb08a" if enemy else "#ffe588"
			parts.append("[color=%s][b]◆ %s[/b][/color]" % [lead_color, title])
		else:
			var tint: String = ("#ff9c82" if enemy else "#9cf0c6") if current_round else ("#d08976" if enemy else "#90c8b0")
			parts.append("[color=%s]%s[/color]" % [tint, title])
	return " [color=#b08858]›[/color] ".join(parts)


func _update_status() -> void:
	$Top/Round.text = "第%d轮" % battle.round_number
	$Top/Current.text = "[color=#f5cf87]当前[/color]  " + _order_text(battle.turn_order(), true)
	$Top/Next.text = "[color=#bfa17a]下轮[/color]  " + _order_text(battle.next_order(), false)
	var active: int = battle.current_actor()
	$Status/Active.visible = active >= 0 and not battle.unit(active).enemy
	var layout: Dictionary = _party_layout(GameState.party_ids.size())
	$Status/Active.position.y = float(layout.top) + maxi(active, 0) * float(layout.step)
	$Status/Active.size.y = float(layout.height)
	_update_party()


func _party_layout(count: int) -> Dictionary:
	if count <= 2:
		return {"top": 13.0, "step": 77.0, "height": 77.0, "face": 69.0, "text_x": 111.0, "hp_x": 228.0, "sp_x": 411.0, "hp_w": 240.0, "sp_x_bar": 368.0, "sp_w": 137.0, "bar_y": 44.0, "bar_h": 13.0, "pip_y": 34.0, "font": 19, "pip_font": 21, "hint_y": 179.0}
	if count == 3:
		return {"top": 8.0, "step": 56.0, "height": 54.0, "face": 44.0, "text_x": 82.0, "hp_x": 200.0, "sp_x": 384.0, "hp_w": 258.0, "sp_x_bar": 356.0, "sp_w": 149.0, "bar_y": 32.0, "bar_h": 11.0, "pip_y": 24.0, "font": 17, "pip_font": 18, "hint_y": 180.0}
	return {"top": 6.0, "step": 44.0, "height": 42.0, "face": 36.0, "text_x": 72.0, "hp_x": 188.0, "sp_x": 374.0, "hp_w": 268.0, "sp_x_bar": 354.0, "sp_w": 151.0, "bar_y": 25.0, "bar_h": 9.0, "pip_y": 18.0, "font": 15, "pip_font": 16, "hint_y": 184.0}


func _layout_party_rows(count: int) -> void:
	var lay: Dictionary = _party_layout(count)
	hint.position.y = float(lay.hint_y)
	hint.size.y = 228.0 - float(lay.hint_y)
	for i: int in _party_rows.size():
		var row: PartyRow = _party_rows[i]
		var y: float = float(lay.top) + i * float(lay.step)
		var face: float = float(lay.face)
		row.portrait.position = Vector2(26.0, y + (float(lay.height) - face) * 0.5)
		row.portrait.size = Vector2(face, face)
		row.name.position = Vector2(float(lay.text_x), y + 4.0)
		row.name.size = Vector2(float(lay.hp_x) - float(lay.text_x) - 6.0, 26.0)
		row.name.add_theme_font_size_override("font_size", int(lay.font) + 1)
		row.hp.position = Vector2(float(lay.hp_x), y + 4.0)
		row.hp.size = Vector2(float(lay.sp_x) - float(lay.hp_x) - 4.0, 26.0)
		row.hp.add_theme_font_size_override("font_size", int(lay.font))
		row.sp.position = Vector2(float(lay.sp_x), y + 4.0)
		row.sp.size = Vector2(140.0, 26.0)
		row.sp.add_theme_font_size_override("font_size", int(lay.font))
		row.bp.position = Vector2(526.0, y + 3.0)
		row.bp.size = Vector2(157.0, 24.0)
		row.bp.add_theme_font_size_override("font_size", int(lay.font) - 1)
		row.health.position = Vector2(float(lay.text_x), y + float(lay.bar_y))
		row.health.size = Vector2(float(lay.hp_w), float(lay.bar_h))
		row.spirit.position = Vector2(float(lay.sp_x_bar), y + float(lay.bar_y))
		row.spirit.size = Vector2(float(lay.sp_w), float(lay.bar_h))
		row.pips.position = Vector2(529.0, y + float(lay.pip_y))
		row.pips.size = Vector2(144.0, 26.0)
		row.pips.add_theme_font_size_override("font_size", int(lay.pip_font))


func _update_party() -> void:
	for i: int in _party_rows.size():
		var row: PartyRow = _party_rows[i]
		var present: bool = i < GameState.party_ids.size()
		for control: Control in row.controls:
			control.visible = present
		if not present:
			continue
		var unit: Dictionary = cast.displayed_unit(i)
		var hero: Dictionary = DataManager.get_character(unit.id)
		row.portrait.texture = DataManager.load_texture(hero.portrait)
		row.name.text = String(hero.name) + (" 火%d" % unit.heat if unit.heat else "")
		var health: String = "HP  %d / %d" % [unit.hp, unit.max_hp]
		if unit.barrier:
			health = "%d/%d  盾%d" % [unit.hp, unit.max_hp, unit.barrier]
		row.hp.text = health
		row.sp.text = "SP  %d / %d" % [unit.sp, unit.max_sp]
		var critical: bool = unit.hp * 4 <= unit.max_hp
		row.health.theme_type_variation = &"CriticalBar" if critical else &"HealthBar"
		row.hp.theme_type_variation = &"WarningLabel" if critical else &"HealthValue"
		row.sp.theme_type_variation = &"WarningLabel" if unit.sp * 4 <= unit.max_sp else &"SpiritValue"
		row.bp.text = "BP   %d" % unit.bp
		row.pips.text = "◆".repeat(unit.bp) + "◇".repeat(int(DataManager.battle_rules.bp_cap) - unit.bp)
		var hp_now: float = float(unit.hp)
		if hp_now < row.health.value:
			row.trail = maxf(row.trail, row.health.value)
			row.hold = 0.14
		elif hp_now > row.trail:
			row.trail = hp_now
			row.hold = 0.0
		row.health.max_value = unit.max_hp
		row.health.value = unit.hp
		row.health.queue_redraw()
		row.spirit.max_value = maxi(1, unit.max_sp)
		row.spirit.value = unit.sp


func _build_menu(next: GameConstants.BattleMenu, selection: int = 0) -> void:
	menu = next
	$Commands/Action.hide()
	_options.clear()
	var unit: Dictionary = battle.unit(battle.current_actor())
	var hero: Dictionary = DataManager.get_character(unit.id)
	match menu:
		GameConstants.BattleMenu.COMMAND:
			$Commands/Title.text = hero.name
			for command: GameConstants.BattleAction in GameConstants.BATTLE_COMMANDS:
				var text: String = GameConstants.COMMAND_NAMES[command]
				var locked: bool = command == GameConstants.BattleAction.ESCAPE and is_zero_approx(battle.escape_chance())
				_options.append({"text": text, "command": command, "locked": locked})
		GameConstants.BattleMenu.SKILL:
			$Commands/Title.text = "选择技能"
			for id: String in unit.skills:
				var skill: Dictionary = battle.skill_info(id)
				var rank: String = ["", "", " Ⅱ", " Ⅲ", " Ⅳ", " Ⅴ"][int(skill.get("rank", 1))]
				var text: String = skill.name + rank
				var locked: bool = unit.sp < skill.sp_cost or skill.has("unavailable")
				if skill.has("line"):
					text = ("觉醒 " if unit.awakened else "EX ") + text
					locked = locked or unit.ex_used or unit.bp < GameConstants.EX_BP
				if skill.get("technique") == "cover":
					locked = locked or not _has_companion(unit.slot)
				_options.append({"text": text, "value": "%d SP" % skill.sp_cost, "id": id, "locked": locked})
		GameConstants.BattleMenu.ITEM:
			$Commands/Title.text = GameConstants.COMMAND_NAMES[GameConstants.BattleAction.ITEM]
			var report: Dictionary = battle.result()
			var inventory: Dictionary = report.inventory
			if report.reserved:
				inventory[report.reserved] -= 1
			for id: String in inventory:
				var item: Dictionary = DataManager.get_item(id)
				if inventory[id] > 0 and item.get("battle_effect") is Dictionary:
					_options.append({"text": item.name, "value": "×%d" % inventory[id], "id": id})
			if _options.is_empty():
				_options.append({"text": "没有可用道具", "locked": true})
		GameConstants.BattleMenu.TARGET:
			$Commands/Title.text = "选择目标"
			var move: Dictionary = battle.skill_info(_id)
			var group: String = move.get("target", "")
			if move.has("supplies"):
				_mail_targets(move)
			elif move.get("technique") == "counter":
				_options.append({"text": cast.display_name(unit.slot), "target": unit.slot})
			elif group in [GameConstants.TARGET_ALL_ALLIES, GameConstants.TARGET_ALL_ENEMIES]:
				_options.append({"text": "敌方全体" if group == GameConstants.TARGET_ALL_ENEMIES else "我方全体", "target": -1, "group": group})
			else:
				for candidate: Dictionary in battle.result().units:
					if candidate.slot in move.get("denied", []) or (candidate.slot == unit.slot and move.get("technique") == "cover"):
						continue
					if candidate.hp > 0 and candidate.enemy == (_action != GameConstants.BattleAction.ITEM and group != GameConstants.TARGET_SINGLE_ALLY):
						_options.append({"text": cast.display_name(candidate.slot), "target": candidate.slot})
	if next == GameConstants.BattleMenu.TARGET and _action == GameConstants.BattleAction.ITEM:
		var kind: String = DataManager.get_item(_id).battle_effect.type
		var lowest: float = 1.0
		for i: int in _options.size():
			var ally: Dictionary = battle.unit(_options[i].target)
			var ratio: float = float(ally.hp) / ally.max_hp if kind == GameConstants.HEAL_HP else float(ally.sp) / maxi(1, ally.max_sp)
			if ratio < lowest:
				lowest = ratio
				selection = i
	_select(clampi(selection, 0, _options.size() - 1), true)


func _mail_targets(move: Dictionary) -> void:
	for item: String in move.supplies:
		var label: String = DataManager.get_item(item).name
		if move.target == GameConstants.TARGET_ALL_ALLIES:
			_options.append({"text": label, "supply": item, "target": -1, "group": move.target})
			continue
		for ally: Dictionary in battle.result().units:
			if not ally.enemy and ally.hp > 0:
				_options.append({"text": label + " → " + cast.display_name(ally.slot), "supply": item, "target": ally.slot})


func _select(i: int, entering: bool = false) -> void:
	if menu >= GameConstants.BattleMenu.RESOLVING or i < 0 or i >= _options.size():
		return
	if not entering and i == _index:
		return
	_index = i
	_offset = i - i % _buttons.size()
	var paged: bool = _options.size() > _buttons.size()
	$Commands/Prev.visible = paged
	$Commands/Next.visible = paged
	if paged:
		var title: String = "技能" if menu == GameConstants.BattleMenu.SKILL else GameConstants.COMMAND_NAMES[GameConstants.BattleAction.ITEM]
		$Commands/Title.text = "%s  %d / %d" % [title, floori(float(i) / _buttons.size()) + 1, ceili(float(_options.size()) / _buttons.size())]
	for j: int in range(_buttons.size()):
		var button: Button = _buttons[j]
		var row: int = _offset + j
		button.visible = row < _options.size()
		if button.visible:
			_present_option(button, _options[row], i == row)
	feedback.mark(_buttons[_index - _offset])
	_preview()


func _present_option(button: Button, choice: Dictionary, selected: bool) -> void:
	var id: StringName = choice.get("id", "")
	var group: StringName = &"Technique" if menu == GameConstants.BattleMenu.SKILL else &"Item"
	if menu == GameConstants.BattleMenu.COMMAND:
		group = &"Command"
		id = GameConstants.BattleAction.find_key(choice.command)
	button.icon = get_theme_icon(id, group) if not id.is_empty() and has_theme_icon(id, group) else null
	button.disabled = choice.get("locked", false)
	button.text = choice.text
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
	var value: Label = button.get_node("Value")
	value.text = choice.get("value", "")
	value.theme_type_variation = &"TurnLabel" if selected else &"InkNote"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT if button.icon else HORIZONTAL_ALIGNMENT_CENTER
	if button.icon:
		button.theme_type_variation = &"IconChosen" if selected else &"IconOrder"
	else:
		button.theme_type_variation = &"OrderChosen" if selected else &"Order"
	button.add_theme_font_size_override("font_size", 20)
	if not value.text.is_empty():
		var available: float = button.size.x - button.get_theme_stylebox("normal").get_minimum_size().x
		available -= button.get_theme_constant("icon_max_width") + button.get_theme_constant("h_separation") + value.get_minimum_size().x + 6
		var font: Font = button.get_theme_font("font")
		var points: int = button.get_theme_font_size("font_size")
		while points > 16 and font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > available:
			points -= 1
		button.add_theme_font_size_override("font_size", points)


func _has_companion(slot: int) -> bool:
	for candidate: Dictionary in battle.result().units:
		if not candidate.enemy and candidate.hp > 0 and candidate.slot != slot:
			return true
	return false


func _preview(pulse: bool = false) -> void:
	_revision += 1
	var choice: Dictionary = _options[_index]
	var command: GameConstants.BattleAction = choice.get("command", _action)
	var data_id: String = choice.get("id", _id)
	var actor: int = battle.current_actor()
	var unit: Dictionary = battle.unit(actor)
	var tags: Array = []
	var hits: int = 0
	var can_boost: bool = false
	match command:
		GameConstants.BattleAction.ATTACK:
			can_boost = true
			tags = [DataManager.get_character(unit.id).weapon_type]
			hits = 1 + _boost
			hint.text = "命中弱点时削盾 1 点" if hits == 1 else "连击 %d 次　命中弱点时每击削盾 1 点" % hits
			if unit.basic_element:
				tags.append(unit.basic_element)
				hint.text = "攻击 %d 次　·　命中武器或%s弱点，每击削盾 1 点" % [hits, GameConstants.BATTLE_TAGS[unit.basic_element]]
		GameConstants.BattleAction.SKILL:
			var skill: Dictionary = battle.skill_info(data_id)
			can_boost = not skill.has("line") and (skill.get("hits", 0) > 0 or skill.has("heal_hp") or skill.get("technique") == "captain_shanty")
			if skill.is_empty():
				hint.text = "可用 SP　%d / %d" % [unit.sp, unit.max_sp]
			else:
				hits = skill.hits
				tags = [skill.weapon_type, skill.element]
				hint.text = "SP 不足　还差 %d 点" % (skill.sp_cost - unit.sp) if unit.sp < skill.sp_cost else skill.description
		GameConstants.BattleAction.ITEM:
			var effect: Variant = DataManager.get_item(data_id).get("battle_effect")
			hint.text = "恢复单名队员的 HP 或 SP"
			if effect is Dictionary:
				hint.text = "回复 %d %s" % [effect.value, "HP" if effect.type == GameConstants.HEAL_HP else "SP"]
		GameConstants.BattleAction.DEFEND:
			var recovery: String = "回 %d SP，" % unit.defend_sp if unit.defend_sp else ""
			hint.text = "%s伤害减半后每击再挡 %d 点，下一轮先出手。" % [recovery, unit.combat.block]
		GameConstants.BattleAction.ESCAPE:
			hint.text = "无法从本场战斗撤退。" if choice.locked else "撤退成功率 %d%%，失败将消耗本次行动。" % roundi(battle.escape_chance() * 100.0)
	$Commands/Notes.hide()
	_forecast.hide()
	var group: String = choice.get("group", "")
	var locked: bool = choice.get("locked", false)
	can_boost = can_boost and not locked
	var preview: String = cast.refresh(choice.get("target", actor), tags, hits, group, data_id, 0 if locked else _boost)
	if group == GameConstants.TARGET_ALL_ENEMIES and hits > 0:
		_forecast.shields(battle, cast)
	log_text.text = _last_action
	if menu == GameConstants.BattleMenu.SKILL and unit.signature:
		var parts: PackedStringArray = [cast.display_name(actor), unit.signature]
		if unit.parcel:
			parts.append(DataManager.get_item(unit.parcel).name)
		if unit.focus >= 0:
			parts.append(cast.display_name(unit.focus))
		log_text.text = "   ·   ".join(parts)
	hint.theme_type_variation = &"WarningLabel" if locked else &""
	if menu == GameConstants.BattleMenu.TARGET:
		var move: String = GameConstants.COMMAND_NAMES[command]
		if command == GameConstants.BattleAction.SKILL:
			var selected: Dictionary = battle.skill_info(data_id)
			move = "%s   %d SP" % [selected.name, selected.sp_cost]
			if selected.has("heal_hp"):
				_preview_meal(selected, choice.target, unit)
		elif command == GameConstants.BattleAction.ITEM:
			move = DataManager.get_item(data_id).name
			_preview_supply(data_id, choice.target)
		log_text.text = "%s     ·     %s      →      %s" % [cast.display_name(actor), move, choice.text]
	if not locked and group.is_empty() and preview != "":
		hint.text = "◆  " + preview
		hint.theme_type_variation = &"AccentLabel"
	elif group.is_empty() and menu == GameConstants.BattleMenu.TARGET and hits > 0:
		hint.text = "目标已破防，伤害提升！" if battle.unit(choice.target).shield == 0 else "无已知弱点匹配"
		if command == GameConstants.BattleAction.ATTACK:
			var damage: String = GameConstants.BATTLE_TAGS[tags[0]]
			if unit.basic_element:
				damage += " / " + String(GameConstants.BATTLE_TAGS[unit.basic_element])
			hint.text = "%s伤害 ×%d　%s" % [damage, hits, hint.text]
	var shown: Dictionary = battle.skill_info(data_id)
	if shown.get("technique") == "captain_shanty":
		hint.text = "全队伤害 +10%　速度 +5　持续 %d 轮" % (2 + _boost) if not locked else hint.text
	if menu == GameConstants.BattleMenu.TARGET and shown.get("technique") == "pocket_check":
		var tag: String = battle.unit(choice.target).price_tag
		hint.text = "胜利时额外获得 " + DataManager.get_item(tag).name if tag else "没有可取的货签，本次只造成伤害。"
	if menu == GameConstants.BattleMenu.TARGET and choice.has("supply"):
		hint.text = "送达时才扣除补给，未送达则退回。"
	if shown.has("unavailable"):
		hint.text = shown.unavailable
	if shown.get("technique") == "cover" and not _has_companion(actor):
		hint.text = "眼下没有同伴需要代挡。"
	if shown.has("line") and (menu != GameConstants.BattleMenu.TARGET or not shown.has("heal_hp")):
		var count: String = "EX 绝技"
		if unit.id == "raine":
			count = "弱点 %d/3" % mini(3, unit.discoveries)
		elif unit.id == "hilda":
			count = "代挡 %d/2" % mini(2, unit.guards)
		hint.text = "本场已用过 EX" if unit.ex_used else "%s · %s" % [count, shown.description]
		if not unit.ex_used and (unit.bp < GameConstants.EX_BP or unit.sp < shown.sp_cost):
			hint.text = "需要 3 BP 和 %d SP    ·    %s" % [shown.sp_cost, count]
	if locked and menu == GameConstants.BattleMenu.ITEM:
		hint.text = "战后可到薄荷药房补充药汤和茶"
	_primer.preview(menu, command == GameConstants.BattleAction.ATTACK, unit.bp, _boost)
	_show_controls(command, locked, can_boost, shown.has("line"), unit.bp)
	feedback.charge(cast.feet(actor), _boost if can_boost else 0, pulse)


func _preview_meal(skill: Dictionary, target: int, unit: Dictionary) -> void:
	var preview: Dictionary = battle.recovery_preview(skill.id, target, _boost)
	if preview.is_empty():
		return
	if preview.turns > 0:
		hint.text = "接下来 %d 轮，每轮最多回复 %d HP" % [preview.turns, preview.soup]
		var first: Dictionary = preview.gains[target]
		if first.hp > 0 or first.barrier > 0:
			_forecast.recovery(cast, preview.gains, _options.size())
		return
	var useful: bool = _forecast.recovery(cast, preview.gains, _options.size())
	if not useful and not skill.has("line"):
		hint.theme_type_variation = &"WarningLabel"
		var who: String = "全队" if preview.gains.size() > 1 else cast.display_name(unit.slot)
		hint.text = "%s HP 已满，仍会消耗 %d SP" % [who, skill.sp_cost]
		if _boost > 0:
			hint.text += "、%d BP" % _boost
	elif skill.get("technique") == "share" and preview.gains.size() == 1:
		hint.text = "只有一人还能战斗，另一份无法分出。"
	if preview.heat != unit.heat:
		if useful:
			hint.text = "为全队回复体力"
		hint.text += "    留火 %d → %d" % [unit.heat, preview.heat]


func _preview_supply(id: String, target: int) -> void:
	var preview: Dictionary = battle.recovery_preview(id, target)
	if preview.is_empty():
		return
	var gain: Dictionary = preview.gains[target]
	var ally: Dictionary = battle.unit(target)
	var health: bool = DataManager.get_item(id).battle_effect.type == GameConstants.HEAL_HP
	var current: int = ally.hp if health else ally.sp
	var maximum: int = ally.max_hp if health else ally.max_sp
	var after: int = current + int(gain.hp if health else gain.sp)
	hint.text = "%s   %d → %d  /  %d" % ["HP" if health else "SP", current, after, maximum]
	if not health and gain.hp > 0:
		hint.text += "    额外回复 %d HP" % gain.hp
	elif current == maximum:
		hint.text += "    已满，仍会消耗道具"
		hint.theme_type_variation = &"WarningLabel"


func _show_controls(command: GameConstants.BattleAction, locked: bool, can_boost: bool, special: bool, bp: int) -> void:
	back.visible = menu != GameConstants.BattleMenu.COMMAND
	back.disabled = not back.visible
	var limit: int = mini(bp, DataManager.battle_rules.damage_boost.size() - 1)
	plus.visible = can_boost and limit > 0
	minus.visible = plus.visible
	plus.disabled = not plus.visible or _boost >= limit
	minus.disabled = not minus.visible or _boost <= 0
	for button: Button in [plus, minus]:
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled else Control.CURSOR_POINTING_HAND
	$Status/Boost/Symbol.visible = plus.visible
	$Status/Boost.text = ""
	if can_boost:
		$Status/Boost.text = "蓄力 %d BP" % _boost if limit > 0 else "BP 已用尽"
	elif special and not locked:
		$Status/Boost.text = "EX · %d BP" % GameConstants.EX_BP
	_proceed.visible = not locked
	if locked:
		return
	var verb: String = "选择目标"
	if menu == GameConstants.BattleMenu.TARGET:
		match command:
			GameConstants.BattleAction.ITEM:
				verb = "使用道具"
			GameConstants.BattleAction.SKILL:
				verb = "施放技能"
			GameConstants.BattleAction.ATTACK:
				verb = "发动攻击"
	elif menu == GameConstants.BattleMenu.COMMAND:
		match command:
			GameConstants.BattleAction.SKILL:
				verb = "查看技能"
			GameConstants.BattleAction.ITEM:
				verb = "查看道具"
			GameConstants.BattleAction.DEFEND:
				verb = "立即防御"
			GameConstants.BattleAction.ESCAPE:
				verb = "尝试撤退"
	_proceed.text = "%s  %s" % [verb, InputPrompts.bracket(GameConstants.ACTION_INTERACT, GameState.gamepad_mode)]


func _change_boost(delta: int) -> void:
	if menu >= GameConstants.BattleMenu.RESOLVING or (plus.disabled if delta > 0 else minus.disabled):
		return
	_boost += delta
	EventBus.sfx_requested.emit("boost_up" if delta > 0 else "cursor", -5.0)
	_preview(true)


func _on_target_pointed(slot: int, confirmed: bool) -> void:
	if menu != GameConstants.BattleMenu.TARGET or _options[_index].has("supply"):
		return
	for i: int in range(_options.size()):
		var group: String = _options[i].get("group", "")
		var matches: bool = not group.is_empty() and battle.unit(slot).enemy == (group == GameConstants.TARGET_ALL_ENEMIES)
		if _options[i].target == slot or matches:
			_select(i)
			if confirmed:
				_confirm()
			return


func _hover(event: InputEvent, i: int) -> void:
	if event is InputEventMouseMotion and not event.relative.is_zero_approx() and _offset + i != _index:
		_select(_offset + i)


func _page(direction: int) -> void:
	var pages: int = ceili(float(_options.size()) / _buttons.size())
	_select(posmod(floori(float(_offset) / _buttons.size()) + direction, pages) * _buttons.size())


func _click(i: int) -> void:
	_select(_offset + i)
	_confirm()


func _confirm() -> void:
	if menu == GameConstants.BattleMenu.RESULT:
		_close()
		return
	if menu == GameConstants.BattleMenu.RESOLVING:
		return
	if _options[_index].get("locked", false):
		EventBus.sfx_requested.emit("invalid", -9.0)
		return
	var choice: Dictionary = _options[_index]
	var opens_menu: bool = menu in [GameConstants.BattleMenu.SKILL, GameConstants.BattleMenu.ITEM]
	if menu == GameConstants.BattleMenu.COMMAND:
		opens_menu = choice.command in [GameConstants.BattleAction.ATTACK, GameConstants.BattleAction.SKILL, GameConstants.BattleAction.ITEM]
	if opens_menu:
		EventBus.sfx_requested.emit("confirm", -11.0)
	match menu:
		GameConstants.BattleMenu.COMMAND:
			_action = choice.command
			_id = ""
			match _action:
				GameConstants.BattleAction.ATTACK:
					_build_menu(GameConstants.BattleMenu.TARGET)
				GameConstants.BattleAction.SKILL:
					_build_menu(GameConstants.BattleMenu.SKILL)
				GameConstants.BattleAction.ITEM:
					_boost = 0
					_build_menu(GameConstants.BattleMenu.ITEM)
				_:
					_resolve(battle.act(_action))
		GameConstants.BattleMenu.SKILL, GameConstants.BattleMenu.ITEM:
			_entry_index = _index
			_id = choice.id
			var skill: Dictionary = battle.skill_info(_id)
			if skill.has("line"):
				_boost = GameConstants.EX_BP
			elif skill.get("hits", 0) == 0 and not skill.has("heal_hp") and skill.get("technique") != "captain_shanty":
				_boost = 0
			_build_menu(GameConstants.BattleMenu.TARGET)
		GameConstants.BattleMenu.TARGET:
			_resolve(battle.act(_action, choice.target, _id, _boost, choice.get("supply", "")))


func _cancel() -> void:
	if menu >= GameConstants.BattleMenu.RESOLVING or menu == GameConstants.BattleMenu.COMMAND:
		return
	EventBus.sfx_requested.emit("cancel", -5.0)
	if battle.skill_info(_id).has("line"):
		_boost = 0
	_id = ""
	if menu == GameConstants.BattleMenu.TARGET and _action != GameConstants.BattleAction.ATTACK:
		_build_menu(GameConstants.BattleMenu.ITEM if _action == GameConstants.BattleAction.ITEM else GameConstants.BattleMenu.SKILL, _entry_index)
	else:
		_build_menu(GameConstants.BattleMenu.COMMAND, GameConstants.BATTLE_COMMANDS.find(_action))


func _resolve(event: Dictionary) -> void:
	if event.is_empty():
		_last_action = "指令不可用，请重新选择。"
		EventBus.sfx_requested.emit("invalid", -9.0)
		_next_turn()
		return
	_primer.resolve(not battle.unit(event.actor).enemy)
	menu = GameConstants.BattleMenu.RESOLVING
	feedback.reset()
	feedback.mark($Log, true)
	_damage.clear()
	$Commands/Title.text = cast.display_name(event.actor)
	_forecast.hide()
	$Commands/Notes.show()
	$Commands/Notes.text = ""
	$Status/Boost/Symbol.visible = event.boost > 0
	$Status/Boost.text = "蓄力 ×%d" % event.boost if event.boost > 0 else ""
	hint.theme_type_variation = &"AccentLabel"
	hint.text = ""
	_proceed.hide()
	plus.hide()
	minus.hide()
	back.hide()
	$Commands/Prev.hide()
	$Commands/Next.hide()
	for button: Button in _buttons:
		button.hide()
		button.disabled = true
	plus.disabled = true
	minus.disabled = true
	back.disabled = true
	var move: String = GameConstants.COMMAND_NAMES[event.action]
	if event.action == GameConstants.BattleAction.SKILL:
		move = battle.skill_info(event.id).name
	elif event.action == GameConstants.BattleAction.ITEM:
		move = DataManager.get_item(event.id).name
	elif event.action == GameConstants.BattleAction.ESCAPE and event.outcome == GameConstants.BattleOutcome.ACTIVE:
		move = "撤退失败"
	if event.get("charging_prep", false):
		move = "蓄力 · " + move
	$Commands/Action.text = move
	$Commands/Action.show()
	log_text.text = "%s    ·    %s" % [cast.display_name(event.actor), move]
	if event.has("guard"):
		log_text.text += "    ·    %s 代挡" % cast.display_name(event.guard)
	if event.boost > 0:
		log_text.text += "     消耗 %d BP" % event.boost
	if event.get("resonance", false):
		log_text.text += "    ·    " + String(event.get("resonance_name", "青风共鸣"))
	if event.has("keepsake"):
		log_text.text += "    ·    " + DataManager.battle_rules.keepsake_traits[event.keepsake].name
	if event.has("charge_line") and not String(event.charge_line).is_empty():
		_show_boss_banner(cast.display_name(event.actor), String(event.charge_line), true)
		log_text.text = String(event.charge_line)
	elif event.has("phase_line") and not String(event.phase_line).is_empty():
		_show_boss_banner(cast.display_name(int(event.get("phase_actor", event.actor))), String(event.phase_line), false)
		log_text.text = String(event.phase_line)
		_trigger_shake(7.5, 0.28)
		EventBus.sfx_requested.emit("seal_resonance", -4.0)
	_last_action = log_text.text
	if event.has("line"):
		_present_ex(event, move)
	else:
		cast.animate_action(event)


func _show_boss_banner(speaker: String, callout: String, warning: bool) -> void:
	if is_instance_valid(_boss_banner):
		_boss_banner.queue_free()
	_boss_banner_time = 0.0
	var panel := Panel.new()
	panel.theme_type_variation = &"ModalCard"
	panel.position = Vector2(180, 96)
	panel.size = Vector2(720, 68)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var accent := ColorRect.new()
	accent.position = Vector2(10, 10)
	accent.size = Vector2(6, 48)
	accent.color = Color("ff7847") if warning else Color("ffd66b")
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(accent)
	var tag := Label.new()
	tag.position = Vector2(28, 6)
	tag.size = Vector2(674, 24)
	tag.theme_type_variation = &"WarningLabel" if warning else &"TurnLabel"
	tag.add_theme_font_size_override("font_size", 16)
	tag.text = ("⚡ 蓄力警告   ·   " if warning else "◆ 阶段转换   ·   ") + speaker
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(tag)
	var quote := Label.new()
	quote.position = Vector2(28, 30)
	quote.size = Vector2(674, 32)
	quote.theme_type_variation = &"AccentLabel"
	quote.add_theme_font_size_override("font_size", 21)
	quote.text = "「%s」" % callout
	quote.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(quote)
	_boss_banner = panel


func _present_ex(event: Dictionary, move: String) -> void:
	if is_instance_valid(_boss_banner):
		_boss_banner.queue_free()
		_boss_banner = null
		_boss_banner_time = 0.0
	cast.clear_targets()
	_ex_event = event
	_ex_time = 0.0
	_cut_in = Control.new()
	_cut_in.position = Vector2.ZERO
	_cut_in.size = Vector2(1080, 560)
	_cut_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cut_in)
	var scrim := ColorRect.new()
	scrim.size = Vector2(1080, 560)
	scrim.color = Color("120805bf")
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cut_in.add_child(scrim)
	var banner := Panel.new()
	banner.name = "Banner"
	banner.theme_type_variation = &"ModalCard"
	banner.position = Vector2(24, 214)
	banner.size = Vector2(1032, 188)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cut_in.add_child(banner)
	var face := TextureRect.new()
	face.material = preload("res://assets/themes/atlas_locket.tres")
	face.texture = DataManager.load_texture(DataManager.get_character(battle.unit(event.actor).id).portrait)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	face.size = Vector2(162, 162)
	face.position = Vector2(36, 13)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(face)
	var emblem := TextureRect.new()
	emblem.texture = get_theme_icon(event.id, &"Technique")
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	emblem.size = Vector2(104, 104)
	emblem.position = Vector2(884, 42)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(emblem)
	var title := Label.new()
	title.text = ("EX 觉醒" if event.awakened else "EX 绝技") + "   ·   " + move
	title.position = Vector2(226, 32)
	title.size = Vector2(630, 52)
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 36)
	banner.add_child(title)
	var rule := ColorRect.new()
	rule.position = Vector2(226, 92)
	rule.size = Vector2(620, 2)
	rule.color = Color(0.95, 0.75, 0.38, 0.65)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(rule)
	var line := Label.new()
	line.position = Vector2(228, 106)
	line.size = Vector2(630, 48)
	line.theme_type_variation = &"AccentLabel"
	line.text = "「%s」" % event.line
	line.add_theme_font_size_override("font_size", 25)
	banner.add_child(line)
	EventBus.sfx_requested.emit("boost_up", -5.0)


func _on_impact(hits: Array) -> void:
	_update_party()
	var broken: bool = false
	var can_pursue: bool = false
	var shake_power: float = 0.0
	var shake_duration: float = 0.0
	var notes: PackedStringArray = []
	for hit: Dictionary in hits:
		if hit.has("damage"):
			_damage[hit.target] = int(_damage.get(hit.target, 0)) + int(hit.damage)
			if hit["break"]:
				broken = true
				shake_power = maxf(shake_power, 9.0)
				shake_duration = maxf(shake_duration, 0.26)
				if not _break_note.is_empty():
					_last_action = _break_note
					log_text.text = _break_note
					_break_note = ""
				can_pursue = can_pursue or battle.unit(hit.target).hp > 0
			elif hit.critical:
				shake_power = maxf(shake_power, 6.0)
				shake_duration = maxf(shake_duration, 0.20)
			elif hit.get("status") == "追击":
				hint.text = "武器 EX · 追击"
				shake_power = maxf(shake_power, 3.8)
				shake_duration = maxf(shake_duration, 0.16)
			elif hit.weak:
				shake_power = maxf(shake_power, 3.8)
				shake_duration = maxf(shake_duration, 0.16)
				if hint.text.is_empty():
					hint.text = "命中弱点"
			elif not battle.unit(hit.target).defending:
				shake_power = maxf(shake_power, 2.0)
				shake_duration = maxf(shake_duration, 0.12)
		elif hit.has("status"):
			notes.append("%s  ·  %s" % [cast.display_name(hit.target), hit.status])
		elif hit.has("revealed"):
			hint.text = "同类敌人的弱点都记下了"
		else:
			var hp: bool = hit.has(GameConstants.HEAL_HP)
			notes.append("%s  +%d %s" % [cast.display_name(hit.target), hit.heal_hp if hp else hit.heal_sp, "HP" if hp else "SP"])
	if shake_power > 0.0:
		_trigger_shake(shake_power, shake_duration)
	if broken:
		hint.text = "◆  破防　·　趁现在追击，伤害更高" if can_pursue else "◆  破防　·　护盾已击碎"
	for slot: int in _damage:
		notes.append("%s   −%d" % [cast.display_name(slot), _damage[slot]])
	$Commands/Notes.text = "\n".join(notes)
	var remaining: int = 0
	var total: int = 0
	for unit: Dictionary in battle.result().units:
		if unit.enemy:
			remaining += int(cast.displayed_unit(unit.slot).hp)
			total += int(unit.max_hp)
	if total > 0:
		pressure_changed.emit(float(remaining) / total, broken)


func _victory_line(member: Dictionary, reward: int) -> String:
	var before: Dictionary = GameState.progression(member.id).stats
	var after: Dictionary = GameState.progression(member.id, reward).stats
	var level: String = "Lv.%d" % before.level
	if after.level > before.level:
		level += " → %d" % after.level
	return "%s   %s     HP %d/%d     SP %d/%d" % [
		DataManager.get_character(member.id).name, level,
		maxi(1, member.hp) + after.max_hp - before.max_hp, after.max_hp,
		member.sp + after.max_sp - before.max_sp, after.max_sp]


func _draw_shine() -> void:
	for i: int in 3:
		var t: float = clampf((_shine - 0.13 * i) / 0.72, 0.0, 1.0)
		var power: float = sin(PI * t)
		for side: float in [-1.0, 1.0]:
			var at: Vector2 = _rare.size * 0.5 + Vector2(side * (166 + 25 * i + 38 * t), (18 if i % 2 else -16) - 32 * t)
			BattleInk.glint(_rare, at, power * (21 - i * 4), -1.8 + t * 0.6, power)


func _show_loot(rewards: Dictionary) -> void:
	_rare.hide()
	var row: HBoxContainer = $Finish/Panel/Loot
	for child: Node in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var ids: Array = rewards.get("drops", {}).keys()
	var gear: String = rewards.get("gear", {}).get("id", "")
	if gear and gear not in ids:
		ids.append(gear)
	for id: String in ids:
		if not has_theme_icon(id, &"Item"):
			continue
		var icon: TextureRect = TextureRect.new()
		icon.texture = get_theme_icon(id, &"Item")
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(40, 40)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.tooltip_text = DataManager.get_item(id).name
		row.add_child(icon)
		icon.pivot_offset = Vector2(20, 20)
		var reveal: Tween = icon.create_tween()
		reveal.tween_property(icon, "scale", Vector2.ONE, 0.2).from(Vector2.ONE * 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if id == gear:
			var frame := TextureRect.new()
			frame.name = "Quality"
			frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			frame.texture = get_theme_icon("tier_%d" % rewards.gear.tier, &"Quality")
			icon.add_child(frame)
			frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			icon.tooltip_text = "%s·%s" % [DataManager.battle_rules.field_loot.grades[rewards.gear.tier].name, icon.tooltip_text]
			var upgraded: bool = rewards.gear.get("upgrade", false)
			if rewards.gear.tier == DataManager.battle_rules.field_loot.grades.size() - 1 and (upgraded or not rewards.gear.get("owned", false)):
				$Finish/Rare/Row/Icon.texture = icon.texture
				$Finish/Rare/Row/Title.text = ("品质提升" if upgraded else "新装备") + "　" + icon.tooltip_text
				_shine = 0.0
				_rare.show()
				_rare.queue_redraw()
	row.visible = row.get_child_count() > 0
	$Finish/Panel/Rewards.visible = not rewards.is_empty()
	$Finish/Panel/Details.offset_top = 94
	if not rewards.is_empty():
		$Finish/Panel/Rewards/Rounds.text = "%d 回合" % battle.round_number
		$Finish/Panel/Rewards/Experience/Amount.text = "+%d EXP" % rewards.exp
		$Finish/Panel/Rewards/Currency/Amount.text = "+%d G" % rewards.gold
		$Finish/Panel/Details.offset_top = 186 if row.visible else 137


func _finish() -> void:
	_primer.begin({})
	_reset_shake()
	pressure_changed.emit(0.0, false)
	menu = GameConstants.BattleMenu.RESULT
	feedback.reset()
	cast.refresh(-1, [], 0)
	$Finish.show()
	var card: Panel = $Finish/Panel
	card.pivot_offset = card.size * 0.5
	if _finish_tween != null and _finish_tween.is_valid():
		_finish_tween.kill()
	_finish_tween = create_tween().set_parallel(true)
	_finish_tween.tween_property(card, "scale", Vector2.ONE, 0.18).from(Vector2.ONE * 0.94).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_finish_tween.tween_property(card, "modulate:a", 1.0, 0.14).from(0.0)
	_update_finish_close_label()
	var report: Dictionary = battle.result()
	_show_loot(report.rewards if battle.outcome == GameConstants.BattleOutcome.VICTORY else {})
	var details: String
	match battle.outcome:
		GameConstants.BattleOutcome.VICTORY:
			EventBus.sfx_requested.emit("victory", -7.0)
			$Finish/Panel/Title.text = "战斗胜利"
			var lines: PackedStringArray = []
			var drops: Array[String] = []
			var gear: Dictionary = report.rewards.get("gear", {})
			for id: String in report.rewards.drops:
				if id != gear.get("id", ""):
					drops.append("%s ×%d" % [DataManager.get_item(id).name, report.rewards.drops[id]])
			if drops:
				lines.append("    ".join(drops))
			if gear:
				var grade: Dictionary = DataManager.battle_rules.field_loot.grades[gear.tier]
				var gear_status: String = "新装备"
				if gear.owned:
					gear_status = "品质提升，旧件拆解" if gear.upgrade else "重复装备，已拆解"
				var item: Dictionary = DataManager.get_item(gear.id)
				if _rare.visible:
					var stat: String = {"atk": "攻击", "def": "防御", "spd": "速度"}[item.passive.stat]
					lines.append("品质加成　%s +%d%s" % [stat, grade.bonus, "　旧件已拆解" if gear.owned else ""])
				else:
					lines.append("%s·%s　%s" % [grade.name, item.name, gear_status])
			elif report.rewards.has("gear_remaining"):
				var drop: String = DataManager.get_encounter(report.encounter_id).gear_drop
				var left: int = report.rewards.gear_remaining
				var drop_hint: String = "下次战胜这组敌人必得" if left == 1 else "再赢 %d 场必得" % left
				lines.append("%s　%s" % [DataManager.get_item(drop).name, drop_hint])
			var reward: int = report.rewards.exp
			var growth: Dictionary = GameState.progression(GameState.get_leader_id(), reward)
			lines.append("已满级" if growth.need == 0 else "本级 %d / %d    距升级 %d EXP" % [growth.current, growth.need, growth.need - growth.current])
			for member: Dictionary in report.units:
				if not member.enemy:
					lines.append(_victory_line(member, reward))
			details = "\n".join(lines)
		GameConstants.BattleOutcome.DEFEAT:
			$Finish/Panel/Title.text = "全队倒下了"
			var destination: String = DataManager.get_room(DataManager.battle_rules.defeat.room).name
			var fee: int = GameState.defeat_fee()
			var retry: String = "出发前看看怪物图鉴，再去药房补些药汤。"
			if DataManager.get_encounter(report.encounter_id).has("story"):
				retry = GameState.journey_progress().goal
			details = "救援费 %d G    ·    剩余 %d G\n回到%s后，队伍的 HP 和 SP 会回满。\n已发现的弱点会保留，用过的补给不会退回。\n\n%s" % [fee, GameState.gold - fee, destination, retry]
			_update_finish_close_label()
		GameConstants.BattleOutcome.ESCAPED:
			$Finish/Panel/Title.text = "成功撤退"
			details = "先拉开距离，再靠近就能重新挑战。"
	$Finish/Panel/Details.text = details


func _close() -> void:
	if menu != GameConstants.BattleMenu.RESULT or battle == null:
		return
	if _finish_tween != null and _finish_tween.is_valid():
		_finish_tween.kill()
	_reset_shake()
	set_process(false)
	_rare.hide()
	hide()
	var finished: BattleEngine = battle
	battle = null
	EventBus.battle_finished.emit(finished)


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameConstants.ACTION_PATH_ACTION):
		_primer.fold()
	elif event.is_action_pressed(GameConstants.ACTION_BOOST_INC):
		_change_boost(1)
	elif event.is_action_pressed(GameConstants.ACTION_BOOST_DEC):
		_change_boost(-1)
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_confirm()
	elif event.is_action_pressed(GameConstants.ACTION_CANCEL):
		_cancel()
	elif menu < GameConstants.BattleMenu.RESOLVING:
		var delta: int = 0
		if event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN) or event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
			delta = 1
		elif event.is_action_pressed(GameConstants.ACTION_MOVE_UP) or event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT):
			delta = -1
		if delta != 0:
			EventBus.sfx_requested.emit("cursor", -10.0)
			if _options.size() > _buttons.size() and (event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT) or event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT)):
				_page(delta)
			else:
				_select(posmod(_index + delta, _options.size()))
