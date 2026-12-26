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
	await _test_wind_puzzle()
	await _test_defeat()
	await _test_guardian_retry()
	await _test_farewell()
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
	_check.call(not _main.dialogue_box.is_dialogue_active(), "Dialogue should finish")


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
	_check.call(not _world.entities_layer.has_node("Enemy_windmill_guardian") and GameState.current_encounter("windmill_guardian").is_empty(), "Guardian only lives inside the ruins")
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


func _portal(point: Vector2, destination: String) -> void:
	await _tree.create_timer(0.51).timeout
	await _move_to(point)
	_check.call(GameState.current_room_id == destination, "Portal to " + destination)


func _bridge_blocked(x: float) -> bool:
	var pose: Transform2D = _world.player.global_transform
	pose.origin = Vector2(x, 406)
	return _world.player.test_move(pose, Vector2(0, -140))


func _test_wind_puzzle() -> void:
	_check.call(not GameState.turn_wind_dial("ruin_wind_dial_l"), "Wind dial unavailable outside ruin")
	await _portal(Vector2(423, 193), "room_windbell_road")
	_check.call(_main.dialogue_box.is_dialogue_active() and "封路" in _main.dialogue_box.text_label.text, "Gate requires the seal")
	_dismiss_dialogue()
	await _portal(Vector2(816, 190), "room_old_windmill_ruin")
	_check.call(_bridge_blocked(416) and GameState.current_encounter("windmill_guardian").is_empty(), "Water blocks crossing and remote battle")
	_check.call(_world.entities_layer.has_node("Enemy_windmill_guardian"), "Guardian guards north bank")
	var clue: Dictionary = GameState.resolve_path_action("ruin_mural_01", "inspect")
	_check.call(clue.success and "左盘迎北风" in clue.lines[0].text, "Mural gives both wind directions")
	var chest: Interactable = _world.entities_layer.get_node("Obj_ruin_badge_chest") as Interactable
	chest.interact()
	_dismiss_dialogue()
	_check.call(GameState.get_item_count("windmill_badge") == 0, "No badge through straw")
	_world.player.restore_facing(GameConstants.DIRECTION_UP)
	await _move_to(Vector2(289, 531))
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.get_inspect_count("ruin_wind_dial_l") == 1 and _bridge_blocked(416), "One press rotates exactly once")
	var partial: Dictionary = GameState.to_save_dict()
	_check.call(_main.save_system.write_slot(2, partial) == OK, "Save incomplete puzzle")
	GameState.turn_wind_dial("ruin_wind_dial_l")
	GameState.from_save_dict(_main.save_system.read_slot(2).data)
	_check.call(GameState.wind_direction("ruin_wind_dial_l") == 3, "Restore west position")
	var dial: Interactable = _world.entities_layer.get_node("Obj_ruin_wind_dial_l") as Interactable
	dial.interact()
	dial.interact()
	_check.call(GameState.has_flag("flag_ruin_hay_cleared") and chest.prop_sprite.texture.resource_path.ends_with("crate.png"), "East gust reveals chest immediately")
	for i: int in range(2):
		chest.interact()
		_dismiss_dialogue()
	_check.call(GameState.get_item_count("windmill_badge") == 1 and GameState.equipped.get("windmill_badge") == "raine", "Single badge reward")
	_world.entities_layer.get_node("Obj_ruin_wind_dial_r").interact()
	_check.call(not GameState.has_flag("flag_ruin_wind_puzzle_solved"), "Right alone cannot lower bridge")
	for i: int in range(3):
		dial.interact()
	await _tree.physics_frame
	await _tree.physics_frame
	_check.call(GameState.has_flag("flag_ruin_wind_puzzle_solved") and not _bridge_blocked(416) and _bridge_blocked(300), "Cross only on the bridge")
	dial.interact()
	await _portal(Vector2(416, 653), "room_windbell_road")
	await _portal(Vector2(816, 190), "room_old_windmill_ruin")
	_check.call(not _bridge_blocked(416) and GameState.has_flag("flag_ruin_badge_taken"), "Open bridge and chest persist after turning again and returning")


func _test_defeat() -> void:
	var snapshot: Dictionary = GameState.to_save_dict()
	snapshot.vitals = {"raine": {"hp": 1, "sp": 4}, "hilda": {"hp": 1, "sp": 5}}
	GameState.from_save_dict(snapshot)
	var before: int = GameState.gold
	var original_camera: Vector2 = _world.player.camera.position
	await _move_to(Vector2(512, 202))
	_check.call(_world._stage != null and _world._stage.has_node("npc_roland") and not _world.player.anim_sprite.visible, "Roland blocks the carts without moving the player")
	_check.call(_main.dialogue_box.is_dialogue_active() and not _ui.visible, "Guardian plays intro before battle")
	_dismiss_dialogue()
	_check.call(_world._stage == null and _world.player.camera.position == original_camera, "Restore camera before combat")
	_check.call(GameState.has_flag("flag_roland_headed_to_ruin"), "Guard scene recorded")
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


func _test_guardian_retry() -> void:
	var original_camera: Vector2 = _world.player.camera.position
	_check.call(not _world.entities_layer.has_node("Npc_npc_roland"), "Roland stays on the road after defeat")
	_world.load_room("room_windbell_road")
	await _portal(Vector2(816, 190), "room_old_windmill_ruin")
	_check.call(not _bridge_blocked(416), "Defeat never resets bridge")
	await _move_to(Vector2(512, 202))
	_check.call(_ui.visible and not _main.dialogue_box.is_dialogue_active(), "Retry skips intro")
	if not _ui.visible:
		return
	var before: int = GameState.gold
	for i: int in range(12):
		if _ui.menu == GameConstants.BattleMenu.RESULT:
			break
		_press(GameConstants.ACTION_MOVE_DOWN)
		_press(GameConstants.ACTION_INTERACT)
		if _ui.battle.round_number >= 3:
			_press(GameConstants.ACTION_BOOST_INC)
			_press(GameConstants.ACTION_BOOST_INC)
		_press(GameConstants.ACTION_INTERACT)
		_press(GameConstants.ACTION_INTERACT)
		await _wait_for_input()
	_check.call(_ui.battle.outcome == GameConstants.BattleOutcome.VICTORY, "Retry wins against guardian")
	_press(GameConstants.ACTION_INTERACT)
	var settled: Dictionary = _main.save_system.read_slot(0).data
	_check.call(settled.flags.has("flag_boss_windmill_defeated") and not settled.flags.has("flag_prologue_seal_obtained"), "Checkpoint precedes handoff")
	_check.call(_main.dialogue_box.is_dialogue_active() and not GameState.can_player_move(), "Redraw the bridge after payout")
	for i: int in range(20):
		if "老巴叔搭着" in _main.dialogue_box.text_label.text:
			break
		_press(GameConstants.ACTION_INTERACT)
	_check.call(_main.dialogue_box.is_dialogue_active() and "老巴叔搭着" in _main.dialogue_box.text_label.text and GameState.equipped == {"windmill_badge": "raine"} and GameState.get_item_count("green_wind_seal") == 0 and GameState.get_item_count("cartographer_goggles") == 0, "Only hidden badge is held before handoff")
	_dismiss_dialogue()
	_check.call(_world._stage == null and _world.player.anim_sprite.visible and _world.player.camera.position == original_camera, "Restore exploration after handoff")
	var saved: Dictionary = _main.save_system.read_slot(0).data
	_check.call(saved.flags.has("flag_prologue_seal_obtained") and saved.equipped.size() == 2 and saved.gold == before + 80, "Seal and gear commit after handoff")
	_world.load_room(GameConstants.TOWN_ROOM_ID)
	await _tree.process_frame
	_check.call(_world.entities_layer.has_node("Npc_npc_roland"), "Roland returns to the square")
	var jar: Interactable = _world.entities_layer.get_node("Obj_pickle_jar_01") as Interactable
	_check.call(jar.prop_sprite.texture.resource_path.ends_with("pickle_pan.svg"), "Pan replaces seal")
	_check.call("锅柄" in GameState.resolve_default_interaction("pickle_jar_01").entry.lines[0].text, "Pan revisit")
	var inspect: Dictionary = GameState.resolve_path_action("pickle_jar_01", "inspect")
	_check.call(inspect.success, "Jar inspection remains available")
	GameState.apply_actions_batch(inspect.actions)
	_check.call("codex_pickle_jar" in GameState.unlocked_codex, "Late jar codex")
	_world.load_room("room_windbell_road")
	await _tree.process_frame
	_check.call(not _main.dialogue_box.is_dialogue_active() and GameState.get_item_count("cartographer_goggles") == 1 and GameState.gold == before + 80, "No repeat payouts")


func _test_farewell() -> void:
	_check.call(GameState.equipped.get("windmill_badge") == "raine" and not GameState.equipped.has("cartographer_goggles"), "Handoff respects equipped accessory")
	_check.call(GameState.equip("cartographer_goggles", "raine") and not GameState.equipped.has("windmill_badge"), "Swap accessory without affecting resonance")
	var inventory: Dictionary = GameState.inventory.duplicate(true)
	await _portal(Vector2(423, 193), "room_west_border_gate")
	_check.call(_main.dialogue_box.is_dialogue_active() and _world._stage != null and not GameState.has_flag("flag_prologue_completed"), "Farewell begins before completion")
	var checkpoint: Dictionary = _main.save_system.read_slot(0).data
	_check.call(checkpoint.current_room_id == "room_west_border_gate" and not checkpoint.flags.has("flag_prologue_completed"), "Pre-farewell save")
	_dismiss_dialogue()
	var saved: Dictionary = _main.save_system.read_slot(0).data
	_check.call(saved.flags.has("flag_prologue_completed") and GameState.inventory == inventory and GameState.can_player_move(), "Farewell saves without spending food")
	await _portal(Vector2(384, 490), "room_windbell_road")
	await _portal(Vector2(423, 193), "room_west_border_gate")
	_check.call(not _main.dialogue_box.is_dialogue_active() and _world._stage == null, "Revisiting gate skips farewell")
	_check.call(_main.save_system.write_slot(0, checkpoint) == OK, "Simulate interruption before last line")
	var parent: Node = _main.get_parent()
	var store: SaveSystem = _main.save_system
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = store
	parent.add_child(_main)
	await _tree.process_frame
	await _tree.process_frame
	_check.call(_main.save_menu.visible and _main.save_menu.selected == 0, "Gate auto slot available on startup")
	_press(GameConstants.ACTION_INTERACT)
	for frame: int in range(6):
		await _tree.physics_frame
	_check.call(_main.dialogue_box.is_dialogue_active() and not GameState.has_flag("flag_prologue_completed"), "Loading gate checkpoint resumes farewell")
	_dismiss_dialogue()
	_check.call(GameState.has_flag("flag_prologue_completed"), "Restored farewell completes exactly once")
	print("M4: wind dials, hidden badge, physical bridge, guardian retry and west gate passed")
