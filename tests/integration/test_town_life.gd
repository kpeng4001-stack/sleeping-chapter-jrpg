extends "res://tests/integration/main_scene_suite.gd"

var _check: Callable
var _tree: SceneTree
var _world: WorldMap


func run(parent: Node, check: Callable, saves: SaveSystem) -> void:
	_tree = parent.get_tree()
	_check = check
	GameState.reset_new_game()
	_clock_and_legacy()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_current_room(GameConstants.TOWN_ROOM_ID)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	parent.add_child(_main)
	_world = _main.world_map
	await _frames()
	await _check_movement()
	await _check_hours()
	await _check_yield()
	await _check_visits()
	await _check_rest()
	await _check_plaza()
	await _check_landscape()
	await _check_homes()
	await _check_households()
	await _check_paths()
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _frames() -> void:
	for i: int in range(4):
		await _tree.physics_frame


func _visit(rid: String, minute: float) -> void:
	var state: Dictionary = GameState.to_save_dict()
	state.world_minutes = minute
	GameState.from_save_dict(state)
	_world.load_room(rid)
	await _frames()


func _clock_and_legacy() -> void:
	var legacy: Dictionary = GameState.to_save_dict()
	legacy.erase("world_minutes")
	GameState.from_save_dict(legacy)
	_check.call(GameState.day_minute() == 600, "Legacy starts in business hours")
	for mode: int in GameConstants.UIMode.values():
		if mode == GameConstants.UIMode.EXPLORE:
			continue
		GameState.set_ui_mode(mode as GameConstants.UIMode)
		GameState._process(15.0)
		_check.call(GameState.world_minutes == 600.0, "Modal clock paused: %d" % mode)
	legacy.world_minutes = 1439.0
	GameState.from_save_dict(legacy)
	GameState._process(1.0)
	_check.call(GameState.day_minute() == 1 and GameState.world_minutes == 1441.0, "Midnight rollover")
	legacy.world_minutes = -100
	GameState.from_save_dict(legacy)
	_check.call(GameState.world_minutes == 600.0, "Discard invalid time")


func _check_movement() -> void:
	await _visit(GameConstants.TOWN_ROOM_ID, 600.0)
	var joe: Interactable = _world.entities_layer.get_node("Npc_npc_postman_joe")
	var probe := AnimatedSprite2D.new()
	probe.sprite_frames = joe.anim_sprite.sprite_frames
	for travel: Vector2 in [Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2.RIGHT]:
		TownPatrol.step(probe, travel, 0)
		var track: String = probe.animation
		_check.call(track.begins_with("walk_") and not probe.is_playing(), "Manual step follows displacement")
		for d: int in [2, 4, 12, 24, 26]:
			TownPatrol.step(probe, travel, d)
			_check.call(probe.frame == (d >> 1) % 12, "Grounded stride " + str(d))
	probe.free()
	var point: Vector2 = joe.position
	var steps: Dictionary = {}
	for i: int in range(90):
		_world._physics_process(0.05)
		if joe.anim_sprite.animation.begins_with("walk_"):
			steps[joe.anim_sprite.frame] = true
	_check.call(steps.size() >= 6, "Delivery route alternates legs")
	var frame: int = joe.anim_sprite.frame
	_check.call(joe.position.distance_to(point) > 1.0, "Postman makes deliveries")
	point = joe.position
	_press(GameConstants.ACTION_TOWN_GUIDE)
	var minute: float = GameState.world_minutes
	_press(GameConstants.ACTION_MOVE_RIGHT)
	await _frames()
	_check.call(joe.anim_sprite.frame == frame, "Guide pauses the walk cycle")
	_check.call(_main.town_guide.roster and joe.position == point and GameState.world_minutes == minute, "Roster freezes schedule and motion")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(_world.restore_player([point.x, point.y + 30], "up"), "Stand near delivery route")
	await _frames()
	_check.call(_world.player.get_current_target_summary().get("id") == "npc_postman_joe", "Moving NPC retains interaction sensor")
	point = joe.position
	for i: int in range(70):
		_world._physics_process(0.05)
	_check.call(joe.position == point and joe.anim_sprite.animation.begins_with("idle_"), "Target stops to talk")
	_check.call(_world.player.try_interact(), "Speak to courier")
	await _frames()
	_check.call(joe.position == point and _main.dialogue_box.is_dialogue_active(), "Dialogue holds position")
	for i: int in range(20):
		if _main.dialogue_box.is_dialogue_active():
			_press(GameConstants.ACTION_INTERACT)


func _check_plaza() -> void:
	await _visit(GameConstants.TOWN_ROOM_ID, 600)
	var well: Interactable = _world.entities_layer.get_node("Obj_town_well") as Interactable
	_check.call(well.prop_sprite.texture.resource_path.ends_with("wishing_well.png"), "Town well loads the plaza artwork")
	_check.call(_world.restore_player([592, 575], "up"), "Stand in front of the well")
	await _frames()
	_check.call(_world.player.get_current_target_summary().get("id") == "town_well", "The well remains reachable from the plaza")


func _check_landscape() -> void:
	var jar: Interactable = _world.entities_layer.get_node("Obj_pickle_jar_01") as Interactable
	_check.call(jar.prop_sprite.texture.resource_path.ends_with("/seal_jar.png"), "Jar shows the seal before the handoff")
	var source: TileSetAtlasSource = _world.wall_layer.tile_set.get_source(0) as TileSetAtlasSource
	var river: Vector2i = _world.wall_layer.get_cell_atlas_coords(Vector2i(8, 20))
	_check.call(source.get_tile_animation_frames_count(river) == 4, "Water ripples at the inn")
	var pose: Transform2D = _world.player.global_transform
	pose.origin = _world.map_root.to_global(Vector2(352, 592))
	_check.call(not _world.player.test_move(pose, Vector2(0, 128)), "The bridge is open from the inn to the south bank")
	pose.origin = _world.map_root.to_global(Vector2(260, 592))
	_check.call(_world.player.test_move(pose, Vector2(0, 128)), "Players cannot cross water beside the bridge")
	_check.call(_world.restore_player([388, 294], "up"), "Stand in front of the mailbox")
	await _frames()
	var box: Interactable = _world.entities_layer.get_node("Obj_town_mailbox") as Interactable
	_check.call(box.prop_sprite.texture.resource_path.ends_with("/landscape/mailbox.png"), "The house uses the detailed mailbox")
	_check.call(_world.player.get_current_target_summary().get("id") == "town_mailbox", "The mailbox remains reachable")


func _check_hours() -> void:
	await _visit(GameConstants.TOWN_ROOM_ID, 839)
	var day: Color = _world.world_modulate.color
	var placard: Label = _world._booths["npc_wade"].sign
	_check.call(not placard.visible and placard.get_theme_stylebox("normal") is StyleBoxTexture, "Fish stall keeps its placard hidden during trade")
	_check.call(GameState.shop_open("npc_wade") and _world.entities_layer.has_node("Npc_npc_wade"), "Fishmonger works before closing")
	GameState._process(0.6)
	await _frames()
	_check.call(not GameState.shop_open("npc_wade") and not _world.entities_layer.has_node("Npc_npc_wade"), "Fishmonger closes at 14:00")
	_check.call(placard.visible and DataManager.town.hours("npc_wade").left(5) in placard.text, "Placard shows next opening time without reloading")
	_main.shop_menu.open("npc_wade")
	_check.call(not _main.shop_menu.visible, "Closed shop cannot open")
	_check.call(GameState.shop_quote("npc_wade", "smoked_trout", GameConstants.ShopAction.BUY).is_empty(), "Closed quote refused")
	await _visit(GameConstants.TOWN_ROOM_ID, 1330)
	for id: String in _world._booths:
		_check.call(_world._booths[id].sign.visible != GameState.shop_open(id), "Placard matches night shift for " + id)
	_check.call(_world.world_modulate.color.g < day.g and _world.entities_layer.has_node("Npc_npc_tarek"), "Night stall and sky")
	_check.call(not _world.entities_layer.has_node("Npc_npc_kip") and _world.entities_layer.has_node("Npc_npc_roland"), "Apprentice rests during night patrol")
	await _visit("room_red_anvil", 1200)
	_check.call("已打烊" in _main.hud.room_sub_label.text, "Indoor shop posts hours")
	await _visit("room_red_anvil", 419)
	GameState._process(0.6)
	await _frames()
	_check.call(_world.entities_layer.has_node("Npc_npc_brann") and GameState.shop_open("npc_brann"), "Smith arrives at 07:00 without a reload")


func _check_yield() -> void:
	var state: Dictionary = GameState.to_save_dict()
	state.current_room_id = "room_red_anvil"
	state.player_position = [216, 222]
	state.world_minutes = 420.0
	GameState.from_save_dict(state)
	GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
	_world.load_room("room_red_anvil")
	await _frames()
	var smith: Interactable = _world.entities_layer.get_node("Npc_npc_brann")
	_check.call(not smith.visible and smith.solid_shape.disabled and smith.interact_shape.disabled, "Arrival avoids saved position")
	_check.call(_world.restore_player(state.player_position, "up"), "Resident does not displace saved player")
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	await _frames()
	_check.call(not smith.visible, "Resident waits until player moves away")
	_world.player.reset_trail(Vector2(216, 271))
	await _frames()
	_check.call(smith.visible and not smith.solid_shape.disabled and not smith.interact_shape.disabled, "Resident resumes after yielding")


func _check_visits() -> void:
	await _visit("room_field_goods", 780)
	_check.call(not _world.entities_layer.has_node("Npc_npc_bert"), "Farmer leaves shop")
	await _visit(GameConstants.TOWN_ROOM_ID, 780)
	_check.call(_world.entities_layer.has_node("Npc_npc_bert"), "Farmer returns to field")
	await _visit("room_windbell_inn", 1160)
	_check.call(_world.entities_layer.has_node("Npc_npc_piper") and _world.entities_layer.has_node("Npc_npc_lew"), "Evening guests arrive")
	var text: String = GameState.resolve_default_interaction("npc_piper").entry.lines[0].text
	_check.call("回执" in text, "Guest uses local dialogue")


func _check_rest() -> void:
	await _visit("room_inn_upstairs", 1160)
	_main.shop_menu.open("inn_west_bed")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.day_minute() == 1160, "Cancel wake time")
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.world_minutes == 1320.0 and GameState.can_player_move(), "Wake at 22:00")
	var saved: Dictionary = _main.save_system.read_slot(0).data
	_check.call(saved.world_minutes == 1320.0, "Wake time autosaved")
	_main.shop_menu.open("inn_east_bed")
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.world_minutes == 2040.0, "Sleep into next day")
	GameState.from_save_dict(saved)
	_check.call(GameState.day_minute() == 1320, "Saved time restored")


func _check_homes() -> void:
	await _visit(GameConstants.TOWN_ROOM_ID, 1330.0)
	var count: int = 0
	for prop: Dictionary in DataManager.get_room(GameConstants.TOWN_ROOM_ID).interactables:
		if not prop.id.begins_with("home_"):
			continue
		count += 1
		_check.call(_world.restore_player([prop.pos[0], prop.pos[1] + 32], "up"), "Stand on the doorstep of " + prop.id)
		await _frames()
		_check.call(_world.player.get_current_target_summary().get("id") == prop.id, "Inspect " + prop.id)
	_check.call(count == 10, "Ten private homes in town")


func _check_households() -> void:
	var schedule: TownSchedule = DataManager.town
	var next: Dictionary = schedule.visit("home_bird", 1400)
	_check.call(next.tomorrow and next.next == 405 and next.hosts.is_empty(), "Next visit crosses midnight")
	_check.call(schedule.address("npc_dolly") == "home_bird", "Find a child's home")
	_check.call(schedule.visit("home_bird", 500).hosts.is_empty(), "Morning visiting hours end exactly")
	_check.call(schedule.visit("home_bird", 480).hosts.size() == 2, "Mother and daughter together")
	_check.call(schedule.hours("npc_iris") == "08:30–19:00" and schedule.hours("npc_wade") == "05:00–14:00", "Home hours do not extend trading")
	await _visit("room_home_fisher", 1274)
	_check.call(_world.entities_layer.has_node("Npc_npc_wade"), "Fisher is home")
	_check.call(GameState.shop_quote("npc_wade", "smoked_trout", GameConstants.ShopAction.BUY).is_empty(), "Cannot trade at the dinner table")
	GameState._process(0.65)
	await _frames()
	_check.call(not _world.entities_layer.has_node("Npc_npc_wade") and _world.entities_layer.has_node("Npc_npc_nella"), "One sibling turns in first")
	await _visit("room_home_post", 1160)
	var before: Dictionary = GameState.to_save_dict()
	var first: Dictionary = GameState.resolve_default_interaction("keepsake_mail")
	GameState.set_flag("flag_joe_letter_01_done")
	GameState.from_save_dict(GameState.to_save_dict())
	var second: Dictionary = GameState.resolve_default_interaction("keepsake_mail")
	_check.call(first.stage_index == 0 and second.stage_index == 1 and first.entry.lines != second.entry.lines, "Letter cabinet remembers the errand after reload")
	GameState.from_save_dict(before)


func _check_paths() -> void:
	GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
	var legs: int = 0
	for rid: String in DataManager.rooms:
		if not DataManager.town.applies(rid):
			continue
		_world.load_room(rid)
		await _frames()
		var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
		var excluded: Array[RID] = []
		for node: Node in _world.entities_layer.get_children():
			if node is Interactable and DataManager.town.speed(node.interactable_id) > 0:
				excluded.append(node.get_node("SolidBody").get_rid())
		query.exclude = excluded
		query.collision_mask = GameConstants.COLLISION_LAYER_WORLD_SOLID
		var space: PhysicsDirectSpaceState2D = _world.get_world_2d().direct_space_state
		for id: String in DataManager.town.residents():
			var cfg: Dictionary = DataManager.town.placement(id)
			var shape: RectangleShape2D = RectangleShape2D.new()
			shape.size = Vector2(cfg.collider_size[0], cfg.collider_size[1])
			var offset: Vector2 = Vector2(cfg.collider_offset[0], cfg.collider_offset[1])
			query.shape = shape
			for shift: Dictionary in DataManager.town.periods(id):
				if shift.room != rid:
					continue
				for i: int in range(shift.stops.size()):
					var a: Array = shift.stops[i]
					var b: Array = shift.stops[(i + 1) % shift.stops.size()]
					query.transform = Transform2D(0.0, _world.map_root.to_global(Vector2(a[0], a[1]) + offset))
					query.motion = Vector2(b[0] - a[0], b[1] - a[1])
					var clear: bool = space.intersect_shape(query, 1).is_empty() and space.cast_motion(query)[0] == 1.0
					_check.call(clear, "Patrol avoids solids: %s %s %s to %s" % [rid, id, a, b])
					legs += 1
	_check.call(legs > 0, "Route detection exercised")
	print("Town: %d patrol segments checked" % legs)
