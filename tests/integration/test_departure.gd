extends "res://tests/integration/main_scene_suite.gd"

var _tree: SceneTree
var _check: Callable
var _store: SaveSystem


func run(parent: Node, check: Callable, directory: String) -> void:
	_tree = parent.get_tree()
	_check = check
	_store = SaveSystem.new(directory)
	await _boot(parent, directory, false)
	await _boot(parent, directory, true)
	await _return_home(parent, directory)
	GameState.reset_new_game()


func _boot(parent: Node, directory: String, returning: bool) -> void:
	GameState.reset_new_game()
	if returning:
		var record: Dictionary = GameState.capture_save(Vector2(288, 256), GameConstants.DIRECTION_DOWN)
		record.flags[GameConstants.INTRO_DONE_FLAG] = true
		record.gold = 194
		_check.call(_store.write_slot(0, record) == OK and _store.write_slot(2, record) == OK, "Set up a returning traveler")
	var before: Array[Dictionary] = _store.slots()
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = _store
	_main.audio_path = directory.path_join("audio.cfg")
	parent.add_child(_main)
	await _tree.process_frame
	await _tree.process_frame
	var title: Control = _main.get_node_or_null("UILayer/UIRoot/TitleScreen")
	_check.call(title != null and title.visible and not _main.save_menu.visible and not _main.prelude.visible, "Open on the illustrated title before story or slots, returning = " + str(returning))
	_check.call(not GameState.can_player_move() and not _main.hud.visible, "Block the attic before the player chooses")
	_check.call(_main.sound.music.current_id == "overture", "Title has its own score")
	if title != null:
		_check_title(title, returning)
		if returning:
			await _check_returning(title, before)
		else:
			_key(KEY_ENTER)
			_check.call(not title.visible and _main.prelude.visible, "Enter starts a new journey")
			_check_opening()
	_check.call(before == _store.slots(), "No changes to any slot before reaching the world")
	_check.call(_tree.auto_accept_quit, "An embedded game must not own the host window close button")
	_check.call(_main.sound.has_method("drain"), "Exit must release the playing score before the scene tree shuts down")
	if _main.sound.has_method("drain"):
		var active: Array[Node] = _main.sound.find_children("*", "AudioStreamPlayer", true, false)
		_check.call(active.any(func(voice: AudioStreamPlayer) -> bool: return voice.stream != null), "A score must be loaded before testing teardown")
		await _main.sound.drain()
		EventBus.sfx_requested.emit("confirm", -8.0)
		_check.call(active.all(func(voice: AudioStreamPlayer) -> bool: return voice.stream == null and not voice.playing), "No live score, layer or late effect survives teardown")
		_check.call(before == _store.slots(), "Closing a game never writes a slot")
	_main.queue_free()
	await _tree.process_frame


func _check_opening() -> void:
	var elapsed: float = GameState.played_seconds
	GameState._process(3.25)
	_check.call(is_equal_approx(GameState.played_seconds, elapsed + 3.25), "The first viewing belongs to a real journey")
	_main.save_menu.back_to_title.emit()
	_check.call(_main.prelude.visible and not _main.title_screen.visible, "A late slot signal cannot put a title over an active prologue")
	var story: Node = _main.prelude.get_node_or_null("Chronicle")
	_check.call(story != null and story.visible and not _main.prelude._caption.visible, "The whole continent precedes the family memory")
	_check.call(_main.sound.music.current_id == "overture" and _main.sound.ambience.current_id.is_empty(), "Continue the overture through the world crisis")
	if story == null:
		return
	_check.call(story.current() == "wind" and not story.manual, "The map breathes before the first input")
	_key(KEY_TAB)
	story._process(45.0)
	_check.call(story.manual and story.current() == "wind", "Manual reading holds")
	_key(KEY_ESCAPE)
	var time: float = story.elapsed
	story._process(32.5)
	_key(KEY_F5)
	_key(KEY_B)
	_key(KEY_F1)
	_check.call(story.paused and is_equal_approx(story.elapsed, time) and not _main.book_reader_ui.visible and not _main.save_menu.visible, "The pause sheet suspends time and blocks gameplay shortcuts")
	_pointer_button(MOUSE_BUTTON_LEFT, Vector2(79, 235))
	_check.call(story.paused and story.visible, "Empty space never confirms skipping")
	_pointer_button(MOUSE_BUTTON_RIGHT)
	_pointer_button(MOUSE_BUTTON_LEFT, Vector2(530, 810))
	_check.call(story.current() == "peach", "One click shows the capital in bloom")
	_key(KEY_LEFT)
	_check.call(story.current() == "wind", "Read the decree again")
	_key(KEY_TAB)
	for key: String in ["peach", "famine", "instrument", "release"]:
		story._process(8.5)
		_check.call(story.current() == key, "Automatic cinematic " + key)
	story._process(30.0)
	_key(KEY_RIGHT)
	_pointer_button(MOUSE_BUTTON_LEFT, Vector2(60, 104))
	_check.call(story.current() == "release", "Release the seals deliberately")
	_pointer_button(MOUSE_BUTTON_LEFT, Vector2(542, 285))
	_check.call(story.current() == "flight" and not GameState.can_player_move(), "Release the six seals with the astrolabe")
	for key: String in ["exodus", "course", "bridge"]:
		_key(KEY_ENTER)
		_check.call(story.current() == key, "A single confirmation advances to " + key)
	_key(KEY_ENTER)
	_check.call(not story.visible and _main.prelude.beat == GameConstants.Memory.BOOTS and _main.prelude._caption.visible, "The chapter card leads into the bridge without dropping a line")
	_check.call(_main.sound.music.current_id == "memory" and _main.sound.ambience.current_id == "river", "Bridge music starts with the first playable scene")


func _hold(control: Control, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = control.get_global_rect().get_center()
	event.pressed = pressed
	_main.get_viewport().push_input(event, true)


func _check_title(title: Control, returning: bool) -> void:
	var seconds: float = GameState.played_seconds
	var minutes: float = GameState.world_minutes
	GameState._process(70.0)
	_check.call(is_equal_approx(minutes, GameState.world_minutes) and is_equal_approx(seconds, GameState.played_seconds), "Title does not advance either clock")
	_check.call(title.get_node("Options/Continue").visible == returning and title.get_node("Options/New").visible, "Only offer records when present")
	EventBus.new_journey_requested.emit()
	_check.call(title.visible and not _main.prelude.visible, "A stale start request cannot reset play")
	_key(KEY_F5)
	_key(KEY_B)
	_key(KEY_F1)
	_check.call(title.visible and not _main.book_reader_ui.visible and not _main.save_menu.visible, "No exploration hotkeys on title")
	_key(KEY_F6)
	_check.call(_main.audio_menu.visible and not _main.hud.visible, "Settings before play")
	GameState._process(20.0)
	_check.call(is_equal_approx(seconds, GameState.played_seconds), "Settings opened before play must leave the clock paused")
	_key(KEY_ESCAPE)
	_check.call(not _main.audio_menu.visible and title.visible and not GameState.can_player_move(), "Settings return to title")
	_key(KEY_ESCAPE)
	_check.call(title.visible and title.get_node("Quit").visible, "Quit asks first")
	_key(KEY_ENTER)
	_check.call(title.visible and not title.get_node("Quit").visible, "Quit defaults to stay")
	var first: Button = title.get_node("Options/Continue" if returning else "Options/New")
	_hold(first, true)
	_key(KEY_DOWN)
	_key(KEY_UP)
	_hold(first, false)
	_check.call(title.visible and not _main.prelude.visible and not _main.save_menu.visible, "Keyboard navigation cancels a held title option even on returning to it")


func _check_returning(title: Control, before: Array[Dictionary]) -> void:
	_key(KEY_ENTER)
	_check.call(_main.save_menu.visible and _main.save_menu.startup and _main.save_menu.selected == 0, "Returners can browse before continuing")
	var seconds: float = GameState.played_seconds
	_key(KEY_F6)
	GameState._process(20.0)
	_check.call(_main.audio_menu.visible and is_equal_approx(seconds, GameState.played_seconds), "Startup slot settings keep the browser clock paused")
	_key(KEY_X)
	_pointer_button(MOUSE_BUTTON_LEFT, _main.save_menu.get_node("Board/New").get_global_rect().get_center())
	_check.call(_main.save_menu._confirm.visible and not _main.save_menu._yes, "New journey from the slot list also asks first")
	_key(KEY_ENTER)
	_check.call(_main.save_menu.visible and not _main.save_menu._confirm.visible, "Declining preserves the slot list")
	_pointer_button(MOUSE_BUTTON_RIGHT)
	_check.call(title.visible and not _main.save_menu.visible and not GameState.can_player_move(), "Back from slots restores title")
	_key(KEY_N)
	_check.call(_main.save_menu._confirm.visible and not _main.save_menu._yes, "Protect old automatic record")
	_key(KEY_ESCAPE)
	_check.call(title.visible and not _main.save_menu.visible, "Cancel new game at title")
	await _tree.process_frame
	_pointer_button(MOUSE_BUTTON_LEFT, title.get_node("Options/Replay").get_global_rect().get_center())
	_check.call(_main.prelude.visible and not title.visible, "Replay from title")
	seconds = GameState.played_seconds
	GameState._process(29.0)
	_check.call(is_equal_approx(seconds, GameState.played_seconds), "Replay cannot add viewing time to the journey")
	_key(KEY_ESCAPE)
	_key(KEY_ENTER)
	_check.call(title.visible and not _main.prelude.visible and not _main.dialogue_box.visible and before == _store.slots(), "Exit replay without waking or saving")
	_main.prelude.finished.emit()
	_check.call(GameState.ui_mode == GameConstants.UIMode.TITLE and not _main.dialogue_box.visible and not _main.hud.visible, "A duplicate prelude completion cannot wake the player behind the title")
	_key(KEY_ENTER)
	_key(KEY_ESCAPE)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check.call(_main.prelude._caption.visible and _main.prelude.beat == GameConstants.Memory.BOOTS, "Start replay from the bridge")
	GameState._process(23.5)
	_check.call(is_equal_approx(seconds, GameState.played_seconds), "The playable bridge memory remains in replay")
	_key(KEY_ESCAPE)
	_key(KEY_ENTER)
	_check.call(title.visible and before == _store.slots() and _main.sound.music.current_id == "overture", "Leave replay from the bridge without changing records")
	_key(KEY_N)
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	_check.call(_main.prelude.visible and not _main.prelude.skipping and not _main.save_menu.visible, "Confirm new after replay starts cleanly")


func _return_home(parent: Node, directory: String) -> void:
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_current_room(GameConstants.TOWN_ROOM_ID)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = _store
	_main.audio_path = directory.path_join("audio.cfg")
	parent.add_child(_main)
	await _tree.process_frame
	await _tree.process_frame
	var before: Array[Dictionary] = _store.slots()
	var menu: SaveMenu = _main.save_menu
	_main.world_map.player.restore_facing(GameConstants.DIRECTION_LEFT)
	var seconds: float = GameState.played_seconds
	_key(KEY_F6)
	GameState._process(2.5)
	_key(KEY_X)
	_check.call(is_equal_approx(seconds + 2.5, GameState.played_seconds), "An active journey keeps its usual clock under settings")
	_key(KEY_F5)
	seconds = GameState.played_seconds
	_key(KEY_F6)
	GameState._process(10.0)
	_key(KEY_X)
	_check.call(menu.visible and is_equal_approx(seconds, GameState.played_seconds), "Leaving the save page for settings does not accumulate time")
	menu.back_to_title.emit()
	_check.call(menu.visible and not _main.title_screen.visible, "A stale return request cannot abandon progress")
	var held_save: Button = menu._action
	_hold(held_save, true)
	_key(KEY_F6)
	_key(KEY_X)
	_hold(held_save, false)
	_check.call(menu.visible and _store.slots() == before, "A settings round trip cancels a held save")
	if not menu.visible:
		_key(KEY_F5)
	var selected: int = menu.selected
	_hold(menu._action, true)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_hold(menu._action, false)
	_check.call(menu.visible and menu.selected != selected and before == _store.slots(), "A mouse release cannot write to a slot chosen later with the keyboard")
	if menu.visible:
		_key(KEY_UP)
		_key(KEY_UP)
		_hold(menu._action, true)
		_key(KEY_F9)
		_hold(menu._action, false)
		_check.call(menu.visible and menu.loading and not menu._confirm.visible, "A held save cannot turn into a load")
		_key(KEY_F5)
	var home: Button = menu.get_node_or_null("Board/Home")
	_check.call(home != null and home.is_visible_in_tree(), "The in-game save page leads back to the title")
	if home != null:
		_key(KEY_T)
		_check.call(menu._confirm.visible and not menu._yes and "未保存" in menu.get_node("Confirm/Box/Note").text, "Warn about unsaved progress, default to cancel")
		_key(KEY_F6)
		_key(KEY_F9)
		_check.call(not menu.loading and not _main.audio_menu.visible, "Nothing can cover an exit prompt")
		var yes: Button = menu.get_node("Confirm/Box/Yes")
		_hold(yes, true)
		_key(KEY_RIGHT)
		_key(KEY_LEFT)
		_hold(yes, false)
		_check.call(menu._confirm.visible and not menu._yes and not _main.title_screen.visible, "A later choice cancels the held confirmation")
		_key(KEY_ENTER)
		_check.call(not menu._confirm.visible and menu.visible and GameState.current_room_id == GameConstants.TOWN_ROOM_ID, "Cancel keeps the active room")
		_key(KEY_F9)
		_pointer_button(MOUSE_BUTTON_LEFT, home.get_global_rect().get_center())
		_check.call(menu._confirm.visible and menu.loading, "Return by mouse from load view")
		_pointer_button(MOUSE_BUTTON_LEFT, menu.get_node("Confirm/Box/Yes").get_global_rect().get_center())
		await _tree.process_frame
		_check.call(_main.title_screen.visible and not menu.visible and not _main.hud.visible and GameState.ui_mode == GameConstants.UIMode.TITLE, "Only the title is active")
		_check.call(_main.sound.music.current_id == "overture" and _main.sound.ambience.current_id.is_empty(), "Return to the overture and silence the town")
		_check.call(before == _store.slots(), "Returning never autosaves or changes a slot")
		_key(KEY_ENTER)
		_key(KEY_T)
		_check.call(menu.startup and menu.visible and not home.visible and not menu._confirm.visible, "No recursive home shortcut over the title")
		_key(KEY_ENTER)
		_key(KEY_T)
		for frame: int in 8:
			await _tree.physics_frame
		_check.call(GameState.can_player_move() and GameState.gold == 194 and not _main.title_screen.visible, "Continue after returning restores the chosen save")
		GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
		_main.world_map.load_room(GameConstants.TOWN_ROOM_ID, "from_house")
		var at_town: Array[Dictionary] = _store.slots()
		_check.call(_main.hud.get_node("Autosave").visible, "Town landing displays its own save notice")
		_key(KEY_F9)
		_key(KEY_T)
		_key(KEY_RIGHT)
		_key(KEY_Z)
		_key(KEY_N)
		_key(KEY_RIGHT)
		_key(KEY_Z)
		_key(KEY_X)
		_key(KEY_Z)
		_check.call(not _main.hud.get_node("Autosave").visible, "The previous journey's autosave notice cannot carry over to the new one")
		var walker: Player = _main.world_map.player
		_check.call(_main.dialogue_box.is_dialogue_active() and GameState.current_room_id == GameConstants.DEFAULT_ROOM_ID and walker.position == Vector2(288, 256) and walker.facing_dir == GameConstants.DIRECTION_DOWN, "New after returning wakes up in the attic")
		_check.call(not GameState.has_flag(GameConstants.TOWN_INTRO_DONE_FLAG) and GameState.gold == GameConstants.DEFAULT_GOLD and _store.slots() == at_town, "A fresh journey carries no old progression and preserves disk records")
	_main.queue_free()
	await _tree.process_frame
