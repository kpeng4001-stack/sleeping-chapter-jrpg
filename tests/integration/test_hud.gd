extends "res://tests/integration/main_scene_suite.gd"

var _check: Callable
var _tree: SceneTree
var _hud: HudOverlay


func run(parent: Node, check: Callable, directory: String) -> void:
	_check = check
	_tree = parent.get_tree()
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_current_room(GameConstants.TOWN_ROOM_ID)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = SaveSystem.new(directory)
	_main.audio_path = directory.path_join("audio.cfg")
	parent.add_child(_main)
	_hud = _main.hud
	await _frames()
	_check.call("腌菜缸" in _hud.room_sub_label.text and "[M]" not in _hud.room_sub_label.text and "[Z]" not in _hud.room_sub_label.text, "Keep the route, remove duplicate shortcut instructions")
	_check.call("探索" in _hud.stats_label.text and "藏书" not in _hud.stats_label.text, "Collection counts belong on the shelf")
	_check.call(_hud.journal_btn.text.contains("C") and _hud.journal_btn.tooltip_text.contains("Esc"), "HUD menu shortcut shows C and documents Esc")
	for node: String in ["Settings", "SaveButton", "LoadButton"]:
		var command: Button = _hud.get_node("BottomBar/PartyPanel/" + node)
		_check.call(command.text.contains("F") and command.tooltip_text.contains("F") and command.get_combined_minimum_size().x >= 75, "Keep a clickable command with visible shortcut " + node)
	_check_arrival()
	await _dialogue_lines()
	await _targets()
	await _navigation()
	await _steer()
	await _vitals()
	await _shortcuts()
	await _fast_travel_and_badges()
	await _input_prompts()
	await _repeat_path_action()
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _frames() -> void:
	for i: int in 5:
		await _tree.physics_frame


func _dialogue_lines() -> void:
	var box: DialogueBox = _main.dialogue_box
	var words: Array[Dictionary] = [
		{"speaker": "莱恩", "portrait": "raine", "text": "刚才东门静得出奇。平常罗兰走到哪儿，我闭着眼都能标出来。", "emphasis": "东门"},
		{"text": "莱恩摸到夹在图册里的那张油纸。两道旧折痕，都绕开了画着灯的窗口。"},
		{"speaker": "巴顿", "portrait": "mayor_barton", "text": "那可怪了！我明明戴着一副。小伙子，劳驾帮我数一数鼻梁上有几副？"},
		{"speaker": "莱恩", "portrait": "raine", "text": "路".repeat(54) + "。"},
		{"text": "我记得。"},
	]
	box.clear_history()
	box.start_dialogue({"lines": words})
	var label: RichTextLabel = box.text_label
	for index: int in words.size():
		await _frames()
		var length: int = label.get_total_character_count()
		var before: int = label.get_line_count()
		box._finish_typing_current_line()
		await _tree.process_frame
		_check.call(label.get_parsed_text() == words[index].text and before == label.get_line_count(), "Reflow preserves emphasis, timing and the exact story text")
		_check.call(label.get_content_height() <= label.size.y and before <= 3, "Dialogue fits without scrolling")
		if index < 3:
			var split: int = [18, 21, 17][index]
			_check.call(label.get_character_line(split - 1) == 0 and label.get_character_line(split) == 1, "Use the clause boundary on page " + str(index))
		if index < 4:
			_check.call(before >= 2 and label.get_character_line(length - 1) == label.get_character_line(length - 5), "Avoid a stranded word at the end of dialogue " + str(index))
		else:
			_check.call(before == 1 and is_zero_approx(label.offset_right), "The next short reply recovers the full width")
		if index == 2:
			_press(GameConstants.ACTION_DIALOGUE_LOG)
			_check.call(box.is_log_open() and box.log_overlay.count() == 3, "L opens dialogue backlog with spoken entries")
			_press(GameConstants.ACTION_INTERACT)
			_check.call(box.is_log_open() and box._line_index == 2, "Confirm inside backlog never advances the underlying dialogue")
			_press(GameConstants.ACTION_CANCEL)
			_check.call(not box.is_log_open() and box._line_index == 2, "Cancel closes backlog back to the exact paused line")
		_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.can_player_move(), "No extra input after dialogue reflow")
	box.clear_history()
	_check.call(box.log_overlay.count() == 0, "Clearing history empties the backlog")


func _fast_travel_and_badges() -> void:
	var saved: Dictionary = GameState.to_save_dict()
	var state: Dictionary = saved.duplicate(true)
	state.flags.erase("flag_seen_pickle_seal")
	state.flags.erase("flag_prologue_seal_obtained")
	state.flags.erase("flag_boss_windmill_defeated")
	state.flags.erase("flag_bridge_redrawn")
	state.current_room_id = "room_wheat_town"
	GameState.from_save_dict(state)
	_check.call(GameState.fast_travel_sites().is_empty() and GameState.unspent_study_points() == 0, "Fast travel and study badges stay locked before story unlocks")
	state.flags["flag_seen_pickle_seal"] = true
	state.flags["flag_boss_windmill_defeated"] = true
	GameState.from_save_dict(state)
	_check.call(GameState.fast_travel_sites().is_empty(), "Fast travel is blocked while bridge redraw is pending")
	state.flags["flag_bridge_redrawn"] = true
	state.flags["flag_prologue_seal_obtained"] = true
	state.current_room_id = "room_windbell_road"
	GameState.from_save_dict(state)
	_main.world_map.load_room("room_windbell_road")
	await _frames()
	var sites: Array[String] = GameState.fast_travel_sites()
	_check.call("room_wheat_town" in sites and "room_west_border_gate" in sites and "room_copper_forge" not in sites, "Fast travel unlocks only opened regional hubs")
	_check.call(GameState.unspent_study_points() > 0, "Unspent study points reported once study unlocks")
	var chart: TownGuide = _main.town_guide
	_press(GameConstants.ACTION_TOWN_GUIDE)
	_check.call(chart.visible and chart._zoom == TownGuide.Zoom.REGION and GameState.can_fast_travel(chart._selected_site), "Regional map selects an unlocked fast-travel destination")
	var first_dest: String = chart._selected_site
	_press(GameConstants.ACTION_BOOST_INC)
	_check.call(chart._selected_site != first_dest and GameState.can_fast_travel(chart._selected_site), "E cycles to the next unlocked fast-travel hub")
	var chosen_dest: String = chart._selected_site
	_press(GameConstants.ACTION_INTERACT)
	await _frames()
	await _frames()
	_check.call(not chart.visible and GameState.current_room_id == chosen_dest and GameState.can_player_move(), "Confirming fast travel transitions cleanly to the selected hub")
	GameState.from_save_dict(saved)
	_main.world_map.load_room(saved.current_room_id)
	await _frames()


func _input_prompts() -> void:
	_check.call(not GameState.gamepad_mode, "Input prompts start in keyboard mode")
	_check.call(_hud.journal_btn.text == "菜单  C" and _hud.get_node("BottomBar/PartyPanel/Guide").text == "地图  M", "HUD displays keyboard captions initially")
	_check.call(_main.battle_ui.minus.text == "Q  −" and _main.battle_ui.plus.text == "E  +", "Battle boost buttons show Q/E on keyboard")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	_main._input(pad)
	_check.call(GameState.gamepad_mode, "Gamepad button press activates gamepad prompt mode")
	_check.call(_hud.journal_btn.text == "菜单  X" and _hud.get_node("BottomBar/PartyPanel/Guide").text == "地图 View", "HUD switches captions to gamepad buttons")
	_check.call(_hud.get_node("BottomBar/PartyPanel/Settings").text == "设置 Menu", "Settings button switches to Menu on gamepad")
	var had_skit: bool = _hud.skit_btn.visible
	_hud.skit_btn.visible = true
	_check.call(_hud.get_node("BottomBar").get_combined_minimum_size().x <= 1040.0, "BottomBar fits inside 1080px viewport on gamepad with companion and skit button")
	var saved_four: Dictionary = GameState.to_save_dict()
	var four_state: Dictionary = saved_four.duplicate(true)
	four_state.party_ids = ["raine", "hilda", "noah", "fina"]
	four_state.recruited_ids = ["raine", "hilda", "noah", "fina"]
	GameState.from_save_dict(four_state)
	GameState.set_gamepad_mode(false)
	_hud.skit_btn.visible = true
	await _frames()
	_check.call(_hud.get_node("BottomBar").get_combined_minimum_size().x <= 1040.0, "BottomBar fits inside 1080px viewport with four active heroes and skit button")
	GameState.from_save_dict(saved_four)
	GameState.set_gamepad_mode(true)
	_hud.skit_btn.visible = had_skit
	_check.call(_main.dialogue_box._history_btn.text == "记录 [R3]", "Dialogue history button switches to R3 on gamepad")
	_check.call(_main.battle_ui.minus.text == "LB  −" and _main.battle_ui.plus.text == "RB  +" and _main.battle_ui.back.text == "返回 [B]", "Battle prompts switch to LB/RB/B on gamepad")
	_check.call(_main.audio_menu.get_node("Center/Panel/Column/Buttons/Close").text == "保存并返回  [B]", "Audio menu switches to B on gamepad")
	var drift := InputEventMouseMotion.new()
	drift.relative = Vector2(2.0, 0.0)
	_main._input(drift)
	_check.call(GameState.gamepad_mode, "Accidental mouse motion does not cancel gamepad prompt mode")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_Z
	key.pressed = true
	_main._input(key)
	_check.call(not GameState.gamepad_mode and _hud.journal_btn.text == "菜单  C" and _main.battle_ui.minus.text == "Q  −", "Keyboard input restores keyboard prompts immediately")


func _repeat_path_action() -> void:
	_main.world_map.load_room(GameConstants.TOWN_ROOM_ID)
	await _frames()
	var menu: PathActionMenu = _main.path_action_menu
	var target: Dictionary = GameState.get_interactable_summary("pickle_jar_01")
	var food: int = GameState.get_item_count("roast_skewer")
	var box: DialogueBox = _main.dialogue_box
	menu.open_for_target(target)
	await _frames()
	_check.call(menu.visible and "赤铜烤肉串" in menu._buttons[1].text and "×1" in menu._buttons[1].text, "Show treat cost before committing")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(box.is_dialogue_active() and not menu.visible and GameState.get_item_count("roast_skewer") == food - 1, "Single keyboard confirmation starts the exchange")
	box.start_dialogue({"lines": [{"text": "另一段话"}]})
	_check.call("另一段话" not in box.text_label.get_parsed_text(), "A second dialogue cannot overwrite the paid response")
	for i: int in 8:
		if not box.is_dialogue_active():
			break
		_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.get_item_count("wind_pickle") == 1 and GameState.can_player_move(), "Gift granted exactly once on closing")
	menu.open_for_target(target)
	await _frames()
	_check.call("已记下" in menu._buttons[1].text and "×1" not in menu._buttons[1].text, "Reopening does not advertise a spent offer")
	_click(menu._buttons[1])
	_check.call(box.is_dialogue_active() and GameState.get_item_count("roast_skewer") == food - 1, "Clicking a spent offer never spends food again")
	for i: int in 8:
		if not box.is_dialogue_active():
			break
		_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.get_item_count("wind_pickle") == 1 and GameState.can_player_move(), "No second gift or stuck dialogue")


func _pointer(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = down
	_main.get_viewport().push_input(event, true)


func _click(control: Control) -> void:
	var center: Vector2 = control.get_global_rect().get_center()
	_pointer(center, true)
	_pointer(center, false)


func _check_arrival() -> void:
	for entry: Dictionary in EventBus.room_loaded.get_connections():
		_check.call(entry.callable.get_object() != _hud, "Do not rebuild the HUD twice on room arrival")
	_main.world_map.load_room("room_windbell_road")
	_check.call(DataManager.rooms.room_windbell_road.name in _hud.room_name_label.text, "Arrival updates the HUD in the current frame")
	_main.world_map.load_room(GameConstants.TOWN_ROOM_ID)
	_check.call(DataManager.rooms[GameConstants.TOWN_ROOM_ID].name in _hud.room_name_label.text, "Return restores the town title")


func _targets() -> void:
	var world: WorldMap = _main.world_map
	_check.call(world.restore_player([388, 294], "up"), "Approach the mailbox")
	await _frames()
	_check.call(_hud.prompt_panel.is_visible_in_tree(), "Show prompt by the mailbox")
	_press(GameConstants.ACTION_PATH_ACTION)
	_check.call(_main.path_action_menu.visible and not _hud.prompt_panel.is_visible_in_tree(), "Hide prompt immediately under path menu")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(_hud.prompt_panel.is_visible_in_tree(), "Cancel restores the same target")
	var inspect: Button = _hud.get_node_or_null("PromptPanel/Actions/Inspect")
	var path: Button = _hud.get_node_or_null("PromptPanel/Actions/Path")
	_check.call(inspect != null and path != null, "Separate clickable interaction and path prompts")
	if not inspect or not path:
		return
	_check.call("信箱" in inspect.text and "勘察" in path.text, "Show mailbox and available action")
	_click(path)
	_pointer_button(MOUSE_BUTTON_WHEEL_DOWN)
	_check.call(_main.path_action_menu._selected_idx == 1, "Wheel previews next path action")
	_pointer_button(MOUSE_BUTTON_WHEEL_UP)
	await _frames()
	_check.call(_main.path_action_menu.visible and not _hud.visible, "Click opens path menu without activating an action")
	_click(_main.path_action_menu.get_node("MenuPanel/MenuVBox/Header/Close"))
	_check.call(_hud.prompt_panel.is_visible_in_tree() and GameState.can_player_move(), "Click to return from path menu")
	var point: Vector2 = inspect.get_global_rect().get_center()
	_pointer(point, true)
	_check.call(world.restore_player([592, 575], "up"), "Move to the well while holding the button")
	await _frames()
	_pointer(point, false)
	_check.call(GameState.can_player_move() and "石井" in inspect.text and not path.visible, "Releasing over another target never triggers it")
	_click(inspect)
	_check.call(_main.dialogue_box.is_dialogue_active() and not _hud.prompt_panel.visible, "Click to inspect without skipping the dialogue")
	for i: int in 20:
		if not _main.dialogue_box.is_dialogue_active():
			break
		_press(GameConstants.ACTION_INTERACT)
	_check.call(_hud.prompt_panel.is_visible_in_tree(), "Prompt comes back after dialogue")
	world.player.reset_trail(Vector2(1250, 624))
	_check.call(not _hud.prompt_panel.visible, "Leaving clears the prompt")
	_all_prompts(inspect, path)


func _all_prompts(inspect: Button, path: Button) -> void:
	for id: String in DataManager.interactables:
		var target: Dictionary = GameState.get_interactable_summary(id)
		EventBus.interaction_target_changed.emit(target)
		_check.call(target.display_name in inspect.text and path.visible != target.path_action_names.is_empty(), "Prompt matches " + id)
		_check.call(_hud.prompt_panel.get_combined_minimum_size().x <= _hud.size.x - 40, "Prompt fits " + id)
		if DataManager.npcs.has(id):
			_check.call("交谈" in inspect.text, "Talk to " + id)
		if DataManager.interactables[id].has("wind_dial"):
			_check.call("转动" in inspect.text, "Turn " + id)
	EventBus.interaction_target_changed.emit({})


func _vitals() -> void:
	var strip: HBoxContainer = _hud.get_node("BottomBar/PartyPanel")
	var state: Dictionary = GameState.to_save_dict()
	state.vitals = {"raine": {"hp": 37, "sp": 0}}
	state.unlocked_skits.assign(DataManager.skits.keys())
	GameState.from_save_dict(state)
	await _frames()
	var stats: Dictionary = GameState.progression("raine").stats
	var face: TextureRect = strip.get_node_or_null("LeaderFace")
	_check.call(face != null and face.visible and face.texture != null, "Leader locket portrait shown on exploration strip")
	_check.call(_hud.get_node("Autosave").theme_type_variation == &"AutosaveBadge", "Autosave uses dedicated badge pill")
	var hp: ProgressBar = strip.get_node("Health/Meter")
	var sp: ProgressBar = strip.get_node("Spirit/Meter")
	_check.call(hp.value == 37 and hp.max_value == stats.max_hp and "37 / " in strip.get_node("Health/Value").text, "Health meter agrees with current vitals")
	_check.call(sp.value == 0 and sp.max_value == stats.max_sp and "0 / " in strip.get_node("Spirit/Value").text, "Empty spirit meter keeps the numeric value")
	_check.call(_hud.skit_btn.visible and _hud.skit_btn.text == "[H] 剧场" and strip.get_combined_minimum_size().x <= strip.size.x and strip.get_global_rect().end.x <= _hud.size.x - 20, "Theatre shortcut stays unnumbered with many unread skits")
	_check.call(hp.theme_type_variation == &"HealthBar" and strip.get_node("Spirit/Value").theme_type_variation == &"WarningLabel", "Low SP is independent of HP")
	var companion_face: TextureRect = strip.get_node_or_null("CompanionFace")
	var companion_hp: ProgressBar = strip.get_node_or_null("CompanionBars/Health")
	_check.call(companion_face != null and companion_face.visible and companion_hp != null and companion_hp.visible, "Companion locket and vitals show when travelling together")
	state.vitals.raine.hp = floori(stats.max_hp * 0.25)
	state.vitals.hilda = {"hp": 12, "sp": 10}
	GameState.from_save_dict(state)
	await _frames()
	_check.call(hp.theme_type_variation == &"CriticalBar" and strip.get_node("Health/Value").theme_type_variation == &"WarningLabel", "Last quarter warns on the road")
	_check.call(companion_hp != null and companion_hp.theme_type_variation == &"CriticalBar" and "12/" in companion_face.tooltip_text, "Companion low HP warns on the exploration strip")
	state.party_ids = ["raine"]
	GameState.from_save_dict(state)
	await _frames()
	_check.call(companion_face != null and not companion_face.visible, "Solo exploration hides companion vitals")
	state.party_ids = ["raine", "hilda"]
	GameState.from_save_dict(state)
	await _frames()
	_click(_hud.skit_btn)
	_check.call(_main.dialogue_box.is_dialogue_active() and not strip.is_visible_in_tree(), "Theatre opens a dialogue and hides the strip")
	for i: int in 40:
		if not _main.dialogue_box.is_dialogue_active():
			break
		_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.can_player_move() and strip.is_visible_in_tree(), "Theatre returns to the HUD")


func _shortcuts() -> void:
	var strip: HBoxContainer = _hud.get_node("BottomBar/PartyPanel")
	var guide: Button = strip.get_node_or_null("Guide")
	var load_button: Button = strip.get_node_or_null("LoadButton")
	_check.call(guide != null and load_button != null, "Town guide and load shortcuts")
	if not guide or not load_button:
		return
	await _frames()
	_click(guide)
	_check.call(_main.town_guide.visible and not _hud.visible, "Open town guide by mouse")
	_press(GameConstants.ACTION_CANCEL)
	_click(load_button)
	_check.call(_main.save_menu.visible and _main.save_menu.loading, "Open load mode directly")
	_press(GameConstants.ACTION_CANCEL)
	_click(strip.get_node("SaveButton"))
	_check.call(_main.save_menu.visible and not _main.save_menu.loading, "Save opens in write mode")
	_press(GameConstants.ACTION_CANCEL)
	_click(strip.get_node("Settings"))
	_check.call(_main.audio_menu.visible, "Open settings by mouse")
	_press(GameConstants.ACTION_CANCEL)
	_click(_hud.journal_btn)
	_check.call(_main.book_reader_ui.is_journal_open(), "Open journal by mouse")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.can_player_move(), "Leaving the journal restores exploration")
	_main.world_map.load_room("room_windbell_road")
	await _frames()
	_check.call(GameState.can_player_move() and _hud.visible, "Room change cannot start combat at the previous room coordinates")
	_check.call(guide.visible and not _hud.prompt_panel.visible, "Map remains available on the road")
	var chart: TownGuide = _main.town_guide
	_click(guide)
	_check.call(chart.visible and chart._zoom == TownGuide.Zoom.REGION and chart._site == "room_windbell_road", "Regional chart marks the road")
	_check.call(TownGuide.REGION_CHARTS.size() == 6, "Dedicated parchment charts exist for all six regional sheets")
	for sheet_key: String in TownGuide.SHEET_ORDER:
		var tex: Texture2D = TownGuide.REGION_CHARTS[sheet_key].texture
		_check.call(tex != null and tex.get_size().x >= 1024 and is_equal_approx(tex.get_size().x, tex.get_size().y), "Regional parchment chart loaded: " + sheet_key)
	var rects_by_sheet: Dictionary = {}
	var clear_stamps: bool = true
	for site_id: String in TownGuide.SITES:
		var sheet: String = chart._sheet_for_region(String(DataManager.rooms[site_id].region))
		var group: Array = rects_by_sheet.get_or_add(sheet, [])
		var center: Vector2 = Vector2(79, 122) + Vector2(700, 700) * Vector2(TownGuide.SITES[site_id][1])
		var stamp := Rect2(center - Vector2(65, 19), Vector2(130, 38))
		for prior: Rect2 in group:
			if stamp.intersects(prior):
				clear_stamps = false
		group.append(stamp)
	_check.call(clear_stamps, "Regional map landmarks never overlap on any regional chart")
	var saved_map: Dictionary = GameState.to_save_dict()
	var multi_map: Dictionary = saved_map.duplicate(true)
	multi_map.flags["flag_seen_pickle_seal"] = true
	multi_map.flags["flag_prologue_seal_obtained"] = true
	multi_map.flags["flag_ch2_arrived"] = true
	multi_map.flags["flag_ch3_arrived"] = true
	multi_map.flags["flag_ch4_arrived"] = true
	multi_map.flags["flag_ch5_arrived"] = true
	multi_map.flags["flag_ch6_arrived"] = true
	GameState.from_save_dict(multi_map)
	chart._refresh_travel_sites()
	_check.call(chart._available_sheets().size() == 6, "All six regional sheets become browsable once unlocked")
	var before_sheet: String = chart._sheet
	chart.switch_page(1)
	_check.call(chart._sheet != before_sheet and chart._zoom == TownGuide.Zoom.REGION, "Right switches to next unlocked regional chart")
	GameState.from_save_dict(saved_map)
	chart._sheet = "valley"
	chart._refresh_travel_sites()
	_press(GameConstants.ACTION_MOVE_UP)
	_check.call(chart._zoom == TownGuide.Zoom.WORLD and chart.LANDS.size() == 7, "Six countries and the central island")
	chart.click_at(chart._map_tab(2).get_center())
	_check.call(chart._zoom == TownGuide.Zoom.TOWN and not chart._point.is_finite(), "Remote town visits do not invent a local position")
	chart.click_at(TownGuide.FOOTER_NEXT.get_center())
	_check.call(chart.roster, "Footer next button opens resident roster")
	chart.click_at(TownGuide.FOOTER_CLOSE.get_center())
	_check.call(not chart.visible and GameState.can_player_move(), "Footer close button exits town guide")
	for id: String in DataManager.rooms:
		var room: Dictionary = DataManager.get_room(id)
		_check.call(chart.LANDS.has(room.region) and (chart.SITES.has(id) or DataManager.town.applies(id)), "Chart covers " + id)
	for id: String in chart.SITES:
		_check.call(DataManager.rooms.has(id), "Mapped landmark exists " + id)


func _navigation() -> void:
	_key(KEY_M)
	_pointer_button(MOUSE_BUTTON_WHEEL_DOWN)
	_check.call(_main.town_guide.roster, "Wheel turns the guide")
	_pointer_button(MOUSE_BUTTON_RIGHT)
	_key(KEY_F5)
	_pointer_button(MOUSE_BUTTON_WHEEL_DOWN)
	_check.call(_main.save_menu.selected == 2, "Wheel changes manual slot without saving")
	_key(KEY_F6)
	_pointer_button(MOUSE_BUTTON_WHEEL_DOWN, Vector2(50, 50))
	_check.call(_main.audio_menu._selected == 1 and _main.save_menu.selected == 2, "Settings own the wheel")
	_pointer_button(MOUSE_BUTTON_RIGHT)
	_check.call(_main.save_menu.visible and not _main.audio_menu.visible, "Right click closes one layer")
	_key(KEY_ESCAPE)
	var book: BookReaderUI = _main.book_reader_ui
	_key(KEY_X)
	_check.call(not book.is_journal_open() and GameState.can_player_move(), "X alone does not open the menu while exploring")
	_key(KEY_ESCAPE)
	_check.call(book.is_journal_open() and book.atlas.visible, "Esc opens the menu during exploration when no trail tip is open")
	_key(KEY_C)
	_check.call(not book.is_journal_open() and GameState.can_player_move(), "C closes the menu from the directory")
	_key(KEY_C)
	_check.call(book.is_journal_open() and book.atlas.visible, "C opens the menu during exploration")
	_pointer_button(MOUSE_BUTTON_WHEEL_DOWN)
	_check.call(book.atlas._selected == 1, "Wheel selects next atlas entry")
	_pointer_button(MOUSE_BUTTON_WHEEL_UP)
	_key(KEY_LEFT)
	_check.call(book.atlas._footer_idx == 0, "Left arrow focuses atlas footer actions")
	_key(KEY_RIGHT)
	_check.call(book.atlas._footer_idx == 1, "Right arrow cycles atlas footer actions")
	_key(KEY_UP)
	_check.call(book.atlas._footer_idx == -1 and book.atlas._selected == 0, "Up arrow returns from footer to atlas contents")
	_key(KEY_TAB, true)
	_check.call(book._active_tab == GameConstants.BESTIARY_PAGE and book.bestiary.visible, "Shift Tab from atlas opens the final page in the cycle")
	_key(KEY_TAB)
	_check.call(book._active_tab == 0 and book.tab_books_btn.theme_type_variation == &"SelectedButton" and book._empty.is_visible_in_tree(), "Tab wraps to the empty shelf with the book tab selected")
	_key(KEY_RIGHT)
	_check.call(book._active_tab == 1, "Right arrow moves to the next journal tab from an empty shelf")
	_key(KEY_LEFT)
	_check.call(book._active_tab == 0, "Left arrow returns to the previous journal tab")
	_key(KEY_Q)
	_check.call(book._active_tab == GameConstants.BESTIARY_PAGE and book.bestiary.visible, "Q cycles backward across journal pages")
	_key(KEY_E)
	_check.call(book._active_tab == 0 and book._prev_tab_btn.visible and book._next_tab_btn.visible and not book._guide_bar.text.is_empty(), "E cycles forward and shows tab arrows with guide bar")
	var captions: Array[String] = []
	for button: Button in book._tabs.get_children():
		captions.append(button.text)
	_check.call(captions == ["风物书架", "见闻录", "行囊", "营火剧场", "装备", "研习", "主线", "任务"], "All journal tabs are names without counters")
	_key(KEY_BACKSPACE)
	_key(KEY_KP_ENTER)
	_check.call(book.party_panel.visible, "Keypad Enter opens equipment")
	_pointer_button(MOUSE_BUTTON_WHEEL_DOWN)
	_check.call(book.party_panel._cursor == 1, "Wheel previews next gear slot")
	_key(KEY_SPACE)
	book.close_btn.pressed.emit()
	_check.call(book.party_panel.is_visible_in_tree() and book.party_panel._picking == -1, "Header back exits candidates like X")
	_key(KEY_C)
	_check.call(GameState.can_player_move(), "C closes from any journal page")
	_key(KEY_B)
	_check.call(book.is_journal_open(), "B still opens the journal")
	_key(KEY_B)
	_check.call(GameState.can_player_move(), "B closes from any journal page")
	var box: DialogueBox = _main.dialogue_box
	box.start_dialogue({"lines": [{"text": "选择"}], "choices": [{"label": "甲"}, {"label": "乙"}]})
	box.click_text()
	_pointer_button(MOUSE_BUTTON_WHEEL_DOWN)
	_check.call(box._selected_choice_idx == 1, "Wheel previews a dialogue choice")
	_pointer_button(MOUSE_BUTTON_RIGHT)
	_check.call(box.is_dialogue_active() and box.choices_panel.visible, "Right click never skips a required choice")
	_key(KEY_Z)
	_check.call(GameState.can_player_move(), "Confirm the selected choice")
	await _frames()


func _steer() -> void:
	var world: WorldMap = _main.world_map
	var player: Player = world.player
	_check.call(world.restore_player([388, 294], "up"), "Stand by mailbox")
	await _frames()
	var target: Vector2 = player._current_target.interact_shape.get_global_transform_with_canvas().origin * GameConstants.PIXEL_SCALE
	_pointer_button(MOUSE_BUTTON_RIGHT, target)
	_check.call(_main.path_action_menu.visible, "Right click nearby target for path actions")
	if _main.path_action_menu.visible:
		_key(KEY_ESCAPE)
	_pointer_button(MOUSE_BUTTON_LEFT, target)
	_check.call(_main.dialogue_box.is_dialogue_active(), "Left click nearby target to inspect")
	for i: int in 24:
		if not _main.dialogue_box.is_dialogue_active():
			break
		_key(KEY_ENTER)
	var initial: Vector2 = player.position
	var point: Vector2 = player.get_global_transform_with_canvas().origin * GameConstants.PIXEL_SCALE + Vector2(0, 175)
	_pointer(point, true)
	await _frames()
	_check.call(player.position.y > initial.y, "Holding on the ground moves toward the pointer")
	_key(KEY_B)
	await _frames()
	var stopped: Vector2 = player.position
	_key(KEY_ESCAPE)
	await _frames()
	_check.call(player.position == stopped, "Closing a modal cannot resume a held walk")
	_pointer(point, false)
	_pointer(point, true)
	await _frames()
	_pointer(point, false)
	await _frames()
	await _frames()
	_check.call(player.position.y > stopped.y and player.velocity == Vector2.ZERO, "Releasing ground stops movement")
