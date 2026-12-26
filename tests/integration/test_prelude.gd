extends "res://tests/integration/main_scene_suite.gd"

const Beat = GameConstants.Memory


func run(root: Node, check: Callable, saves: SaveSystem) -> void:
	GameState.reset_new_game()
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	root.add_child(_main)
	await root.get_tree().process_frame
	await root.get_tree().process_frame
	var memory: Prelude = _main.prelude
	var minute: int = GameState.day_minute()
	for key: String in Beat.keys():
		check.call(DataManager.journey.prelude.has(key.to_lower()), "Playable memory " + key)
	for i: int in 3:
		_press("interact")
	memory._walk(Vector2.UP, 1.7)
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
	_press("interact")
	check.call(memory.beat == Beat.LAMP and memory.father == Prelude.HOME, "Light the window")
	for i: int in 8:
		_press("interact")
	check.call(memory.beat == Beat.STARS, "Six lights precede lettering")
	memory._process(1.8)
	for i: int in 4:
		_press("interact")
	check.call(not memory.visible and _main.dialogue_box.is_dialogue_active() and "咚" in _main.dialogue_box.text_label.text, "Cut to knocking")
	check.call(minute == GameState.day_minute() and saves.read_slot(0).status == GameConstants.SlotStatus.EMPTY, "No time or save during memory")
	_main.queue_free()
	await root.get_tree().process_frame
	GameState.reset_new_game()
