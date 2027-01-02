extends "res://tests/integration/main_scene_suite.gd"

const FrameReel := preload("res://tests/integration/frame_reel.gd")

var _check: Callable
var _box: DialogueBox
var _world: WorldMap
var _tree: SceneTree


func run(parent: Node, check: Callable, saves: SaveSystem) -> void:
	_check = check
	_tree = parent.get_tree()
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_current_room(GameConstants.TOWN_ROOM_ID)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	_main.audio_path = saves._directory.path_join("audio.cfg")
	parent.add_child(_main)
	_box = _main.dialogue_box
	_world = _main.world_map
	await _frames()
	await _test_duplicate_stage()
	await _test_filtered_lines()
	_test_stage_variant()
	_test_callbacks()
	_test_overlays()
	await _test_transition()
	await _test_restore()
	_test_confirm_save()
	_test_caption_order(_main.book_reader_ui)
	await _test_replay_arrivals()
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _frames() -> void:
	for i: int in 7:
		await _tree.physics_frame


func _read() -> void:
	for i: int in 32:
		if not _box.is_dialogue_active():
			return
		_box.click_text()
	_check.call(false, "Unexpected dialogue loop")


func _test_duplicate_stage() -> void:
	var payload: Dictionary = {"staging": DataManager.get_dialogue("dlg_road_guard").staging, "lines": [{"text": "守车"}]}
	var home: Vector2 = _world.player.camera.position
	var count: int = _world.map_root.get_child_count()
	for i: int in 3:
		EventBus.dialogue_requested.emit(payload)
		var stage: Node2D = _world._stage
		var shot: Vector2 = _world.player.camera.position
		_check.call(stage != null and shot != home and not _world.player.anim_sprite.visible, "Accepted dialogue owns the shot")
		EventBus.dialogue_requested.emit(payload)
		EventBus.dialogue_id_requested.emit("dlg_road_guard")
		_check.call(_world._stage == stage and _world.map_root.get_child_count() == count + 1 and _world.player.camera.position == shot, "Duplicate requests keep a single stage")
		_read()
		await _tree.process_frame
		_check.call(_world._stage == null and _world.map_root.get_child_count() == count and _world.player.camera.position == home, "Release actors and restore the original camera")
		_check.call(_world.player.anim_sprite.visible and _world.follower.anim_sprite.visible and GameState.can_player_move(), "Return the party to the field")


func _test_filtered_lines() -> void:
	var before: int = GameState.gold
	var payload := {
		"lines": [{"text": "隐藏", "condition": {"flag": "flag_joe_letter_01_done"}}],
		"staging": DataManager.get_dialogue("dlg_road_guard").staging,
		"meta": {"dialogue_id": "dlg_borrow_seal"},
		"actions": [{"type": "add_gold", "amount": 3}]
	}
	EventBus.dialogue_requested.emit(payload)
	_check.call(not _box.is_dialogue_active() and _world._stage == null and _world.player.anim_sprite.visible, "A filtered script cannot hide the party")
	_box.start_dialogue({"lines": [{"text": "独白"}]})
	_check.call(_main.sound._story.is_empty() and _main.sound._in_dialogue, "Ignored script leaves no queued score")
	_read()
	_check.call(GameState.gold == before and not _main.sound._in_dialogue, "No side effects of filtered lines")
	payload.lines[0].erase("condition")
	EventBus.dialogue_requested.emit(payload)
	_check.call(_main.sound._story == "seal" and _world._stage != null, "Actor and score start together")
	_read()
	await _tree.process_frame
	_check.call(GameState.gold == before + 3 and _main.sound._story.is_empty(), "Accepted passage settles once")


func _test_stage_variant() -> void:
	var jar: Interactable = _world.entities_layer.get_node("Obj_pickle_jar_01")
	var prop: Dictionary = DataManager.interactables.pickle_jar_01
	var scene: Dictionary = DataManager.get_dialogue("dlg_borrow_seal")
	var speed: int = _box.text_speed
	_box.text_speed = GameConstants.TEXT_SPEED_FACTORS.find(0.0)
	_box.start_dialogue({"lines": scene.lines, "staging": scene.staging})
	_check.call(jar.prop_sprite.texture.resource_path == prop.sprite_path, "The seal still weights the jar when the scene opens")
	_box.click_text()
	_check.call(jar.prop_sprite.texture.resource_path == prop.sprite_variant.path, "The frying pan appears with the receipt")
	_box.click_text()
	_check.call(jar.prop_sprite.texture.resource_path == prop.sprite_variant.path and not GameState.has_flag(prop.sprite_variant.flag), "The staged lid persists without awarding the seal")
	_read()
	_check.call(jar.prop_sprite.texture.resource_path == prop.sprite_path, "A preview without settlement restores the original jar")
	_box.text_speed = speed


func _test_callbacks() -> void:
	var before: int = GameState.get_item_count("old_gear")
	var attempt: Callable = func(_id: String, _count: int) -> void:
		EventBus.dialogue_requested.emit({"lines": [{"text": "插话"}]})
		EventBus.journal_toggle_requested.emit(-1)
	EventBus.item_received.connect(attempt)
	_box.start_dialogue({"lines": [{"text": "拾取"}], "actions": [{"type": "add_item", "id": "old_gear"}]})
	_box.click_text()
	_box.click_text()
	EventBus.item_received.disconnect(attempt)
	_check.call(GameState.get_item_count("old_gear") == before + 1, "One item from the only accepted dialogue")
	_check.call(not _box.is_dialogue_active() and not _main.book_reader_ui.visible and GameState.can_player_move(), "Finish the settlement before accepting another interaction")
	_read()
	_main.book_reader_ui.close_journal()
	var hidden: String = DataManager.skits.keys().filter(func(id: String) -> bool: return id not in GameState.unlocked_skits).front()
	EventBus.skit_play_requested.emit(hidden)
	_check.call(not _box.is_dialogue_active(), "A stale shortcut cannot reveal a locked skit")
	_read()


func _test_overlays() -> void:
	var cues: Array[String] = []
	var listen: Callable = func(key: String, _db: float) -> void: cues.append(key)
	EventBus.sfx_requested.connect(listen)
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	_check.call(cues == ["page_turn"], "Opening the journal from the keyboard confirms the action once")
	_press(GameConstants.ACTION_AUDIO_MENU)
	var voice: int = _main.sound._next_idx
	cues.clear()
	EventBus.journal_toggle_requested.emit(-1)
	EventBus.path_action_menu_requested.emit(GameState.get_interactable_summary("pickle_jar_01"))
	_check.call(_main.sound._next_idx == voice and cues.is_empty() and _main.book_reader_ui.visible, "Ignored shortcuts cannot play confirmation cues or dismiss the background journal")
	EventBus.sfx_requested.disconnect(listen)
	EventBus.save_menu_requested.emit(false)
	EventBus.dialogue_requested.emit({"lines": [{"text": "插话"}]})
	_check.call(GameState.ui_mode == GameConstants.UIMode.AUDIO and _main.audio_menu.visible and _main.book_reader_ui.visible, "Preserve the settings stack on stale events")
	_check.call(not _main.save_menu.visible and not _box.is_dialogue_active(), "No save menu or dialogue under settings")
	_main.audio_menu.close()
	_read()
	if _main.save_menu.visible:
		_main.save_menu.close()
	_main.book_reader_ui.close_journal()


func _test_transition() -> void:
	var room: String = "room_raine_living"
	EventBus.room_transition_requested.emit(room, "from_town")
	EventBus.room_transition_requested.emit("room_windbell_road", "default")
	EventBus.journal_toggle_requested.emit(-1)
	EventBus.dialogue_id_requested.emit("dlg_road_guard")
	_check.call(_main.curtain.visible and _main.curtain.is_active() and _main.curtain.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Room transition starts a non-blocking curtain fade")
	_check.call(not _main.book_reader_ui.visible and not _box.is_dialogue_active() and not GameState.can_player_move(), "Lock input while waiting for the deferred room change")
	await _frames()
	_check.call(GameState.current_room_id == room and GameState.can_player_move(), "One transition and one input owner")
	_main.curtain._process(0.3)
	_check.call(not _main.curtain.visible and not _main.curtain.is_active(), "Room curtain settles cleanly and stops processing")
	_main.curtain.play_battle_in()
	_check.call(_main.curtain.visible and _main.curtain.is_active(), "Battle curtain activates for combat entry")
	_main.curtain._process(0.4)
	_check.call(not _main.curtain.visible and not _main.curtain.is_active(), "Battle curtain completes cleanly")
	_read()
	_main.book_reader_ui.close_journal()


func _test_restore() -> void:
	var rooms: Array[String] = []
	var modes: Array[int] = []
	var on_room: Callable = func(id: String) -> void: rooms.append(id)
	var observe: Callable = func() -> void: modes.append(GameState.ui_mode)
	_check.call(_main.save_system.write_slot(1, GameState.to_save_dict()) == OK, "Prepare a manual slot")
	_press(GameConstants.ACTION_LOAD_MENU)
	_main.save_menu._select(1)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	EventBus.room_loaded.connect(on_room)
	EventBus.state_changed.connect(observe)
	_press(GameConstants.ACTION_INTERACT)
	EventBus.load_slot_requested.emit(1)
	EventBus.state_changed.disconnect(observe)
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	_press(GameConstants.ACTION_CANCEL)
	await _frames()
	EventBus.room_loaded.disconnect(on_room)
	_check.call(rooms == [GameState.current_room_id], "Reject a duplicate request while waiting for physics")
	_check.call(not modes.is_empty() and not modes.has(GameConstants.UIMode.EXPLORE), "Restore signals never expose a temporary exploration frame")
	_check.call(not _main.save_menu.visible and GameState.can_player_move() and not _main.book_reader_ui.visible, "Restore gives control back exactly once")


func _test_confirm_save() -> void:
	var before: Dictionary = _main.save_system.read_slot(1)
	GameState.set_flag("flag_talked_uncle_ba")
	_press(GameConstants.ACTION_SAVE_MENU)
	_main.save_menu._select(1)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_main.save_menu._confirm.visible, "Request overwrite confirmation")
	EventBus.save_slot_requested.emit(1)
	_check.call(_main.save_system.read_slot(1) == before and _main.save_menu._confirm.visible, "A stale signal cannot bypass overwrite confirmation")
	_press(GameConstants.ACTION_CANCEL)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.can_player_move() and _main.save_system.read_slot(1) == before, "Cancel leaves the slot unchanged")


func _test_caption_order(book: BookReaderUI) -> void:
	var rows: Array[Button] = []
	var early: Array[String] = []
	var collect: Callable = func(node: Node) -> void:
		if node is Button:
			rows.append(node)
			if not node.text.is_empty():
				early.append(node.text)
	var party: PartyPanel = book.party_panel
	var groups: Array[Node] = [party._profile.get_node("Members"), party._rows, book.list_vbox]
	for group: Node in groups:
		group.child_entered_tree.connect(collect)
	for index: int in [4, 5, 7, 2]:
		rows.clear()
		early.clear()
		book.open_journal(index)
		_check.call(early.is_empty(), "Mount rows before shaping captions on page %d" % index)
		_check.call(not rows.is_empty() and rows.all(func(entry: Button) -> bool: return not entry.text.is_empty()), "Populate captions immediately after mounting rows %d" % index)
		book.close_journal()
	for group: Node in groups:
		group.child_entered_tree.disconnect(collect)

	rows.clear()
	early.clear()
	_box.choices_vbox.child_entered_tree.connect(collect)
	EventBus.dialogue_requested.emit({"lines": [{"text": "测试"}], "choices": [{"label": "留下"}, {"label": "返回"}]})
	for step: int in 2:
		_box.click_text()
	_box.choices_vbox.child_entered_tree.disconnect(collect)
	_check.call(early.is_empty() and rows.size() == 2 and rows[0].text == "留下", "Mount dialogue choices before shaping their text")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.can_player_move(), "Closing test choices restores exploration")
	var status: HeroStatus = book._status
	_check.call(status.get_theme_font("font", "InkNote") == status.get_theme_default_font(), "Status text uses the journal body font with Chinese coverage")


func _test_replay_arrivals() -> void:
	var before: Dictionary = GameState.to_save_dict()
	for id: String in FrameReel.BATTLES:
		_check.call(FrameReel.prepare_fight(_world, id), "Prepare the measured encounter after arrival " + id)
		_check.call(not _box.is_dialogue_active() and GameState.begin_battle(id, 42) != null, "Measure battle commands without an overlapping scene " + id)
		await _tree.process_frame
		GameState.from_save_dict(before)
