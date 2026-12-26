extends RefCounted

var _check: Callable
var _main: Node
var _world: WorldMap
var _tree: SceneTree


func run(parent: Node, check: Callable, saves: SaveSystem) -> void:
	_check = check
	_tree = parent.get_tree()
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_current_room(GameConstants.TOWN_ROOM_ID)
	var snapshot: Dictionary = GameState.to_save_dict()
	snapshot.vitals = {"raine": {"hp": 2, "sp": 0}}
	GameState.from_save_dict(snapshot)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	parent.add_child(_main)
	_world = _main.world_map
	await _tree.process_frame
	await _tree.process_frame
	_press(GameConstants.ACTION_TOWN_GUIDE)
	_check.call(_main.town_guide.visible and not GameState.can_player_move(), "Town guide pauses exploration")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(not _main.town_guide.visible and GameState.can_player_move(), "Close town guide")
	await _check_routes()
	await _test_floors()
	await _test_trade()
	await _test_counters()
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _press(action: String) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	_main.get_viewport().push_input(event, true)


func _travel(point: Vector2, destination: String) -> void:
	await _tree.create_timer(0.55).timeout
	_world.player.reset_trail(point)
	for i: int in range(5):
		await _tree.physics_frame
	_check.call(GameState.current_room_id == destination, "Portal arrival at " + destination)


func _visit(pos: Array, id: String) -> void:
	_check.call(_world.restore_player(pos, "up"), "Walkable service point for " + id)
	for i: int in range(4):
		await _tree.physics_frame
	_check.call(_world.player.try_interact(), "Reach " + id)
	for i: int in range(12):
		if not _main.dialogue_box.is_dialogue_active():
			break
		_press(GameConstants.ACTION_INTERACT)
	_check.call(_main.shop_menu.visible and _main.shop_menu.keeper == id, "Service after dialogue at " + id)


func _test_floors() -> void:
	await _travel(Vector2(288, 256), "room_raine_living")
	await _travel(Vector2(460, 166), "room_raine_house")
	await _travel(Vector2(248, 396), "room_raine_living")
	await _travel(Vector2(288, 428), GameConstants.TOWN_ROOM_ID)
	await _travel(Vector2(248, 540), "room_windbell_inn")
	await _travel(Vector2(460, 166), "room_inn_upstairs")
	var gold: int = GameState.gold
	for x: int in [142, 326]:
		await _visit([x, 251], "inn_west_bed" if x == 142 else "inn_east_bed")
		_press(GameConstants.ACTION_INTERACT)
		if x == 142:
			_press(GameConstants.ACTION_CANCEL)
			_check.call(GameState.vitals.raine.hp == 2, "Cancel before rest leaves HP unchanged")
			_press(GameConstants.ACTION_INTERACT)
		_press(GameConstants.ACTION_INTERACT)
		_press(GameConstants.ACTION_CANCEL)
	var auto: Dictionary = _main.save_system.read_slot(0).get("data", {})
	for actor: String in GameState.party_ids:
		var stats: Dictionary = DataManager.get_character(actor).stats
		var saved: Dictionary = auto.get("vitals", {}).get(actor, {})
		_check.call(saved.get("hp") == stats.max_hp and saved.get("sp") == stats.max_sp, "Rest saves full vitals for " + actor)
	_check.call(GameState.gold == gold, "Inn beds are free")
	await _travel(Vector2(288, 428), "room_windbell_inn")
	await _travel(Vector2(288, 428), GameConstants.TOWN_ROOM_ID)


func _test_trade() -> void:
	_check.call(GameState.shop_quote("npc_brann", "iron_wrist", GameConstants.ShopAction.BUY).is_empty(), "Remote shop denied")
	await _travel(Vector2(208, 1632), "room_red_anvil")
	var gold: int = GameState.gold
	_check.call(not GameState.trade("npc_brann", "iron_wrist", GameConstants.ShopAction.BUY), "No transaction outside shop")
	await _visit([216, 271], "npc_brann")
	_check.call(not GameState.trade("npc_brann", "wheat_roll", GameConstants.ShopAction.BUY), "Reject foreign merchandise")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.gold == gold, "First press previews cost")
	_press(GameConstants.ACTION_INTERACT)
	var auto: Dictionary = _main.save_system.read_slot(0).get("data", {})
	_check.call(auto.get("gold") == gold - 38 and auto.get("inventory", {}).get("iron_wrist") == 1, "Save purchased equipment")
	_check.call(not GameState.trade("npc_brann", "iron_wrist", GameConstants.ShopAction.BUY), "No duplicate equipment")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.equip("iron_wrist", "raine"), "Equip a purchase")
	var base: int = DataManager.get_character("raine").stats.atk
	for i: int in range(2):
		_check.call(GameState.get_battle_setup("windbell_slimes").heroes[0].stats.atk == base + 1, "Apply one craft bonus per battle")
	_check.call(DataManager.get_character("raine").stats.atk == base, "Unchanged character template")
	await _visit([216, 271], "npc_brann")
	_check.call(not GameState.trade("npc_brann", "iron_wrist", GameConstants.ShopAction.SELL), "Reject sale while equipped")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.equip("iron_wrist", ""), "Unequip before selling")
	await _visit([216, 271], "npc_brann")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.gold == gold - 19 and GameState.get_item_count("iron_wrist") == 0, "Sell once for half price")
	_check.call(not GameState.trade("npc_brann", "iron_wrist", GameConstants.ShopAction.SELL), "Cannot sell missing stock")
	_check.call(not GameState.trade("npc_brann", "iron_wrist", GameConstants.ShopAction.BUY), "Insufficient gold")
	_press(GameConstants.ACTION_CANCEL)


func _test_counters() -> void:
	for keeper: String in DataManager.shops:
		if DataManager.get_shop(keeper).rest:
			continue
		var room: String = DataManager.get_interactable(keeper).room
		_world.load_room(room)
		for i: int in range(4):
			await _tree.physics_frame
		for npc: Dictionary in DataManager.get_room(room).npcs:
			if npc.npc_id == keeper:
				await _visit([npc.pos[0], npc.pos[1] + 49], keeper)
				_press(GameConstants.ACTION_CANCEL)
				_check.call(GameState.can_player_move(), "Leave " + keeper)


func _check_routes() -> void:
	var town: Dictionary = DataManager.get_room(GameConstants.TOWN_ROOM_ID)
	var rooms: Array[String] = ["room_raine_house", "room_inn_upstairs"]
	for door: Dictionary in town.portals:
		if not door.has("requires_flag"):
			rooms.append(door.target_room)
	rooms.append(GameConstants.TOWN_ROOM_ID)
	for id: String in rooms:
		_world.load_room(id)
		await _tree.physics_frame
		await _tree.physics_frame
		var room: Dictionary = DataManager.get_room(id)
		var reached: Dictionary = _reachable(room)
		for portal: Dictionary in room.portals:
			var p: Vector2i = Vector2i(portal.pos[0], portal.pos[1])
			var nearest: Vector2i = p.snapped(Vector2i(8, 8))
			_check.call(reached.has(nearest), "Walk from spawn to " + portal.id)
		for prop: Dictionary in room.interactables:
			if prop.id.ends_with("_display") or prop.id in ["inn_west_bed", "inn_east_bed", "home_kettle"]:
				var access: Vector2i = Vector2i(prop.pos[0], prop.pos[1] + 32).snapped(Vector2i(8, 8))
				_check.call(reached.has(access), "Reach interior fixture: " + prop.id)
		for npc: Dictionary in room.npcs:
			if DataManager.shops.has(npc.npc_id):
				var point: Vector2i = Vector2i(npc.pos[0], npc.pos[1] + 47).snapped(Vector2i(8, 8))
				_check.call(reached.has(point), "Walk to counter at " + npc.npc_id)


func _reachable(room: Dictionary) -> Dictionary:
	var area: Rect2i = Rect2i(0, 0, room.width_tiles * room.tile_size, room.height_tiles * room.tile_size)
	var origin: Vector2i = Vector2i(_world.player.position).snapped(Vector2i(8, 8))
	var stack: Array[Vector2i] = [origin]
	var reached: Dictionary = {}
	var pose: Transform2D = _world.player.global_transform
	while not stack.is_empty():
		var point: Vector2i = stack.pop_back()
		if reached.has(point):
			continue
		reached[point] = true
		pose.origin = _world.map_root.to_global(Vector2(point))
		for step: Vector2i in [Vector2i(8, 0), Vector2i(-8, 0), Vector2i(0, 8), Vector2i(0, -8)]:
			var next: Vector2i = point + step
			if area.has_point(next) and not reached.has(next) and not _world.player.test_move(pose, Vector2(step)):
				stack.append(next)
	return reached
