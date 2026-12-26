extends Node

@onready var world_viewport_container: SubViewportContainer = $WorldViewportContainer
@onready var world_viewport: SubViewport = $WorldViewportContainer/WorldViewport
@onready var world_map: WorldMap = $WorldViewportContainer/WorldViewport/WorldMap
@onready var dialogue_box: DialogueBox = $UILayer/UIRoot/DialogueBox
@onready var path_action_menu: PathActionMenu = $UILayer/UIRoot/PathActionMenu
@onready var book_reader_ui: BookReaderUI = $UILayer/UIRoot/BookReaderUI
@onready var battle_ui: BattleUI = $UILayer/UIRoot/BattleUI
@onready var hud: HudOverlay = $UILayer/UIRoot/HudOverlay
@onready var save_menu: SaveMenu = $UILayer/UIRoot/SaveMenu

var save_system: SaveSystem = SaveSystem.new()
var _restoring: bool = false
var _transitioning: bool = false


func _ready() -> void:
	world_viewport_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world_viewport_container.stretch = true
	world_viewport_container.stretch_shrink = GameConstants.PIXEL_SCALE
	world_viewport.snap_2d_transforms_to_pixel = true
	world_viewport.snap_2d_vertices_to_pixel = true

	EventBus.save_menu_requested.connect(_open_saves)
	EventBus.save_slot_requested.connect(_save_manual)
	EventBus.load_slot_requested.connect(_load_slot)
	EventBus.new_journey_requested.connect(_play_intro_if_needed)
	EventBus.battle_requested.connect(_on_battle_requested)
	EventBus.battle_finished.connect(_on_battle_finished)
	EventBus.dialogue_id_requested.connect(_play_dialogue_by_id)
	EventBus.room_transition_requested.connect(_on_room_transition_requested)
	EventBus.room_loaded.connect(_on_room_loaded)
	EventBus.skit_play_requested.connect(_play_skit)

	call_deferred("_start_session")


func _start_session() -> void:
	var entries: Array[Dictionary] = save_system.slots()
	for entry: Dictionary in entries:
		if entry.status != GameConstants.SlotStatus.EMPTY:
			save_menu.open(entries, true, true)
			return
	_play_intro_if_needed()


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
	if GameState.current_room_id == GameConstants.TOWN_ROOM_ID and not GameState.has_flag(GameConstants.TOWN_INTRO_DONE_FLAG):
		_play_dialogue_by_id(GameConstants.TOWN_INTRO_DIALOGUE_ID)


func _play_intro_if_needed() -> void:
	if GameState.has_flag(GameConstants.INTRO_DONE_FLAG):
		return
	_play_dialogue_by_id(GameConstants.INTRO_DIALOGUE_ID)


func _on_room_transition_requested(target_room: String, target_spawn: String) -> void:
	if not GameState.can_player_move() or _transitioning or not DataManager.rooms.has(target_room):
		return
	_transitioning = true
	world_map.call_deferred("load_room", target_room, target_spawn)


func _on_room_loaded(room_id: String) -> void:
	_transitioning = false
	if _restoring:
		return
	if GameState.can_player_move():
		_autosave()
	if room_id == GameConstants.TOWN_ROOM_ID and not GameState.has_flag(GameConstants.TOWN_INTRO_DONE_FLAG):
		call_deferred("_play_dialogue_by_id", GameConstants.TOWN_INTRO_DIALOGUE_ID)


func _play_dialogue_by_id(dialogue_id: String) -> void:
	var dlg: Dictionary = DataManager.get_dialogue(dialogue_id)
	if dlg.is_empty():
		return
	EventBus.dialogue_requested.emit({
		"lines": dlg.get("lines", []),
		"actions": dlg.get("actions", []),
		"meta": {
			"type": GameConstants.META_TYPE_DIALOGUE,
			"dialogue_id": dialogue_id,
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
	var battle: BattleEngine = GameState.begin_battle(encounter_id, randi())
	if battle == null:
		return
	hud.hide()
	world_viewport_container.hide()
	battle_ui.open(battle)


func _on_battle_finished(battle: BattleEngine) -> void:
	if not GameState.finish_battle(battle):
		return
	if battle.outcome == GameConstants.BattleOutcome.DEFEAT:
		var rule: Dictionary = DataManager.battle_rules.defeat.duplicate(true)
		world_map.load_room(rule.room, rule.spawn)
	else:
		_autosave()
	world_viewport_container.show()
	hud.show()


func _unhandled_input(event: InputEvent) -> void:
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
		if event.is_action_pressed(GameConstants.ACTION_OPEN_JOURNAL) or event.is_action_pressed(GameConstants.ACTION_CANCEL):
			book_reader_ui.close_journal()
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
		book_reader_ui.open_journal(0)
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
