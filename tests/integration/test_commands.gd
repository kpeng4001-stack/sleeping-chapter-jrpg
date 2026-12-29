extends "res://tests/integration/main_scene_suite.gd"

var _check: Callable
var _ui: BattleUI


func _mouse(button: MouseButton, point: Vector2, double: bool = false) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.double_click = double
	event.position = point
	event.pressed = true
	_main.get_viewport().push_input(event, true)
	event.pressed = false
	_main.get_viewport().push_input(event, true)


func run(parent: Node, check: Callable, saves: SaveSystem) -> void:
	_check = check
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	var snapshot: Dictionary = GameState.to_save_dict()
	snapshot.party_exp = 45
	snapshot.inventory.roast_skewer = 2
	snapshot.current_room_id = "room_windbell_road"
	snapshot.flags.flag_prologue_seal_obtained = true
	snapshot.vitals = {"hilda": {"hp": 50, "sp": 2}}
	for item: String in DataManager.items:
		if DataManager.get_item(item).get("battle_effect") is Dictionary:
			snapshot.inventory[item] = 1
	GameState.from_save_dict(snapshot)
	GameState.set_study("raine", {"skill_fork_arrow": 1}, [])
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	parent.add_child(_main)
	await parent.get_tree().process_frame
	await parent.get_tree().process_frame
	_ui = _main.battle_ui
	var fight: BattleEngine = GameState.begin_battle("windbell_slimes", 3)
	_test_locked()
	_test_pending_clicks()
	_test_drag_and_repeat()
	_test_sweep()
	_test_recovery()
	_test_rejected_order()
	_ui.open(fight)
	await parent.get_tree().process_frame
	_test_charge()
	_test_selection()
	_test_supplies()
	var cast: BattleCast = _ui.cast
	_press(GameConstants.ACTION_INTERACT)
	var target: Vector2 = cast._sprites[3].global_position
	var cues: Array[String] = []
	var listen: Callable = func(key: String, _db: float) -> void:
		cues.append(key)
	EventBus.sfx_requested.connect(listen)
	_mouse(MOUSE_BUTTON_LEFT, target)
	EventBus.sfx_requested.disconnect(listen)
	_check.call(cues.has("bow") and not cues.has("confirm"), "Final target click plays bow without a menu chime")
	_check.call(_ui.menu == GameConstants.BattleMenu.RESOLVING and fight.unit(3).hp < fight.unit(3).max_hp and fight.unit(2).hp == fight.unit(2).max_hp, "Click the right-hand monster")
	var hp: ProgressBar = cast._cards[3].get_node("HP")
	var remaining: int = fight.unit(3).hp
	_check.call(hp.value > remaining and cast._pins.is_empty() and _ui.feedback.levels == 0, "Clear preview immediately and show damage on contact")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(fight.unit(3).hp == remaining, "Repeated confirm cannot resolve twice")
	var start: float = cast._sprites[0].position.x
	await parent.get_tree().create_timer(0.1).timeout
	_check.call(cast._sprites[0].position.x > start, "Hero steps toward enemies")
	await parent.get_tree().create_timer(0.21).timeout
	_check.call(hp.value == remaining and not _ui.feedback.is_processing() and _ui.menu == GameConstants.BattleMenu.RESOLVING, "HP updates at impact and command animation ends inside action time")
	await parent.get_tree().create_timer(0.69).timeout
	await _test_trio(parent)
	_main.queue_free()
	await parent.get_tree().process_frame
	GameState.reset_new_game()


func _test_trio(parent: Node) -> void:
	var setup: Dictionary = GameState.get_battle_setup("canyon_shell")
	setup.heroes[0].stats.spd = 50
	var fight := BattleEngine.new(setup, 8, true)
	_ui.open(fight)
	await parent.get_tree().process_frame
	var cast: BattleCast = _ui.cast
	_check.call(cast._cards.size() == 3 and cast._areas.size() == 5, "All five targets available")
	for slot: int in [2, 3, 4]:
		var rect: Rect2 = cast._areas[slot].get_rect()
		_check.call(rect.has_point(cast._sprites[slot].position) and rect.end.x < 1080, "Clickable trio sprite")
		_check.call(cast._cards[slot].scale == Vector2.ONE, "Compact trio cards render at native scale")
		_check.call(cast._cards[slot].get_node("Assist").visible and cast._cards[slot].get_node("Intent").visible, "Show role and action together")
		var role: Rect2 = cast._cards[slot].get_node("Assist").get_rect()
		var symbols: Array = cast._tags[slot]
		_check.call(role.position.y > cast._cards[slot].get_node("ShieldBar").get_rect().end.y and role.position.x > symbols.back().get_rect().end.x, "Assist sits after the weakness icons, clear of the shield")
		_check.call(not rect.intersects(cast._areas[slot - 1].get_rect()), "Trio targets do not overlap")
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_check.call(cast._arrows[4].visible and "熔背龟 A 代挡" in _ui.hint.text, "Warn before striking the healer")
	_mouse(MOUSE_BUTTON_LEFT, cast._sprites[4].global_position)
	_check.call(fight.unit(4).hp == fight.unit(4).max_hp and fight.unit(2).hp < fight.unit(2).max_hp and "代挡" in _ui.log_text.text, "Guardian takes click on C")


func _test_locked() -> void:
	var setup: Dictionary = GameState.get_battle_setup("windbell_slimes")
	setup.heroes[0].vitals = {"hp": 100, "sp": 0}
	setup.inventory = {"roast_skewer": 2}
	_ui.open(BattleEngine.new(setup, 3))
	var names: Array[String] = []
	for button: Button in _ui._buttons:
		names.append(button.text)
	_check.call(names == ["攻击", "技能", "道具", "防御", "撤退"], "Base commands use unadorned action names")
	_check.call(not _ui.has_node("Status/Keys") and _ui.hint.get_rect().end.y <= _ui._proceed.position.y, "Effect above action row without a second key legend")
	_check.call(not _ui.back.visible, "No dead return button at command level")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_BOOST_INC)
	_check.call(_ui._boost == 0 and not _ui.plus.visible and not _ui.minus.visible and "SP 不足" in _ui.hint.text, "No charging an unaffordable skill")
	var row: Button = _ui._buttons[0]
	var value: Label = row.get_node("Value")
	_check.call(value.text == "%d SP" % _ui.battle.skill_info(_ui._options[0].id).sp_cost, "Locked skill keeps its price")
	for id: String in DataManager.skills:
		var skill: Dictionary = DataManager.get_skill(id)
		if not skill.has("line"):
			continue
		_ui._present_option(row, {"text": "觉醒 " + skill.name, "id": id, "value": "%d SP" % skill.sp_cost}, true)
		var width: float = row.get_theme_font("font").get_string_size(row.text, HORIZONTAL_ALIGNMENT_LEFT, -1, row.get_theme_font_size("font_size")).x
		width += row.get_theme_stylebox("normal").get_minimum_size().x + row.get_theme_constant("icon_max_width") + row.get_theme_constant("h_separation")
		_check.call(width + value.get_minimum_size().x + 4 <= row.size.x, "Awakened name clears the SP column " + id)
	_check.call(not _ui._proceed.visible and _ui.feedback.levels == 0, "No confirm prompt or ring for a locked skill")
	_press(GameConstants.ACTION_CANCEL)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_ui.get_node("Commands/Title").text == "道具" and _ui._buttons[0].text == "没有可用道具", "Meals alone leave the item menu empty")
	_check.call(row.icon == null and value.text.is_empty(), "Empty supplies leave no command icon or price")
	_check.call("补充" in _ui.hint.text and _ui.back.visible and not _ui.plus.visible, "Empty item menu explains how to restock")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_ui.menu == GameConstants.BattleMenu.ITEM and not _ui._proceed.visible, "Empty menu never commits a turn")


func _hold(button: Button, key: Key) -> void:
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = button.get_global_rect().get_center()
		click.pressed = pressed
		_main.get_viewport().push_input(click, true)
		if pressed:
			_key(key)


func _test_pending_clicks() -> void:
	var setup: Dictionary = GameState.get_battle_setup("windbell_slimes")
	for button: Button in [_ui._buttons[0], _ui._proceed]:
		var fight := BattleEngine.new(setup, 3)
		_ui.open(fight)
		_hold(button, KEY_Z)
		_check.call(_ui.menu == GameConstants.BattleMenu.TARGET and fight.unit(0).actions_taken == 0, "Do not turn a pending command press into an attack on release " + button.name)
	_ui.open(BattleEngine.new(setup, 3))
	_key(KEY_Z)
	_hold(_ui._proceed, KEY_DOWN)
	_check.call(_ui.menu == GameConstants.BattleMenu.TARGET and _ui._index == 1 and _ui.battle.unit(0).actions_taken == 0, "Changing target cancels the old confirmation")
	_ui.open(BattleEngine.new(setup, 3))
	_key(KEY_Z)
	_hold(_ui._buttons[0], KEY_E)
	_check.call(_ui.menu == GameConstants.BattleMenu.TARGET and _ui._boost == 1 and _ui.battle.unit(0).actions_taken == 0, "A queued click cannot spend a newly selected BP")
	_ui.open(BattleEngine.new(setup, 3))
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_Z)
	_hold(_ui._buttons[0], KEY_RIGHT)
	_check.call(_ui.menu == GameConstants.BattleMenu.ITEM and _ui._offset == _ui._buttons.size(), "Changing pages cancels a click on a recycled item row")
	_ui.open(BattleEngine.new(setup, 3))
	_key(KEY_DOWN)
	_key(KEY_Z)
	_key(KEY_Z)
	_hold(_ui.back, KEY_X)
	_check.call(_ui.menu == GameConstants.BattleMenu.SKILL, "One cancellation cannot skip the skill list")
	_mouse(MOUSE_BUTTON_LEFT, _ui._buttons[0].get_global_rect().get_center())
	_check.call(_ui.menu == GameConstants.BattleMenu.TARGET and _ui._id == GameConstants.GALE_SHOT, "A new click can choose the same row after cancelling an earlier press")
	_mouse(MOUSE_BUTTON_LEFT, _ui._proceed.get_global_rect().get_center())
	_check.call(_ui.menu == GameConstants.BattleMenu.RESOLVING and _ui.battle.unit(0).actions_taken == 1, "The next deliberate click spends exactly one turn")


func _drag(button: Button, return_inside: bool) -> void:
	var start: Vector2 = button.get_global_rect().get_center()
	var outside: Vector2 = Vector2(20, 20)
	var click := InputEventMouseButton.new()
	click.position = start
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_main.get_viewport().push_input(click, true)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = outside
	motion.relative = outside - start
	_main.get_viewport().push_input(motion, true)
	if return_inside:
		_key(KEY_DOWN)
		motion.position = start
		motion.relative = start - outside
		_main.get_viewport().push_input(motion, true)
	click.position = motion.position
	click.pressed = false
	_main.get_viewport().push_input(click, true)


func _test_drag_and_repeat() -> void:
	var fight := BattleEngine.new(GameState.get_battle_setup("windbell_slimes"), 3)
	_ui.open(fight)
	_drag(_ui._buttons[0], false)
	_check.call(_ui.menu == GameConstants.BattleMenu.COMMAND, "A drag released off the attack button cancels the click")
	var point: Vector2 = _ui._buttons[0].get_global_rect().get_center()
	_mouse(MOUSE_BUTTON_LEFT, point)
	_mouse(MOUSE_BUTTON_LEFT, point, true)
	_check.call(_ui.menu == GameConstants.BattleMenu.TARGET and fight.unit(0).actions_taken == 0, "Double clicking attack cannot accept an unseen target")
	var setup: Dictionary = GameState.get_battle_setup("windbell_slimes").duplicate(true)
	setup.rules.bp_initial = 3
	_ui.open(BattleEngine.new(setup, 3))
	_key(KEY_Z)
	_drag(_ui._proceed, true)
	_check.call(_ui.menu == GameConstants.BattleMenu.TARGET and _ui._index == 1 and _ui.battle.unit(0).actions_taken == 0, "Dragging back over a changed confirm still needs a new click")
	point = _ui.plus.get_global_rect().get_center()
	_mouse(MOUSE_BUTTON_LEFT, point)
	_mouse(MOUSE_BUTTON_LEFT, point, true)
	_check.call(_ui._boost == 2, "Double clicking boost within one menu adds two levels")
	point = _ui._proceed.get_global_rect().get_center()
	_mouse(MOUSE_BUTTON_LEFT, point)
	_mouse(MOUSE_BUTTON_LEFT, point, true)
	_check.call(_ui.menu == GameConstants.BattleMenu.RESOLVING and _ui.battle.unit(0).actions_taken == 1, "Double clicking a selected target spends a single turn")


func _test_sweep() -> void:
	var setup: Dictionary = GameState.get_battle_setup("canyon_shell").duplicate(true)
	setup.heroes[0].stats.spd = 60
	setup.heroes[0].skills = ["skill_fork_arrow", "ex_skyline", GameConstants.GALE_SHOT]
	setup.skills.ex_skyline = DataManager.get_skill("ex_skyline")
	setup.rules.bp_initial = 3
	setup.known_weaknesses = {"basalt_tortoise": ["wind"], "soot_drake": ["wind"]}
	var fight := BattleEngine.new(setup, 8, true)
	_ui.open(fight)
	var before: Dictionary = fight.result()
	_key(KEY_DOWN)
	_key(KEY_Z)
	_key(KEY_Z)
	var panel: Control = _ui.get_node_or_null("Commands/Forecast")
	var names: Label = _ui.get_node_or_null("Commands/Forecast/Names")
	var values: Label = _ui.get_node_or_null("Commands/Forecast/Values")
	_check.call(panel != null and panel.visible and names.text == "熔背龟 A\n炭球龙 B\n水银浮母 C", "Area forecast names all three targets in battlefield order")
	_check.call(values != null and values.text == "无已知匹配\n无已知匹配\n无已知匹配", "A matching but unknown weakness does not leak into the estimate")
	_key(KEY_X)
	_check.call(panel != null and not panel.visible, "Back hides all target estimates")
	_key(KEY_DOWN)
	_key(KEY_Z)
	_check.call(values != null and values.text == "4 → 2\n2 → 0  破防\n无已知匹配", "EX shows separate drops and the exact shield break")
	_check.call("风箭" in _ui.hint.text and fight.result() == before, "Forecast retains the skill effect and leaves the whole battle untouched")
	_key(KEY_X)
	_key(KEY_DOWN)
	_key(KEY_Z)
	_key(KEY_DOWN)
	var cast: BattleCast = _ui.cast
	var chosen: StyleBox = cast.get_theme_stylebox("panel", "BattleTarget")
	_check.call(cast._cards[2].get_theme_stylebox("panel") == chosen and cast._cards[3].get_theme_stylebox("panel") != chosen and cast._arrows[3].visible, "Distinguish selected foe B from actual recipient A")
	_check.call(cast.shield_losses == {2: 2}, "Only the guard's shield is hatched")
	_key(KEY_X)
	_check.call(cast.shield_losses.is_empty(), "Returning to skill selection clears shield overlays")
	setup.known_weaknesses.gauge_jelly = ["bow"]
	fight = BattleEngine.new(setup, 8, true)
	_ui.open(fight)
	_key(KEY_DOWN)
	_key(KEY_Z)
	_key(KEY_DOWN)
	_key(KEY_Z)
	_check.call(values != null and values.text == "4 → 2\n2 → 0  破防\n3 → 1", "Discovered weaknesses update all three projections")
	_check.call(cast.shield_losses == {2: 2, 3: 2, 4: 2}, "All three gauges show exactly two at-risk segments")
	_key(KEY_Z)
	_check.call(panel != null and not panel.visible and cast._pins.is_empty() and cast.shield_losses.is_empty(), "Hide the forecast and pins before the EX cut-in")
	_check.call(fight.unit(2).shield == 2 and fight.unit(3).shield == 0 and fight.unit(4).shield == 1, "Projected EX shield losses match the resolution")
	_ui._process(0.32)
	_check.call(fight.unit(0).bp == 0 and "消耗 3 BP" in _ui.log_text.text, "Charge log describes an expense instead of a gain")
	_ui._process(1.01)
	_ui._process(0.52)
	_check.call(fight.unit(3).hp == 0 and "破防" in _ui.hint.text and "追击" not in _ui.hint.text, "Do not suggest chasing a foe killed by the same action")


func _test_recovery() -> void:
	var setup: Dictionary = GameState.get_battle_setup("windbell_slimes").duplicate(true)
	setup.heroes[1].stats.spd = 60
	setup.heroes[1].vitals = {"hp": setup.heroes[1].stats.max_hp, "sp": setup.heroes[1].stats.max_sp}
	setup.heroes[1].skills = ["skill_skillet_feast", "skill_share", "skill_soup"]
	setup.skills.skill_share = DataManager.get_skill("skill_share").duplicate(true)
	setup.skills.skill_soup = DataManager.get_skill("skill_soup").duplicate(true)
	setup.skills.skill_share.rank = 3
	var full := BattleEngine.new(setup, 3)
	_ui.open(full)
	_key(KEY_DOWN)
	_key(KEY_Z)
	_key(KEY_Z)
	_key(KEY_E)
	_check.call("已满" in _ui.hint.text and "9 SP" in _ui.hint.text and "1 BP" in _ui.hint.text and _ui._proceed.visible, "Full-party warning identifies SP and selected BP without disabling a legal meal")
	_key(KEY_X)
	_check.call(full.unit(1).bp == 1 and full.unit(1).sp == full.unit(1).max_sp, "Backing out of a full-party meal spends nothing")
	setup.heroes[0].vitals = {"hp": 10, "sp": 20}
	setup.heroes[1].vitals.hp -= 10
	var fight := BattleEngine.new(setup, 3)
	_ui.open(fight)
	var before: Dictionary = fight.result()
	_key(KEY_DOWN)
	_key(KEY_Z)
	_key(KEY_Z)
	var panel: Control = _ui.get_node("Commands/Forecast")
	var values: Label = panel.get_node("Values")
	var meal: int = fight.skill_info("skill_skillet_feast").heal_hp
	_check.call(panel.visible and values.text == "+%d HP\n+10 HP" % meal, "Cap each ally's actual meal recovery separately")
	_key(KEY_E)
	var charged: int = floori(float(meal) * float(setup.rules.heal_boost[1]))
	_check.call(values.text == "+%d HP\n+10 HP" % charged and fight.result() == before, "Boost updates healing without committing a charge")
	_key(KEY_Q)
	_key(KEY_X)
	_key(KEY_DOWN)
	_key(KEY_Z)
	_check.call(values.text == "+76 HP\n+10 HP", "Rank three share includes its direct heal and caps the second portion")
	_key(KEY_DOWN)
	_check.call(values.text == "+34 HP\n+10 HP" and fight.result() == before, "Changing the big portion updates both rows")
	_check.call(panel.get_global_rect().position.y >= _ui._buttons[1].get_global_rect().end.y, "Meal preview leaves both target rows clickable")
	_key(KEY_X)
	_key(KEY_DOWN)
	_key(KEY_Z)
	_check.call("每轮" in _ui.hint.text and "18 HP" in _ui.hint.text and "3 轮" in _ui.hint.text, "Soup distinguishes future recovery from immediate healing")
	_key(KEY_X)
	_check.call(not panel.visible and fight.result() == before, "No pending recovery after cancelling")
	setup.heroes[1].bonuses = {"apron": 10}
	setup.inventory = {"herb_broth": 1, "sage_tea": 1}
	fight = BattleEngine.new(setup, 3)
	_ui.open(fight)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_Z)
	_key(KEY_Z)
	var bonus: int = floori(fight.unit(0).max_hp * 0.1)
	_check.call("10 → %d" % (64 + bonus) in _ui.hint.text, "The first medicine includes the apron's percentage heal")
	_key(KEY_X)
	_key(KEY_DOWN)
	_key(KEY_Z)
	_check.call("额外回复 %d HP" % bonus in _ui.hint.text, "SP tea also shows the unused apron bonus")
	_key(KEY_Z)
	_check.call(fight.unit(0).hp == 10 + bonus and fight.result().inventory.sage_tea == 0, "Only the committed tea spends the extra heal and item")


func _test_charge() -> void:
	var bp: int = _ui.battle.unit(0).bp
	var rect: Rect2 = _ui._buttons[0].get_global_rect()
	_press(GameConstants.ACTION_BOOST_INC)
	for id: String in ["BP0", "BP1"]:
		var counter: Label = _ui.status.get_node(id)
		_check.call(counter.get_global_rect().encloses(counter.get_node("Symbol").get_global_rect()), "BP symbol inside clipped label " + id)
	_check.call(_ui.get_node("Status/BP0/Symbol").texture == _ui.get_theme_icon(&"bp", &"Combat") and _ui.get_node("Status/Boost/Symbol").visible, "BP and boost emblems")
	_check.call(_ui.feedback.levels == 1 and _ui.battle.unit(0).bp == bp, "Charge preview without spending BP")
	_press(GameConstants.ACTION_BOOST_INC)
	_check.call(_ui.plus.disabled and not _ui.minus.disabled and _ui._boost == bp, "Do not exceed available BP")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_check.call(_ui.feedback.levels == 0 and not _ui.get_node("Status/Boost/Symbol").visible, "No charge ring or boost emblem on items")
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_MOVE_UP)
	_check.call(_ui.feedback.levels == 1 and _ui._buttons[0].get_global_rect() == rect, "Re-select attack without moving hit boxes")
	_press(GameConstants.ACTION_BOOST_DEC)
	_check.call(_ui.feedback.levels == 0 and _ui.battle.unit(0).bp == bp, "Decrease cancels charge without waiting")


func _test_selection() -> void:
	var cast: BattleCast = _ui.cast
	for slot: int in [0, 1, 2, 3]:
		var sprite: Node2D = cast._sprites[slot]
		_check.call((sprite.position.x < 540) == (slot < 2) and sprite.get("flip_h"), "Team sides and facing")
		_check.call(cast._areas[slot].get_rect().has_point(sprite.position), "Clickable sprite")
	_check.call("选择目标" in _ui._proceed.text, "First click only opens the target list")
	_mouse(MOUSE_BUTTON_LEFT, _ui._proceed.get_global_rect().get_center())
	_check.call("发动攻击" in _ui._proceed.text and _ui.back.visible, "Confirmation names the incoming action")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_check.call(cast._arrows[3].visible and not cast._arrows[2].visible and cast._sprites[2].position.x < cast._sprites[3].position.x, "Right selects right monster")
	_mouse(MOUSE_BUTTON_RIGHT, Vector2(500, 500))
	_check.call(_ui.menu == GameConstants.BattleMenu.COMMAND, "Right click backs out")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(cast._arrows[2].visible and cast._arrows[3].visible and not cast._arrows[0].visible, "Group preview selects all living enemies")
	_check.call(_ui.battle.unit(0).sp == 51 and _ui.menu == GameConstants.BattleMenu.TARGET, "Preview costs nothing")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(_ui._index == 2 and _ui.menu == GameConstants.BattleMenu.SKILL, "Cancel keeps chosen skill")
	_check.call(_ui._buttons[2].icon == _ui.get_theme_icon("skill_fork_arrow", &"Technique"), "Battle uses study medal")
	_press(GameConstants.ACTION_CANCEL)
	for i: int in GameConstants.BATTLE_COMMANDS.size():
		var command: Button = _ui._buttons[i]
		var key: String = GameConstants.BattleAction.find_key(GameConstants.BATTLE_COMMANDS[i])
		_check.call(command.get_node("Value").text.is_empty() and command.icon != null and command.icon == _ui.get_theme_icon(key, &"Command"), "Command regains its own seal after leaving skills " + key)


func _test_supplies() -> void:
	_press(GameConstants.ACTION_MOVE_DOWN)
	_check.call("查看道具" in _ui._proceed.text, "Item command opens the bag")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_ui.menu == GameConstants.BattleMenu.ITEM and _ui.get_node("Commands/Next").visible, "Full inventory pages")
	for i: int in _ui._options.size():
		_ui._select(i)
		_check.call(DataManager.items[_ui._options[i].id].category == "战斗补给", "Exclude field meals even with stock")
		_check.call(_ui._buttons[i % _ui._buttons.size()].icon == _ui.get_theme_icon(_ui._options[i].id, &"Item"), "Battle supply icon " + _ui._options[i].id)
	_ui._select(0)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_check.call(_ui._index == _ui._buttons.size(), "Right key flips one shelf of items")
	_press(GameConstants.ACTION_MOVE_LEFT)
	_check.call(_ui._index == 0, "Left key flips back")
	_ui._select(0)
	_ui.get_node("Commands/Next").pressed.emit()
	var row: int = _ui._buttons.size()
	_check.call("道具  2 /" in _ui.get_node("Commands/Title").text, "Paging uses page count instead of row count")
	_check.call(_ui._buttons[0].get_node("Value").text == "×%d" % _ui.battle.result().inventory[_ui._options[row].id], "Quantity follows item page")
	_check.call(_ui._index == row and String(_ui._options[row].text) in _ui._buttons[0].text, "Second page button represents visible supply")
	_ui._buttons[0].pressed.emit()
	_check.call("使用道具" in _ui._proceed.text, "Target confirmation names the item action")
	_check.call(_ui._options[_ui._index].target == 1 and "→" in _ui.hint.text, "Supply targets depleted ally with recovery preview")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(_ui._index == row and _ui._offset == row, "Return to same page")
	_mouse(MOUSE_BUTTON_WHEEL_UP, Vector2(88, 740))
	_check.call(_ui._index == row - 1 and _ui._offset == 0, "Wheel crosses pages")
	_press(GameConstants.ACTION_CANCEL)
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_MOVE_UP)


func _test_rejected_order() -> void:
	var setup: Dictionary = GameState.get_battle_setup("windbell_slimes").duplicate(true)
	setup.inventory = {"herb_broth": 1}
	var fight := BattleEngine.new(setup, 3)
	_ui.open(fight)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_Z)
	_key(KEY_Z)
	fight._inventory.clear()
	var before: Dictionary = fight.result()
	_key(KEY_Z)
	_check.call(_ui.menu == GameConstants.BattleMenu.COMMAND and "不可用" in _ui.log_text.text and before == fight.result(), "Rejected order keeps the turn and a visible explanation")
	_key(KEY_Z)
	_key(KEY_Z)
	_check.call(_ui.menu == GameConstants.BattleMenu.RESOLVING and fight.unit(0).actions_taken == 1 and "不可用" not in _ui.log_text.text, "Next legal action replaces the error and spends one turn")
