extends RefCounted

var _check: Callable
var _main: Node
var _world: WorldMap
var _ui: BattleUI
var _tree: SceneTree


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
	_world = _main.world_map
	_ui = _main.battle_ui
	await _test_gate_and_road()
	await _test_victory()
	_test_save_and_escape()
	await _test_defeat()
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _press(action: String) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	_main.get_viewport().push_input(event, true)


func _move_to(point: Vector2) -> void:
	_world.player.reset_trail(point)
	for i: int in range(4):
		await _tree.physics_frame


func _wait_for_input() -> void:
	for i: int in range(240):
		if _ui.menu != GameConstants.BattleMenu.RESOLVING:
			return
		await _tree.physics_frame
	_check.call(false, "Battle UI stalled during action playback")


func _dismiss_dialogue() -> void:
	for i: int in range(20):
		if not _main.dialogue_box.is_dialogue_active():
			return
		_press(GameConstants.ACTION_INTERACT)
	_check.call(false, "Dialogue should finish")


func _test_gate_and_road() -> void:
	_check.call(GameState.begin_battle("windbell_slimes", 1) == null, "Encounter outside current room must fail")
	await _tree.create_timer(0.52).timeout
	await _move_to(Vector2(1378, 624))
	_check.call(_main.dialogue_box.is_dialogue_active() and GameState.current_room_id == GameConstants.TOWN_ROOM_ID, "Locked exit gives a hint")
	_dismiss_dialogue()
	await _move_to(Vector2(1174, 312))
	_world.entities_layer.get_node("Obj_pickle_jar_01").interact()
	_dismiss_dialogue()
	_check.call(GameState.has_flag("flag_seen_pickle_seal"), "Actual pickle jar dialogue unlocks east gate")
	await _tree.create_timer(0.65).timeout
	await _move_to(Vector2(1378, 624))
	_check.call(GameState.current_room_id == "room_windbell_road", "Enter Windbell Road through town exit")
	_check.call(_world.ground_layer.get_used_cells().size() == 540, "Complete 30 by 18 field")
	_check.call(_world.entities_layer.has_node("Enemy_windmill_guardian"), "Guardian is present at the ruins")
	var skewers: int = GameState.get_item_count("roast_skewer")
	for i: int in range(2):
		_world.entities_layer.get_node("Obj_road_chest_01").interact()
		_dismiss_dialogue()
	_check.call(GameState.get_item_count("roast_skewer") == skewers + 2, "Road provisions awarded once")


func _test_victory() -> void:
	await _move_to(Vector2(420, 332))
	_check.call(_ui.visible and not GameState.can_player_move() and not _main.hud.visible, "Contact pauses exploration")
	if not _ui.visible:
		return
	var original: BattleEngine = _ui.battle
	var before: int = GameState.gold
	var position: Vector2 = _world.player.position
	_check.call(not GameState.finish_battle(original), "Active encounter cannot settle")
	_press(GameConstants.ACTION_SAVE_MENU)
	_check.call(not _main.save_menu.visible, "No saving while in battle")
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	_check.call(not _main.book_reader_ui.is_journal_open(), "Prevent journal input in battle")
	var key_event: InputEventKey = InputEventKey.new()
	key_event.physical_keycode = KEY_E
	key_event.pressed = true
	_main.get_viewport().push_input(key_event, true)
	_check.call(_ui.menu == GameConstants.BattleMenu.COMMAND and _ui.plus.disabled and not _ui.minus.disabled, "E boosts without also confirming")
	_press(GameConstants.ACTION_BOOST_DEC)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(_ui.menu == GameConstants.BattleMenu.COMMAND, "Back from target selection")
	for turn: int in range(4):
		_press(GameConstants.ACTION_MOVE_DOWN)
		_press(GameConstants.ACTION_INTERACT)
		_press(GameConstants.ACTION_INTERACT)
		_check.call(_ui.menu == GameConstants.BattleMenu.TARGET, "Single skill opens target picker")
		if turn == 2:
			_check.call("预计削盾 2" in _ui.hint.text, "Revealed weakness previews shield damage")
		_press(GameConstants.ACTION_INTERACT)
		await _wait_for_input()
	_check.call(_ui.menu == GameConstants.BattleMenu.RESULT and original.outcome == GameConstants.BattleOutcome.VICTORY, "Victory summary after four commands")
	_check.call(GameState.gold == before, "Payout waits for confirmation")
	_press(GameConstants.ACTION_INTERACT)
	await _tree.process_frame
	var auto: Dictionary = _main.save_system.read_slot(0).data
	_check.call(auto.flags.flag_road_slimes_defeated and auto.gold == before + 32 and auto.party_exp == 28, "Autosave includes settled reward and cleared marker")
	_check.call(_main.hud.visible and GameState.can_player_move() and _world.player.position == position, "Victory restores position and input")
	_check.call(not _world.entities_layer.has_node("Enemy_windbell_slimes"), "Defeated field enemy disappears")
	EventBus.battle_finished.emit(original)
	_check.call(GameState.gold == before + 32 and GameState.party_exp == 28, "Settlement is idempotent")
	_check.call(GameState.vitals.raine.sp == 33 and GameState.vitals.hilda.sp == 16, "Party SP persists")
	_check.call("codex_wheat_slime" in GameState.unlocked_codex, "Victory unlocks bestiary")
	await _move_to(Vector2(46, 304))
	_check.call(GameState.current_room_id == GameConstants.TOWN_ROOM_ID and _world.player.position == Vector2(1250, 624), "West exit returns to town")


func _test_save_and_escape() -> void:
	var snapshot: Dictionary = GameState.to_save_dict()
	snapshot.schema_version = GameConstants.BATTLE_SAVE_VERSION
	for key: String in ["player_position", "player_facing", "played_seconds"]:
		snapshot.erase(key)
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(snapshot)))
	_check.call(GameState.vitals.raine.sp == 33 and GameState.party_exp == 28, "Version 3 battle snapshot roundtrip")
	_check.call(GameState.player_position.is_empty() and GameState.played_seconds == 0, "Old snapshots start without saved coordinates or time")
	_check.call("wind" in GameState.known_weaknesses.wheat_slime, "Encounter memory persists")
	_world.load_room("room_windbell_road")
	_check.call(not _world.entities_layer.has_node("Enemy_windbell_slimes"), "Reload does not respawn defeated enemies")
	_check.call(GameState.begin_battle("windbell_slimes", 42) == null, "Cannot replay cleared encounter")
	snapshot.schema_version = 2
	snapshot.current_room_id = "room_windbell_road"
	snapshot.flags.erase("flag_road_slimes_defeated")
	GameState.from_save_dict(snapshot)
	_check.call(GameState.vitals.is_empty() and GameState.known_weaknesses.is_empty() and GameState.party_exp == 0, "Legacy save defaults")
	var fight: BattleEngine = GameState.begin_battle("windbell_slimes", 1)
	var before: int = GameState.gold
	for i: int in range(20):
		if fight.outcome != GameConstants.BattleOutcome.ACTIVE:
			break
		if fight.unit(fight.current_actor()).enemy:
			fight.enemy_step()
		else:
			fight.act(GameConstants.BattleAction.ESCAPE)
	EventBus.battle_finished.emit(fight)
	_check.call(fight.outcome == GameConstants.BattleOutcome.ESCAPED and GameState.can_player_move(), "Can retreat")
	_check.call(GameState.gold == before and not GameState.has_flag("flag_road_slimes_defeated"), "Escape grants nothing and leaves enemy")
	var auto: Dictionary = _main.save_system.read_slot(0).data
	_check.call(auto.gold == before and not auto.flags.has("flag_road_slimes_defeated"), "Retreat autosave grants no reward or victory flag")
	for id: String in GameState.party_ids:
		var saved: Dictionary = auto.vitals.get(id, {})
		var current: Dictionary = GameState.vitals[id]
		_check.call(saved.get("hp") == current.hp and saved.get("sp") == current.sp, "Retreat saves HP/SP for %s" % id)
	_world.load_room("room_windbell_road")


func _test_defeat() -> void:
	var snapshot: Dictionary = GameState.to_save_dict()
	snapshot.vitals = {"raine": {"hp": 1, "sp": 4}, "hilda": {"hp": 1, "sp": 5}}
	GameState.from_save_dict(snapshot)
	var before: int = GameState.gold
	await _move_to(Vector2(818, 290))
	_check.call(_ui.visible and _ui.battle.escape_chance() == 0.0, "Guardian contact starts a forced battle")
	if not _ui.visible:
		return
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_INTERACT)
	await _wait_for_input()
	_check.call(_ui.menu == GameConstants.BattleMenu.RESULT and _ui.battle.outcome == GameConstants.BattleOutcome.DEFEAT, "Guardian sweep defeats weakened team")
	_press(GameConstants.ACTION_INTERACT)
	await _tree.process_frame
	_check.call(GameState.current_room_id == GameConstants.TOWN_ROOM_ID and _world.player.position == Vector2(592, 594), "Defeat returns to stone well")
	var auto: Dictionary = _main.save_system.read_slot(0).data
	_check.call(auto.current_room_id == GameConstants.TOWN_ROOM_ID and auto.gold == before - 10 and auto.vitals.is_empty(), "Defeat saves after revival")
	_check.call(GameState.vitals.is_empty() and GameState.gold == before - 10 and GameState.can_player_move(), "Revive party and charge tea")
	_check.call(not GameState.has_flag("flag_boss_windmill_defeated") and GameState.get_inspect_count("road_chest_01") == 2, "Defeat preserves chest and boss")
