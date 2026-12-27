extends "res://tests/integration/main_scene_suite.gd"


func run(parent: Node, check: Callable, directory: String) -> void:
	var catalog: Dictionary = DataManager.tutorials
	var chapter_set: Dictionary = {}
	var pages: int = 0
	for id: String in catalog:
		var entry: Dictionary = catalog[id]
		check.call(LessonBook.valid(id, entry) and entry.is_read_only(), "Validated lesson " + id)
		chapter_set[entry.chapter] = true
		for leaf: Dictionary in entry.pages:
			check.call(ResourceLoader.exists(leaf.image), "Shipped illustration " + leaf.image)
			pages += 1
	check.call(chapter_set.size() == LessonBook.CHAPTERS.size() and pages > catalog.size(), "Every chapter has illustrated material and steps")
	check.call(not LessonBook.valid("a", null) and not LessonBook.valid("b", {"id": "b", "pages": []}), "Reject broken entries individually")
	GameState.reset_new_game()
	check.call(GameState.lesson_index().entries.is_empty(), "No overlay during prologue")
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	var first: Dictionary = GameState.lesson_index()
	check.call("walk" in first.entries and "break" not in first.entries and "personal" not in first.entries, "Free movement without late mechanics")
	GameState.set_ui_mode(GameConstants.UIMode.DIALOGUE)
	check.call(GameState.next_lesson_notice().is_empty(), "Defer while speaking")
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	check.call(GameState.next_lesson_notice() == "walk" and GameState.next_lesson_notice().is_empty(), "Batch and dismiss the first reminder")
	check.call(GameState.lesson_index().read.is_empty(), "Dismissing notices leaves entries unread")
	GameState.set_ui_mode(GameConstants.UIMode.JOURNAL)
	check.call(not GameState.read_lesson("break", 0) and not GameState.read_lesson("walk", -1), "Reject locked or malformed pages")
	check.call(GameState.read_lesson("journal", 0) and "journal" not in GameState.lesson_index().read, "Reading position before the final page")
	var save: Dictionary = GameState.to_save_dict()
	GameState.reset_new_game()
	check.call(GameState.lesson_index().last.is_empty(), "Independent journeys")
	GameState.from_save_dict(save)
	check.call(GameState.lesson_index().last == "journal" and GameState.next_lesson_notice().is_empty(), "Return without repeating the notice")
	var old: Dictionary = save.duplicate(true)
	old.tutorials.last = "map"
	old.tutorials.pages = {"map": 0}
	old.tutorials.read = ["map"]
	GameState.from_save_dict(old)
	check.call(GameState.lesson_index().last == "map" and "map" in GameState.lesson_index().read, "Keep a map bookmark which used to be available in the attic")
	old.erase("tutorials")
	old.flags[GameConstants.SIGNED_PASS] = true
	GameState.from_save_dict(old)
	check.call("break" in GameState.lesson_index().entries and GameState.next_lesson_notice().is_empty(), "Legacy progress with quiet unlock")
	check.call("transfer" in GameState.lesson_index().entries and "study" in GameState.lesson_index().entries, "Legacy signed records retain key town and growth lessons")
	old.tutorials = {"events": [false, "removed"], "read": ["gone"], "last": 5, "pages": {"journal": 999}}
	GameState.from_save_dict(old)
	check.call(GameState.lesson_index().last.is_empty() and GameState.lesson_index().pages.journal == 1 and GameState.lesson_index().read.is_empty(), "Ignore removed lessons and clamp damaged bookmarks")
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_flag(DataManager.battle_rules.growth.unlock_flag)
	var growth: Array = GameState.lesson_index().entries
	check.call("study" in growth and "refund" in growth and "talent" in growth and "personal" in growth, "The first seal opens study and EX before signing at the gate")
	check.call("rework" not in growth, "The first seal alone does not unlock reforging")
	GameState.from_save_dict(save)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = SaveSystem.new(directory)
	_main.audio_path = directory.path_join("audio.cfg")
	parent.add_child(_main)
	for i: int in 6:
		await parent.get_tree().process_frame
	var book: BookReaderUI = _main.book_reader_ui
	_key(KEY_F1)
	check.call(book.lessons.is_visible_in_tree() and book.lessons._id == "journal", "Open bookmark with F1")
	_key(KEY_RIGHT)
	check.call(book.lessons._page == 1 and "journal" in GameState.lesson_index().read, "Read the final illustrated page")
	_key(KEY_LEFT)
	_key(KEY_TAB)
	check.call(book.lessons._category == "地图与探索", "Next unlocked category")
	_key(KEY_ESCAPE)
	check.call(book.atlas.is_visible_in_tree() and not book.lessons.visible, "Back to directory")
	var button: Button = book.atlas.get_node("Lessons")
	_pointer_button(MOUSE_BUTTON_LEFT, button.get_global_rect().get_center())
	check.call(book.lessons.is_visible_in_tree(), "Open by mouse")
	_pointer_button(MOUSE_BUTTON_RIGHT)
	_key(KEY_B)
	check.call(GameState.can_player_move(), "Leave the journal")
	_key(KEY_F5)
	_key(KEY_F1)
	check.call(_main.save_menu.visible and not book.visible, "Do not cover a save prompt")
	_main.queue_free()
	await parent.get_tree().process_frame
	GameState.reset_new_game()
