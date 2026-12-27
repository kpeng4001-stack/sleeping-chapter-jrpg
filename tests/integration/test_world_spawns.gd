extends RefCounted


func run(parent: Node, check: Callable) -> void:
	check.call(MapGeometry.vector([12.5, -4]) == Vector2(12.5, -4), "Fractional room coordinates")
	check.call(MapGeometry.vector(null) == Vector2.ZERO, "Missing room offset")
	check.call(MapGeometry.vector([1], Vector2.INF) == Vector2.INF, "Incomplete room coordinates")
	GameState.reset_new_game()
	GameState.set_ui_mode(GameConstants.UIMode.SAVE_MENU)
	var tree: SceneTree = parent.get_tree()
	var world: WorldMap = preload("res://scenes/world/world_map.tscn").instantiate() as WorldMap
	parent.add_child(world)
	var tested: int = 0
	for room_id: String in DataManager.rooms:
		var room: Dictionary = DataManager.get_room(room_id)
		world.load_room(room_id)
		await tree.physics_frame
		await tree.physics_frame
		check.call(GameState.current_room_id == room_id, "Room loaded: " + room_id)
		check.call(world.portals_layer.get_child_count() == room.portals.size(), "Portal count: " + room_id)
		if room.get("backdrop_path", "") == "":
			_check_tiles(world.ground_layer, room, "ground_grid", check)
			_check_tiles(world.wall_layer, room, "wall_grid", check)
			_check_tiles(world.overhead_layer, room, "overhead_grid", check)
		for marker: Dictionary in room.get("encounters", []):
			var enemy: FieldEnemy = world.entities_layer.get_node_or_null("Enemy_" + marker.id)
			if enemy != null:
				_check_formation(enemy, marker, check)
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
				if entity is FieldEnemy:
					check.call(not entity.overlaps_body(world.player), "Spawn overlaps enemy: " + label)
			tested += 1
	world.queue_free()
	await tree.process_frame
	GameState.reset_new_game()
	print("World: %d rooms and %d spawn points checked" % [DataManager.rooms.size(), tested])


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
	var foes: Array = DataManager.get_encounter(marker.id).enemies
	var sprites: Array[Node] = enemy.find_children("*", "Sprite2D", false, false)
	check.call(sprites.size() == foes.size(), "Field shows every opponent " + marker.id)
	var start: Vector2 = enemy.position
	if marker.has("patrol"):
		enemy.advance(0.1, start + Vector2(128, 0))
	var positions: Array[Vector2] = []
	for i: int in mini(foes.size(), sprites.size()):
		var sprite: Sprite2D = sprites[i]
		var foe: Dictionary = DataManager.get_enemy(foes[i])
		check.call(sprite.texture == DataManager.load_texture(foe.sprite_path), "Field roster " + marker.id)
		check.call(sprite.global_position not in positions, "Separate silhouettes " + marker.id)
		positions.append(sprite.global_position)
		if not is_equal_approx(start.x, enemy.position.x):
			check.call((sprite.flip_h != foe.get("faces_left", false)) == (enemy.position.x < start.x), "Face direction of travel " + marker.id)
	check.call(enemy.hitbox.shape.size == MapGeometry.vector(marker.size), "One unchanged contact area " + marker.id)
