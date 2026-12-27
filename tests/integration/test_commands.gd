extends "res://tests/integration/main_scene_suite.gd"

var _check: Callable
var _ui: BattleUI


func _mouse(button: MouseButton, point: Vector2) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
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
	_ui.open(fight)
	await parent.get_tree().process_frame
	_test_charge()
	_test_selection()
	_test_meals()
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
	_main.queue_free()
	await parent.get_tree().process_frame
	GameState.reset_new_game()


func _test_charge() -> void:
	var bp: int = _ui.battle.unit(0).bp
	var rect: Rect2 = _ui._buttons[0].get_global_rect()
	_press(GameConstants.ACTION_BOOST_INC)
	for id: String in ["BP0", "BP1"]:
		var counter: Label = _ui.status.get_node(id)
		_check.call(counter.get_global_rect().encloses(counter.get_node("Symbol").get_global_rect()), "BP symbol inside clipped label " + id)
	_check.call(_ui.get_node("Status/BP0/Symbol").texture == _ui.get_theme_icon(&"bp", &"Combat") and _ui.get_node("Status/Boost/Symbol").visible, "BP and boost emblems")
	_check.call(_ui.feedback.levels == 1 and _ui.battle.unit(0).bp == bp, "Charge preview without spending BP")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_check.call(_ui.feedback.levels == 0 and not _ui.get_node("Status/Boost/Symbol").visible, "No charge ring or boost emblem on meals")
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
	_press(GameConstants.ACTION_INTERACT)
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
	_check.call(_ui.battle.unit(0).sp == 50 and _ui.menu == GameConstants.BattleMenu.TARGET, "Preview costs nothing")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(_ui._index == 2 and _ui.menu == GameConstants.BattleMenu.SKILL, "Cancel keeps chosen skill")
	_check.call(_ui._buttons[2].icon == _ui.get_theme_icon("skill_fork_arrow", &"Technique"), "Battle uses study medal")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(_ui._buttons[0].icon == null, "No stale medal on basic commands")


func _test_meals() -> void:
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_ui.menu == GameConstants.BattleMenu.ITEM and _ui.get_node("Commands/Next").visible, "Full inventory pages")
	for i: int in _ui._options.size():
		_ui._select(i)
		_check.call(_ui._buttons[i % _ui._buttons.size()].icon == _ui.get_theme_icon(_ui._options[i].id, &"Item"), "Food or potion icon " + _ui._options[i].id)
	_ui._select(0)
	_ui.get_node("Commands/Next").pressed.emit()
	var row: int = _ui._buttons.size()
	_check.call(_ui._index == row and String(_ui._options[row].text) in _ui._buttons[0].text, "Second page button represents visible food")
	_ui._buttons[0].pressed.emit()
	_check.call(_ui._options[_ui._index].target == 1 and "→" in _ui.hint.text, "Meal targets depleted ally with recovery preview")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(_ui._index == row and _ui._offset == row, "Return to same page")
	_mouse(MOUSE_BUTTON_WHEEL_UP, Vector2(88, 740))
	_check.call(_ui._index == row - 1 and _ui._offset == 0, "Wheel crosses pages")
	_press(GameConstants.ACTION_CANCEL)
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_MOVE_UP)
