extends "res://tests/integration/replay.gd"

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
		await _finish_replay(_main, 1)


func _ready() -> void:
	AudioServer.set_bus_mute(0, true)
	GameState.reset_new_game()
	if "--title" in OS.get_cmdline_user_args():
		await _title()
		return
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
	_main = _make_main()
	add_child(_main)
	await _frames(16)
	await _photo("explore")
	if "--pages" in OS.get_cmdline_user_args():
		await _pages()
		return
	if "--charts" in OS.get_cmdline_user_args():
		await _charts()
		return
	if "--gear" in OS.get_cmdline_user_args():
		_main.sound.set_level("effects", 0)
		var book: BookReaderUI = _main.book_reader_ui
		book.open_journal(1)
		await _frames(18)
		await _photo("empty_collection")
		book.close_journal()
		book.open_journal(6)
		await _press(GameConstants.ACTION_MOVE_DOWN, 20)
		await _photo("report")
		book.close_journal()
		var base_gear: Dictionary = GameState.to_save_dict()
		var supplies: Dictionary = base_gear.duplicate(true)
		supplies.inventory.merge({"roast_skewer": 2, "baked_small_fish": 1, "orchard_apple": 2, "sage_tea": 1, "herb_broth": 1})
		supplies.vitals = {"raine": {"hp": 80, "sp": 12}}
		GameState.from_save_dict(supplies)
		book.open_journal(2)
		await _press(GameConstants.ACTION_BOOST_INC, 18)
		await _photo("meals")
		await _press(GameConstants.ACTION_BOOST_INC, 18)
		await _photo("supplies")
		await _press(GameConstants.ACTION_BOOST_INC, 18)
		book._show_item_detail("iron_wrist")
		await _frames(18)
		await _photo("bag")
		book.close_journal()
		GameState.from_save_dict(base_gear)
		await _gear_previews()
		return
	if "--hud" in OS.get_cmdline_user_args():
		await _hud()
		return
	if "--lessons" in OS.get_cmdline_user_args():
		_main.book_reader_ui.open_journal(GameConstants.LESSON_PAGE)
		await _frames(14)
		await _photo("lessons")
		await _finish_replay(_main)
		return
	if "--saves" in OS.get_cmdline_user_args():
		await _saves()
		return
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
	if "--keepsakes" in OS.get_cmdline_user_args():
		_main.sound.set_level("effects", 0)
		await _press(GameConstants.ACTION_MOVE_UP, 14)
		await _press(GameConstants.ACTION_INTERACT, 20)
		await _photo("keepsakes")
		await _press(GameConstants.ACTION_INTERACT, 20)
		await _photo("worn")
		await _press(GameConstants.ACTION_OPEN_JOURNAL, 22)
		_main.book_reader_ui.open_journal(GameConstants.STATUS_PAGE)
		await _frames(18)
		await _photo("token_status")
		await _press(GameConstants.ACTION_OPEN_JOURNAL, 18)
		GameState.set_current_room("room_old_windmill_ruin")
		_main.world_map.load_room(GameState.current_room_id)
		await _frames(10)
		var owl: BattleEngine = GameState.begin_battle("ridge_watch", 3)
		if owl == null:
			push_error("Missing ridge battle for keepsake demonstration")
			await _finish_replay(_main, 1)
			return
		_main.hud.hide()
		_main.world_viewport_container.hide()
		_main.battle_ui.open(owl)
		await _frames(34)
		await _photo("element")
		await _press(GameConstants.ACTION_INTERACT, 18)
		await _press(GameConstants.ACTION_INTERACT, 64)
		await _photo("element_hit")
		await _frames(100)
		await _press(GameConstants.ACTION_INTERACT, 16)
		await _press(GameConstants.ACTION_INTERACT, 158)
		await _press(GameConstants.ACTION_INTERACT, 16)
		await _press(GameConstants.ACTION_INTERACT, 28)
		await _photo("relay")
		await _finish_replay(_main)
		return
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
	await _press(GameConstants.ACTION_MOVE_RIGHT, 12)
	await _press(GameConstants.ACTION_MOVE_RIGHT, 12)
	await _press(GameConstants.ACTION_MOVE_DOWN, 44)
	await _photo("advanced")
	await _press(GameConstants.ACTION_TOWN_GUIDE, 48)
	await _press(GameConstants.ACTION_BOOST_INC, 72)
	await _photo("passive")
	await _press(GameConstants.ACTION_TOWN_GUIDE, 36)
	await _photo("hearth")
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
		await _finish_replay(_main, 1)
		return
	_main.hud.hide()
	_main.world_viewport_container.hide()
	_main.battle_ui.open(fight)
	await _frames(34)
	await _photo("battle")
	await _press(GameConstants.ACTION_MOVE_DOWN)
	await _press(GameConstants.ACTION_INTERACT)
	await _photo("skills")
	await _press(GameConstants.ACTION_INTERACT)
	await _press(GameConstants.ACTION_BOOST_INC)
	await _press(GameConstants.ACTION_INTERACT, 70)
	await _finish_replay(_main)


func _pages() -> void:
	GameState.begin_journey()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	var box: DialogueBox = _main.dialogue_box
	box.text_speed = GameConstants.TEXT_SPEED_FACTORS.find(0.0)
	_main.world_map.load_room(GameConstants.TOWN_ROOM_ID, "from_house")
	await _frames(22)
	if not box.is_dialogue_active() or GameState.party_ids != ["raine"] or _main.world_map.follower.visible:
		push_error("The first town dialogue must open with Raine alone")
		await _finish_replay(_main, 1)
		return
	await _photo("dialogue")
	for i: int in box._lines.size():
		box.click_text()
	if not GameState.has_flag(GameConstants.TOWN_INTRO_DONE_FLAG):
		push_error("The town introduction did not finish")
		await _finish_replay(_main, 1)
		return
	if not GameState.open_commissions("notice_board_01"):
		push_error("Failed to open the commission board")
		await _finish_replay(_main, 1)
		return
	await _frames(24)
	await _photo("commissions")
	await _press(GameConstants.ACTION_INTERACT, 16)
	await _press(GameConstants.ACTION_CANCEL, 12)
	GameState.record_default_inspection("town_well")
	if not GameState.open_commissions("notice_board_01"):
		push_error("Failed to reopen the commission board")
		await _finish_replay(_main, 1)
		return
	await _frames(24)
	await _photo("commission_ready")
	await _press(GameConstants.ACTION_INTERACT, 16)
	await _photo("commission_reply")
	await _press(GameConstants.ACTION_CANCEL, 12)
	GameState.set_flag("flag_joe_letter_01_started")
	_main.hud.clear_notifications()
	var mayor: Node2D = _main.world_map.entities_layer.get_node("Npc_npc_mayor_barton")
	_main.world_map.restore_player([mayor.position.x, mayor.position.y + 49], "up")
	await _frames(22)
	mayor.interact()
	await _frames(16)
	await _photo("resident")
	await _press(GameConstants.ACTION_DIALOGUE_LOG, 12)
	await _photo("dialogue_log")
	await _press(GameConstants.ACTION_CANCEL, 8)
	await _finish_replay(_main)


func _charts() -> void:
	await _press(GameConstants.ACTION_TOWN_GUIDE)
	await _photo("regional")
	await _press(GameConstants.ACTION_MOVE_UP)
	await _photo("world")
	await _press(GameConstants.ACTION_MOVE_DOWN, 14)
	await _press(GameConstants.ACTION_MOVE_DOWN, 14)
	await _photo("town_map")
	await _press(GameConstants.ACTION_MOVE_RIGHT, 14)
	await _photo("town_roster")
	await _press(GameConstants.ACTION_MOVE_RIGHT, 14)
	await _photo("town_homes")
	await _press(GameConstants.ACTION_CANCEL)
	var state: Dictionary = GameState.to_save_dict()
	state.vitals = {"raine": {"hp": 26, "sp": 0}, "hilda": {"hp": 140, "sp": 21}}
	GameState.from_save_dict(state)
	await _frames(15)
	var fight: BattleEngine = GameState.begin_battle("windbell_slimes", 3)
	_main.hud.hide()
	_main.world_viewport_container.hide()
	_main.battle_ui.open(fight)
	await _frames(34)
	await _photo("danger")
	await _frames(60)
	await _finish_replay(_main)


func _growth() -> void:
	for step: int in 4:
		await _press(GameConstants.ACTION_MOVE_UP, 8)
	await _press(GameConstants.ACTION_INTERACT, 10)
	await _photo("status")
	await _press(GameConstants.ACTION_MOVE_RIGHT, 10)
	await _photo("partner")
	await _press(GameConstants.ACTION_INTERACT, 10)
	await _press(GameConstants.ACTION_MOVE_DOWN, 8)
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
	near.party_exp = 346873 - 122
	GameState.from_save_dict(near)
	GameState.set_flag("flag_meadow_home")
	await _frames(75)
	await _photo("level_cap")
	_main.hud.clear_notifications()
	_main.book_reader_ui.open_journal(GameConstants.STATUS_PAGE)
	await _frames(10)
	await _photo("max")
	await _press(GameConstants.ACTION_INTERACT, 10)
	await _photo("completed")
	await _frames(16)
	await _press(GameConstants.ACTION_OPEN_JOURNAL, 8)
	await _finish_replay(_main)


func _bestiary() -> void:
	for i: int in 3:
		await _press(GameConstants.ACTION_MOVE_UP, 9)
	await _press(GameConstants.ACTION_INTERACT, 15)
	await _photo("tracks")
	await _press(GameConstants.ACTION_CANCEL)
	await _press(GameConstants.ACTION_OPEN_JOURNAL)
	var save: Dictionary = GameState.to_save_dict()
	save.bestiary = {"moss_stag": 1, "gauge_jelly": 3, "wheat_slime": 4, "grumpy_scarecrow": 2, "honey_guard": 2, "lost_ram": 1, "bell_magpie": 3, "windmill_golem": 1, "boiler_crab": 2, "slag_slime": 2, "steam_colossus": 1}
	save.known_weaknesses = {"wheat_slime": ["fire"], "boiler_crab": ["wind", "shield"], "bell_magpie": ["bow"], "windmill_golem": ["fire", "bow"]}
	GameState.from_save_dict(save)
	await _press(GameConstants.ACTION_OPEN_JOURNAL)
	await _press(GameConstants.ACTION_INTERACT)
	var book: Bestiary = _main.book_reader_ui.bestiary
	for i: int in DataManager.enemies.size():
		if book._selected in ["mail_mole", "moss_stag", "gauge_jelly", "boiler_crab", "bell_magpie", "windmill_golem", "slag_slime", "steam_colossus"]:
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
	if "--shell" in OS.get_cmdline_user_args():
		patrol = "canyon_shell"
	var fight: BattleEngine = GameState.begin_battle(patrol, 17)
	if fight == null:
		push_error("Missing foundry patrol")
		await _finish_replay(_main, 1)
		return
	_main.hud.hide()
	_main.world_viewport_container.hide()
	_main.battle_ui.open(fight)
	await _frames(92)
	if patrol == "canyon_shell":
		await _press(GameConstants.ACTION_INTERACT, 8)
		await _press(GameConstants.ACTION_MOVE_RIGHT, 8)
	await _photo(patrol)
	if patrol == "canyon_shell":
		await _sweep_preview()
	await _finish_replay(_main)


func _title() -> void:
	_main = _make_main()
	add_child(_main)
	await _frames(56)
	await _photo("first_title")
	await _press(GameConstants.ACTION_AUDIO_MENU, 16)
	await _photo("first_options")
	await _press(GameConstants.ACTION_CANCEL, 6)
	await _press(GameConstants.ACTION_CANCEL, 8)
	await _photo("exit_title")
	await _release_scene(_main)
	_main = _make_main()
	var record: Dictionary = GameState.capture_save(Vector2(288, 256), GameConstants.DIRECTION_DOWN)
	record.current_room_id = GameConstants.TOWN_ROOM_ID
	record.flags[GameConstants.INTRO_DONE_FLAG] = true
	record.flags[GameConstants.TOWN_INTRO_DONE_FLAG] = true
	record.saved_at = "2026-05-08 17:45:29"
	if _main.save_system.write_slot(0, record) != OK:
		push_error("Could not stage a returning traveler")
		await _finish_replay(_main, 1)
		return
	add_child(_main)
	await _frames(56)
	await _photo("return_title")
	await _press(GameConstants.ACTION_NEW_GAME, 8)
	await _photo("title_new")
	await _press(GameConstants.ACTION_CANCEL, 8)
	await _press(GameConstants.ACTION_MOVE_DOWN, 8)
	await _photo("title_replay")
	await _finish_replay(_main)


func _sweep_preview() -> void:
	var setup: Dictionary = GameState.get_battle_setup("canyon_shell").duplicate(true)
	setup.heroes[0].skills.append("ex_skyline")
	setup.skills.ex_skyline = DataManager.get_skill("ex_skyline")
	setup.rules.bp_initial = 3
	setup.known_weaknesses = {"basalt_tortoise": ["wind"], "soot_drake": ["wind"], "gauge_jelly": ["bow"]}
	_main.battle_ui.open(BattleEngine.new(setup, 17))
	await _press(GameConstants.ACTION_MOVE_DOWN, 8)
	await _press(GameConstants.ACTION_INTERACT, 8)
	await _press(GameConstants.ACTION_MOVE_UP, 8)
	await _press(GameConstants.ACTION_INTERACT, 16)
	await _photo("sweep")
	await _press(GameConstants.ACTION_INTERACT, 26)
	await _photo("ex_skyline")


func _saves() -> void:
	var menu: SaveMenu = _main.save_menu
	var entries: Array[Dictionary] = _main.save_system.slots()
	var record: Dictionary = GameState.to_save_dict()
	record.played_seconds = 5025
	record.saved_at = "2026-05-08 17:45:29"
	entries[0] = {"status": GameConstants.SlotStatus.READY, "data": record}
	var earlier: Dictionary = record.duplicate(true)
	earlier.current_room_id = GameConstants.TOWN_ROOM_ID
	earlier.played_seconds = 3874
	earlier.saved_at = "2026-05-08 17:26:18"
	entries[1] = {"status": GameConstants.SlotStatus.READY, "data": earlier}
	menu.open(entries, true, true)
	await _frames(18)
	await _photo("continue")
	await _press(GameConstants.ACTION_NEW_GAME, 6)
	await _photo("new_game")
	await _press(GameConstants.ACTION_CANCEL, 6)
	menu.open(entries, false)
	await _frames(20)
	await _photo("save")
	await _press(GameConstants.ACTION_RETURN_TITLE, 8)
	await _photo("return_home")
	await _press(GameConstants.ACTION_CANCEL, 8)
	await _press(GameConstants.ACTION_MOVE_UP, 18)
	await _press(GameConstants.ACTION_INTERACT, 6)
	await _photo("overwrite")
	entries[0].recovered = true
	entries[1] = {"status": GameConstants.SlotStatus.UNREADABLE}
	entries[2] = {"status": GameConstants.SlotStatus.DAMAGED}
	entries[3] = {"status": GameConstants.SlotStatus.FUTURE}
	menu.open(entries, true)
	await _press(GameConstants.ACTION_MOVE_UP, 20)
	await _photo("load")
	earlier.schema_version = 2
	earlier.party_ids = ["retired", "raine", "raine", "hilda"]
	entries[1] = {"status": GameConstants.SlotStatus.READY, "data": earlier, "protected_backup": true}
	menu.open(entries, false)
	await _frames(16)
	await _photo("protected_backup")
	entries[0] = {"status": GameConstants.SlotStatus.FUTURE}
	menu.open(entries, true, true)
	await _press(GameConstants.ACTION_NEW_GAME, 8)
	await _photo("protected_auto")
	await _finish_replay(_main)


func _hud() -> void:
	var snapshot: Dictionary = GameState.to_save_dict()
	snapshot.world_minutes = 360
	snapshot.inventory.roast_skewer = 2
	snapshot.vitals = {"raine": {"hp": 89, "sp": 21}}
	GameState.from_save_dict(snapshot)
	_main.world_map.load_room(GameConstants.TOWN_ROOM_ID)
	await _frames(8)
	var joe: Interactable = _main.world_map.entities_layer.get_node("Npc_npc_postman_joe")
	var placed: bool = _main.world_map.restore_player([joe.position.x, joe.position.y + 30], GameConstants.DIRECTION_UP)
	await _frames(112)
	if not placed or _main.world_map.player.get_current_target_summary().get("id") != joe.interactable_id:
		push_error("HUD camera missed the morning courier")
		await _finish_replay(_main, 1)
		return
	await _photo("interact")
	await _press(GameConstants.ACTION_PATH_ACTION, 20)
	await _photo("path_menu")
	await _press(GameConstants.ACTION_MOVE_DOWN, 12)
	await _photo("path_cost")
	await _press(GameConstants.ACTION_INTERACT, 20)
	for line: int in 32:
		if not _main.dialogue_box.is_dialogue_active():
			break
		await _press(GameConstants.ACTION_INTERACT, 3)
	await _press(GameConstants.ACTION_PATH_ACTION, 16)
	if not _main.path_action_menu.visible or GameState.get_item_count("roast_skewer") != 1:
		push_error("Courier exchange did not complete")
		await _finish_replay(_main, 1)
		return
	await _photo("path_used")
	await _press(GameConstants.ACTION_CANCEL, 5)
	_main.hud.clear_notifications()
	_main.world_map.restore_player([592, 575], GameConstants.DIRECTION_UP)
	await _frames(30)
	await _photo("well")
	await _finish_replay(_main)


func _gear_previews() -> void:
	var base: Dictionary = GameState.to_save_dict()
	for key: String in ["quality", "gear_pairs", "gear_transfer"]:
		var snapshot: Dictionary = base.duplicate(true)
		snapshot.inventory = {"gale_bow": 1, "reed_bow": 1, "thorn_bow": 1, "cable_bow": 1}
		snapshot.equipped = {"reed_bow": "raine"}
		snapshot.grades = {"thorn_bow": 1, "gale_bow": 2}
		if key == "gear_pairs":
			snapshot.inventory.merge({"quilt_band": 1, "wheat_pendant": 1})
			snapshot.equipped.merge({"quilt_band": "raine", "wheat_pendant": "raine"})
			snapshot.secondary.assign(["wheat_pendant"])
			snapshot.grades = {"thorn_bow": 2, "gale_bow": 1}
			snapshot.enhancements = {"thorn_bow": 3}
		if key == "gear_transfer":
			snapshot.inventory.merge({"quilt_band": 1, "iron_wrist": 1, "windmill_badge": 1, "wheat_pendant": 1, "riveted_shield": 1})
			snapshot.equipped.merge({"quilt_band": "raine", "iron_wrist": "hilda", "riveted_shield": "hilda", "wheat_pendant": "hilda"})
			snapshot.secondary.assign(["wheat_pendant"])
			snapshot.grades = {"reed_bow": 2, "iron_wrist": 1}
		GameState.from_save_dict(snapshot)
		_main.book_reader_ui.open_journal(4)
		await _frames(10)
		if key == "gear_transfer":
			await _press(GameConstants.ACTION_MOVE_DOWN, 10)
		await _press(GameConstants.ACTION_INTERACT, 38)
		await _photo(key)
		_main.book_reader_ui.close_journal()
	base.current_room_id = "room_red_anvil"
	base.world_minutes = 630
	base.gold = 175
	base.inventory.erase("iron_wrist")
	base.grades.erase("iron_wrist")
	base.inventory.windmill_badge = 1
	base.equipped.windmill_badge = "raine"
	base.secondary.assign(["windmill_badge"])
	GameState.from_save_dict(base)
	_main.world_map.load_room(GameState.current_room_id)
	await _frames(16)
	_main.shop_menu.open("npc_brann")
	await _frames(18)
	await _photo("smith")
	await _press(GameConstants.ACTION_CANCEL, 10)
	base.gold = 100
	base.inventory = {"thorn_bow": 1, "reed_bow": 1, "riveted_shield": 1, "honey_shield": 1, "iron_sand": 7}
	base.equipped = {"thorn_bow": "raine"}
	base.secondary.clear()
	base.grades = {"thorn_bow": 2}
	GameState.from_save_dict(base)
	_main.shop_menu.open("npc_brann")
	await _press(GameConstants.ACTION_MOVE_LEFT, 12)
	await _press(GameConstants.ACTION_BOOST_INC, 10)
	await _press(GameConstants.ACTION_BOOST_INC, 20)
	await _photo("forge")
	await _press(GameConstants.ACTION_INTERACT, 18)
	await _photo("forge_confirm")
	await _press(GameConstants.ACTION_CANCEL, 8)
	await _press(GameConstants.ACTION_CANCEL, 8)
	base.enhancements = {"thorn_bow": 3}
	base.inventory.erase("honey_shield")
	base.grades.clear()
	GameState.from_save_dict(base)
	_main.shop_menu.open("npc_brann")
	_main.shop_menu._set_action(GameConstants.ShopAction.TRANSFER)
	await _frames(16)
	await _photo("forge_transfer")
	await _press(GameConstants.ACTION_CANCEL, 8)
	base.enhancements = {}
	base.current_room_id = "room_mint_leaf"
	base.gold = 92
	base.inventory = {"slime_gel": 4}
	base.equipped = {}
	base.grades = {}
	GameState.from_save_dict(base)
	_main.world_map.load_room(GameState.current_room_id)
	await _frames(16)
	_main.shop_menu.open("npc_orio")
	_main.shop_menu._set_action(GameConstants.ShopAction.ALCHEMY)
	await _frames(60)
	await _photo("alchemy")
	await _finish_replay(_main)
