extends "res://tests/integration/main_scene_suite.gd"

var _check: Callable
var _tree: SceneTree
var _book: BookReaderUI


func run(parent: Node, check: Callable, saves: SaveSystem) -> void:
	_check = check
	_tree = parent.get_tree()
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_current_room(GameConstants.TOWN_ROOM_ID)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	parent.add_child(_main)
	_book = _main.book_reader_ui
	await _tree.process_frame
	await _tree.process_frame
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_book._active_tab == GameConstants.QUEST_TAB and _book._selected_task == "main", "Open tasks from index")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	await _tree.process_frame
	_check.call("乔" in GameState.tracked_goal() and "35 G" in _book.detail_body.text and "追踪中" in _book.detail_meta.text, "Keyboard tracking and rewards")
	_check.call(_book.tasks_btn.get_global_rect().end.x <= 1080 and _book._tabs.get_global_rect().position.x >= 0, "Eight tabs fit")
	_check.call(_book._selected_task == "letter" and "乔" in _main.hud.room_sub_label.text, "Keep focus and update HUD")
	_book.action_btn.pressed.emit()
	_check.call(GameState.tracked_goal().is_empty(), "Mouse untrack")
	_book.action_btn.pressed.emit()
	GameState.set_flag("flag_joe_letter_01_started")
	_check.call("巴顿" in GameState.tracked_goal(), "Objective advances without repinning")
	GameState.set_flag("flag_joe_letter_01_done")
	_check.call(not _book.action_btn.visible and "已完成" in _book.detail_meta.text and GameState.tracked_goal().is_empty(), "Completion clears tracker")
	_press(GameConstants.ACTION_CANCEL)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.can_player_move(), "Leave tasks via index")
	_main.queue_free()
	await _tree.process_frame
	_test_progress(saves)
	GameState.reset_new_game()


func _test_progress(saves: SaveSystem) -> void:
	GameState.reset_new_game()
	_check.call(GameState.quest_log().keys() == ["main"] and not GameState.track_quest("main"), "No future errands or remote pin")
	GameState.set_ui_mode(GameConstants.UIMode.JOURNAL)
	_check.call(not GameState.track_quest("letter") and not GameState.track_quest("unknown"), "Reject hidden and unknown tasks")
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	var initial: Dictionary = GameState.journey_progress()
	_check.call(GameState.track_quest("kerchief"), "Pin side quest")
	GameState.apply_actions_batch([{"type": "add_item", "id": "roland_kerchief", "qty": 1}])
	_check.call("罗兰回镇" in GameState.tracked_goal(), "Wait for handoff")
	var save: Dictionary = GameState.to_save_dict()
	_check.call(saves.write_slot(1, save) == OK, "Write pin")
	GameState.reset_new_game()
	GameState.from_save_dict(saves.read_slot(1).data)
	_check.call("罗兰回镇" in GameState.tracked_goal() and GameState.journey_progress() == initial, "Restore pin without advancing main quest")
	save.erase("tracked_quest")
	GameState.from_save_dict(save)
	_check.call(GameState.tracked_goal().is_empty() and GameState.quest_log().kerchief.progress == "1 / 3 步", "Legacy task derivation")
	save.tracked_quest = "missing"
	GameState.from_save_dict(save)
	_check.call(GameState.to_save_dict().tracked_quest.is_empty(), "Discard stale pins")
	save.flags = {"flag_returned_roland_kerchief": true, "flag_meadow_nest": true, "flag_prologue_completed": true}
	save.inventory = {}
	GameState.from_save_dict(save)
	var tasks: Dictionary = GameState.quest_log()
	_check.call(tasks.main.done and tasks.kerchief.done and tasks.seventh_bell.progress == "1 / 8 步", "Consumed item, old clear and out-of-order victory")
	_check.call(tasks.seventh_bell.goal.contains("角羊"), "First unmet step wins")
	tasks.kerchief.reward = "changed"
	_check.call(GameState.quest_log().kerchief.reward != "changed", "Task snapshots isolated")
