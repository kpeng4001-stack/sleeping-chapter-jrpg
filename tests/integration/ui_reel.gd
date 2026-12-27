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
	if "--growth" in OS.get_cmdline_user_args():
		await _growth()
		return
	if "--bestiary" in OS.get_cmdline_user_args():
		await _bestiary()
		return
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


func _growth() -> void:
	for step: int in 4:
		await _press(GameConstants.ACTION_MOVE_UP, 8)
	await _press(GameConstants.ACTION_INTERACT, 10)
	await _photo("status")
	await _press(GameConstants.ACTION_MOVE_RIGHT, 10)
	await _photo("partner")
	await _press(GameConstants.ACTION_INTERACT, 10)
	await _photo("milestones")
	await _press(GameConstants.ACTION_INTERACT, 10)
	await _photo("future")
	await _press(GameConstants.ACTION_INTERACT, 10)
	await _photo("last")
	await _press(GameConstants.ACTION_OPEN_JOURNAL, 8)
	var near: Dictionary = GameState.to_save_dict()
	near.party_exp = 257
	GameState.from_save_dict(near)
	_main.hud.clear_notifications()
	GameState.set_flag("flag_meadow_home")
	await _frames(38)
	await _photo("level_glow")
	await _frames(34)
	await _photo("level_up")
	_main.hud.clear_notifications()
	near.party_exp = 867098 - 122
	GameState.from_save_dict(near)
	GameState.set_flag("flag_meadow_home")
	await _frames(75)
	await _photo("level_cap")
	_main.hud.clear_notifications()
	_main.book_reader_ui.open_journal(GameConstants.STATUS_PAGE)
	await _frames(10)
	await _photo("max")
	_main.sound.music.switch_to("", {}, 0.01)
	_main.sound.ambience.switch_to("", {}, 0.01)
	await _frames(16)
	await _press(GameConstants.ACTION_OPEN_JOURNAL, 8)
	_main.queue_free()
	await _frames(60)
	GameState.reset_new_game()
	get_tree().quit()


func _bestiary() -> void:
	for i: int in 3:
		await _press(GameConstants.ACTION_MOVE_UP, 9)
	await _press(GameConstants.ACTION_INTERACT, 15)
	await _photo("tracks")
	await _press(GameConstants.ACTION_CANCEL)
	await _press(GameConstants.ACTION_OPEN_JOURNAL)
	var save: Dictionary = GameState.to_save_dict()
	save.bestiary = {"wheat_slime": 4, "grumpy_scarecrow": 2, "honey_guard": 2, "lost_ram": 1, "bell_magpie": 3, "windmill_golem": 1, "boiler_crab": 2, "slag_slime": 2, "steam_colossus": 1}
	save.known_weaknesses = {"wheat_slime": ["fire"], "boiler_crab": ["wind", "shield"], "bell_magpie": ["bow"], "windmill_golem": ["fire", "bow"]}
	GameState.from_save_dict(save)
	await _press(GameConstants.ACTION_OPEN_JOURNAL)
	await _press(GameConstants.ACTION_INTERACT)
	var book: Bestiary = _main.book_reader_ui.bestiary
	for i: int in DataManager.enemies.size():
		if book._selected in ["boiler_crab", "bell_magpie", "windmill_golem", "slag_slime", "steam_colossus"]:
			await _photo("bestiary_" + book._selected)
		if book._selected == "boiler_crab":
			await _press(GameConstants.ACTION_INTERACT, 6)
			await _photo("charge")
		await _press(GameConstants.ACTION_MOVE_DOWN, 8)
	await _press(GameConstants.ACTION_MOVE_RIGHT, 10)
	await _photo("known")
	await _press(GameConstants.ACTION_OPEN_JOURNAL)
	save.current_room_id = "room_ember_hall"
	save.region_progress["red_canyon"] = 100
	for flag: String in ["flag_ch1_valve", "flag_ch1_track", "flag_ch1_brace", "flag_ch1_giant", "flag_ch1_seal_obtained", "flag_ch1_completed"]:
		save.flags[flag] = true
	GameState.from_save_dict(save)
	_main.world_map.load_room(save.current_room_id)
	await _frames(36)
	await _photo("patrols")
	var patrol: String = "canyon_rail" if "--rail" in OS.get_cmdline_user_args() else "canyon_kiln"
	var fight: BattleEngine = GameState.begin_battle(patrol, 17)
	if fight == null:
		push_error("Missing foundry patrol")
		get_tree().quit(1)
		return
	_main.hud.hide()
	_main.world_viewport_container.hide()
	_main.battle_ui.open(fight)
	await _frames(92)
	await _photo(patrol)
	_main.queue_free()
	await _frames(6)
	GameState.reset_new_game()
	get_tree().quit()
