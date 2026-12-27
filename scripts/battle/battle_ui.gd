class_name BattleUI
extends Control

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


@onready var _rare: PanelContainer = $Finish/Rare
@onready var _field: TextureRect = $Field/View/Greenfield
@onready var _default_field: Texture2D = _field.texture
@onready var feedback: CommandFeedback = $Feedback
@onready var cast: BattleCast = $Actors
@onready var log_text: Label = $Log/Text
@onready var status: Panel = $Status
@onready var plus: Button = $Status/Plus
@onready var minus: Button = $Status/Minus
@onready var back: Button = $Status/Back
@onready var hint: Label = $Status/Hint

var battle: BattleEngine
var menu: GameConstants.BattleMenu
var _party_rows: Array[PartyRow] = []
var _buttons: Array[Button] = []
var _options: Array[Dictionary] = []
var _index: int = 0
var _entry_index: int = 0
var _offset: int = 0
var _boost: int = 0
var _action: GameConstants.BattleAction
var _id: String = ""
var _last_action: String = ""
var _break_note: String
var _damage: Dictionary = {}
var _cut_in: Panel
var _ex_event: Dictionary = {}
var _ex_time: float = 0.0
var _shine: float = 1.0


func _ready() -> void:
	for i: int in 2:
		_party_rows.append(PartyRow.new(status, i))
	$Finish/Panel/Rewards/Currency/Coin.texture = get_theme_icon(&"gold", &"Reward")
	$Finish/Panel/Rewards/Experience/Book.texture = get_theme_icon(&"exp", &"Reward")
	cast.impact.connect(_on_impact)
	cast.target_pointed.connect(_on_target_pointed)
	for i: int in range(GameConstants.BATTLE_COMMANDS.size()):
		var button: Button = $Commands.get_node("Option%d" % i) as Button
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		button.gui_input.connect(_hover.bind(i))
		button.pressed.connect(_click.bind(i))
		_buttons.append(button)
	$Status/BP0/Symbol.texture = get_theme_icon(&"bp", &"Combat")
	$Status/BP1/Symbol.texture = get_theme_icon(&"bp", &"Combat")
	$Status/Boost/Symbol.texture = get_theme_icon(&"boost", &"Combat")
	plus.pressed.connect(_change_boost.bind(1))
	minus.pressed.connect(_change_boost.bind(-1))
	back.pressed.connect(_cancel)
	$Commands/Prev.pressed.connect(_page.bind(-1))
	$Commands/Next.pressed.connect(_page.bind(1))
	$Finish/Panel/Close.pressed.connect(_close)
	_rare.draw.connect(_draw_shine)
	$Status/Keys.text = "方向键 / WASD  选择      Z  确认      X  返回      Q / E  蓄力"
	set_process(false)


func handle_pointer(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventMouseButton or not event.pressed:
		return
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
	_ex_event.clear()
	battle = engine
	var encounter_id: String = battle.result().encounter_id
	_field.texture = _battlefield(encounter_id)
	_break_note = DataManager.get_encounter(encounter_id).get("story", {}).get("first_break", "")
	feedback.reset()
	_rare.hide()
	$Finish.hide()
	show()
	cast.setup(battle)
	log_text.text = "命中弱点可削盾，破防后再用蓄力追击！"
	if not battle.opening_reveal.is_empty():
		log_text.text = "制图师护目镜  ·  揭露弱点【%s】" % GameConstants.BATTLE_TAGS.get(battle.opening_reveal, battle.opening_reveal)
	_last_action = log_text.text
	set_process(true)
	_next_turn()


func _process(delta: float) -> void:
	if _rare.visible and _shine < 1.0:
		_shine = minf(1.0, _shine + delta / 0.65)
		_rare.queue_redraw()
	if not _ex_event.is_empty():
		_ex_time += delta
		_cut_in.position.x = -120.0 * pow(1.0 - minf(1.0, _ex_time * 5.0), 3)
		_cut_in.modulate.a = clampf(minf(_ex_time * 8.0, (1.3 - _ex_time) * 6.0), 0.0, 1.0)
		if _ex_time >= 1.3:
			_cut_in.queue_free()
			cast.animate_action(_ex_event)
			_ex_event = {}
		return
	if menu == GameConstants.BattleMenu.RESOLVING and cast.advance(delta):
		_next_turn()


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
		_build_menu(GameConstants.BattleMenu.COMMAND)


func _order_text(order: Array[int]) -> String:
	var names: PackedStringArray = []
	for slot: int in order:
		names.append(cast.display_name(slot))
	return "  ›  ".join(names)


func _update_status() -> void:
	$Top/Round.text = "第%d轮" % battle.round_number
	$Top/Current.text = "当前   " + _order_text(battle.turn_order())
	$Top/Next.text = "下轮   " + _order_text(battle.next_order())
	var active: int = battle.current_actor()
	$Status/Active.visible = active >= 0 and not battle.unit(active).enemy
	$Status/Active.position.y = 13 + maxi(active, 0) * 77
	_update_party()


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
		row.hp.theme_type_variation = &"WarningLabel" if unit.hp * 4 <= unit.max_hp else &""
		row.sp.theme_type_variation = &"WarningLabel" if unit.sp * 4 <= unit.max_sp else &""
		row.bp.text = "BP   %d" % unit.bp
		row.pips.text = "◆".repeat(unit.bp) + "◇".repeat(int(DataManager.battle_rules.bp_cap) - unit.bp)
		row.health.value = 100.0 * float(unit.hp) / unit.max_hp
		row.spirit.value = 100.0 * float(unit.sp) / maxf(1.0, unit.max_sp)


func _build_menu(next: GameConstants.BattleMenu, selection: int = 0) -> void:
	menu = next
	$Commands/Action.hide()
	plus.show()
	minus.show()
	back.show()
	_options.clear()
	var unit: Dictionary = battle.unit(battle.current_actor())
	var hero: Dictionary = DataManager.get_character(unit.id)
	match menu:
		GameConstants.BattleMenu.COMMAND:
			$Commands/Title.text = hero.name + "  ·  指令"
			for command: GameConstants.BattleAction in GameConstants.BATTLE_COMMANDS:
				var text: String = GameConstants.COMMAND_NAMES[command]
				if command == GameConstants.BattleAction.ATTACK:
					text += "  ·  " + String(GameConstants.BATTLE_TAGS[hero.weapon_type])
				var locked: bool = command == GameConstants.BattleAction.ESCAPE and is_zero_approx(battle.escape_chance())
				_options.append({"text": text, "command": command, "locked": locked})
		GameConstants.BattleMenu.SKILL:
			$Commands/Title.text = "选择技能"
			for id: String in unit.skills:
				var skill: Dictionary = battle.skill_info(id)
				var rank: String = ["", "", " Ⅱ", " Ⅲ", " Ⅳ", " Ⅴ"][int(skill.get("rank", 1))]
				var text: String = "%s%s   %d SP" % [skill.name, rank, skill.sp_cost]
				var locked: bool = unit.sp < skill.sp_cost
				if skill.has("line"):
					text = ("觉醒 " if unit.awakened else "EX ") + text
					locked = locked or unit.ex_used or unit.bp < GameConstants.EX_BP
				if skill.get("technique") == "cover":
					locked = locked or not _has_companion(unit.slot)
				_options.append({"text": text, "id": id, "locked": locked})
		GameConstants.BattleMenu.ITEM:
			$Commands/Title.text = "选择料理"
			var inventory: Dictionary = battle.result().inventory
			for id: String in inventory:
				var item: Dictionary = DataManager.get_item(id)
				if inventory[id] > 0 and item.get("battle_effect") is Dictionary:
					_options.append({"text": "%s   ×%d" % [item.name, inventory[id]], "id": id})
			if _options.is_empty():
				_options.append({"text": "没有可用料理", "locked": true})
		GameConstants.BattleMenu.TARGET:
			$Commands/Title.text = "选择目标"
			var group: String = battle.skill_info(_id).get("target", "")
			if battle.skill_info(_id).get("technique") == "counter":
				_options.append({"text": cast.display_name(unit.slot), "target": unit.slot})
			elif group in [GameConstants.TARGET_ALL_ALLIES, GameConstants.TARGET_ALL_ENEMIES]:
				_options.append({"text": "敌方全体" if group == GameConstants.TARGET_ALL_ENEMIES else "我方全体", "target": -1, "group": group})
			else:
				for candidate: Dictionary in battle.result().units:
					if candidate.slot == unit.slot and battle.skill_info(_id).get("technique") == "cover":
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
		$Commands/Title.text = "料理  %d / %d" % [i + 1, _options.size()]
	for j: int in range(_buttons.size()):
		var button: Button = _buttons[j]
		var row: int = _offset + j
		button.visible = row < _options.size()
		if button.visible:
			var id: StringName = _options[row].get("id", "")
			var group: StringName = &"Technique" if menu == GameConstants.BattleMenu.SKILL else &"Item"
			button.icon = get_theme_icon(id, group) if not id.is_empty() and has_theme_icon(id, group) else null
			button.disabled = _options[row].get("locked", false)
			button.text = String(_options[row].text) + ("  ·  不可用" if button.disabled and menu == GameConstants.BattleMenu.COMMAND else "")
			if button.icon:
				button.theme_type_variation = &"IconChosen" if i == row else &"IconOrder"
			else:
				button.theme_type_variation = &"OrderChosen" if i == row else &"Order"
	feedback.mark(_buttons[_index - _offset])
	_preview()


func _has_companion(slot: int) -> bool:
	for candidate: Dictionary in battle.result().units:
		if not candidate.enemy and candidate.hp > 0 and candidate.slot != slot:
			return true
	return false


func _preview(pulse: bool = false) -> void:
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
			hint.text = "连续攻击 %d 次，命中武器弱点时每击削盾 1 点。" % hits
		GameConstants.BattleAction.SKILL:
			var skill: Dictionary = battle.skill_info(data_id)
			can_boost = not skill.has("line") and (skill.get("hits", 0) > 0 or skill.has("heal_hp"))
			if skill.is_empty():
				hint.text = "选择技能，消耗 SP 施展招式。"
			else:
				hits = skill.hits
				tags = [skill.weapon_type, skill.element]
				hint.text = "SP 不足，使用料理回复 SP 或改用普攻。" if unit.sp < skill.sp_cost else skill.description
		GameConstants.BattleAction.ITEM:
			var effect: Variant = DataManager.get_item(data_id).get("battle_effect")
			hint.text = "为一名队员回复体力或精神。"
			if effect is Dictionary:
				hint.text = "回复 %d %s" % [effect.value, "HP" if effect.type == GameConstants.HEAL_HP else "SP"]
		GameConstants.BattleAction.DEFEND:
			hint.text = "下次行动前受到的伤害减半，下回合优先行动。"
		GameConstants.BattleAction.ESCAPE:
			hint.text = "无法从本场战斗撤退。" if choice.locked else "撤退成功率 %d%%，失败将消耗本次行动。" % roundi(battle.escape_chance() * 100.0)
	$Commands/Notes.visible = menu == GameConstants.BattleMenu.TARGET
	var group: String = choice.get("group", "")
	var preview: String = cast.refresh(choice.get("target", actor), tags, hits, group, data_id, _boost)
	log_text.text = _last_action
	hint.theme_type_variation = &"WarningLabel" if choice.get("locked", false) else &""
	if menu == GameConstants.BattleMenu.TARGET:
		var move: String = GameConstants.COMMAND_NAMES[command]
		if command == GameConstants.BattleAction.SKILL:
			var selected: Dictionary = battle.skill_info(data_id)
			move = "%s   %d SP" % [selected.name, selected.sp_cost]
			if selected.has("heal_hp") and not selected.has("line"):
				var kind: String = selected.get("technique", "")
				var amount: int = floori(float(selected.heal_hp) * DataManager.battle_rules.heal_boost[_boost])
				if kind in ["meal", "share"]:
					amount += unit.simmer
				if kind == "meal":
					amount += unit.heat * 8
				hint.text = "为每位存活队员回复 %d HP" % amount
				if kind == "share":
					hint.text = "目标回复 %d HP，另一人回复 %d HP" % [amount, amount >> 1]
				elif kind == "soup":
					hint.text = "接下来三轮，每轮回复 %d HP" % amount
		elif command == GameConstants.BattleAction.ITEM:
			move = DataManager.get_item(data_id).name
			var food: Dictionary = DataManager.get_item(data_id).battle_effect
			var ally: Dictionary = battle.unit(choice.target)
			var health: bool = food.type == GameConstants.HEAL_HP
			var current: int = ally.hp if health else ally.sp
			var maximum: int = ally.max_hp if health else ally.max_sp
			hint.text = "%s   %d → %d  /  %d" % ["HP" if health else "SP", current, mini(maximum, current + int(food.value)), maximum]
			if current == maximum:
				hint.text += "    已满，使用仍会消耗料理"
				hint.theme_type_variation = &"WarningLabel"
		log_text.text = "%s     ·     %s      →      %s" % [cast.display_name(actor), move, choice.text]
		var notes: Label = $Commands/Notes
		notes.text = "确认后对全部存活目标生效"
		if group.is_empty():
			var target: Dictionary = battle.unit(choice.target)
			notes.text = "体力    %d / %d" % [target.hp, target.max_hp]
			if target.enemy:
				var known: PackedStringArray = []
				for tag: String in battle.result().known_weaknesses.get(target.id, []):
					known.append(GameConstants.BATTLE_TAGS[tag])
				notes.text += "\n" + ("护盾    %d" % target.shield if target.shield > 0 else "破防中")
				notes.text += "\n已知弱点    " + ("尚未发现" if known.is_empty() else "  ".join(known))
			else:
				notes.text += "\n精神    %d / %d" % [target.sp, target.max_sp]
	if group.is_empty() and preview != "":
		hint.text = preview
	elif group.is_empty() and menu == GameConstants.BattleMenu.TARGET and hits > 0:
		hint.text = "目标已破防，伤害提升！" if battle.unit(choice.target).shield == 0 else "攻击 %d 次  ·  尚未发现匹配弱点" % hits
	var shown: Dictionary = battle.skill_info(data_id)
	if shown.get("technique") == "cover" and not _has_companion(actor):
		hint.text = "没有可以代挡的同伴。"
	if shown.has("line"):
		var count: String = "弱点 %d/3" % mini(3, unit.discoveries) if unit.id == "raine" else "代挡 %d/2" % mini(2, unit.guards)
		hint.text = "本场已用过 EX" if unit.ex_used else "%s · %s" % [count, shown.description]
		if not unit.ex_used and (unit.bp < GameConstants.EX_BP or unit.sp < shown.sp_cost):
			hint.text = "需要 3 BP 和 %d SP    ·    %s" % [shown.sp_cost, count]
	back.disabled = menu == GameConstants.BattleMenu.COMMAND
	plus.disabled = not can_boost or _boost >= mini(unit.bp, DataManager.battle_rules.damage_boost.size() - 1)
	minus.disabled = not can_boost or _boost <= 0
	feedback.charge(cast.feet(actor), _boost if can_boost else 0, pulse)
	$Status/Boost/Symbol.visible = can_boost
	$Status/Boost.text = "消耗 %d BP" % _boost if can_boost else ("EX · 3 BP" if shown.has("line") else "不可蓄力")
	$Status/Keys.text = "方向键  选择      Z  确认      X / 右键  返回" + ("      Q / E  蓄力" if can_boost else "")


func _change_boost(delta: int) -> void:
	if menu >= GameConstants.BattleMenu.RESOLVING or (plus.disabled if delta > 0 else minus.disabled):
		return
	_boost += delta
	EventBus.sfx_requested.emit("boost_up" if delta > 0 else "cursor", -5.0)
	_preview(true)


func _on_target_pointed(slot: int, confirmed: bool) -> void:
	if menu != GameConstants.BattleMenu.TARGET:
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
			elif skill.get("hits", 0) == 0 and not skill.has("heal_hp"):
				_boost = 0
			_build_menu(GameConstants.BattleMenu.TARGET)
		GameConstants.BattleMenu.TARGET:
			_resolve(battle.act(_action, choice.target, _id, _boost))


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
		log_text.text = "指令不可用，请重新选择。"
		_next_turn()
		return
	menu = GameConstants.BattleMenu.RESOLVING
	feedback.reset()
	feedback.mark($Log, true)
	_damage.clear()
	$Commands/Title.text = cast.display_name(event.actor)
	$Commands/Notes.show()
	$Commands/Notes.text = ""
	$Status/Keys.text = ""
	$Status/Boost/Symbol.visible = event.boost > 0
	$Status/Boost.text = "蓄力 ×%d" % event.boost if event.boost > 0 else ""
	hint.theme_type_variation = &"AccentLabel"
	hint.text = ""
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
	$Commands/Action.text = move
	$Commands/Action.show()
	log_text.text = "%s    ·    %s" % [cast.display_name(event.actor), move]
	if event.boost > 0:
		log_text.text += "     +%d BP" % event.boost
	if event.get("resonance", false):
		log_text.text += "    ·    青风共鸣"
	_last_action = log_text.text
	if event.has("line"):
		_present_ex(event, move)
	else:
		cast.animate_action(event)


func _present_ex(event: Dictionary, move: String) -> void:
	_ex_event = event
	_ex_time = 0.0
	_cut_in = Panel.new()
	_cut_in.position = Vector2(0, 280)
	_cut_in.size = Vector2(1080, 186)
	_cut_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cut_in)
	var face: TextureRect = TextureRect.new()
	face.texture = DataManager.load_texture(DataManager.get_character(battle.unit(event.actor).id).portrait)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.size = Vector2(220, 220)
	face.position = Vector2(48, -34)
	_cut_in.add_child(face)
	var title: Label = Label.new()
	title.text = ("EX 觉醒" if event.awakened else "EX") + "   ·   " + move
	title.position = Vector2(300, 32)
	title.theme_type_variation = &"AccentLabel"
	title.add_theme_font_size_override("font_size", 36)
	_cut_in.add_child(title)
	var line: Label = Label.new()
	line.position = Vector2(302, 106)
	line.text = event.line
	line.add_theme_font_size_override("font_size", 26)
	_cut_in.add_child(line)
	EventBus.sfx_requested.emit("boost_up", -5.0)


func _on_impact(hits: Array) -> void:
	_update_party()
	var notes: PackedStringArray = []
	for hit: Dictionary in hits:
		if hit.has("damage"):
			_damage[hit.target] = int(_damage.get(hit.target, 0)) + int(hit.damage)
			if hit["break"]:
				if not _break_note.is_empty():
					_last_action = _break_note
					log_text.text = _break_note
					_break_note = ""
				hint.text = "护盾击碎    ·    敌人失衡，追击伤害提升"
			elif hit.get("status") == "追击":
				hint.text = "武器 EX · 追击"
			elif hit.weak and hint.text.is_empty():
				hint.text = "命中弱点"
		elif hit.has("status"):
			notes.append("%s  ·  %s" % [cast.display_name(hit.target), hit.status])
		elif hit.has("revealed"):
			hint.text = "已揭示同种敌人的弱点"
		else:
			var hp: bool = hit.has(GameConstants.HEAL_HP)
			notes.append("%s  +%d %s" % [cast.display_name(hit.target), hit.heal_hp if hp else hit.heal_sp, "HP" if hp else "SP"])
	for slot: int in _damage:
		notes.append("%s   −%d" % [cast.display_name(slot), _damage[slot]])
	$Commands/Notes.text = "\n".join(notes)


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
	menu = GameConstants.BattleMenu.RESULT
	feedback.reset()
	cast.refresh(-1, [], 0)
	$Finish.show()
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
			var reward: int = report.rewards.exp
			var growth: Dictionary = GameState.progression(GameState.get_leader_id(), reward)
			lines.append("已满级" if growth.need == 0 else "本级 %d / %d    距升级 %d EXP" % [growth.current, growth.need, growth.need - growth.current])
			for member: Dictionary in report.units:
				if not member.enemy:
					lines.append(_victory_line(member, reward))
			details = "\n".join(lines)
		GameConstants.BattleOutcome.DEFEAT:
			$Finish/Panel/Title.text = "全队倒下了"
			details = "回镇休整，体力与精神全部恢复。热茶费 %d G\n驿道南侧有游荡的怪物。击败它们可以升级，\n赚到的铜币能在红砧铁匠铺买武器。" % GameState.defeat_fee()
		GameConstants.BattleOutcome.ESCAPED:
			$Finish/Panel/Title.text = "成功撤退"
			details = "离开敌人后可再次挑战。"
	$Finish/Panel/Details.text = details


func _close() -> void:
	if menu != GameConstants.BattleMenu.RESULT or battle == null:
		return
	set_process(false)
	_rare.hide()
	hide()
	var finished: BattleEngine = battle
	battle = null
	EventBus.battle_finished.emit(finished)


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(GameConstants.ACTION_BOOST_INC):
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
			_select(posmod(_index + delta, _options.size()))
