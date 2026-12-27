extends RefCounted


func run(parent: Node, check: Callable) -> void:
	check.call(MapGeometry.vector([12.5, -4]) == Vector2(12.5, -4), "Fractional room coordinates")
	check.call(MapGeometry.vector(null) == Vector2.ZERO, "Missing room offset")
	check.call(MapGeometry.vector([1], Vector2.INF) == Vector2.INF, "Incomplete room coordinates")
	for invalid: Array in [[0, 0, 1], [NAN, 1], [0, INF], ["23", 4], [true, 20]]:
		check.call(MapGeometry.vector(invalid, Vector2.INF) == Vector2.INF, "Invalid map coordinate pair " + str(invalid))
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	for id: String in DataManager.encounters:
		var entry: Dictionary = DataManager.get_encounter(id)
		if entry.has("lure"):
			save.lure_counts[id] = entry.lure.wins
	GameState.from_save_dict(save)
	GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
	var tree: SceneTree = parent.get_tree()
	var world: WorldMap = preload("res://scenes/world/world_map.tscn").instantiate() as WorldMap
	check.call(not world.landing_error(Vector2(0, 0), true).is_empty(), "Cannot land before a room is built")
	parent.add_child(world)
	for key: String in DataManager.enemies:
		var member := FieldGait.new()
		member.setup(DataManager.get_enemy(key), 0.25, Vector2.ZERO, 0.0)
		_check_sheet(member, key, check)
		member.free()
	await _check_resident_assets(world, tree, check)
	await _check_revisit(world, tree, check)
	await _check_collision_handoff(world, tree, check)
	_check_arrival_work(world, check)
	_check_party(world, check)
	var tested: int = 0
	for room_id: String in DataManager.rooms:
		var room: Dictionary = DataManager.get_room(room_id)
		if room.region == "red_canyon":
			GameState.set_flag("flag_ch1_completed")
		world.load_room(room_id)
		await tree.physics_frame
		await tree.physics_frame
		check.call(GameState.current_room_id == room_id, "Room loaded: " + room_id)
		check.call(world.portals_layer.get_child_count() == room.portals.size(), "Portal count: " + room_id)
		for i: int in room.portals.size():
			_check_waypost(world.portals_layer.get_child(i), room.portals[i], check)
			var before: Vector2 = world.player.position
			check.call(not world.restore_player(room.portals[i].pos, "down") and world.player.position == before, "No restore inside portal " + room.portals[i].id)
		if room.get("backdrop_path", "") == "":
			if room_id in ["room_windbell_road", "room_bell_meadow", "room_west_border_gate"]:
				_check_countryside(world.wall_layer, room, check)
			_check_tiles(world.ground_layer, room, "ground_grid", check)
			_check_tiles(world.wall_layer, room, "wall_grid", check)
			_check_tiles(world.overhead_layer, room, "overhead_grid", check)
		for marker: Dictionary in room.get("encounters", []):
			var enemy: FieldEnemy = world.entities_layer.get_node_or_null("Enemy_" + marker.id)
			if enemy != null:
				_check_formation(enemy, marker, check)
				if marker.id == "road_reeds":
					_check_contact(enemy, world.player, check)
					_check_rotation(enemy, marker, check)
				_check_walk(enemy, marker, check)
			if marker.has("patrol"):
				var start: Vector2 = MapGeometry.vector(marker.pos)
				for point: Array in marker.patrol.points + [marker.pos]:
					var end: Vector2 = MapGeometry.vector(point)
					var pose: Transform2D = world.player.global_transform
					pose.origin = world.map_root.to_global(start)
					check.call(not world.player.test_move(pose, end - start, null, 0.01, true), "Unobstructed patrol " + marker.id + str(start))
					start = end
		for key: String in room.spawn_points:
			var point: Array = room.spawn_points[key]
			var label: String = room_id + "/" + key
			check.call(world.restore_player(point, GameConstants.DIRECTION_DOWN), "Traversable spawn: " + label)
			await tree.physics_frame
			await tree.physics_frame
			check.call(world.player.position == Vector2(point[0], point[1]), "Exact spawn: " + label)
			for portal: MapPortal in world.portals_layer.get_children():
				check.call(not portal.overlaps_body(world.player), "Spawn overlaps portal: " + label)
			for entity: Node in world.entities_layer.get_children():
				if entity is Interactable and entity.anim_sprite.visible:
					check.call(entity.anim_sprite.scale == world.player.anim_sprite.scale and entity.indicator.position.y <= -68, "Resident scale and overhead cue: " + entity.name)
				if entity is FieldEnemy:
					check.call(not entity.overlaps_body(world.player), "Spawn overlaps enemy: " + label)
			tested += 1
	save.flags.flag_ch1_completed = true
	GameState.from_save_dict(save)
	GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
	var ridge: Dictionary = DataManager.get_room("room_old_windmill_ruin")
	world.load_room(ridge.id)
	await tree.physics_frame
	await tree.physics_frame
	var bridge: Array = ridge.wind_puzzle.bridge.rect
	for y: int in range(bridge[1], bridge[1] + bridge[3]):
		for x: int in range(bridge[0], bridge[0] + bridge[2]):
			check.call(world.wall_layer.get_cell_source_id(Vector2i(x, y)) == -1, "Restored bridge removes obstruction at %d,%d" % [x, y])
	check.call(not world.entities_layer.has_node("Enemy_windmill_guardian"), "No guard in recovered chapter")
	var draft: Dictionary = DataManager.get_room(GameConstants.DEFAULT_ROOM_ID)
	draft.width_tiles = 2
	world.build_layout(draft, "default")
	await tree.physics_frame
	await tree.physics_frame
	check.call(world.landing_error(MapGeometry.vector(draft.player_spawn), true) == "超出地图范围", "Validate actual draft dimensions")
	world.queue_free()
	await tree.process_frame
	GameState.reset_new_game()
	print("World: %d rooms and %d spawn points checked" % [DataManager.rooms.size(), tested])


func _check_waypost(portal: MapPortal, door: Dictionary, check: Callable) -> void:
	var waypost := portal.get_node_or_null("Waypost") as Label
	var visible: bool = door.get("show_label", false)
	check.call((waypost != null and waypost.visible) == visible, "Exit marker visibility " + door.id)
	if not visible or waypost == null:
		return
	check.call(waypost.text == door.label and waypost.size == waypost.get_combined_minimum_size(), "Fit exit name " + door.id)
	check.call(absf(waypost.get_rect().get_center().x) <= 0.5 and waypost.get_rect().end.y < 0, "Center above exit " + door.id)
	check.call(waypost.material is CanvasItemMaterial and waypost.material.light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED, "Keep exit contrast at night " + door.id)


func _check_countryside(layer: TileMapLayer, room: Dictionary, check: Callable) -> void:
	var town: Dictionary = DataManager.get_room(GameConstants.TOWN_ROOM_ID)
	check.call(layer.tile_set.resource_path == town.tileset, "Shared outdoor terrain " + room.id)
	var atlas := layer.tile_set.get_source(0) as TileSetAtlasSource
	for symbol: String in room.legend:
		var coords: Variant = room.legend[symbol]
		if coords == null:
			continue
		var tile := Vector2i(coords[0], coords[1])
		check.call(town.legend.get(symbol) == coords and atlas.has_tile(tile), "Town brush %s in %s" % [symbol, room.id])
		if not atlas.has_tile(tile):
			continue
		var data: TileData = atlas.get_tile_data(tile, 0)
		check.call(data.get_collision_polygons_count(0) == (1 if tile.y >= 4 else 0), "Terrain collision %s in %s" % [symbol, room.id])
		if tile.y == 5 and tile.x < 10:
			check.call(atlas.get_tile_animation_frames_count(tile) == 4, "Four-frame river " + room.id)


func _check_tiles(layer: TileMapLayer, room: Dictionary, key: String, check: Callable) -> void:
	var label: String = room.id + "/" + key
	var tiles: TileSet = layer.tile_set
	check.call(tiles != null and tiles.tile_size == Vector2i(32, 32) and tiles.has_source(0), "Tileset " + label)
	if tiles == null or not tiles.has_source(0):
		return
	var atlas: TileSetAtlasSource = tiles.get_source(0) as TileSetAtlasSource
	check.call(atlas != null, "Atlas source " + label)
	if atlas == null:
		return
	var rows: Array = room[key]
	var expected: int = 0
	for y in range(rows.size()):
		var row: String = rows[y]
		for x in range(row.length()):
			var coords: Variant = room.legend[row[x]]
			if coords == null:
				continue
			expected += 1
			var cell := Vector2i(x, y)
			var tile := Vector2i(coords[0], coords[1])
			check.call(atlas.has_tile(tile) and layer.get_cell_source_id(cell) == 0 and layer.get_cell_atlas_coords(cell) == tile, "Painted tile %s %s" % [label, cell])
	check.call(layer.get_used_cells().size() == expected, "Tile count " + label)


func _check_formation(enemy: FieldEnemy, marker: Dictionary, check: Callable) -> void:
	var encounter: Dictionary = DataManager.get_encounter(marker.id)
	if encounter.has("lure"):
		enemy.advance(0.1, enemy.position)
		check.call(not enemy.visible, "Never spawn rare patrol on top of player")
	var foes: Array = encounter.enemies
	var sprites: Array[Node] = enemy.find_children("*", "Sprite2D", false, false)
	check.call(sprites.size() == foes.size(), "Field shows every opponent " + marker.id)
	var start: Vector2 = enemy.position
	if marker.has("patrol"):
		enemy.advance(0.1, start + Vector2(128, 0))
		check.call(enemy.visible, "Patrol visible after clearing spawn " + marker.id)
	if enemy._members.size() == 2:
		var spacing: float = enemy._members[1].ground.x - enemy._members[0].ground.x
		check.call(spacing >= enemy.hitbox.shape.size.x * 0.88, "Readable paired patrol " + marker.id)
	var positions: Array[Vector2] = []
	for i: int in mini(foes.size(), sprites.size()):
		var sprite: Sprite2D = sprites[i]
		var foe: Dictionary = DataManager.get_enemy(foes[i])
		var path: String = foe.field_walk.sheet
		check.call(sprite.texture == DataManager.load_texture(path), "Field roster " + marker.id)
		check.call(sprite.global_position not in positions, "Separate silhouettes " + marker.id)
		positions.append(sprite.global_position)
		if not is_equal_approx(start.x, enemy.position.x):
			check.call((sprite.flip_h != foe.get("faces_left", false)) == (enemy.position.x < start.x), "Face direction of travel " + marker.id)
	check.call(enemy.hitbox.shape.size == MapGeometry.vector(marker.size), "One unchanged contact area " + marker.id)


func _check_rotation(enemy: FieldEnemy, marker: Dictionary, check: Callable) -> void:
	var original: Dictionary = GameState.to_save_dict()
	var night: Dictionary = original.duplicate(true)
	night.world_minutes = 1140
	night.patrol_picks = {marker.id: 2}
	var start: Vector2 = MapGeometry.vector(marker.pos)
	for save: Dictionary in [night, original]:
		GameState.from_save_dict(save)
		GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
		enemy.advance(0.1, start)
		check.call(not enemy.visible, "Shift change waits for player to clear spawn")
		enemy.advance(0.1, start + Vector2(128, 0))
		var pack: Array = GameState.current_encounter(marker.id).enemies
		check.call(enemy.visible and enemy._lineup == pack and enemy._members.size() == pack.size(), "Field roster changes with the clock")
		for i: int in pack.size():
			var foe: Dictionary = DataManager.get_enemy(pack[i])
			check.call(enemy._members[i].texture == DataManager.load_texture(foe.field_walk.sheet), "Matching patrol gait " + pack[i])


func _check_contact(enemy: FieldEnemy, player: Player, check: Callable) -> void:
	var fights: Array[String] = []
	var capture: Callable = func(id: String) -> void: fights.append(id)
	EventBus.battle_requested.connect(capture)
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	enemy._on_enter(player)
	check.call(fights.is_empty(), "Ignore a late overlap from the previous room after teleport")
	var start: Vector2 = player.position
	player.position = enemy.position
	enemy._on_enter(player)
	check.call(fights == [enemy.encounter_id], "Actual patrol contact starts exactly one fight")
	player.position = start
	GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
	EventBus.battle_requested.disconnect(capture)


func _check_walk(enemy: FieldEnemy, marker: Dictionary, check: Callable) -> void:
	var sprites: Array[Node] = enemy.find_children("*", "Sprite2D", false, false)
	var start: Vector2 = enemy.position
	for member: FieldGait in sprites:
		check.call(member.hframes == 16, "Travel frames " + marker.id)
		if member.hframes != 16:
			continue
		var before: int = member.frame
		enemy._physics_process(0.1)
		check.call(member.frame == before, "Menu freezes walk " + marker.id)
		var seen: Dictionary = {}
		for tick: int in 90:
			if marker.has("patrol"):
				enemy.advance(0.025, Vector2.INF)
			else:
				enemy._animate(0.025, Vector2.ZERO)
			seen[member.frame] = true
		check.call(seen.size() > 6, "Ground contact or wing cycle " + marker.id)
	if not marker.has("patrol"):
		check.call(enemy.position == start, "Guard never drifts past the trigger " + marker.id)


func _check_sheet(member: FieldGait, label: String, check: Callable) -> void:
	var pixels: Image = member.texture.get_image()
	var size: int = pixels.get_width() >> 4
	check.call(pixels.get_size() == Vector2i(16, member.vframes) * size, "Square field poses " + label)
	var rows: int = 2 if member._gait == "fly" else 4
	check.call(member.vframes == rows, "Full movement and rest strips " + label)
	for row: int in range(0, member.vframes, 2):
		var poses: Dictionary = {}
		for i: int in 32:
			var cell: Image = pixels.get_region(Rect2i(i % 16 * size, (row + (i >> 4)) * size, size, size))
			poses[hash(cell.get_data())] = true
			var rect: Rect2i = cell.get_used_rect()
			check.call(rect.has_area() and Rect2i(1, 1, size - 2, size - 2).encloses(rect), "Unclipped field pose " + label)
		check.call(poses.size() >= (32 if row == 0 else 24), "Distinct field poses %s %d row %d" % [label, poses.size(), row])
	if member._stride > 0.0:
		var step: Vector2 = Vector2.RIGHT * member._stride / 32.0
		member.advance(0.01, step)
		var first: int = member.frame
		for i: int in 32:
			member.advance(0.05, step)
			check.call(member.frame == (first + i + 1) % 32, "Stride follows distance across both strips " + label)
		member.advance(0.0, Vector2.ZERO)
		check.call(member.frame == 32 + first, "Stopped pose preserves phase " + label)
		member.advance(0.02, -step)
		check.call(member.frame == (first + 1) % 32 and member.flip_h != member._faces_left, "Turn resumes stride " + label)


func _check_resident_assets(world: WorldMap, tree: SceneTree, check: Callable) -> void:
	var start: Dictionary = DataManager.rooms[GameConstants.DEFAULT_ROOM_ID]
	var town: Dictionary = DataManager.rooms[GameConstants.TOWN_ROOM_ID]
	var door: Dictionary = start.portals.front()
	var next: Dictionary = DataManager.rooms[door.target_room]
	var indoors: WeakRef = weakref(world.wall_layer.tile_set)
	var sprites: String = DataManager.npcs[town.npcs.front().npc_id].sprite_frames
	var target: String = next.decorations.back().sprite_path
	for i: int in 90:
		if ResourceLoader.has_cached(town.tileset) and ResourceLoader.has_cached(sprites) and ResourceLoader.has_cached(target):
			break
		await tree.process_frame
	check.call(ResourceLoader.has_cached(town.tileset), "Prepare the outdoor atlas beyond the stairs")
	check.call(ResourceLoader.has_cached(sprites), "Prepare resident animations ahead of the town entrance")
	check.call(ResourceLoader.has_cached(target), "Prepare the other side of the nearest door")
	check.call(GameState.current_room_id == start.id, "Preparation cannot publish an arrival")
	world.load_room(GameConstants.TOWN_ROOM_ID)
	await tree.process_frame
	world.load_room("room_windbell_road")
	await tree.process_frame
	world.load_room("room_bell_meadow")
	await tree.process_frame
	check.call(indoors.get_ref() != null, "Keep the other terrain atlas while outdoors")
	world.load_room(start.id)
	check.call(world.wall_layer.tile_set == indoors.get_ref(), "Reuse the exact indoor terrain on return")


func _check_revisit(world: WorldMap, tree: SceneTree, check: Callable) -> void:
	world.load_room(GameConstants.TOWN_ROOM_ID)
	var jar: Interactable = world.entities_layer.get_node("Obj_pickle_jar_01")
	var ground: TileMapLayer = world.ground_layer
	var walls: TileMapLayer = world.wall_layer
	var base: Texture2D = jar.prop_sprite.texture
	var offset: Vector2 = jar.prop_sprite.offset
	var snapshot: Dictionary = GameState.to_save_dict()
	var flag: String = DataManager.interactables.pickle_jar_01.sprite_variant.flag
	GameState.set_flag(flag)
	check.call(jar.prop_sprite.texture != base, "Reflect the new jar clue")
	GameState.from_save_dict(snapshot)
	check.call(jar.prop_sprite.texture == base and jar.prop_sprite.offset == offset, "Earlier saves restore the original object image and anchor")
	GameState.set_flag(flag)
	jar.set_targeted(true)
	world.load_room("room_windbell_road")
	check.call(not jar.is_inside_tree() and not EventBus.state_changed.is_connected(jar._refresh_indicator_texture), "Dormant props cannot react to events")
	check.call(ground.visibility_layer == 0 and not walls.collision_enabled, "Dormant terrain cannot render or collide")
	await tree.physics_frame
	GameState.from_save_dict(snapshot)
	GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
	world.load_room(GameConstants.TOWN_ROOM_ID)
	var again: Interactable = world.entities_layer.get_node("Obj_pickle_jar_01")
	check.call(is_instance_valid(jar) and again == jar and ground == world.ground_layer, "Reuse town scenery on return")
	check.call(not again.is_targeted() and again.prop_sprite.texture == base, "Rebind only the current save on return")
	check.call(world.ground_layer.visibility_layer == 1 and world.wall_layer.collision_enabled, "Restore terrain and collision together")
	var draft: Dictionary = DataManager.get_room(GameConstants.TOWN_ROOM_ID)
	draft.decorations.clear()
	world.build_layout(draft, "default")
	check.call(world.decor_back_layer.get_child_count() == 0, "Do not restore town scenery into the map editor")
	world.load_room(GameConstants.TOWN_ROOM_ID)
	check.call(world.decor_back_layer.get_child_count() > 0, "Do not keep draft changes after leaving the editor")


func _check_collision_handoff(world: WorldMap, tree: SceneTree, check: Callable) -> void:
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	world.load_room("room_inn_upstairs")
	await tree.physics_frame
	await tree.physics_frame
	world.load_room("room_raine_house")
	var spawn: Vector2 = MapGeometry.vector(DataManager.rooms.room_raine_house.spawn_points.default)
	check.call(world.landing_error(spawn, true).is_empty(), "Previous walls cannot push the player on the first physics step")
	for id: String in DataManager.rooms:
		var room: Dictionary = DataManager.rooms[id]
		world.load_room(id)
		var expected: int = room.get("collision_rects", []).size()
		for prop: Dictionary in room.get("decorations", []):
			expected += int(prop.has("solid_rect"))
		check.call(world.collision_bodies.get_child_count() == expected, "No stale collision bodies on arrival " + id)
		check.call(world.portals_layer.get_child_count() == room.portals.size(), "No stale portals on arrival " + id)
		check.call(world.lights_layer.get_child_count() == room.get("lights", []).size(), "No stale light sources on arrival " + id)
		check.call(world.landing_error(world.player.position, false).is_empty(), "Ready for physics on arrival " + id)
		await tree.physics_frame
		check.call(world.player.position == MapGeometry.vector(room.spawn_points.default), "Hold the new spawn through the first step " + id)
	GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)


func _check_arrival_work(world: WorldMap, check: Callable) -> void:
	var missing: PackedStringArray = []
	var actors: Array[Node] = []
	var watch: Callable = func(child: Node) -> void:
		if child is Interactable:
			actors.append(child)
			if child.interactable_id.is_empty():
				missing.append(child.name)
	world.entities_layer.child_entered_tree.connect(watch)
	for id: String in [GameConstants.TOWN_ROOM_ID, "room_windbell_road", "room_raine_living", GameConstants.TOWN_ROOM_ID]:
		var former: Array[Node] = []
		for actor: Node in world.entities_layer.get_children():
			if actor is Interactable or actor is FieldEnemy:
				former.append(actor)
		world.load_room(id)
		var dangling: PackedStringArray = []
		for entry: Dictionary in EventBus.state_changed.get_connections():
			var listener: Object = entry.callable.get_object()
			if listener in former:
				dangling.append(listener.name)
		check.call(dangling.is_empty(), "Discard previous room listeners before publishing " + id)
		var hint: Dictionary = GameState.room_guidance()
		check.call(not hint.is_read_only(), "Guidance is a standalone result for " + id)
		if not hint.is_read_only():
			hint.text = "修改副本"
			check.call(GameState.room_guidance().text != hint.text, "Room hints cannot change the table")
	world.entities_layer.child_entered_tree.disconnect(watch)
	check.call(actors.size() > 20 and missing.is_empty(), "Prepare each object and resident before tree entry")


func _check_party(world: WorldMap, check: Callable) -> void:
	var player: Player = world.player
	var follower: Follower = world.follower
	player.reset_trail(Vector2.ZERO)
	follower.configure_character("hilda", player)
	for sprite: AnimatedSprite2D in [player.anim_sprite, follower.anim_sprite]:
		check.call(sprite.scale == Vector2.ONE and sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).get_size() == Vector2(80, 80), "Field hero height fits door and counter")
		check.call(sprite.to_global(sprite.offset + Vector2(0, 33)) == sprite.get_parent().global_position, "Feet anchored to map")
	check.call(follower.position.distance_to(player.position) >= 32.0, "Separate party silhouettes at spawn")
	var spawn: Vector2 = follower.position
	player.path_points.assign([Vector2(4, 0), Vector2.ZERO])
	player.position = Vector2(4, 0)
	follower._physics_process(1.0 / 60.0)
	check.call(follower.position == spawn, "Keep initial spacing while trail is short")
	player.path_points.assign([Vector2(60, 0), Vector2.ZERO])
	player.position = Vector2(61.5, 0)
	follower.position = Vector2(60 - follower.follow_distance, 0)
	follower._physics_process(1.0 / 60.0)
	check.call(is_equal_approx(follower.position.x, player.position.x - follower.follow_distance) and follower.anim_sprite.animation == &"walk_right", "Follow sub-sample steps without dropping to idle")
	check.call(not follower.anim_sprite.is_playing(), "Foot pose follows travel instead of elapsed time")
	for i: int in 5:
		player.position.x += 1.5
		follower._physics_process(1.0 / 60.0)
	check.call(follower.anim_sprite.frame == 3, "Nine pixels advance one sixth of the walk")
	player.is_sprinting = true
	player.position.x += 2.5
	follower._physics_process(1.0 / 60.0)
	check.call(follower.anim_sprite.animation == &"run_right" and follower.anim_sprite.frame == 3, "Changing pace keeps the supporting foot")
	for i: int in 3:
		player.position.x += 2.5
		follower._physics_process(1.0 / 60.0)
	check.call(follower.anim_sprite.frame == 5 and follower.anim_sprite.position == Vector2.ZERO, "Sprint keeps the shadow planted")
	follower._physics_process(1.0 / 60.0)
	check.call(follower.anim_sprite.position == Vector2.ZERO and follower.anim_sprite.animation == &"idle_right", "Stop grounded")
	check.call(follower.anim_sprite.is_playing(), "Breathing resumes after stopping")
	var sounds: Array[int] = []
	var collect: Callable = func() -> void: sounds.append(player.anim_sprite.frame)
	EventBus.footstep.connect(collect)
	for sprint: bool in [false, true]:
		player.is_sprinting = sprint
		for i: int in 16:
			player._step((72.0 if sprint else 54.0) / 16)
			check.call(player.anim_sprite.frame == (i + 1) % 16, "Full stride without skipped frames")
		player._step(0)
		check.call(player.anim_sprite.frame == 0 and player.anim_sprite.is_playing(), "Grounded stop")
	EventBus.footstep.disconnect(collect)
	check.call(sounds == [4, 12, 4, 12], "One footfall per contact and none on stop")
	var actor := AnimatedSprite2D.new()
	actor.sprite_frames = player.anim_sprite.sprite_frames
	world._step_actor(0.5, actor, Vector2.ZERO, Vector2.UP * 27)
	check.call(actor.animation == &"walk_up" and actor.frame == 4 and not actor.is_playing(), "Staging follows vertical travel")
	world._step_actor(1.0, actor, Vector2.ZERO, Vector2.UP * 27)
	check.call(actor.animation == &"idle_up" and actor.is_playing(), "Staging closes the step")
	actor.free()
