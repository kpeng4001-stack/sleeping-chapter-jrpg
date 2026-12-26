extends Node

var _ui: BattleUI
var _main: Node


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _press(action: String) -> void:
	var key: InputEventAction = InputEventAction.new()
	key.action = action
	key.pressed = true
	get_viewport().push_input(key, true)


func _command(skill: bool, boost: int, second: bool = false) -> void:
	await _frames(24)
	if skill:
		_press(GameConstants.ACTION_MOVE_DOWN)
		await _frames(15)
		_press(GameConstants.ACTION_INTERACT)
		await _frames(23)
		if second:
			_press(GameConstants.ACTION_MOVE_DOWN)
			await _frames(17)
	_press(GameConstants.ACTION_INTERACT)
	await _frames(23)
	for i: int in boost:
		_press(GameConstants.ACTION_BOOST_INC)
		await _frames(16)
	if boost:
		await _frames(10)
	_press(GameConstants.ACTION_INTERACT)
	print("FRAME ", Engine.get_process_frames(), " ", _ui.log_text.text, " HP ", _ui.battle.unit(2).hp)
	while _ui.menu == GameConstants.BattleMenu.RESOLVING:
		await get_tree().process_frame


func _exhibition(id: String, party: Array[String]) -> bool:
	var fight: BattleEngine = BattleEngine.new(DataManager.get_battle_setup(id, party), 3)
	_ui.open(fight)
	await _frames(24)
	while _ui.menu == GameConstants.BattleMenu.RESOLVING:
		await get_tree().process_frame
	for i: int in 2:
		var actor: int = fight.current_actor()
		if _ui.menu != GameConstants.BattleMenu.COMMAND or actor < 0:
			return false
		await _command(true, 0, fight.unit(actor).id == "amu")
		if fight.unit(actor).actions_taken != 1:
			return false
	await _frames(25)
	return fight.round_number >= 2


func _ready() -> void:
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_flag("flag_seen_pickle_seal")
	GameState.set_flag("flag_road_slimes_defeated")
	GameState.set_flag("flag_ruin_wind_puzzle_solved")
	GameState.set_flag("flag_roland_headed_to_ruin")
	GameState.set_current_room("room_old_windmill_ruin")
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = SaveSystem.new("user://reel_%d" % OS.get_process_id())
	add_child(_main)
	_ui = _main.battle_ui
	await _frames(3)
	if "--roster" in OS.get_cmdline_user_args():
		GameState.set_ui_mode(GameConstants.UIMode.BATTLE)
		_main.hud.hide()
		_main.world_viewport_container.hide()
		EventBus.battle_music_changed.emit("meadow_nest")
		var first: bool = await _exhibition("windmill_guardian", ["fina", "noah"])
		var second: bool = await _exhibition("meadow_nest", ["kasim", "amu"])
		print("Exhibition complete ", first and second)
		_main.queue_free()
		await _frames(6)
		get_tree().quit(0 if first and second else 1)
		return
	var fight: BattleEngine = GameState.begin_battle("windmill_guardian", 3)
	if not fight:
		push_error("Guardian unavailable")
		get_tree().quit(1)
		return
	_main.hud.hide()
	_main.world_viewport_container.hide()
	EventBus.battle_music_changed.emit("windmill_guardian")
	_ui.open(fight)
	await _frames(24)
	while _ui.menu == GameConstants.BattleMenu.COMMAND and fight.round_number < 6:
		var archer: bool = fight.current_actor() == 0
		var skill: bool = (fight.round_number == 1 and not archer) or (fight.round_number == 2 and archer)
		var boost: int = 0
		if fight.round_number > 2 or (fight.round_number == 2 and not archer):
			boost = mini(3, fight.unit(fight.current_actor()).bp)
		await _command(skill, boost)
	print("Reel outcome ", fight.outcome)
	await _frames(98)
	_main.queue_free()
	await _frames(6)
	get_tree().quit(0 if fight.outcome == GameConstants.BattleOutcome.VICTORY else 1)
