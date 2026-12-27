extends RefCounted


func run(parent: Node, check: Callable) -> void:
	check.call(MapGeometry.vector([12.5, -4]) == Vector2(12.5, -4), "Fractional room coordinates")
	check.call(MapGeometry.vector(null) == Vector2.ZERO, "Missing room offset")
	check.call(MapGeometry.vector([1], Vector2.INF) == Vector2.INF, "Incomplete room coordinates")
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
				if room.region == "greenfield":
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
	var positions: Array[Vector2] = []
	for i: int in mini(foes.size(), sprites.size()):
		var sprite: Sprite2D = sprites[i]
		var foe: Dictionary = DataManager.get_enemy(foes[i])
		var path: String = foe.get("field_walk", {}).get("sheet", foe.sprite_path)
		check.call(sprite.texture == DataManager.load_texture(path), "Field roster " + marker.id)
		check.call(sprite.global_position not in positions, "Separate silhouettes " + marker.id)
		positions.append(sprite.global_position)
		if not is_equal_approx(start.x, enemy.position.x):
			check.call((sprite.flip_h != foe.get("faces_left", false)) == (enemy.position.x < start.x), "Face direction of travel " + marker.id)
	check.call(enemy.hitbox.shape.size == MapGeometry.vector(marker.size), "One unchanged contact area " + marker.id)


func _check_walk(enemy: FieldEnemy, marker: Dictionary, check: Callable) -> void:
	var sprites: Array[Node] = enemy.find_children("*", "Sprite2D", false, false)
	var start: Vector2 = enemy.position
	for member: FieldGait in sprites:
		check.call(member.hframes == 16, "Travel frames " + marker.id)
		if member.hframes != 16:
			continue
		_check_sheet(member, marker.id, check)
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
	for row: int in member.vframes:
		var poses: Dictionary = {}
		for i: int in 16:
			var cell: Image = pixels.get_region(Rect2i(i * size, row * size, size, size))
			poses[hash(cell.get_data())] = true
			var rect: Rect2i = cell.get_used_rect()
			check.call(rect.has_area() and Rect2i(1, 1, size - 2, size - 2).encloses(rect), "Unclipped field pose " + label)
		check.call(poses.size() >= 8, "Distinct field poses " + label)
	if member._stride > 0.0:
		var step: Vector2 = Vector2.RIGHT * member._stride / 16.0
		member.advance(0.01, step)
		var first: int = member.frame
		for i: int in 4:
			member.advance(0.05, step)
		check.call(member.frame == (first + 4) % 16, "Stride follows distance " + label)
		member.advance(0.01, Vector2.ZERO)
		check.call(member.frame_coords.y == member.vframes - 1, "Stopped pose " + label)
