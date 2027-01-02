extends Node

@onready var sound: SfxPlayer = $SfxPlayer
@onready var audio_menu: AudioMenu = $UILayer/UIRoot/AudioMenu
@onready var world_viewport_container: SubViewportContainer = $WorldViewportContainer
@onready var world_viewport: SubViewport = $WorldViewportContainer/WorldViewport
@onready var world_map: WorldMap = $WorldViewportContainer/WorldViewport/WorldMap
@onready var dialogue_box: DialogueBox = $UILayer/UIRoot/DialogueBox
@onready var path_action_menu: PathActionMenu = $UILayer/UIRoot/PathActionMenu
@onready var book_reader_ui: BookReaderUI = $UILayer/UIRoot/BookReaderUI
@onready var battle_ui: BattleUI = $UILayer/UIRoot/BattleUI
@onready var hud: HudOverlay = $UILayer/UIRoot/HudOverlay
@onready var town_guide: TownGuide = $UILayer/UIRoot/TownGuide
@onready var shop_menu: ShopMenu = $UILayer/UIRoot/ShopMenu
@onready var title_screen: TitleScreen = $UILayer/UIRoot/TitleScreen
@onready var save_menu: SaveMenu = $UILayer/UIRoot/SaveMenu

var prelude: Prelude
var curtain: ScreenCurtain
var audio_path: String = GameConstants.AUDIO_SETTINGS_PATH
var save_system: SaveSystem = SaveSystem.new()
var _preferences: TravelPreferences = TravelPreferences.new()
var _restoring: bool = false
var _closing: bool = false


func _ready() -> void:
	if DataManager.town == null:
		return
	if get_tree().current_scene == self:
		get_tree().auto_accept_quit = false
		get_window().close_requested.connect(_close_game)
	world_viewport_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world_viewport_container.stretch = true
	world_viewport_container.stretch_shrink = GameConstants.PIXEL_SCALE
	world_viewport.snap_2d_transforms_to_pixel = true
	world_viewport.snap_2d_vertices_to_pixel = true

	prelude = Prelude.new()
	prelude.hide()
	$UILayer/UIRoot.add_child(prelude)
	prelude.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	curtain = ScreenCurtain.new()
	$UILayer/UIRoot.add_child(curtain)
	prelude.starfall.connect(sound.set_opening)
	prelude.crossing.connect(sound.set_prelude.bind(true))
	prelude.finished.connect(_wake)
	var launching: bool = not GameState.has_flag(GameConstants.INTRO_DONE_FLAG)
	sound.configure(DataManager.audio.duplicate(true), GameState.current_room_id, audio_path, GameState.day_minute(), launching)
	title_screen.start_requested.connect(_request_start)
	title_screen.continue_requested.connect(_browse_slots)
	title_screen.quit_requested.connect(_quit_from_title)
	save_menu.back_to_title.connect(_return_to_title)
	_sync_music()
	EventBus.state_changed.connect(_sync_music)
	battle_ui.pressure_changed.connect(sound.music.pressure)
	_preferences.read(audio_path.get_base_dir().path_join("travel.cfg"))
	_apply_preferences()
	audio_menu.level_changed.connect(sound.set_level)
	audio_menu.closed.connect(_on_audio_closed)
	EventBus.audio_menu_requested.connect(_open_audio)
	EventBus.shop_transaction_completed.connect(_autosave)
	EventBus.commission_changed.connect(_autosave)
	EventBus.save_menu_requested.connect(_open_saves)
	EventBus.save_slot_requested.connect(_save_manual)
	EventBus.load_slot_requested.connect(_load_slot)
	EventBus.new_journey_requested.connect(_accept_new_game)
	EventBus.battle_requested.connect(_on_battle_requested)
	EventBus.battle_finished.connect(_on_battle_finished)
	EventBus.dialogue_id_requested.connect(_play_dialogue_by_id)
	EventBus.dialogue_finished.connect(_on_story_finished)
	EventBus.room_transition_requested.connect(_on_room_transition_requested)
	EventBus.room_loaded.connect(_on_room_loaded)
	EventBus.skit_play_requested.connect(_play_skit)

	world_viewport_container.gui_input.connect(_world_pointer)
	get_window().focus_exited.connect(world_map.player.stop_pointer)
	EventBus.dialogue_started.connect(world_map.player.stop_pointer.unbind(1))
	hud.target_action_requested.connect(_target_action)
	hud.guide_requested.connect(_open_guide)
	hud.trail.project = _project_trail
	hud.trail.read_requested.connect(_open_field_lesson)
	for overlay: Control in [book_reader_ui, save_menu, shop_menu, town_guide, audio_menu, path_action_menu]:
		overlay.visibility_changed.connect(_refresh_hud)
	if launching:
		_show_title(false)
	else:
		_resume_room_story.call_deferred()


func _refresh_hud() -> void:
	world_map.player.stop_pointer()
	hud.visible = not (title_screen.visible or prelude.visible or audio_menu.visible or book_reader_ui.visible or save_menu.visible or shop_menu.visible or town_guide.visible or battle_ui.visible or path_action_menu.visible)


func _show_title(returning: bool) -> void:
	GameState.set_ui_mode(GameConstants.UIMode.TITLE)
	hud.hide()
	title_screen.open(save_system.slots(), returning)


func _return_to_title() -> void:
	if title_screen.visible and not save_menu.visible and GameState.ui_mode == GameConstants.UIMode.EXPLORE:
		_show_title(true)
	elif GameState.ui_mode == GameConstants.UIMode.SAVE_MENU and save_menu.leaving_journey() and not _restoring:
		save_menu.close()
		hud.clear_notifications()
		dialogue_box.clear_history()
		GameState.reset_new_game()
		_show_title(false)
		sound.set_opening()
		world_map.player.restore_facing(GameState.player_facing)
		world_map.load_room(GameState.current_room_id)
		curtain.play_room()


func _quit_from_title() -> void:
	if title_screen.exit_pending() and GameState.ui_mode == GameConstants.UIMode.TITLE:
		await _close_game()


func _close_game() -> void:
	if _closing:
		return
	_closing = true
	get_viewport().gui_disable_input = true
	process_mode = Node.PROCESS_MODE_DISABLED
	await sound.drain()
	get_tree().quit()


func _browse_slots() -> void:
	if title_screen.visible and GameState.ui_mode == GameConstants.UIMode.TITLE:
		save_menu.open(save_system.slots(), true, true)


func _request_start(replay: bool) -> void:
	if not title_screen.visible or GameState.ui_mode != GameConstants.UIMode.TITLE:
		return
	if replay:
		_begin_prelude(true)
		return
	var entries: Array[Dictionary] = save_system.slots()
	for entry: Dictionary in entries:
		if entry.status != GameConstants.SlotStatus.EMPTY:
			save_menu.confirm_new(entries)
			return
	_start_new_game()


func _accept_new_game() -> void:
	if title_screen.visible and not save_menu.visible and GameState.ui_mode == GameConstants.UIMode.EXPLORE:
		_start_new_game()


func _start_new_game() -> void:
	dialogue_box.clear_history()
	GameState.begin_journey()
	_begin_prelude(false)


func _apply_preferences() -> void:
	dialogue_box.text_speed = _preferences.text_speed
	world_map.player.run_by_default = _preferences.running
	battle_ui.shake_enabled = _preferences.screen_shake
	world_map.shake_enabled = _preferences.screen_shake
	prelude.shake_enabled = _preferences.screen_shake
	_apply_window_mode()


func _apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless" or get_tree().current_scene != self:
		return
	var desired: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if _preferences.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != desired:
		DisplayServer.window_set_mode(desired)


func _is_alt_enter(event: InputEvent) -> bool:
	return event is InputEventKey and event.pressed and not event.echo and event.alt_pressed and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]


func _toggle_fullscreen() -> void:
	if _preferences.set_fullscreen(not _preferences.fullscreen) != OK:
		EventBus.toast_requested.emit("显示设置只在本次游戏生效，未能保存。", GameConstants.TOAST_INFO)
	_apply_window_mode()
	audio_menu.sync_fullscreen(_preferences.fullscreen)


func _open_audio() -> void:
	if GameState.ui_mode not in [GameConstants.UIMode.EXPLORE, GameConstants.UIMode.JOURNAL, GameConstants.UIMode.SAVE_MENU, GameConstants.UIMode.TITLE]:
		return
	if title_screen.exit_pending():
		return
	if save_menu.visible and (save_menu.busy or save_menu.get_node("Confirm").visible):
		return
	GameState.set_ui_mode(GameConstants.UIMode.AUDIO)
	audio_menu.open(sound.levels.duplicate(), DataManager.audio.levels.duplicate(), _preferences.text_speed, _preferences.running, _preferences.fullscreen, _preferences.screen_shake)


func _on_audio_closed(changed: bool) -> void:
	if save_menu.visible:
		GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
	elif title_screen.visible:
		GameState.set_ui_mode(GameConstants.UIMode.TITLE)
	else:
		GameState.set_ui_mode(GameConstants.UIMode.JOURNAL if book_reader_ui.is_journal_open() else GameConstants.UIMode.EXPLORE)
	if _preferences.update(audio_menu.text_speed, audio_menu.running, audio_menu.fullscreen, audio_menu.screen_shake) != OK:
		EventBus.toast_requested.emit("操作设置只在本次游戏生效，未能保存。", GameConstants.TOAST_INFO)
	_apply_preferences()
	if sound.save_levels(changed) != OK:
		EventBus.toast_requested.emit("音量设置只在本次游戏生效，未能保存。", GameConstants.TOAST_INFO)


func _open_saves(loading: bool) -> void:
	if GameState.ui_mode not in [GameConstants.UIMode.EXPLORE, GameConstants.UIMode.JOURNAL]:
		return
	if book_reader_ui.is_journal_open():
		book_reader_ui.close_journal()
	if not GameState.can_player_move():
		return
	save_menu.open(save_system.slots(), loading)


func _store(slot: int) -> Error:
	var snapshot: Dictionary = GameState.capture_save(world_map.player.position, world_map.player.facing_dir)
	var err: Error = save_system.write_slot(slot, snapshot)
	if err == OK:
		EventBus.save_completed.emit(slot)
	return err


func _autosave() -> void:
	if _store(GameConstants.AUTO_SLOT) != OK:
		EventBus.toast_requested.emit("自动保存失败，请检查存档版本与磁盘空间。", GameConstants.TOAST_INFO)
	else:
		hud.show_autosave()


func _save_manual(slot: int) -> void:
	if not save_menu.visible or not save_menu.busy or save_menu.loading or slot == GameConstants.AUTO_SLOT:
		return
	if not save_menu.verify_selection(slot, save_system.read_slot(slot)):
		return
	if _store(slot) != OK:
		save_menu.show_error("保存失败，请检查存档版本与磁盘空间。")
		return
	save_menu.close()
	EventBus.toast_requested.emit("已保存到存档 %02d" % slot, GameConstants.TOAST_INFO)


func _load_slot(slot: int) -> void:
	if _restoring or not save_menu.visible or not save_menu.loading or not save_menu.busy:
		return
	var entry: Dictionary = save_system.read_slot(slot)
	if not save_menu.verify_selection(slot, entry):
		return
	if entry.status != GameConstants.SlotStatus.READY:
		save_menu.show_error("无法读取这个存档，当前进度已保留。")
		return
	_restoring = true
	hud.clear_notifications()
	dialogue_box.clear_history()
	GameState.from_save_dict(entry.data, true)
	world_map.load_room(GameState.current_room_id)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var positioned: bool = world_map.restore_player(GameState.player_position, GameState.player_facing)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_restoring = false
	if title_screen.visible:
		title_screen.hide()
		sound.set_prelude(false)
	save_menu.close()
	curtain.play_room()
	var note: String = "已从备份恢复" if entry.get("recovered", false) else "已读取存档"
	if not positioned:
		note += "，已回到地图起点"
	EventBus.toast_requested.emit(note, GameConstants.TOAST_INFO)
	_resume_room_story()


func _resume_room_story() -> void:
	if not GameState.can_player_move():
		return
	if GameState.current_room_id == GameConstants.TOWN_ROOM_ID and not GameState.has_flag(GameConstants.TOWN_INTRO_DONE_FLAG):
		_play_dialogue_by_id(GameConstants.TOWN_INTRO_DIALOGUE_ID)
		return
	var room: Dictionary = DataManager.rooms.get(GameState.current_room_id, {})
	var arrival: Dictionary = room.get("arrival", {})
	if not arrival.is_empty() and GameState.has_flag(arrival.requires_flag) and not GameState.has_flag(arrival.complete_flag):
		_play_dialogue_by_id(arrival.dialogue)
		return
	var ids: Array = room.get("resume_encounters", []).duplicate()
	for marker: Dictionary in room.get("encounters", []):
		ids.append(marker.id)
	for id: String in ids:
		var encounter: Dictionary = DataManager.get_encounter(id)
		if encounter.has("story") and GameState.has_flag(encounter.clear_flag) and not GameState.has_flag(encounter.story.outro_flag):
			_play_dialogue_by_id(encounter.story.outro[0], id)
			return


func _begin_prelude(replay: bool) -> void:
	curtain.clear()
	title_screen.hide()
	GameState.set_ui_mode(GameConstants.UIMode.REPLAY if replay else GameConstants.UIMode.PRELUDE)
	if DataManager.journey.get("prelude", {}).is_empty():
		_wake()
		return
	hud.hide()
	prelude.begin(replay)


func _wake() -> void:
	if prelude.visible or GameState.ui_mode not in [GameConstants.UIMode.PRELUDE, GameConstants.UIMode.REPLAY]:
		return
	if GameState.ui_mode == GameConstants.UIMode.REPLAY:
		sound.set_opening()
		_show_title(true)
		return
	sound.set_prelude(false)
	hud.show()
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	_play_dialogue_by_id(GameConstants.INTRO_DIALOGUE_ID)


func _on_room_transition_requested(target_room: String, target_spawn: String) -> void:
	if not GameState.can_player_move() or not DataManager.rooms.has(target_room):
		return
	GameState.set_ui_mode(GameConstants.UIMode.TRANSITION)
	world_map.player.stop_pointer()
	var zones: Dictionary = DataManager.audio.zones
	var rooms: Dictionary = DataManager.audio.rooms
	if zones[rooms[target_room]].indoor != zones[rooms[GameState.current_room_id]].indoor:
		EventBus.sfx_requested.emit("door", -8.0)
	curtain.play_room()
	world_map.call_deferred("load_room", target_room, target_spawn)


func _sync_music() -> void:
	sound.music.progress(GameState.story_flags())


func _on_room_loaded(room_id: String) -> void:
	sound.enter_room(room_id, GameState.day_minute())
	if GameState.ui_mode == GameConstants.UIMode.TRANSITION:
		GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	if _restoring:
		return
	if GameState.can_player_move():
		_autosave()
	_resume_room_story()


func _on_story_finished(meta: Dictionary) -> void:
	var id: String = meta.get("story_encounter", "")
	if not GameState.can_player_move():
		return
	var room: Dictionary = DataManager.rooms.get(GameState.current_room_id, {})
	if meta.has("morning"):
		if GameState.finish_morning_step(meta.morning, meta.interactable_id):
			_autosave()
		return
	if meta.has("tale") or meta.has("milestone"):
		_autosave()
		return
	if id.is_empty():
		var keeper: String = meta.get("interactable_id", "")
		if meta.get("type") == GameConstants.META_TYPE_INTERACTABLE and keeper == DataManager.journey.commissions.board:
			GameState.open_commissions(keeper)
			return
		if meta.get("type") == GameConstants.META_TYPE_INTERACTABLE and GameState.shop_open(keeper):
			shop_menu.open(keeper)
			return
		var arrival: Dictionary = room.get("arrival", {})
		if not arrival.is_empty() and meta.get("dialogue_id") == arrival.dialogue and GameState.has_flag(arrival.complete_flag):
			_autosave()
		return
	var encounter: Dictionary = GameState.current_encounter(id)
	if id in room.get("resume_encounters", []):
		encounter = DataManager.get_encounter(id)
	if not encounter.has("story"):
		return
	var story: Dictionary = encounter.story
	if meta.dialogue_id == story.intro:
		_on_battle_requested(id)
		return
	var index: int = story.outro.find(meta.dialogue_id)
	if index < 0 or not GameState.has_flag(encounter.clear_flag):
		return
	if index + 1 < story.outro.size():
		_play_dialogue_by_id(story.outro[index + 1], id)
	elif GameState.has_flag(story.outro_flag):
		_autosave()


func _has_next_scene(dialogue_id: String, story_encounter: String) -> bool:
	if story_encounter.is_empty():
		return false
	var outro: Array = DataManager.get_encounter(story_encounter).get("story", {}).get("outro", [])
	var index: int = outro.find(dialogue_id)
	return index >= 0 and index + 1 < outro.size()


func _play_dialogue_by_id(dialogue_id: String, story_encounter: String = "") -> void:
	if not GameState.can_player_move():
		return
	var dlg: Dictionary = DataManager.get_dialogue(dialogue_id)
	if dlg.is_empty():
		return
	EventBus.dialogue_requested.emit({
		"staging": dlg.get("staging", {}),
		"stage_offset": DataManager.get_room(GameState.current_room_id).get("encounter_stage_offset", []) if not story_encounter.is_empty() else [],
		"lines": dlg.get("lines", []),
		"actions": dlg.get("actions", []),
		"meta": {
			"type": GameConstants.META_TYPE_DIALOGUE,
			"dialogue_id": dialogue_id,
			"title": dlg.get("title", ""),
			"story_encounter": story_encounter,
			"has_next_scene": _has_next_scene(dialogue_id, story_encounter),
		},
	})


func _play_skit(skit_id: String) -> void:
	if not GameState.can_player_move() or not GameState.can_play_skit(skit_id):
		return
	var skit: Dictionary = DataManager.get_skit(skit_id)
	if skit.is_empty():
		return
	EventBus.dialogue_requested.emit({
		"lines": skit.get("lines", []),
		"actions": [],
		"meta": {
			"type": GameConstants.META_TYPE_SKIT,
			"skit_id": skit_id,
			"title": String(skit.get("title", skit_id)),
		},
	})


func _on_battle_requested(encounter_id: String) -> void:
	if not GameState.can_player_move():
		return
	var encounter: Dictionary = GameState.current_encounter(encounter_id)
	if encounter.is_empty() or not GameState.encounter_ready(encounter_id):
		return
	if encounter.has("story") and not GameState.has_flag(encounter.story.intro_flag):
		_play_dialogue_by_id(encounter.story.intro, encounter_id)
		return
	var battle: BattleEngine = GameState.begin_battle(encounter_id, randi())
	if battle == null:
		return
	hud.hide()
	world_viewport_container.hide()
	EventBus.battle_music_changed.emit(encounter_id)
	battle_ui.open(battle)
	curtain.play_battle_in()


func _on_battle_finished(battle: BattleEngine) -> void:
	if not GameState.finish_battle(battle):
		return
	if battle.outcome == GameConstants.BattleOutcome.DEFEAT:
		var rule: Dictionary = DataManager.battle_rules.defeat.duplicate(true)
		world_map.load_room(rule.room, rule.spawn)
	else:
		_autosave()
	EventBus.battle_music_changed.emit("")
	world_viewport_container.show()
	hud.show()
	curtain.play_battle_out()
	if battle.outcome == GameConstants.BattleOutcome.VICTORY:
		_resume_room_story()


func _world_pointer(event: InputEvent) -> void:
	if not GameState.can_player_move() or not event is InputEventMouse:
		return
	var player: Player = world_map.player
	var point: Vector2 = event.position / world_viewport_container.stretch_shrink
	if event is InputEventMouseMotion:
		player.update_pointer(point)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if player.points_at_target(point):
				_target_action(GameConstants.ACTION_INTERACT)
			else:
				player.start_pointer(point)
		elif event.button_index == MOUSE_BUTTON_RIGHT and player.points_at_target(point):
			_target_action(GameConstants.ACTION_PATH_ACTION)


func _pointer_action(action: String) -> void:
	var mapped := InputEventAction.new()
	mapped.action = action
	mapped.pressed = true
	_unhandled_input(mapped)
	get_viewport().set_input_as_handled()


func _track_input_device(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		GameState.set_gamepad_mode(true)
	elif event is InputEventJoypadMotion and absf(event.axis_value) >= 0.45:
		GameState.set_gamepad_mode(true)
	elif (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed):
		GameState.set_gamepad_mode(false)


func _input(event: InputEvent) -> void:
	_track_input_device(event)
	if event.is_action_pressed(GameConstants.ACTION_FULLSCREEN) or _is_alt_enter(event):
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		world_map.player.stop_pointer()
	if prelude.visible:
		return
	if dialogue_box.is_log_open():
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			dialogue_box.close_log()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse and (dialogue_box.exhibit.visible or dialogue_box.survey.selecting or dialogue_box.register.visible):
		dialogue_box.handle_input(event)
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton or not event.pressed:
		return
	var wheel: bool = event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
	var back: bool = event.button_index == MOUSE_BUTTON_RIGHT
	if battle_ui.visible:
		battle_ui.handle_pointer(event)
	elif back and not GameState.can_player_move():
		_pointer_action(GameConstants.ACTION_CANCEL)
	elif wheel and not GameState.can_player_move():
		var down: bool = event.button_index == MOUSE_BUTTON_WHEEL_DOWN
		if audio_menu.visible and audio_menu.over_slider(event.position):
			return
		if not down and dialogue_box.can_open_log() and not dialogue_box.choices_panel.visible:
			dialogue_box.open_log()
			get_viewport().set_input_as_handled()
			return
		if town_guide.visible:
			_pointer_action(GameConstants.ACTION_MOVE_RIGHT if down else GameConstants.ACTION_MOVE_LEFT)
		elif not audio_menu.visible and not save_menu.visible and book_reader_ui.is_journal_open() and book_reader_ui.scroll_page(event):
			get_viewport().set_input_as_handled()
		else:
			_pointer_action(GameConstants.ACTION_MOVE_DOWN if down else GameConstants.ACTION_MOVE_UP)
	elif event.button_index == MOUSE_BUTTON_LEFT and dialogue_box.is_dialogue_active() and not dialogue_box.choices_panel.visible:
		if dialogue_box.over_history_button(event.position):
			dialogue_box.open_log()
		else:
			dialogue_box.click_text()
		get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_LEFT and town_guide.visible:
		town_guide.click_at(event.position)
		get_viewport().set_input_as_handled()


func _project_trail(goal: Vector2, via: Vector2) -> Vector4:
	if via.is_finite() and world_map.player.position.y < via.y:
		goal = via
	var at: Vector2 = world_map.map_root.get_global_transform_with_canvas() * goal
	var feet: Vector2 = world_map.player.get_global_transform_with_canvas().origin
	return Vector4(at.x, at.y, feet.x, feet.y) * world_viewport_container.stretch_shrink


func _open_field_lesson(id: String) -> void:
	if GameState.can_player_move():
		book_reader_ui.open_journal(GameConstants.LESSON_PAGE, id)


func _open_guide() -> void:
	if GameState.can_player_move():
		town_guide.toggle(world_map.player.position)


func _target_action(action: String, expected_id: String = "") -> void:
	if not GameState.can_player_move():
		return
	var player: Player = world_map.player
	if not is_instance_valid(player):
		return
	var target: Dictionary = player.get_current_target_summary()
	if target.is_empty() or (not expected_id.is_empty() and expected_id != target.id):
		return
	if action == GameConstants.ACTION_PATH_ACTION:
		EventBus.path_action_menu_requested.emit(target)
		get_viewport().set_input_as_handled()
	elif action == GameConstants.ACTION_INTERACT and player.try_interact():
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if prelude.visible:
		prelude.handle_input(event)
		get_viewport().set_input_as_handled()
		return
	if audio_menu.visible:
		audio_menu.handle_input(event)
		get_viewport().set_input_as_handled()
		return
	if title_screen.visible and not save_menu.visible:
		title_screen.handle_input(event)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(GameConstants.ACTION_LESSONS):
		if GameState.can_player_move() or (GameState.ui_mode == GameConstants.UIMode.JOURNAL and not GameState.at_commission_board()):
			book_reader_ui.open_journal(GameConstants.LESSON_PAGE, hud.trail.shortcut())
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(GameConstants.ACTION_AUDIO_MENU):
		_open_audio()
		get_viewport().set_input_as_handled()
		return
	if GameState.can_player_move() and event.is_action_pressed(GameConstants.ACTION_TOWN_GUIDE):
		_open_guide()
		get_viewport().set_input_as_handled()
		return
	if town_guide.visible:
		if event.is_action_pressed(GameConstants.ACTION_TOWN_GUIDE) or event.is_action_pressed(GameConstants.ACTION_CANCEL):
			town_guide.toggle(world_map.player.position)
		elif event.is_action_pressed(GameConstants.ACTION_BOOST_DEC) or event.is_action_pressed(GameConstants.ACTION_BOOST_INC):
			town_guide.select_site(-1 if event.is_action_pressed(GameConstants.ACTION_BOOST_DEC) else 1)
		elif event.is_action_pressed(GameConstants.ACTION_INTERACT):
			town_guide.confirm_travel()
		elif event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) or event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
			town_guide.switch_page(-1 if event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) else 1)
		elif event.is_action_pressed(GameConstants.ACTION_MOVE_UP) or event.is_action_pressed(GameConstants.ACTION_MOVE_DOWN):
			town_guide.change_zoom(-1 if event.is_action_pressed(GameConstants.ACTION_MOVE_UP) else 1)
		get_viewport().set_input_as_handled()
		return
	if shop_menu.visible:
		shop_menu.handle_input(event)
		get_viewport().set_input_as_handled()
		return
	if save_menu.visible:
		save_menu.handle_input(event)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed(GameConstants.ACTION_SAVE_MENU) or event.is_action_pressed(GameConstants.ACTION_LOAD_MENU):
		_open_saves(event.is_action_pressed(GameConstants.ACTION_LOAD_MENU))
		get_viewport().set_input_as_handled()
		return

	if battle_ui.visible:
		battle_ui.handle_input(event)
		get_viewport().set_input_as_handled()
		return

	if book_reader_ui.is_journal_open():
		if event.is_action_pressed(GameConstants.ACTION_OPEN_JOURNAL):
			book_reader_ui.close_journal()
		else:
			book_reader_ui.handle_input(event)
		get_viewport().set_input_as_handled()
		return

	if dialogue_box.is_dialogue_active():
		if dialogue_box.handle_input(event):
			get_viewport().set_input_as_handled()
		return

	if path_action_menu.is_menu_open():
		if path_action_menu.handle_input(event):
			get_viewport().set_input_as_handled()
		return

	if not GameState.can_player_move():
		return
	if event.is_action_pressed(GameConstants.ACTION_CANCEL):
		if hud.trail.fold():
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and (event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE):
			book_reader_ui.open_journal()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(GameConstants.ACTION_OPEN_JOURNAL):
		book_reader_ui.open_journal()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed(GameConstants.ACTION_OPEN_SKIT):
		var unwatched: Array[String] = GameState.get_unwatched_skits()
		if not unwatched.is_empty():
			_play_skit(unwatched[0])
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed(GameConstants.ACTION_PATH_ACTION):
		_target_action(GameConstants.ACTION_PATH_ACTION)
	elif event.is_action_pressed(GameConstants.ACTION_INTERACT):
		_target_action(GameConstants.ACTION_INTERACT)
