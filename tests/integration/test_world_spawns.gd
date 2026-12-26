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
