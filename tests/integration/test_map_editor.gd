extends RefCounted

const Editor := preload("res://map_editor/editor.gd")
const Canvas := preload("res://map_editor/canvas.gd")

var _check: Callable
var _tree: SceneTree
var _editor: Editor
var _canvas: Canvas


func run(parent: Node, check: Callable) -> void:
	_tree = parent.get_tree()
	_check = check
	GameState.reset_new_game()
	_editor = preload("res://map_editor/editor.tscn").instantiate()
	parent.add_child(_editor)
	_canvas = _editor.canvas
	await _frames()
	var town: Dictionary = DataManager.get_room(GameConstants.TOWN_ROOM_ID)
	check.call(_canvas.room == town and _editor.physics_error() == "", "Editor opens wheat town with traversable spawns")
	check.call(_editor.status.text.is_empty(), "Editor reserves status for operation feedback")
	_editor._show_help()
	check.call(_editor.notice.dialog_text.contains("Alt"), "Tile help includes sampling")
	_editor.notice.hide()
	_round_trip(town)
	await _paint()
	await _objects()
	await _preview()
	check.call(DataManager.get_room(town.id) == town, "Draft never mutates loaded region")
	for id: String in DataManager.rooms:
		_editor._open(id)
		await _frames()
		var problem: String = _editor.physics_error()
		check.call(problem == "", "Map editor physics %s %s" % [id, problem])
		if id == "room_windbell_road":
			var start: Array = _canvas.room.spawn_points.default
			_canvas.room.spawn_points.default = _canvas.room.encounters[0].pos
			check.call(_editor.physics_error().contains("怪物"), "Do not place a new spawn in an enemy")
			_canvas.room.spawn_points.default = start
			_tool("encounters")
			_canvas.begin()
			_canvas.move_entry(Vector2(442, 333))
			_canvas.finish()
			check.call(_canvas.room.encounters[0].pos == [442, 333], "Encounter marker placement")
			_tool("interactables")
			_editor._select(1)
			check.call(_canvas.room.interactables[1].id == "road_chest_01", "Chest placement available")
	_editor.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _frames() -> void:
	for i: int in range(3):
		await _tree.physics_frame
	await _tree.process_frame


func _round_trip(town: Dictionary) -> void:
	var file: String = "user://town_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	_check.call(not _editor.files.process(_canvas.room, "sav").ok, "Unknown mode cannot look like a successful save")
	_check.call(not _editor.files.process(_canvas.room, "export").ok, "Export needs a destination")
	var unopened := Editor.EditorIO.new()
	_check.call(not unopened.process(_canvas.room, "check").ok, "Validate an opened source only")
	unopened.open_region("red_canyon")
	_check.call(not unopened.revision.is_empty() and not unopened.process(_canvas.room, "check").ok, "Reject a mismatched region")
	unopened.open_region("missing")
	_check.call(unopened.revision.is_empty() and unopened.source.is_empty(), "Unknown region cannot retain the old revision")
	var result: Dictionary = _editor.files.process(_canvas.room, "export", file)
	_check.call(result.ok, "Export via editor: " + result.message)
	if not result.ok:
		return
	var output: PackedByteArray = FileAccess.get_file_as_bytes(file)
	_check.call(output == FileAccess.get_file_as_bytes(_editor.files.source), "Full greenfield shard is byte-identical")
	var loaded: Dictionary = JSON.parse_string(output.get_string_from_utf8())
	_check.call(loaded.rooms[town.id] == town, "Read back entire wheat town including guide and all decorations")
	_check.call(DirAccess.remove_absolute(ProjectSettings.globalize_path(file)) == OK, "Remove temporary map export")
	print("Map editor: wheat town, %d bytes unchanged" % output.size())


func _tool(group: String) -> void:
	var index: int = Canvas.GROUPS.keys().find(group)
	_editor.tools.select(index)
	_editor.tools.item_selected.emit(index)


func _mouse(pos: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = _canvas.get_global_transform_with_canvas() * (_canvas.offset + pos * _canvas.zoom)
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	_editor.get_viewport().push_input(event, true)


func _paint() -> void:
	_tool("overhead_grid")
	_editor._isolate(true)
	_check.call(_editor.world.overhead_layer.visible and not _editor.world.ground_layer.visible, "Isolate active layer")
	_editor._isolate(false)
	_editor._choose_brush("g")
	_mouse(Vector2(112, 144), true)
	_mouse(Vector2(112, 144), false)
	_check.call(not _canvas.room.overhead_grid.is_empty() and _canvas.room.overhead_grid[4][3] == "g", "Real mouse paints empty overhead")
	_check.call(_editor.world.overhead_layer.get_cell_source_id(Vector2i(3, 4)) == 0, "Immediate tile rendering")
	var checked: Dictionary = _editor.files.process(_canvas.room, "check")
	_check.call(checked.ok, "Check edited layer in memory: " + checked.message)
	_canvas.step(true)
	_check.call(_canvas.room == _canvas.base, "Undo restores sparse empty layer")
	_canvas.step(false)
	_check.call(not _canvas.room.overhead_grid.is_empty(), "Redo layer")
	_canvas.step(true)
	_tool("wall_grid")
	_canvas.begin()
	_canvas.paint(Vector2i(9, 8), "H")
	_canvas.finish(false)
	await _frames()
	_check.call(not _editor.physics_error().is_empty(), "Blocked default spawn refused")
	await _editor._perform("check")
	_check.call(_editor.notice.visible and _editor.status.text == _editor.notice.title, "Failed check replaces pending status")
	_editor.notice.hide()
	_canvas.step(true)
	_check.call(_editor.status.text.is_empty(), "Editing clears previous check results")
	_tool("collision_rects")
	_editor._show_help()
	_check.call(_editor.notice.dialog_text.contains("Shift"), "Collision help includes overlapping boxes")
	_editor.notice.hide()
	_mouse(Vector2(112, 112), true)
	_mouse(Vector2(176, 144), false)
	_check.call(_canvas.room.get("collision_rects") == [[112, 112, 64, 32]], "Drag a solid rectangle")
	_canvas.step(true)
	await _frames()


func _objects() -> void:
	for group: String in ["interactables", "npcs", "decorations", "portals", "spawn_points"]:
		_tool(group)
		var before: Dictionary = _canvas.room.duplicate(true)
		_canvas.begin()
		_canvas.move_entry(Vector2(201, 233))
		_canvas.finish()
		_check.call(_canvas.point(0) == Vector2(201, 233), "Place " + group)
		if group == "spawn_points":
			_check.call(_canvas.room.player_spawn == [201, 233], "Default and player spawn moved together")
		_canvas.step(true)
		_check.call(before == _canvas.room, "Undo " + group)
		await _frames()
	_tool("interactables")
	var first: Dictionary = _canvas.room.interactables[0].duplicate(true)
	_editor._remove()
	_editor._place("id", first.id)
	_check.call(_canvas.room.interactables.back() == first, "Restore registered placement with its collider")
	_canvas.step(true)
	_canvas.step(true)
	_tool("portals")
	_editor._set_target(DataManager.rooms.keys().find("room_windbell_road"))
	_check.call(_canvas.room.portals[0].target_spawn == "default", "Retarget portal resets stale spawn")
	_canvas.step(true)
	_editor._add_link()
	await _frames()
	_check.call(not _editor.physics_error().is_empty(), "Door on spawn refused")
	_canvas.step(true)
	_tool("spawn_points")
	_editor._add_link()
	_check.call(_canvas.room.spawn_points.size() == _canvas.base.spawn_points.size() + 1, "Add named arrival")
	_canvas.step(true)
	await _frames()


func _preview() -> void:
	_tool("spawn_points")
	_editor._select(_canvas.room.spawn_points.keys().find("from_road"))
	_editor._toggle_preview()
	await _frames()
	_check.call(_editor.world.player.position == MapGeometry.vector(_canvas.room.spawn_points.from_road) and GameState.can_player_move(), "Preview begins at selected spawn")
	_check.call(_editor.status.text.ends_with("from_road"), "Preview status ends with selected spawn")
	var prior: Vector2 = _editor.world.player.position
	Input.action_press(GameConstants.ACTION_MOVE_LEFT)
	await _frames()
	Input.action_release(GameConstants.ACTION_MOVE_LEFT)
	_check.call(_editor.world.player.position.x < prior.x, "Movement enabled in draft")
	EventBus.room_transition_requested.emit("room_raine_living", "from_town")
	await _frames()
	_check.call(_editor.world._room_id == "room_raine_living", "Preview visits linked room")
	_editor._toggle_preview()
	await _frames()
	_check.call(_editor.world._room_id == _canvas.room.id and not GameState.can_player_move(), "Back to original draft")
