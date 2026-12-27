extends "res://tests/integration/main_scene_suite.gd"

const Menu = GameConstants.BattleMenu

var _tree: SceneTree
var _check: Callable
var _ui: BattleUI
var _strip: Control


func run(parent: Node, check: Callable, directory: String) -> void:
	_tree = parent.get_tree()
	_check = check
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag("flag_seen_pickle_seal")
	GameState.set_current_room("room_windbell_road")
	var virgin: Dictionary = GameState.to_save_dict()
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = SaveSystem.new(directory)
	_main.audio_path = directory.path_join("audio.cfg")
	parent.add_child(_main)
	await _tree.process_frame
	await _tree.process_frame
	_ui = _main.battle_ui
	_strip = _ui.get_node_or_null("Primer")
	await _begin(virgin)
	check.call(_strip != null and _strip.is_visible_in_tree(), "The first command offers one contextual step before action")
	if _strip != null:
		_invalid()
		await _first_commands()
		await _next_battle(virgin)
		await _basic_attack(virgin)
		await _dismiss(virgin)
		await _skip_slimes(virgin)
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _begin(snapshot: Dictionary, encounter: String = "windbell_slimes") -> void:
	GameState.from_save_dict(snapshot)
	var engine: BattleEngine = GameState.begin_battle(encounter, 28)
	_check.call(engine != null, "Open a real battle " + encounter)
	_ui.open(engine)
	await _tree.process_frame


func _invalid() -> void:
	var entry: Dictionary = DataManager.tutorials.commands.duplicate(true)
	for bad: Variant in [null, [3, "A"], ["", "B"], ["A", "B\nC"], ["A", "B", "C"], ["字".repeat(13), "C"], ["A", "字".repeat(15)], ["A", "B\tC"]]:
		entry.cue = bad
		_check.call(not LessonBook.valid("commands", entry), "Unsafe cue cannot reach combat UI")


func _first_commands() -> void:
	var engine: BattleEngine = _ui.battle
	var initial: Dictionary = engine.result()
	_check.call(_strip.topic == "commands" and "Z" in _strip.heading.text, "Choose a command before choosing a target")
	_check.call(not _strip.get_global_rect().intersects(_ui.get_node("Top").get_global_rect()), "No overlap with turn order")
	_key(KEY_DOWN)
	_key(KEY_Z)
	_check.call(_ui.menu == Menu.SKILL and _strip.topic == "skills" and "SP" in _strip.body.text, "Learn skill cost inside the menu")
	_key(KEY_Z)
	_check.call(_ui.menu == Menu.TARGET and _strip.topic == "target", "Explain targets before committing")
	_key(KEY_X)
	_check.call(_ui.menu == Menu.SKILL and not _strip.visible, "Backing up does not reopen a completed step")
	_key(KEY_Z)
	_check.call(engine.result() == initial, "Browsing never performs an action")
	_key(KEY_Z)
	_check.call(_ui.menu == Menu.RESOLVING and not _strip.visible, "Combat strip hides before impact")
	await _decide()
	_check.call(_strip.topic == "break" and _strip.visible and engine.unit(2).shield == 0, "React to actual shield break")
	_key(KEY_Z)
	_key(KEY_Z)
	await _decide()
	_check.call(_ui.menu == Menu.COMMAND and _strip.topic == "boost", "Introduce BP at the next available attack")
	_key(KEY_E)
	_check.call(_ui._boost == 1 and not _strip.visible, "Acting on boost dismisses the instruction")
	for step: int in 10:
		if _ui.menu == Menu.RESULT:
			break
		_key(KEY_Z)
		_key(KEY_Z)
		await _decide()
	_check.call(_ui.menu == Menu.RESULT and not _strip.visible, "No strip over rewards")
	_key(KEY_Z)
	await _tree.process_frame


func _decide() -> void:
	for i: int in 8:
		if _ui.menu != Menu.RESOLVING:
			break
		_ui._process(1.6)
	await _tree.process_frame


func _next_battle(virgin: Dictionary) -> void:
	var next: Dictionary = GameState.to_save_dict()
	_check.call("commands" in next.tutorials.guided and "commands" not in next.tutorials.read, "Remember the first combat without marking full lessons as read")
	await _begin(next, "road_grass")
	_check.call(not _strip.visible, "No repeat on a new encounter")
	var old: Dictionary = virgin.duplicate(true)
	old.tutorials.erase("guided")
	await _begin(old)
	_check.call(not _strip.visible, "Stay quiet on existing saves")
	var returning: Dictionary = virgin.duplicate(true)
	returning.flags.flag_prologue_seal_obtained = true
	await _begin(returning)
	_check.call(not _strip.visible, "No beginners guide for the journey home")
	var studied: Dictionary = virgin.duplicate(true)
	studied.tutorials.read.append("commands")
	await _begin(studied)
	_check.call(not _strip.visible, "No repeat for readers")


func _basic_attack(virgin: Dictionary) -> void:
	await _begin(virgin)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_Z)
	_check.call(_ui.menu == Menu.ITEM and _strip.topic == "items", "Explain choosing a supply in the item list")
	_key(KEY_X)
	_key(KEY_UP)
	_key(KEY_UP)
	_key(KEY_Z)
	_key(KEY_Z)
	await _decide()
	_check.call(_strip.visible and _strip.topic == "weakness", "A shield still up calls for a weakness tip")
	_check.call(not _strip.body.get_global_rect().intersects(_strip.get_node("Fold").get_global_rect()), "Shield explanation clears the fold control")


func _dismiss(virgin: Dictionary) -> void:
	await _begin(virgin)
	var report: Dictionary = _ui.battle.result()
	_key(KEY_TAB)
	_check.call(not _strip.visible and _ui.menu == Menu.COMMAND and _ui.battle.result() == report, "Tab folds without consuming the turn")
	_key(KEY_Z)
	_check.call(not _strip.visible and _ui.menu == Menu.TARGET, "Do not reopen on a submenu")
	await _begin(virgin)
	_pointer_button(MOUSE_BUTTON_LEFT, _strip.get_node("Fold").get_global_rect().get_center())
	_check.call(not _strip.visible and _ui.battle.result() == report, "Mouse folds without touching the battlefield")


func _skip_slimes(virgin: Dictionary) -> void:
	var direct: Dictionary = virgin.duplicate(true)
	direct.current_room_id = "room_old_windmill_ruin"
	direct.flags.flag_ruin_wind_puzzle_solved = true
	var encounter: Dictionary = DataManager.get_encounter("windmill_guardian")
	direct.flags[encounter.story.intro_flag] = true
	await _begin(direct, "windmill_guardian")
	await _decide()
	_check.call(_strip.visible and _strip.topic == "commands", "A first boss encounter can also introduce commands")
