extends "res://tests/integration/main_scene_suite.gd"

var _check: Callable
var _guide: Bestiary


func run(parent: Node, check: Callable, saves: SaveSystem) -> void:
	_check = check
	_test_progress()
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_current_room(GameConstants.TOWN_ROOM_ID)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	parent.add_child(_main)
	_guide = _main.book_reader_ui.bestiary
	await parent.get_tree().process_frame
	await parent.get_tree().process_frame
	_test_index()
	await _test_details(parent)
	_main.queue_free()
	await parent.get_tree().process_frame
	GameState.reset_new_game()


func _test_progress() -> void:
	GameState.reset_new_game()
	_check.call(GameState.bestiary_entry("missing").is_empty() and not GameState.bestiary_entry("steam_colossus").known, "New collection and unknown ID")
	var save: Dictionary = GameState.to_save_dict()
	save.erase("bestiary")
	save.flags["flag_road_slimes_defeated"] = true
	save.flags["flag_ch1_giant"] = true
	save.respawn_at = {"road_grass": save.world_minutes + 10}
	save.unlocked_codex.append("codex_lost_ram")
	save.known_weaknesses = {"boiler_crab": ["wind", "bow"]}
	GameState.from_save_dict(save)
	_check.call(GameState.bestiary_entry("wheat_slime").defeated == 3 and GameState.bestiary_entry("steam_colossus").defeated == 1, "Legacy victories count individual enemies")
	_check.call(GameState.bestiary_entry("lost_ram").known and not GameState.bestiary_entry("lost_ram").defeated, "Codex knowledge does not invent victories")
	var clue: Dictionary = GameState.bestiary_entry("boiler_crab")
	_check.call(clue.known and clue.weaknesses == ["wind"] and clue.defeated == 0, "Survey records only verified weaknesses")
	clue.weaknesses.clear()
	_check.call(GameState.known_weaknesses.boiler_crab == ["wind"], "Returned records are copies")
	save = GameState.to_save_dict()
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(save)))
	_check.call(GameState.to_save_dict().bestiary == save.bestiary, "No repeated migration on roundtrip")
	save.bestiary = {"missing": 9, "geode": -1, "ore_cart": 0, "mail_mole": 1.5, "honey_guard": "1"}
	GameState.from_save_dict(save)
	_check.call(GameState.to_save_dict().bestiary == {"ore_cart": 0}, "Invalid counts filtered without losing a sighting")


func _test_index() -> void:
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	for i: int in 3:
		_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_guide.is_visible_in_tree() and _guide._rows.size() == DataManager.enemies.size(), "One field guide entry per species")
	_check.call(_guide.get_node("Scroll").offset_bottom <= 660.0 and _guide.get_node("Portrait").modulate.a >= 0.9, "Bestiary list clears bottom botanicals and unknown silhouette is opaque")
	var progress: ProgressBar = _guide.get_node_or_null("Collection")
	_check.call(progress != null and progress.value == 0 and int(progress.max_value) == _guide._rows.size(), "Empty collection uses the entire guide as denominator")
	_check.call(_guide.get_node("Track").visible and not _guide.get_node("Profile").visible and not _guide.get_node("Pose").visible, "Hidden species has only a clue")
	_check.call(_guide.get_node("Name").text == DataManager.enemies[_guide._selected].trail_name, "Clue title hides true name")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_guide._pose == 0, "No poses before discovery")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_check.call(_guide._filter == Bestiary.Filter.MISSING, "Skip empty filters")
	_press(GameConstants.ACTION_MOVE_LEFT)
	_press(GameConstants.ACTION_PATH_ACTION)
	_check.call(_main.book_reader_ui._active_tab == 0, "Tab from guide reaches shelf")
	_press(GameConstants.ACTION_CANCEL)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.can_player_move(), "Back to exploration")


func _test_details(parent: Node) -> void:
	var save: Dictionary = GameState.to_save_dict()
	save.bestiary = {"boiler_crab": 1, "ore_cart": 0}
	save.known_weaknesses = {"boiler_crab": ["wind"]}
	GameState.from_save_dict(save)
	var before: Dictionary = GameState.to_save_dict()
	_main.book_reader_ui.open_journal(GameConstants.BESTIARY_PAGE)
	_check.call(_guide._selected == "boiler_crab" and _guide.get_node("Profile/Weak").get_parsed_text().replace(" ", "").replace("\ufffc", "") == "？风？", "Partial weaknesses stay masked")
	_check.call("铁砂" in _guide.get_node("Profile/Drops").get_parsed_text(), "Victory reveals loot")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_check.call(_guide._filter == Bestiary.Filter.KNOWN, "Known filter")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_check.call(_guide._selected == "ore_cart" and "首次讨伐" in _guide.get_node("Profile/Drops").get_parsed_text(), "Sightings hide loot")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_check.call(_guide._selected == "boiler_crab", "Filter wraps")
	_guide.get_node("Close").pressed.emit()
	_check.call(_main.book_reader_ui.atlas.visible and GameState.to_save_dict() == before, "Guide never changes saves")
	_main.book_reader_ui.close_journal()
	for id: String in DataManager.enemies:
		save.bestiary[id] = 1
		save.known_weaknesses[id] = DataManager.get_enemy(id).weaknesses
	GameState.from_save_dict(save)
	_main.book_reader_ui.open_journal(GameConstants.BESTIARY_PAGE)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_check.call(_guide._filter == Bestiary.Filter.ALL, "Completed collection skips missing and study")
	for row: Button in _guide._rows:
		row.pressed.emit()
		await parent.get_tree().process_frame
		var foe: Dictionary = DataManager.get_enemy(row.get_meta("id"))
		_check.call(_guide.get_node("Name").text == foe.name and not _guide.get_node("Location").text.is_empty(), "Visible name and habitat " + foe.id)
		var location: Label = _guide.get_node("Location")
		_check.call(location.get_combined_minimum_size().x <= 636, "Habitat fits field guide " + foe.id)
		if foe.id == "key_owl":
			_check.call("风铃驿道（夜）" in location.text, "Guide shows nocturnal visitor")
		for tag: String in foe.weaknesses:
			_check.call(_guide.has_theme_icon(tag, &"Combat") and GameConstants.BATTLE_TAGS[tag] in _guide.get_node("Profile/Weak").get_parsed_text(), "Known weakness uses battle icon and name " + tag)
		for path: String in ["Profile/Moves", "Profile/Drops", "Profile/Weak", "Profile/Reward"]:
			var text: RichTextLabel = _guide.get_node(path)
			_check.call(text.get_content_height() <= text.size.y, "Single row " + path + " " + foe.id)
		for frame: int in 4:
			_press(GameConstants.ACTION_INTERACT)
			_check.call(_guide._pose == (frame + 1) % 4 and _guide.get_node("Portrait").texture != null, "Pose " + foe.id)
	_main.book_reader_ui.close_journal()
