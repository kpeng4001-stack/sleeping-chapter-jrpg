extends Node


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].begins_with("user://tests_"):
		get_tree().quit(1)
		return
	var main: Node = preload("res://scenes/main.tscn").instantiate()
	main.save_system = SaveSystem.new(args[0])
	main.audio_path = args[0].path_join("audio.cfg")
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var menu: SaveMenu = main.save_menu
	var ok: bool = main.title_screen.visible and not menu.visible
	var event: InputEventAction = InputEventAction.new()
	event.action = GameConstants.ACTION_INTERACT
	event.pressed = true
	get_viewport().push_input(event, true)
	ok = ok and menu.visible and menu.startup and menu.loading and menu.selected == 1
	get_viewport().push_input(event, true)
	for i: int in range(7):
		await get_tree().physics_frame
	var world: WorldMap = main.world_map
	ok = ok and GameState.can_player_move() and not menu.visible and not main.title_screen.visible and not main.dialogue_box.is_dialogue_active()
	ok = ok and GameState.current_room_id == "room_windbell_road" and GameState.gold == 123
	ok = ok and world.player.position.is_equal_approx(Vector2(345.25, 301.5))
	ok = ok and world.player.facing_vector == Vector2.LEFT and world.player.facing_dir == GameConstants.DIRECTION_LEFT
	ok = ok and world.follower.leader == world.player and world.player.path_points.size() == 1
	ok = ok and GameState.party_exp == 28 and GameState.vitals.raine.sp == 33
	ok = ok and GameState.known_weaknesses.wheat_slime == ["wind"]
	ok = ok and not world.entities_layer.has_node("Enemy_windbell_slimes")
	ok = ok and GameState.get_item_count("roast_skewer") == 2 and GameState.played_seconds >= 3750
	ok = ok and GameState.unlocked_books == ["book_greenfield_guide"] and GameState.get_region_progress("greenfield") == 39
	ok = ok and GameState.inspect_counts == {"pickle_jar_01": 2, "road_stone_pillar": 1}
	ok = ok and GameState.path_action_used == {"pickle_jar_01::inspect": true}
	if ok:
		print("CROSS-PROCESS LOAD PASSED")
	main.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if ok else 1)
