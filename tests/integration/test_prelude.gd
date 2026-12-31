extends "res://tests/integration/main_scene_suite.gd"

const Beat = GameConstants.Memory


func run(root: Node, check: Callable, saves: SaveSystem) -> void:
	await _start_memory(root, saves)
	var memory: Prelude = _main.prelude
	var player: AnimatedSprite2D = _main.world_map.player.anim_sprite
	for sprite: Sprite2D in [memory._art._boy, memory._art._dad, memory._art._adult]:
		check.call(sprite.get_viewport_rect().size == player.get_viewport_rect().size, "Prelude uses the same pixel grid as the town")
		check.call(sprite.material == player.material and sprite.texture_filter == player.texture_filter, "Prelude uses the town sprite filter")
		check.call(sprite.scale == player.scale and sprite.offset == player.offset, "Prelude shares the town scale and anchor")
	var minute: int = GameState.day_minute()
	check.call(_main.sound.music.current_id == "memory" and _main.sound.ambience.current_id == "river", "Yellow window dream opens with bridge music and river")
	for key: String in Beat.keys():
		check.call(DataManager.journey.prelude.has(key.to_lower()), "Dream beat " + key)
	check.call(memory.beat == Beat.MIST and not memory._caption.body.visible, "Minimal dark opening draws its poetic line directly")
	_press("interact")
	check.call(memory.beat == Beat.WIND, "Second poetic line")
	_press("interact")
	check.call(memory.beat == Beat.CHART and memory._caption.body.visible, "Oilpaper dream frame")
	_press("interact")
	check.call(memory.beat == Beat.AWAY, "Father asks the bridge question")
	_check_portrait(memory._caption, "father", true, check)
	_press("interact")
	check.call(memory.beat == Beat.PROMISE, "Young Raine promises to wait at the bridge")
	_check_portrait(memory._caption, "young_raine", false, check)
	_press("interact")
	check.call(memory.beat == Beat.WINDOW and not memory._caption.bust.visible, "Single interaction asks to light the yellow window")
	_click(Vector2(180, 420))
	check.call(memory.beat == Beat.WINDOW, "Clicking empty space does not light the window")
	_press("interact")
	check.call(memory.beat == Beat.LIT, "Confirming lights the attic window")
	_check_portrait(memory._caption, "young_raine", false, check)
	_press("interact")
	check.call(memory.beat == Beat.FLASH, "Teal-white flash shatters the dream")
	check.call(_main.sound.music.current_id == "overture" and _main.sound.ambience.current_id.is_empty(), "Wind chimes stop before the flash")
	memory._process(Starfall.IMPACT - 0.03)
	_press("interact")
	check.call(not memory._tiles_fell and memory.beat == Beat.FLASH and not memory._caption.body.visible, "The flash cannot be dismissed early")
	memory._process(0.06)
	check.call(memory._tiles_fell and memory.elapsed < Starfall.READY and not memory._caption.body.visible, "Northeast tiles crash before the caption settles")
	_press("cancel")
	var held: float = memory.elapsed
	memory._process(3.7)
	_press("cancel")
	check.call(is_equal_approx(memory.elapsed, held) and not memory._caption.body.visible, "Skip confirmation holds the flash")
	memory._process(Starfall.READY - held + 0.01)
	check.call(memory._caption.body.visible, "Flash caption appears after the crash")
	_press("interact")
	check.call(not memory.visible and _main.dialogue_box.is_dialogue_active() and not _main.world_map.follower.visible, "Dream ends directly in playable attic alone")
	check.call(_main.sound.music.current_id == "town" and _main.sound.ambience.current_id.is_empty(), "Waking up restores attic audio")
	check.call(minute == GameState.day_minute() and saves.read_slot(0).status == GameConstants.SlotStatus.EMPTY, "No time or save during dream")
	_test_exhibits(check)
	_main.queue_free()
	await root.get_tree().process_frame
	await _start_memory(root, saves)
	_press("cancel")
	check.call(_main.sound.music.current_id == "memory", "Skip prompt keeps dream music")
	_press("interact")
	check.call(_main.sound.music.current_id == "town" and _main.sound.ambience.current_id.is_empty(), "Skipping restores attic audio")
	var box: DialogueBox = _main.dialogue_box
	check.call(box.is_dialogue_active() and "序章" in box._meta.title and box.stage_badge.text.is_empty(), "A chapter heading replaces the generic event tag")
	_press("interact")
	check.call(box.continue_label.text.contains("Z") and box.continue_label.text.contains("点击"), "A player who skipped still learns how to read the first page")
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
	check.call(saves.slots() == original and not GameState.has_flag(GameConstants.INTRO_DONE_FLAG), "Replaying the dream neither loads nor overwrites a record")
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
		return
	_press(GameConstants.ACTION_INTERACT)


func _click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = at
		event.pressed = down
		_main.get_viewport().push_input(event, true)


func _mouse_route(check: Callable, replay: bool = false) -> void:
	var scene: Prelude = _main.prelude
	var next := Vector2(540, 850)
	var caption: MemoryCaption = scene._caption
	check.call(scene.beat == Beat.MIST, "Mouse route begins on mist")
	_click(MemoryCaption.ACTION.get_center())
	check.call(scene.skipping and not caption.bust.visible and not caption.body.visible, "Skip replaces the active frame")
	_click(MemoryCaption.RESUME.get_center())
	check.call(not scene.skipping and scene.beat == Beat.MIST, "Resume restores the same beat")
	_click(next, MOUSE_BUTTON_RIGHT)
	_click(Vector2(400, 410))
	check.call(scene.skipping and scene.visible, "Skip requires explicit confirmation")
	_click(next, MOUSE_BUTTON_RIGHT)
	_click(next)
	check.call(scene.beat == Beat.WIND, "Click advances to second dark line")
	_click(next)
	check.call(scene.beat == Beat.CHART, "Click advances to oilpaper chart")
	_click(MemoryCaption.LOCATION.get_center())
	check.call(scene.beat == Beat.CHART, "Location ribbon does not advance the story")
	_click(next)
	_check_portrait(caption, "father", true, check)
	_click(next)
	_check_portrait(caption, "young_raine", false, check)
	_click(next)
	check.call(scene.beat == Beat.WINDOW, "Reach yellow window interaction by mouse")
	_click(MemoryArt.WINDOW_HIT.get_center())
	check.call(scene.beat == Beat.LIT, "Clicking the second-floor window lights it")
	_check_portrait(caption, "young_raine", false, check)
	_click(next)
	check.call(scene.beat == Beat.FLASH, "Advance to dawn flash")
	scene._process(Starfall.READY + 0.05)
	_click(next)
	if replay:
		check.call(not scene.visible and _main.title_screen.visible and not _main.dialogue_box.is_dialogue_active(), "Replay ends on title without the morning story")
	else:
		check.call(not scene.visible and _main.dialogue_box.is_dialogue_active(), "Mouse finishes dream")


func _check_portrait(caption: MemoryCaption, key: String, on_right: bool, check: Callable) -> void:
	var bust: TextureRect = caption.bust
	check.call(bust.visible and bust.texture.resource_path == "res://assets/sprites/portraits/%s.png" % key, "Speaker artwork " + key)
	check.call(caption.speaker.visible and (bust.position.x > 540) == on_right, "Speaker side " + key)
	check.call(caption.body.visible and not caption.body.get_rect().intersects(bust.get_rect()), "Text clears the portrait " + key)


func _test_exhibits(check: Callable) -> void:
	var panels: Dictionary = DataManager.journey.exhibits.duplicate(true)
	check.call(DataManager._valid_exhibits(panels), "All exhibit notes are available")
	panels.pins.pop_back()
	check.call(not DataManager._valid_exhibits(panels), "Reject missing map notes before displaying the atlas")
	var box: DialogueBox = _main.dialogue_box
	for i: int in 16:
		if not box.is_dialogue_active():
			break
		_press("interact")
	for mode: String in ["chronicle", "window", "world_map", "compass"]:
		var exhibit: AtticExhibit = box.exhibit
		box.start_dialogue({"lines": [{"text": "翻开。", "exhibit": mode}, {"text": "收好。"}]})
		check.call(exhibit.visible and box._line_index == 0, "Open exhibit " + mode)
		check.call(exhibit.is_processing() == (mode in ["window", "compass"]), "Only animated exhibits redraw each frame")
		if mode == "chronicle":
			_click(AtticExhibit.BTN_MAIN.get_center())
			check.call(exhibit.page == 1, "The central button advances the book")
			_click(AtticExhibit.BTN_PREV.get_center())
			check.call(exhibit.page == 0, "Previous returns to the opening plate")
		if mode == "compass":
			_press("move_right")
			check.call(exhibit.rotated and not exhibit.flipped, "Rotate before reading the engraving")
			_press("interact")
			check.call(exhibit.flipped and not exhibit.is_processing(), "Turn over the cover and stop redrawing the needle")
		_click(AtticExhibit.BTN_CLOSE.get_center())
		check.call(not exhibit.visible and box._line_index == 1, "One click closes the exhibit without skipping the reply " + mode)
		if mode == "window":
			check.call(exhibit.traced, "Closing the window preserves the tracing")
		for i: int in 8:
			if not box.is_dialogue_active():
				break
			_press("interact")
