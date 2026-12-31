extends RefCounted

const SessionFiles := preload("res://tests/integration/session_files.gd")
const RouteProbe := preload("res://tests/integration/route_probe.gd")

var _world: WorldMap
var _check: Callable
var _objects: Dictionary = {}
var _encounters: Dictionary = {}


func run(parent: Node, check: Callable) -> void:
	_check = check
	_test_replay(parent)
	_world = preload("res://scenes/world/world_map.tscn").instantiate()
	parent.add_child(_world)
	var sample: Dictionary = GameState.to_save_dict()
	for id: String in DataManager.encounters:
		var encounter: Dictionary = DataManager.encounters[id]
		if encounter.has("lure"):
			sample.lure_counts[id] = encounter.lure.wins
	for minute: int in [540, 1250]:
		sample.world_minutes = minute
		GameState.from_save_dict(sample)
		GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
		if minute == 1250:
			GameState.set_flag("flag_ch1_completed")
			GameState.set_flag("flag_ruin_wind_puzzle_solved")
		for id: String in DataManager.rooms:
			_world.load_room(id)
			await _settle()
			await _inspect(DataManager.rooms[id])
	for id: String in DataManager.interactables:
		check.call(_objects.has(id), "No reachable position selects " + id)
	for id: String in DataManager.encounters:
		check.call(_encounters.has(id), "No route to encounter " + id)
	await _sever_exit()
	print("Walkable routes: %d targets and %d formations" % [_objects.size(), _encounters.size()])
	_world.queue_free()
	await parent.get_tree().process_frame
	GameState.reset_new_game()


func _test_replay(parent: Node) -> void:
	var pass_line: String = "Replay released"
	_check.call(SessionFiles.log_issue("午饭时间\n" + pass_line).is_empty(), "Accept a clean report")
	for issue: String in ["Unicode parsing error, damaged bytes", "TEST FAIL sample", "parse Error", "SCRIPT ERROR", "error: missing", "WARNING: leak"]:
		_check.call(SessionFiles.log_issue("Opening\n" + issue + "\n" + pass_line) == issue, "Reject errors followed by a success marker")
	var unfinished := preload("res://tests/integration/replay.gd").new()
	parent.add_child(unfinished)
	var files: SessionFiles = unfinished._files
	_check.call(DirAccess.make_dir_recursive_absolute(files.root) == OK, "Create an interrupted session")
	unfinished.free()
	_check.call(not DirAccess.dir_exists_absolute(files.root), "Clean temporary files on early scene exit")
	_check.call(files.clean(), "Repeated cleanup is safe")
	var flags: PackedStringArray = ["--quick", "--survey-ruin", "--meadow", "--reload", "--retry"]
	var report: String = SessionFiles.check_replay(_check, "res://tests/integration/prologue.tscn", flags, 30)
	for event: String in ["friends joined", "meadow visit OK", "manual reload OK", "retry OK", "bridge located", "rewards 152 G, 73 battle EXP", "END "]:
		_check.call(event in report, "Complete the route across two physics steps per frame: " + event)

	for retry: bool in [false, true]:
		var bypass: PackedStringArray = ["--quick", "--avoid-slimes"]
		if retry:
			bypass.append("--retry")
		var route: String = SessionFiles.check_replay(_check, "res://tests/integration/prologue.tscn", bypass, 30 if retry else 60)
		_check.call(route.count("slimes bypassed east") == (2 if retry else 1), "Take the north path on every trip to the ruins")
		_check.call(route.count("slimes bypassed west") == 1, "Carry the updated map back past both live slimes")
		_check.call(route.count("slimes bypassed gate") == 1, "Go north again after borrowing the seal")
		_check.call(("retry OK" in route) == retry and "battle slimes" not in route, "No bypass turns into a slime fight")
		var rewards: String = "rewards %d G, 45 battle EXP, 167 total EXP" % (120 if retry else 130)
		_check.call(rewards in route and "END " in route, "Check the bypassed gate save after the guardian")


func _settle() -> void:
	await _world.get_tree().physics_frame
	await _world.get_tree().physics_frame


func _inspect(room: Dictionary) -> void:
	var probe := RouteProbe.new(_world)
	probe.trace()
	var lowered: bool = not room.has("wind_puzzle") or GameState.has_flag(room.wind_puzzle.bridge.flag)
	for i: int in probe.doors.size():
		var door: Dictionary = room.portals[i]
		var reachable: bool = not probe.within(probe.doors[i]).is_empty()
		_check.call(reachable == (lowered or door.target_room != "room_wind_cellar"), "Exit from " + room.id + "/" + door.id)
	for key: String in room.spawn_points:
		var connected: bool = probe.connected(MapGeometry.vector(room.spawn_points[key]))
		_check.call(connected == (lowered or key != "from_cellar"), "Return from " + room.id + "/" + key)
	for child: Node in _world.entities_layer.get_children():
		if child is FieldEnemy:
			var nearby: bool = not probe.within(probe.contact(child.hitbox)).is_empty()
			if nearby:
				_encounters[child.encounter_id] = true
			_check.call(nearby == (lowered or child.encounter_id != "windmill_guardian"), "Route to " + child.encounter_id)
		elif child is Interactable and child.visible:
			var selected: bool = await probe.select(child)
			_check.call(selected, "Select " + room.id + "/" + child.interactable_id)
			if selected:
				_objects[child.interactable_id] = true


func _sever_exit() -> void:
	var room: Dictionary = DataManager.get_room(GameConstants.DEFAULT_ROOM_ID)
	var door: Dictionary = room.portals[0]
	room.get_or_add("collision_rects", []).append([0, door.pos[1] - door.size[1] - 12, room.width_tiles * room.tile_size, 4])
	_world.build_layout(room, GameConstants.DEFAULT_SPAWN_KEY)
	await _settle()
	var probe := RouteProbe.new(_world)
	probe.trace()
	_check.call(probe.within(probe.doors[0]).is_empty(), "A blocked exit is detected even when both spawns are valid")
