extends Node

@onready var world_viewport_container: SubViewportContainer = $WorldViewportContainer
@onready var world_viewport: SubViewport = $WorldViewportContainer/WorldViewport
@onready var world_map: WorldMap = $WorldViewportContainer/WorldViewport/WorldMap
@onready var dialogue_box: DialogueBox = $UILayer/UIRoot/DialogueBox
@onready var path_action_menu: PathActionMenu = $UILayer/UIRoot/PathActionMenu
@onready var book_reader_ui: BookReaderUI = $UILayer/UIRoot/BookReaderUI


func _ready() -> void:
	world_viewport_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world_viewport_container.stretch = true
	world_viewport_container.stretch_shrink = GameConstants.PIXEL_SCALE
	world_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	world_viewport.snap_2d_transforms_to_pixel = true
	world_viewport.snap_2d_vertices_to_pixel = true

	EventBus.room_transition_requested.connect(_on_room_transition_requested)
	EventBus.room_loaded.connect(_on_room_loaded)
	EventBus.skit_play_requested.connect(_play_skit)

	call_deferred("_play_intro_if_needed")


func _play_intro_if_needed() -> void:
	if GameState.has_flag(GameConstants.INTRO_DONE_FLAG):
		return
	_play_dialogue_by_id(GameConstants.INTRO_DIALOGUE_ID)


func _on_room_transition_requested(target_room: String, target_spawn: String) -> void:
	world_map.call_deferred("load_room", target_room, target_spawn)


func _on_room_loaded(room_id: String) -> void:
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


func _unhandled_input(event: InputEvent) -> void:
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
