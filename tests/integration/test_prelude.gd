extends "res://tests/integration/main_scene_suite.gd"

const Beat = GameConstants.Memory


func run(root: Node, check: Callable, saves: SaveSystem) -> void:
	await _start_memory(root, saves)
	var memory: Prelude = _main.prelude
	var player: AnimatedSprite2D = _main.world_map.player.anim_sprite
	for sprite: Sprite2D in [memory._art._boy, memory._art._dad]:
		check.call(sprite.get_viewport_rect().size == player.get_viewport_rect().size, "Prelude uses the same pixel grid as the town")
		check.call(sprite.material == player.material and sprite.texture_filter == player.texture_filter, "Prelude uses the town sprite filter")
		check.call(sprite.scale == player.scale and sprite.offset == player.offset, "Prelude shares the town scale and anchor")
	check.call(memory.child.x - memory.father.x >= 30, "Bridge entrance keeps the two silhouettes apart")
	var minute: int = GameState.day_minute()
	check.call(_main.sound.music.current_id == "memory" and _main.sound.ambience.current_id == "river", "Old bridge has its own music and river")
	for key: String in Beat.keys():
		check.call(DataManager.journey.prelude.has(key.to_lower()), "Playable memory " + key)
	for i: int in 3:
		_press("interact")
	memory._walk(Vector2.UP, 0.0625)
	check.call(memory._art._boy.frame_coords.x == 6 and memory._art._dad.frame_coords.x == 6, "Six pixels advance both walkers")
	memory._walk(Vector2.UP, 0.0625)
	memory._walk(Vector2.UP, 0.0625)
	check.call(memory._art._boy.frame_coords.x == 10 and memory._art._dad.frame_coords.x == 0, "Father stops while the child keeps walking")
	memory._walk(Vector2.UP, 1.5125)
	check.call(memory.beat == Beat.LEAD and memory.child.y > Prelude.EDGE.y, "Still crossing after the first span")
	memory._walk(Vector2.UP, 1.35)
	check.call(memory.beat == Beat.WAIT and memory.father == Prelude.EDGE, "Father stops at the map edge")
	memory._walk(Vector2.DOWN, 0.12)
	check.call(memory.beat == Beat.BOOT, "First look")
	memory._walk(Vector2.ZERO, 0.12)
	memory._walk(Vector2.DOWN, 0.42)
	check.call(memory.beat == Beat.SOCK, "Second look")
	for i: int in 3:
		_press("interact")
	check.call(memory.beat == Beat.WRONG, "Wrong home keeps chart")
	_press("cancel")
	check.call(memory.beat == Beat.LOOK and not memory.skipping, "Look at windmills")
	for action: String in ["interact", "move_right", "interact", "move_up", "move_right"]:
		_press(action)
	check.call(memory.beat == Beat.CHASE, "Trace both legs")
	memory._walk(Vector2.UP, 0.6)
	memory._walk(Vector2.RIGHT, 1.8)
	check.call(memory._art._boy.frame_coords.x >= 20 and memory._art._dad.frame_coords.x >= 20, "Orchard chase uses running poses")
	check.call(memory.father.x > memory.child.x + 30, "Father leads through the orchard without hiding the child")
	_press("interact")
	check.call(memory.beat == Beat.CHASE and memory.father != Prelude.HOME, "Orchard separates mill and house")
	memory._walk(Vector2.RIGHT, 1.8)
	_press("interact")
	check.call(memory.beat == Beat.LAMP and memory.father == Prelude.HOME, "Light the window")
	for i: int in range(Beat.LAMP, Beat.STOVE):
		_press("interact")
	check.call(memory.beat == Beat.STOVE and _main.sound.music.current_id == "lamplight" and _main.sound.ambience.current_id == "crickets", "Leave the river for town at night")
	for i: int in range(Beat.STOVE, Beat.STARS):
		_press("interact")
	check.call(memory.beat == Beat.STARS, "Six lights precede lettering")
	check.call(_main.sound.music.current_id == "overture" and _main.sound.ambience.current_id.is_empty(), "Night falls silent before the stars")
	memory._process(Starfall.IMPACT - 0.03)
	_press("interact")
	check.call(not memory._tiles_fell and memory.beat == Beat.STARS and not memory._caption.body.visible, "The streaks cannot be dismissed early")
	memory._process(0.06)
	check.call(memory._tiles_fell and memory.elapsed < Starfall.WRITING and not memory._caption.body.visible, "Tiles fall before the words light up")
	_press("cancel")
	var held: float = memory.elapsed
	memory._process(3.7)
	_press("cancel")
	check.call(memory.elapsed == held and not memory._caption.body.visible, "Skip confirmation holds the scene")
	memory._process(Starfall.READY - held + 0.01)
	check.call(memory._caption.body.visible, "Narration resumes after the complete inscription")
	for i: int in range(Beat.STARS, Beat.TEAR + 1):
		_press("interact")
	check.call(not memory.visible and _main.dialogue_box.is_dialogue_active() and "咔哒" in _main.dialogue_box.text_label.text and not _main.world_map.follower.visible, "The town mailbox wakes Raine alone")
	check.call(_main.sound.music.current_id == "town" and _main.sound.ambience.current_id.is_empty(), "Waking up restores attic audio")
	check.call(minute == GameState.day_minute() and saves.read_slot(0).status == GameConstants.SlotStatus.EMPTY, "No time or save during memory")
	_main.queue_free()
	await root.get_tree().process_frame
	await _start_memory(root, saves)
	_press("cancel")
	check.call(_main.sound.music.current_id == "memory", "Skip prompt keeps bridge music")
	_press("interact")
	check.call(_main.sound.music.current_id == "town" and _main.sound.ambience.current_id.is_empty(), "Skipping restores attic audio")
	var box: DialogueBox = _main.dialogue_box
	check.call(box.is_dialogue_active() and "序章" in box._meta.title and box.stage_badge.text.is_empty(), "A chapter heading replaces the generic event tag")
	_press("interact")
	check.call(box.continue_label.text.contains("Z") and box.continue_label.text.contains("点击"), "A player who skipped still learns how to read the first page")
	_main.queue_free()
	await root.get_tree().process_frame
	await _start_memory(root, saves)
	_follow_directions(check)
	_main.queue_free()
	await root.get_tree().process_frame
	await _start_memory(root, saves)
	_mouse_route(check)
	_main.queue_free()
	await root.get_tree().process_frame
	GameState.reset_new_game()
	var record: Dictionary = GameState.capture_save(Vector2(288, 256), GameConstants.DIRECTION_DOWN)
	record.flags[GameConstants.INTRO_DONE_FLAG] = true
	check.call(saves.write_slot(1, record) == OK, "Prepare a returning traveler")
	var original: Array[Dictionary] = saves.slots()
	await _start_memory(root, saves, true)
	_mouse_route(check, true)
	check.call(saves.slots() == original and not GameState.has_flag(GameConstants.INTRO_DONE_FLAG), "Replaying the full memory neither loads nor overwrites a record")
	_main.queue_free()
	await root.get_tree().process_frame
	GameState.reset_new_game()


func _start_memory(root: Node, saves: SaveSystem, replay: bool = false) -> void:
	GameState.reset_new_game()
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	root.add_child(_main)
	await root.get_tree().process_frame
	await root.get_tree().process_frame
	if replay:
		_key(KEY_DOWN)
		_key(KEY_DOWN)
		_key(KEY_ENTER)
		for cut: String in WindChronicle.CUTS:
			_key(KEY_ENTER)
		return
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_CANCEL)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = at
		event.pressed = down
		_main.get_viewport().push_input(event, true)


func _follow_directions(check: Callable) -> void:
	var scene: Prelude = _main.prelude
	for i: int in 3:
		_press(GameConstants.ACTION_INTERACT)
	scene._walk(Vector2.UP, 3.36)
	check.call(scene.beat == Beat.WAIT and scene.child.distance_to(scene.father) > 36, "Continued walking passes the father")
	_press(GameConstants.ACTION_INTERACT)
	for i: int in 80:
		scene._process(0.016)
	check.call(scene.child.distance_to(scene.father) < 36, "Confirm from afar leads the child back to the father")
	check.call("Z" in scene._caption.body.text, "The first look keeps the talk command visible")
	_click(Vector2(500, 430))
	check.call(scene.beat == Beat.PAPER, "Touching the father up close opens the oilpaper dialogue")
	for action: String in ["interact", "move_right", "interact", "move_up", "move_right"]:
		_press(action)
	check.call(scene.beat == Beat.CHASE and scene.child.y > 222, "The tracing lesson returns to the bridge deck")
	for i: int in 340:
		scene._walk(Vector2.RIGHT, 0.016)
	check.call(scene.father == Prelude.HOME and scene.child.distance_to(Prelude.HOME) < 46, "The displayed right arrow reaches home without catching on the bridge")
	_press(GameConstants.ACTION_INTERACT)
	check.call(scene.beat == Beat.LAMP, "One confirmation at the window continues")
	scene.child = Prelude.HOME + Vector2(64, 0)
	scene._go(Beat.CHASE)
	check.call("←" in scene._caption.body.text, "Returning from a survey beyond the house reverses the hint")
	scene._walk(Vector2.LEFT, 0.32)
	check.call("Z" in scene._caption.body.text, "Approach from the far side also lights the window")


func _mouse_route(check: Callable, replay: bool = false) -> void:
	var scene: Prelude = _main.prelude
	var next := Vector2(540, 850)
	var caption: MemoryCaption = scene._caption
	_check_portrait(caption, "father", true, check)
	_click(MemoryCaption.LOCATION.get_center())
	check.call(scene.beat == Beat.BOOTS, "Location ribbon does not advance the story")
	_click(MemoryCaption.ACTION.get_center())
	check.call(scene.skipping and not caption.bust.visible and not caption.body.visible, "Skip replaces the active postcard")
	_click(MemoryCaption.RESUME.get_center())
	check.call(not scene.skipping and scene.beat == Beat.BOOTS, "Resume restores the same beat")
	_check_portrait(caption, "father", true, check)
	_click(next, MOUSE_BUTTON_RIGHT)
	_click(Vector2(400, 410))
	check.call(scene.skipping and scene.visible, "Skip requires explicit confirmation")
	_click(next, MOUSE_BUTTON_RIGHT)
	_click(next)
	_check_portrait(caption, "young_raine", false, check)
	_click(next)
	_click(next)
	check.call(not caption.bust.visible and not caption.speaker.visible and caption.body.visible, "Navigation gives the map more space")
	check.call(scene.beat == Beat.LEAD, "Pick up pencil by mouse")
	_click(Vector2(535, 355))
	for i: int in 210:
		scene._process(0.016)
	check.call(scene.beat == Beat.WAIT, "Click to cross the bridge")
	_click(Vector2(540, 470))
	for i: int in 40:
		scene._process(0.016)
	_click(next)
	_click(next)
	_click(MemoryCaption.ACTION.get_center())
	check.call(scene.beat == Beat.LOOK and not scene.skipping, "Chart action folds the paper")
	_click(next)
	_click(Vector2(240, 260))
	check.call(scene.beat == Beat.WRONG, "Choose wrong house")
	_click(Vector2(540, 260))
	check.call(scene.beat == Beat.WRONG, "Blank chart cannot submit")
	_click(Vector2(840, 260))
	_click(Vector2(540, 260))
	_click(Vector2(840, 260))
	check.call(scene.beat == Beat.CHASE, "Trace to mill and home by mouse")
	_click(Vector2(884, 260))
	for i: int in 300:
		scene._process(0.016)
	_click(next)
	check.call(scene.beat == Beat.LAMP, "Mouse follows father to the window")
	_check_portrait(caption, "father", true, check)
	for i: int in range(Beat.LAMP, Beat.STARS):
		_click(next)
	scene._process(Starfall.READY + 0.05)
	for i: int in range(Beat.STARS, Beat.TEAR + 1):
		_click(next)
	if replay:
		check.call(not scene.visible and _main.title_screen.visible and not _main.dialogue_box.is_dialogue_active(), "Replay ends on title without the morning story")
	else:
		check.call(not scene.visible and _main.dialogue_box.is_dialogue_active(), "Mouse finishes prelude")


func _check_portrait(caption: MemoryCaption, key: String, on_right: bool, check: Callable) -> void:
	var bust: TextureRect = caption.bust
	check.call(bust.visible and bust.texture.resource_path == "res://assets/sprites/portraits/%s.png" % key, "Speaker artwork " + key)
	check.call(caption.speaker.visible and (bust.position.x > 540) == on_right, "Speaker side " + key)
	check.call(caption.body.visible and not caption.body.get_rect().intersects(bust.get_rect()), "Text clears the portrait " + key)
