extends Node

var _main: Node
var _out: String = OS.get_environment("UI_OUT")


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _press(action: String, frames: int = 28) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_viewport().push_input(event, true)
	await _frames(frames)


func _photo(key: String) -> void:
	if _out.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var path: String = _out.path_join(key + ".png")
	if get_viewport().get_texture().get_image().save_png(path) != OK:
		push_error("Could not save " + path)
		get_tree().quit(1)


func _ready() -> void:
	AudioServer.set_bus_mute(0, true)
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_flag("flag_seen_pickle_seal")
	GameState.set_flag("flag_prologue_seal_obtained")
	GameState.set_current_room("room_windbell_road")
	var snapshot: Dictionary = GameState.to_save_dict()
	snapshot.party_exp = 73
	snapshot.grades = {"reed_bow": 2, "riveted_shield": 1, "iron_wrist": 1}
	snapshot.unlocked_books.assign(DataManager.books.keys())
	snapshot.inventory = {"reed_bow": 1, "quilt_band": 1, "riveted_shield": 1, "iron_wrist": 1, "green_wind_seal": 1}
	GameState.from_save_dict(snapshot)
	GameState.equip("reed_bow", "raine")
	GameState.equip("quilt_band", "raine")
	GameState.equip("riveted_shield", "hilda")
	GameState.equip("green_wind_seal", "raine")
	var directory: String = "user://ui_reel_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = SaveSystem.new(directory)
	_main.audio_path = directory.path_join("audio.cfg")
	add_child(_main)
	await _frames(16)
	await _photo("explore")
	await _press(GameConstants.ACTION_OPEN_JOURNAL, 48)
	await _photo("atlas")
	await _press(GameConstants.ACTION_MOVE_UP, 12)
	await _press(GameConstants.ACTION_MOVE_UP, 16)
	await _press(GameConstants.ACTION_INTERACT, 32)
	await _press(GameConstants.ACTION_MOVE_DOWN, 18)
	await _press(GameConstants.ACTION_INTERACT, 54)
	await _photo("tasks")
	await _press(GameConstants.ACTION_CANCEL, 32)
	await _press(GameConstants.ACTION_MOVE_DOWN, 12)
	await _press(GameConstants.ACTION_MOVE_DOWN, 12)
	await _press(GameConstants.ACTION_AUDIO_MENU, 58)
	await _photo("settings")
	await _press(GameConstants.ACTION_CANCEL)
	await _press(GameConstants.ACTION_INTERACT, 56)
	await _photo("equipment")
	await _press(GameConstants.ACTION_MOVE_DOWN, 18)
	await _press(GameConstants.ACTION_MOVE_DOWN)
	await _press(GameConstants.ACTION_INTERACT)
	await _press(GameConstants.ACTION_INTERACT, 40)
	await _press(GameConstants.ACTION_MOVE_RIGHT, 36)
	await _press(GameConstants.ACTION_MOVE_LEFT)
	await _press(GameConstants.ACTION_PATH_ACTION)
	await _press(GameConstants.ACTION_MOVE_RIGHT)
	await _press(GameConstants.ACTION_INTERACT, 48)
	await _photo("study")
	await _press(GameConstants.ACTION_MOVE_DOWN)
	await _press(GameConstants.ACTION_INTERACT, 36)
	await _press(GameConstants.ACTION_TOWN_GUIDE, 72)
	await _photo("advanced")
	await _press(GameConstants.ACTION_TOWN_GUIDE, 48)
	await _press(GameConstants.ACTION_BOOST_INC, 72)
	await _photo("passive")
	_main.book_reader_ui.tab_books_btn.pressed.emit()
	await _frames(36)
	await _press(GameConstants.ACTION_MOVE_DOWN, 40)
	await _press(GameConstants.ACTION_MOVE_UP, 36)
	await _press(GameConstants.ACTION_OPEN_JOURNAL, 10)
	GameState.apply_actions_batch([
		{"type": GameConstants.EFFECT_SET_FLAG, "key": "flag_returned_roland_kerchief"},
		{"type": GameConstants.EFFECT_ADD_GOLD, "amount": 40},
		{"type": GameConstants.EFFECT_ADD_ITEM, "id": "roast_skewer", "qty": 2},
	])
	await _frames(40)
	await _photo("award")
	await _frames(352)
	var fight: BattleEngine = GameState.begin_battle("windbell_slimes", 3)
	if fight == null or GameState.secondary.is_empty() or not GameState.study_plan("raine").ranks.has("skill_fork_arrow"):
		push_error("Journal demonstration failed")
		get_tree().quit(1)
		return
	_main.hud.hide()
	_main.world_viewport_container.hide()
	_main.battle_ui.open(fight)
	await _frames(34)
	await _photo("battle")
	await _press(GameConstants.ACTION_MOVE_DOWN)
	await _press(GameConstants.ACTION_INTERACT)
	await _press(GameConstants.ACTION_INTERACT)
	await _press(GameConstants.ACTION_BOOST_INC)
	await _press(GameConstants.ACTION_INTERACT, 70)
	_main.queue_free()
	await _frames(6)
	GameState.reset_new_game()
	get_tree().quit()
