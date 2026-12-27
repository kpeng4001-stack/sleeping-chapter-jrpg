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
@onready var save_menu: SaveMenu = $UILayer/UIRoot/SaveMenu

var prelude: Prelude = Prelude.new()
var audio_path: String = GameConstants.AUDIO_SETTINGS_PATH
var save_system: SaveSystem = SaveSystem.new()
var _preferences: TravelPreferences = TravelPreferences.new()
var _restoring: bool = false
var _transitioning: bool = false


func _ready() -> void:
	world_viewport_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world_viewport_container.stretch = true
	world_viewport_container.stretch_shrink = GameConstants.PIXEL_SCALE
	world_viewport.snap_2d_transforms_to_pixel = true
	world_viewport.snap_2d_vertices_to_pixel = true

	prelude.hide()
	$UILayer/UIRoot.add_child(prelude)
	prelude.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prelude.finished.connect(_wake)
	sound.configure(DataManager.audio.duplicate(true), GameState.current_room_id, audio_path)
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
	EventBus.new_journey_requested.connect(_play_intro_if_needed)
	EventBus.battle_requested.connect(_on_battle_requested)
	EventBus.battle_finished.connect(_on_battle_finished)
	EventBus.dialogue_id_requested.connect(_play_dialogue_by_id)
	EventBus.dialogue_finished.connect(_on_story_finished)
	EventBus.room_transition_requested.connect(_on_room_transition_requested)
	EventBus.room_loaded.connect(_on_room_loaded)
	EventBus.skit_play_requested.connect(_play_skit)

	for overlay: Control in [book_reader_ui, save_menu, shop_menu, town_guide, audio_menu]:
		overlay.visibility_changed.connect(_refresh_hud)
	call_deferred("_start_session")


func _refresh_hud() -> void:
	hud.visible = not (audio_menu.visible or book_reader_ui.visible or save_menu.visible or shop_menu.visible or town_guide.visible or battle_ui.visible)


func _start_session() -> void:
	var entries: Array[Dictionary] = save_system.slots()
	for entry: Dictionary in entries:
		if entry.status != GameConstants.SlotStatus.EMPTY:
			save_menu.open(entries, true, true)
			return
	_play_intro_if_needed()


func _apply_preferences() -> void:
	dialogue_box.text_speed = _preferences.text_speed
	world_map.player.run_by_default = _preferences.running


func _open_audio() -> void:
	if _transitioning or GameState.ui_mode not in [GameConstants.UIMode.EXPLORE, GameConstants.UIMode.JOURNAL, GameConstants.UIMode.SAVE_MENU]:
		return
	if save_menu.visible and (save_menu.busy or save_menu.get_node("Confirm").visible):
		return
	GameState.set_ui_mode(GameConstants.UIMode.AUDIO)
	audio_menu.open(sound.levels.duplicate(), DataManager.audio.levels.duplicate(), _preferences.text_speed, _preferences.running)


func _on_audio_closed(changed: bool) -> void:
	if save_menu.visible:
		GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
	else:
		GameState.set_ui_mode(GameConstants.UIMode.JOURNAL if book_reader_ui.is_journal_open() else GameConstants.UIMode.EXPLORE)
	if _preferences.update(audio_menu.text_speed, audio_menu.running) != OK:
		EventBus.toast_requested.emit("操作设置未能保存，本次仍生效。", GameConstants.TOAST_INFO)
	_apply_preferences()
	if changed and sound.save_levels() != OK:
		EventBus.toast_requested.emit("音量设置未能保存，本次仍生效。", GameConstants.TOAST_INFO)


func _open_saves(loading: bool) -> void:
	if book_reader_ui.is_journal_open():
		book_reader_ui.close_journal()
	if not GameState.can_player_move() or _transitioning:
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
	if not save_menu.visible or save_menu.loading or slot == GameConstants.AUTO_SLOT:
		return
	if not save_menu.verify_selection(slot, save_system.read_slot(slot)):
		return
	if _store(slot) != OK:
		save_menu.show_error("保存失败，请检查存档版本与磁盘空间。")
		return
	save_menu.close()
	EventBus.toast_requested.emit("已写入存档 %02d" % slot, GameConstants.TOAST_INFO)


func _load_slot(slot: int) -> void:
	if not save_menu.visible or not save_menu.loading or not save_menu.busy:
		return
	var entry: Dictionary = save_system.read_slot(slot)
	if not save_menu.verify_selection(slot, entry):
		return
	if entry.status != GameConstants.SlotStatus.READY:
		save_menu.show_error("无法读取这个存档，当前进度已保留。")
		return
	_restoring = true
	hud.clear_notifications()
	GameState.from_save_dict(entry.data)
	GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
	world_map.load_room(GameState.current_room_id)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var positioned: bool = world_map.restore_player(GameState.player_position, GameState.player_facing)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_restoring = false
	save_menu.close()
	var note: String = "已从备份恢复" if entry.get("recovered", false) else "已读取存档"
	if not positioned:
		note += "，已回到地图出生点"
	EventBus.toast_requested.emit(note, GameConstants.TOAST_INFO)
	_resume_room_story()


func _resume_room_story() -> void:
	if not GameState.can_player_move():
		return
	if GameState.current_room_id == GameConstants.TOWN_ROOM_ID and not GameState.has_flag(GameConstants.TOWN_INTRO_DONE_FLAG):
		_play_dialogue_by_id(GameConstants.TOWN_INTRO_DIALOGUE_ID)
		return
	var room: Dictionary = DataManager.get_room(GameState.current_room_id)
	var arrival: Dictionary = room.get("arrival", {})
	if not arrival.is_empty() and GameState.has_flag(arrival.requires_flag) and not GameState.has_flag(arrival.complete_flag):
		_play_dialogue_by_id(arrival.dialogue)
		return
	var ids: Array = room.get("resume_encounters", [])
	for marker: Dictionary in room.get("encounters", []):
		ids.append(marker.id)
	for id: String in ids:
		var encounter: Dictionary = DataManager.get_encounter(id)
		if encounter.has("story") and GameState.has_flag(encounter.clear_flag) and not GameState.has_flag(encounter.story.outro_flag):
			_play_dialogue_by_id(encounter.story.outro[0], id)
			return


func _play_intro_if_needed() -> void:
	if GameState.has_flag(GameConstants.INTRO_DONE_FLAG):
		_resume_room_story()
		return
	if DataManager.journey.get("prelude", {}).is_empty():
		_wake()
		return
	GameState.set_ui_mode(GameConstants.UIMode.PRELUDE)
	hud.hide()
	prelude.begin()


func _wake() -> void:
	hud.show()
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	_play_dialogue_by_id(GameConstants.INTRO_DIALOGUE_ID)


func _on_room_transition_requested(target_room: String, target_spawn: String) -> void:
	if not GameState.can_player_move() or _transitioning or not DataManager.rooms.has(target_room):
		return
	_transitioning = true
	var zones: Dictionary = DataManager.audio.zones
	var rooms: Dictionary = DataManager.audio.rooms
	if zones[rooms[target_room]].indoor != zones[rooms[GameState.current_room_id]].indoor:
		EventBus.sfx_requested.emit("door", -8.0)
	world_map.call_deferred("load_room", target_room, target_spawn)


func _on_room_loaded(_room_id: String) -> void:
	_transitioning = false
	if _restoring:
		return
	if GameState.can_player_move():
		_autosave()
	_resume_room_story()


func _on_story_finished(meta: Dictionary) -> void:
	var id: String = meta.get("story_encounter", "")
	if not GameState.can_player_move():
		return
	var room: Dictionary = DataManager.get_room(GameState.current_room_id)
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
	if not GameState.can_player_move() or _transitioning:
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
	if battle.outcome == GameConstants.BattleOutcome.VICTORY:
		_resume_room_story()


func _input(event: InputEvent) -> void:
	if event is InputEventMouse and (dialogue_box.survey.selecting or dialogue_box.register.visible):
		dialogue_box.handle_input(event)
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton or not event.pressed:
		return
	if audio_menu.visible:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			audio_menu.close()
			get_viewport().set_input_as_handled()
		return
	if battle_ui.visible:
		battle_ui.handle_pointer(event)
	elif shop_menu.visible and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		shop_menu.handle_input(event)
		get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_RIGHT and (shop_menu.visible or save_menu.visible or town_guide.visible or book_reader_ui.is_journal_open() or path_action_menu.is_menu_open()):
		var cancel: InputEventAction = InputEventAction.new()
		cancel.action = GameConstants.ACTION_CANCEL
		cancel.pressed = true
		_unhandled_input(cancel)
	elif event.button_index == MOUSE_BUTTON_LEFT and dialogue_box.is_dialogue_active() and not dialogue_box.choices_panel.visible:
		dialogue_box.click_text()
		get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_LEFT and town_guide.visible:
		town_guide.click_at(event.position)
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
	if event.is_action_pressed(GameConstants.ACTION_AUDIO_MENU):
		_open_audio()
		get_viewport().set_input_as_handled()
		return
	if town_guide.visible or (GameState.can_player_move() and event.is_action_pressed(GameConstants.ACTION_TOWN_GUIDE)):
		if event.is_action_pressed(GameConstants.ACTION_TOWN_GUIDE) or event.is_action_pressed(GameConstants.ACTION_CANCEL):
			town_guide.toggle(world_map.player.position)
		elif event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) or event.is_action_pressed(GameConstants.ACTION_MOVE_RIGHT):
			town_guide.switch_page(-1 if event.is_action_pressed(GameConstants.ACTION_MOVE_LEFT) else 1)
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
		var player: Player = world_map.get_player()
		var target_info: Dictionary = player.get_current_target_summary() if player != null else {}
		if not target_info.is_empty():
			EventBus.path_action_menu_requested.emit(target_info)
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed(GameConstants.ACTION_INTERACT):
		var player_node: Player = world_map.get_player()
		if player_node != null and player_node.try_interact():
			get_viewport().set_input_as_handled()
