extends "res://tests/integration/main_scene_suite.gd"

var _check: Callable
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
	_main.audio_path = saves._directory.path_join("test_audio.cfg")
	parent.add_child(_main)
	_world = _main.world_map
	_ui = _main.battle_ui
	await _test_gate_and_road()
	await _test_roaming()
	await _test_victory()
	_test_save_and_escape()
	await _test_wind_puzzle()
	await _test_survey_plate()
	await _test_defeat()
	await _test_guardian_retry()
	await _test_farewell()
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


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
	await _move_to(Vector2(1378, 624))
	_check.call(_main.dialogue_box.is_dialogue_active() and GameState.current_room_id == GameConstants.TOWN_ROOM_ID, "Locked exit gives a hint")
	_dismiss_dialogue()
	await _move_to(Vector2(1378, 624))
	_check.call(GameState.can_player_move(), "Standing in a locked gate does not repeat the hint")
	await _move_to(Vector2(1320, 624))
	await _move_to(Vector2(1378, 624))
	_check.call(_main.dialogue_box.is_dialogue_active(), "Immediate re-entry gives the locked gate hint again")
	_dismiss_dialogue()
	await _move_to(Vector2(1174, 312))
	_world.entities_layer.get_node("Obj_pickle_jar_01").interact()
	_dismiss_dialogue()
	_check.call(GameState.has_flag("flag_seen_pickle_seal"), "Actual pickle jar dialogue unlocks east gate")
	var checkpoint: Dictionary = _main.save_system.read_slot(GameConstants.AUTO_SLOT)
	_check.call(checkpoint.get("data", {}).get("inspect_counts", {}).get("pickle_jar_01") == 1, "Milestone autosave includes the visit that found the seal")
	_check.call(GameState.resolve_default_interaction("pickle_jar_01").stage_index == 1, "Return to the jar without replaying the first clue")
	var pages: int = GameState.journey_progress().papers.size()
	_world.entities_layer.get_node("Obj_pickle_jar_01").interact()
	_check.call(_main.dialogue_box.text_label.get_parsed_text() == DataManager.interactables.pickle_jar_01.default[1].lines[0].text, "Second visit plays the short follow-up")
	_dismiss_dialogue()
	_check.call(GameState.get_inspect_count("pickle_jar_01") == 2 and GameState.journey_progress().papers.size() == pages, "Revisits advance ordinary dialogue only")
	_check.call(GameState.room_guidance().get("pin") == "portal_to_windbell_road" and "往东出镇" in GameState.room_hint(), "East road marked after jar")
	var pose: Transform2D = _world.player.global_transform
	for x: int in [1072, 1104]:
		pose.origin = Vector2(x, 368)
		_check.call(not _world.player.test_move(pose, Vector2(0, 256)), "Both stair lanes connect to the east road")
	await _move_to(Vector2(1378, 624))
	_check.call(GameState.current_room_id == "room_windbell_road", "Enter Windbell Road through town exit")
	_check.call(_world.ground_layer.get_used_cells().size() == 540, "Complete 30 by 18 field")
	_check.call(not _world.entities_layer.has_node("Enemy_windmill_guardian") and GameState.current_encounter("windmill_guardian").is_empty(), "Guardian only lives inside the ruins")
	var skewers: int = GameState.get_item_count("roast_skewer")
	for i: int in range(2):
		_world.entities_layer.get_node("Obj_road_chest_01").interact()
		_dismiss_dialogue()
	_check.call(GameState.get_item_count("roast_skewer") == skewers + 2, "Road provisions awarded once")


func _test_roaming() -> void:
	var prior: Dictionary = GameState.to_save_dict()
	var enemy: FieldEnemy = _world.entities_layer.get_node("Enemy_road_grass")
	await _tree.physics_frame
	var start: Vector2 = enemy.position
	await _tree.physics_frame
	_check.call(enemy.visible and enemy.position != start, "Grass slime walks while exploring")
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	start = enemy.position
	await _tree.physics_frame
	_check.call(enemy.position == start, "Journal pauses roaming")
	_press(GameConstants.ACTION_CANCEL)
	await _move_to(enemy.position)
	_check.call(_ui.visible and _ui.battle.result().encounter_id == "road_grass", "Actual contact with moving enemy")
	if not _ui.visible:
		return
	var battle: BattleEngine = _ui.battle
	for turn: int in range(8):
		if _ui.menu == GameConstants.BattleMenu.RESULT:
			break
		_press(GameConstants.ACTION_INTERACT)
		_press(GameConstants.ACTION_INTERACT)
		await _wait_for_input()
	var missed: bool = not battle.result().rewards.has("gear")
	if missed:
		var details: Label = _ui.get_node("Finish/Panel/Details")
		_check.call("麦穗坠" in details.text and "再赢 4 场必得" in details.text, "First missed drop shows the remaining win limit")
	_press(GameConstants.ACTION_INTERACT)
	await _tree.physics_frame
	var save: Dictionary = _main.save_system.read_slot(0).data
	_check.call(save.gear_misses.get("wheat_pendant", 0) == int(missed), "Autosave includes only earned miss progress")
	_check.call(not enemy.visible and save.party_exp == 14 and save.gold == prior.gold + 16, "Patrol rewards saved")
	_check.call(not GameState.finish_battle(battle) and save.flags == prior.flags, "No double payment or story flag")
	_check.call(save.respawn_at.has("road_grass") and not GameState.encounter_ready("road_grass"), "Cooldown saved")
	GameState.from_save_dict(save)
	_check.call(GameState.begin_battle("road_grass", 1) == null, "Reload cannot bypass cooldown")
	await _move_to(Vector2(117, 381))
	save.world_minutes = save.respawn_at.road_grass
	GameState.from_save_dict(save)
	await _tree.physics_frame
	await _tree.physics_frame
	_check.call(not enemy.visible and GameState.can_player_move(), "No respawn on player")
	await _move_to(Vector2(180, 305))
	_check.call(enemy.visible and GameState.encounter_ready("road_grass"), "Returns when safe")
	_check.call(save.patrol_picks.has("road_grass") and enemy._lineup.size() == 2, "Saved roll replaces solo slime")
	_check.call(enemy._lineup == GameState.current_encounter("road_grass").enemies, "Respawn shows saved party")
	var roster: Array = enemy._lineup.duplicate()
	var picks: Dictionary = GameState.to_save_dict().patrol_picks
	_check.call(picks.road_grass == save.patrol_picks.road_grass, "Restore saved patrol index")
	var prior_misses: Dictionary = GameState.to_save_dict().gear_misses
	_check.call(prior_misses.get("wheat_pendant", 0) == int(missed), "Restore progress from the autosave before retreat")
	seed(170)
	await _move_to(enemy.position)
	start = enemy.position
	for turn: int in range(12):
		if _ui.menu == GameConstants.BattleMenu.RESULT:
			break
		_press(GameConstants.ACTION_MOVE_UP)
		_press(GameConstants.ACTION_INTERACT)
		await _wait_for_input()
	_check.call(_ui.battle.outcome == GameConstants.BattleOutcome.ESCAPED, "Can escape a returning slime")
	_press(GameConstants.ACTION_INTERACT)
	await _move_to(start + Vector2(35, 0))
	_check.call(GameState.can_player_move() and enemy.visible and enemy.position == start, "Retreat leaves room to walk away")
	_check.call(GameState.party_exp == 14 and GameState.gold == save.gold, "Retreat gives no loot")
	_check.call(GameState.to_save_dict().patrol_picks == picks and enemy._lineup == roster and GameState.current_encounter("road_grass").enemies == roster, "Retreat preserves roster")
	_check.call(GameState.to_save_dict().gear_misses == prior_misses, "Retreat preserves gear progress")
	await _move_to(Vector2(180, 305))
	_check.call(enemy.position != start, "Patrol resumes when player moves away")
	GameState.from_save_dict(prior)


func _test_victory() -> void:
	await _move_to(Vector2(420, 332))
	_check.call(_main.sound.music.current_id == "battle" and _main.sound.ambience.current_id.is_empty(), "Wild encounter suspends wind")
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
			_check.call("预计削盾 2" in _ui.hint.text and _ui.hint.theme_type_variation == &"AccentLabel", "Revealed weakness previews shield damage")
		_press(GameConstants.ACTION_INTERACT)
		await _wait_for_input()
	_check.call(_ui.menu == GameConstants.BattleMenu.RESULT and original.outcome == GameConstants.BattleOutcome.VICTORY, "Victory summary after four commands")
	var details: Label = _ui.get_node("Finish/Panel/Details")
	var rewards: HBoxContainer = _ui.get_node("Finish/Panel/Rewards")
	_check.call(rewards.visible and rewards.get_node("Experience/Book").texture == _ui.get_theme_icon("exp", &"Reward") and rewards.get_node("Experience/Amount").text == "+28 EXP", "Victory previews actual experience and book")
	_check.call(rewards.get_node("Currency/Coin").texture == _ui.get_theme_icon("gold", &"Reward") and rewards.get_node("Currency/Amount").text == "+32 G", "Victory previews actual currency and coins")
	var loot: HBoxContainer = _ui.get_node("Finish/Panel/Loot")
	var drops: Array = original.result().rewards.drops.keys()
	_check.call(loot.visible and loot.get_child_count() == drops.size() and "slime_gel" in drops, "Victory shows each drop once")
	for i: int in drops.size():
		_check.call(loot.get_child(i).texture == _ui.get_theme_icon(drops[i], &"Item"), "Victory item order")
	_check.call("28 / 167" in details.text and "SP 33/45" in details.text and "SP 16/30" in details.text, "Preview earned progress and each survivor")
	var preview: Dictionary = original.result().rewards.duplicate(true)
	preview.gear = {"id": "reed_bow", "tier": 2}
	_ui._show_loot(preview)
	_check.call(loot.get_child(-1).get_node("Quality").texture == _ui.get_theme_icon("tier_2", &"Quality"), "Loot displays its incoming quality before payout")
	var ribbon: PanelContainer = _ui.get_node("Finish/Rare")
	var title: Label = ribbon.get_node("Row/Title")
	_check.call(ribbon.visible and DataManager.get_item("reed_bow").name in title.text and "新装备" in title.text, "Rare find uses the actual item")
	_ui._process(0.8)
	_check.call(ribbon.visible and _ui.menu == GameConstants.BattleMenu.RESULT and _ui._shine == 1.0, "Glints stop without closing or advancing results")
	preview.gear.owned = true
	_ui._show_loot(preview)
	_check.call(not ribbon.visible, "Salvaged duplicate skips the celebration")
	preview.gear.upgrade = true
	_ui._show_loot(preview)
	_check.call(ribbon.visible and "品质提升" in title.text and _ui._shine == 0.0, "Rare upgrade restarts the reveal")
	preview.gear.tier = 1
	_ui._show_loot(preview)
	_check.call(not ribbon.visible, "Ordinary upgrade retains its quality frame only")
	_ui._show_loot(original.result().rewards)
	_check.call(not ribbon.visible, "No stale ribbon without a gear reward")
	_check.call(GameState.gold == before and GameState.party_exp == 0, "Payout waits for confirmation")
	_press(GameConstants.ACTION_INTERACT)
	await _tree.process_frame
	var auto: Dictionary = _main.save_system.read_slot(0).data
	_check.call(auto.flags.flag_road_slimes_defeated and auto.gold == before + 32 and auto.party_exp == 28, "Autosave includes settled reward and cleared marker")
	_check.call(_main.sound.music.current_id == "road" and _main.sound.ambience.current_id == "wind", "Victory restores road and wind")
	_check.call(_main.hud.visible and GameState.can_player_move() and _world.player.position == position, "Victory restores position and input")
	_check.call(not _world.entities_layer.has_node("Enemy_windbell_slimes"), "Defeated field enemy disappears")
	EventBus.battle_finished.emit(original)
	_check.call(GameState.gold == before + 32 and GameState.party_exp == 28, "Settlement is idempotent")
	_check.call(GameState.vitals.raine.sp == 33 and GameState.vitals.hilda.sp == 16, "Party SP persists")
	_check.call(auto.bestiary.wheat_slime == 2 and GameState.bestiary_entry("wheat_slime").defeated == 2, "Duplicate species counted once per individual even if settlement repeats")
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
	snapshot.bestiary = {}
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
	_check.call(_main.sound.music.current_id == "road", "Escape restores road music")
	_check.call(GameState.gold == before and not GameState.has_flag("flag_road_slimes_defeated"), "Escape grants nothing and leaves enemy")
	var auto: Dictionary = _main.save_system.read_slot(0).data
	_check.call(auto.bestiary.wheat_slime == 0 and GameState.bestiary_entry("wheat_slime").known, "Escape records a sighting without a kill")
	_check.call(auto.gold == before and not auto.flags.has("flag_road_slimes_defeated"), "Retreat autosave grants no reward or victory flag")
	for id: String in GameState.party_ids:
		var saved: Dictionary = auto.vitals.get(id, {})
		var current: Dictionary = GameState.vitals[id]
		_check.call(saved.get("hp") == current.hp and saved.get("sp") == current.sp, "Retreat saves HP/SP for %s" % id)
	_world.load_room("room_windbell_road")


func _portal(point: Vector2, destination: String) -> void:
	await _move_to(point)
	_check.call(GameState.current_room_id == destination, "Portal to " + destination)


func _bridge_blocked(x: float) -> bool:
	var pose: Transform2D = _world.player.global_transform
	pose.origin = Vector2(x, 406)
	return _world.player.test_move(pose, Vector2(0, -140))


func _ridge_path(points: PackedVector2Array) -> bool:
	var pose: Transform2D = _world.player.global_transform
	for i: int in range(1, points.size()):
		pose.origin = points[i - 1]
		if _world.player.test_move(pose, points[i] - pose.origin):
			return false
	return true


func _test_wind_puzzle() -> void:
	_check.call(not GameState.turn_wind_dial("ruin_wind_dial_l"), "Wind dial unavailable outside ruin")
	await _portal(Vector2(390, 193), "room_windbell_road")
	_check.call(_main.dialogue_box.is_dialogue_active() and "封路" in _main.dialogue_box.text_label.text, "Gate requires the seal")
	_dismiss_dialogue()
	await _portal(Vector2(816, 190), "room_old_windmill_ruin")
	_check.call(_bridge_blocked(416) and GameState.current_encounter("windmill_guardian").is_empty(), "Water blocks crossing and remote battle")
	_check.call(_world.entities_layer.has_node("Enemy_windmill_guardian"), "Guardian guards north bank")
	var approach: Vector2 = Vector2(416, 554)
	_check.call(_ridge_path([Vector2(416, 653), approach, Vector2(289, 534), Vector2(202, 529)]), "West court leads to the survey plate")
	_check.call(_ridge_path([approach, Vector2(543, 534), Vector2(649, 539)]), "East court leads to the hidden badge")
	for side: int in [-1, 1]:
		var x: int = 416 + side * 60
		_check.call(_ridge_path([approach, Vector2(x, 550), Vector2(x, 432), Vector2(416, 406)]), "Pass on either side of the stele")
	var mural: Interactable = _world.entities_layer.get_node("Obj_ruin_mural_01") as Interactable
	mural.interact()
	var riddle: String = _main.dialogue_box.text_label.text
	_check.call("朝阳" in riddle and "朝右" not in riddle, "First reading invites deduction")
	_dismiss_dialogue()
	var clue: Dictionary = GameState.resolve_path_action("ruin_mural_01", "inspect")
	_check.call(clue.success and "左盘迎北风" in clue.lines[0].text and "朝右" in clue.lines[0].text, "Survey gives both wind directions")
	for i: int in range(2):
		mural.interact()
		var answer: String = _main.dialogue_box.text_label.text
		_check.call("左盘朝上" in answer and "右盘朝右" in answer and _bridge_blocked(416), "Repeatable help never solves the puzzle")
		_dismiss_dialogue()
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
	_check.call(_main.sound._stream_cache.has("wind_dial"), "Turning the dial makes a click")
	await _tree.create_timer(float(DataManager.audio.bridge_delay) + 0.1).timeout
	_check.call(_main.sound._stream_cache.has("bridge"), "Bridge impact after the dial")
	_check.call(GameState.has_flag("flag_ruin_wind_puzzle_solved") and not _bridge_blocked(416) and _bridge_blocked(300), "Cross only on the bridge")
	_check.call(_ridge_path([Vector2(416, 406), Vector2(416, 244), Vector2(512, 202)]), "Walk between the eagle plinths to the guardian")
	_check.call(_ridge_path([Vector2(512, 221), Vector2(512, 276), Vector2(416, 276), Vector2(416, 390)]), "Clear return past the east plinth")
	dial.interact()
	mural.interact()
	_check.call("锁定" in _main.dialogue_box.text_label.text, "Bridge status takes priority over old clues")
	_dismiss_dialogue()
	await _portal(Vector2(416, 151), "room_old_windmill_ruin")
	_check.call(_main.dialogue_box.is_dialogue_active(), "Bronze door needs the seal")
	_dismiss_dialogue()
	await _portal(Vector2(416, 653), "room_windbell_road")
	await _portal(Vector2(816, 190), "room_old_windmill_ruin")
	_check.call(not _bridge_blocked(416) and GameState.has_flag("flag_ruin_badge_taken"), "Open bridge and chest persist after turning again and returning")


func _test_survey_plate() -> void:
	var before: Dictionary = GameState.to_save_dict()
	var plate: Interactable = _world.entities_layer.get_node("Obj_ruin_survey_plate") as Interactable
	var box: DialogueBox = _main.dialogue_box
	_world.player.restore_facing(GameConstants.DIRECTION_UP)
	await _move_to(Vector2(202, 529))
	_check.call(_world.player.get_current_target_summary().get("id") == plate.interactable_id, "Face the plate after lowering the bridge")
	_press(GameConstants.ACTION_PATH_ACTION)
	_press(GameConstants.ACTION_INTERACT)
	_check.call("一列" in box.text_label.text and not box.choice_detail.visible, "Survey explains the bearings without pressing any stud")
	_dismiss_dialogue()
	for pick: int in [-1, 0, 2, 3, 1]:
		_press(GameConstants.ACTION_INTERACT)
		if not box.choices_panel.visible:
			_press(GameConstants.ACTION_INTERACT)
		_check.call(box.choice_detail.visible and box.close_up.texture == plate.prop_sprite.texture and box.choices_panel.visible, "Read the same carving even with a follower in front")
		if pick < 0:
			_press(GameConstants.ACTION_CANCEL)
		else:
			for i: int in range(pick):
				_press(GameConstants.ACTION_MOVE_DOWN)
			_press(GameConstants.ACTION_INTERACT)
		if pick in [-1, 3]:
			_check.call(not box.is_dialogue_active(), "Leave without another page or a forced choice")
		_check.call(not box.choice_detail.visible and GameState.get_item_count("hawk_dividers") == 0, "No early equipment before the last line")
		_dismiss_dialogue()
		if pick != 1:
			_check.call(not GameState.get_interactable_summary(plate.interactable_id).is_exhausted and not GameState.has_flag("flag_ruin_dividers_found"), "Misses and leaving preserve the puzzle")
	_check.call(GameState.has_flag("flag_ruin_dividers_found") and plate.prop_sprite.texture.resource_path.ends_with("survey_plate_open.svg"), "The concealed compartment opens instantly")
	_check.call(GameState.get_item_count("hawk_dividers") == 1 and GameState.equipped == before.equipped, "Keep the badge equipped")
	_check.call(not _bridge_blocked(416) and GameState.region_progress == before.region_progress and GameState.gold == before.gold, "No bridge or progress side effects")
	var atk: int = GameState.equipped_stats("hilda").atk
	_check.call(GameState.equip("hawk_dividers", "hilda") and GameState.equipped_stats("hilda").atk == atk + 2, "Dividers grant attack only when worn")
	_check.call(_main.save_system.write_slot(2, GameState.to_save_dict()) == OK, "Save opened compartment")
	GameState.from_save_dict(_main.save_system.read_slot(2).data)
	_world.load_room("room_old_windmill_ruin")
	await _tree.physics_frame
	plate = _world.entities_layer.get_node("Obj_ruin_survey_plate") as Interactable
	plate.interact()
	_check.call(plate.prop_sprite.texture.resource_path.ends_with("survey_plate_open.svg") and "赶路的人" in box.text_label.text, "Restore the open plate and its inscription")
	_dismiss_dialogue()
	_check.call(GameState.get_item_count("hawk_dividers") == 1 and GameState.equipped.get("hawk_dividers") == "hilda", "No repeat payout across saves")
	GameState.from_save_dict(before)
	_world.load_room("room_old_windmill_ruin")
	await _tree.physics_frame
	_check.call(not GameState.has_flag("flag_ruin_dividers_found") and GameState.get_item_count("hawk_dividers") == 0, "Earlier save keeps the optional puzzle available")


func _test_defeat() -> void:
	var snapshot: Dictionary = GameState.to_save_dict()
	snapshot.vitals = {"raine": {"hp": 1, "sp": 4}, "hilda": {"hp": 1, "sp": 5}}
	GameState.from_save_dict(snapshot)
	var before: int = GameState.gold
	var original_camera: Vector2 = _world.player.camera.position
	await _move_to(Vector2(512, 202))
	_check.call(not _world._convoy.visible and _world._stage.has_node("prop1"), "Convoy hands off to moving carts")
	_check.call(_world._stage != null and _world._stage.has_node("npc_roland") and not _world.player.anim_sprite.visible, "Roland blocks the carts without moving the player")
	_check.call(_main.sound.music.current_id == "ruin" and _main.sound.music.duck < 1.0, "Intro ducks ruin music before fight")
	_check.call(_main.dialogue_box.is_dialogue_active() and not _ui.visible, "Guardian plays intro before battle")
	_dismiss_dialogue()
	_check.call(_world._stage == null and _world.player.camera.position == original_camera, "Restore camera before combat")
	_check.call(GameState.has_flag("flag_roland_headed_to_ruin"), "Guard scene recorded")
	_check.call(_main.sound.music.current_id == "guardian" and _main.sound.music.duck == 1.0, "Guardian switches only after intro")
	_check.call(_ui.visible and _ui.battle.escape_chance() == 0.0, "Guardian contact starts a forced battle")
	if not _ui.visible:
		return
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_INTERACT)
	await _wait_for_input()
	_check.call(_ui.menu == GameConstants.BattleMenu.RESULT and _ui.battle.outcome == GameConstants.BattleOutcome.DEFEAT, "Guardian sweep defeats weakened team")
	_check.call(not _ui.get_node("Finish/Panel/Rewards").visible and not _ui.get_node("Finish/Panel/Loot").visible, "No stale victory rewards on defeat")
	_press(GameConstants.ACTION_INTERACT)
	await _tree.process_frame
	_check.call(_main.sound.music.current_id == "town" and _main.sound.ambience.current_id == "birds", "Defeat restores town instead of ruins")
	_check.call(GameState.current_room_id == GameConstants.TOWN_ROOM_ID and _world.player.position == Vector2(592, 594), "Defeat returns to stone well")
	var auto: Dictionary = _main.save_system.read_slot(0).data
	_check.call(auto.current_room_id == GameConstants.TOWN_ROOM_ID and auto.gold == before - 10 and auto.vitals.is_empty(), "Defeat saves after revival")
	_check.call(GameState.vitals.is_empty() and GameState.gold == before - 10 and GameState.can_player_move(), "Revive party and charge tea")
	_check.call(GameState.to_save_dict().bestiary.windmill_golem == 0, "Defeat records the guardian without a victory")
	_check.call(not GameState.has_flag("flag_boss_windmill_defeated") and GameState.get_inspect_count("road_chest_01") == 2, "Defeat preserves chest and boss")


func _survey_input() -> void:
	var box: DialogueBox = _main.dialogue_box
	var chart: BridgeSurvey = box.survey
	var page: int = box._line_index
	var before: Dictionary = GameState.to_save_dict()
	_check.call(chart.selected == 0 and not GameState.can_player_move(), "Survey starts on the old bridge in dialogue mode")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(chart.selecting and not chart._note.is_empty(), "Old bridge gives feedback, no accidental skip")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(chart.selected == 1 and chart.selecting and not chart._note.is_empty(), "Shoal is not a crossing")
	_press(GameConstants.ACTION_CANCEL)
	_press(GameConstants.ACTION_SAVE_MENU)
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	_check.call(chart._note == chart._chart.hint and not _main.save_menu.visible and not _main.book_reader_ui.visible, "Hint keeps survey modal")
	_press(GameConstants.ACTION_MOVE_LEFT)
	_check.call(chart.selected == 0 and chart._note.is_empty() and box._line_index == page, "Can reposition pen without changing page")
	_check.call(GameState.to_save_dict() == before, "Looking for a crossing costs nothing")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(not chart.drawing and box._line_index == page + 1 and chart.tracing == 1 and not chart.selecting, "Correct site first uncovers the window")
	_check.call(not GameState.has_flag("flag_prologue_seal_obtained") and GameState.get_item_count("green_wind_seal") == 0, "Drawing never grants the seal")


func _finish_scene(last_prompt: String, expected_surveys: int = 0) -> void:
	var box: DialogueBox = _main.dialogue_box
	var lines: int = box._lines.size()
	var surveys: int = 0
	for i: int in range(lines):
		if box.survey.selecting:
			surveys += 1
			_survey_input()
			continue
		if box.text_label.visible_characters >= 0:
			_press(GameConstants.ACTION_INTERACT)
		if box.survey.tracing == 2:
			_check.call("松开纸角" in box.continue_label.text and not box.survey.drawing, "Wait for release after Hilda folds the tracing")
			_press(GameConstants.ACTION_INTERACT)
			_check.call(box.survey.drawing and box.survey.selected == 2, "Ink stays on the confirmed site")
		if i == lines - 1:
			_check.call(last_prompt in box.continue_label.text, "Scene boundary prompt: " + last_prompt)
		_press(GameConstants.ACTION_INTERACT)
	_check.call(not box.survey.visible and surveys == expected_surveys, "Exactly one chart before the handoff")


func _test_guardian_retry() -> void:
	var original_camera: Vector2 = _world.player.camera.position
	_check.call(not _world.entities_layer.has_node("Npc_npc_roland"), "Roland stays on the road after defeat")
	_world.load_room("room_windbell_road")
	await _portal(Vector2(816, 190), "room_old_windmill_ruin")
	_check.call(not _bridge_blocked(416), "Defeat never resets bridge")
	_check.call(_world._convoy.visible and _world._convoy.get_node("prop0").position == Vector2(506, 232) and _world._convoy.has_node("npc_roland"), "Retry restores the parked convoy")
	await _move_to(Vector2(512, 202))
	_check.call(_ui.visible and not _main.dialogue_box.is_dialogue_active(), "Retry skips intro")
	if not _ui.visible:
		return
	var before: int = GameState.gold
	var drums: bool = false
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
		drums = drums or _main.sound.music._wanted > 0
	_check.call(drums and _main.sound.music._wanted == 0, "Guardian impacts request percussion until the results screen")
	_check.call(_ui.battle.outcome == GameConstants.BattleOutcome.VICTORY, "Retry wins against guardian")
	_press(GameConstants.ACTION_INTERACT)
	var settled: Dictionary = _main.save_system.read_slot(0).data
	_check.call(settled.flags.has("flag_boss_windmill_defeated") and not settled.flags.has("flag_bridge_redrawn") and not settled.flags.has("flag_prologue_seal_obtained"), "Checkpoint precedes bridge redraw")
	_check.call(_main.dialogue_box.is_dialogue_active() and not GameState.can_player_move(), "Redraw the bridge after payout")
	var redraw: Array = _main.dialogue_box._lines.duplicate()
	_finish_scene("结束", 1)
	_check.call(not redraw.is_empty() and GameState.has_flag("flag_bridge_redrawn") and not GameState.has_flag("flag_prologue_seal_obtained"), "Bridge redraw completes before returning to Wheat Town")
	_check.call(GameState.equipped == {"windmill_badge": "raine"} and GameState.get_item_count("green_wind_seal") == 0 and GameState.get_item_count("cartographer_goggles") == 0, "Only hidden badge is held before returning to town for the seal")
	_check.call(_main.sound.music.current_id == "ruin" and _main.sound.music.duck == 1.0, "Resume ruin music after redrawing the bridge")
	_check.call(_world._stage == null and _world.player.anim_sprite.visible and _world.player.camera.position == original_camera, "Restore exploration after bridge redraw")
	_check.call("回麦穗镇" in _main.hud.room_sub_label.text, "HUD points back to Wheat Town for the seal handoff")
	_world.load_room(GameConstants.TOWN_ROOM_ID)
	await _tree.process_frame
	_check.call(_main.dialogue_box.is_dialogue_active() and _world._stage != null and _world._stage.has_node("npc_uncle_ba"), "Returning to Wheat Town triggers the yard seal handoff")
	_check.call(_main.sound.music.current_id == "seal", "Town seal handoff uses story music")
	_finish_scene("结束")
	_check.call(_main.sound._stream_cache.has("seal_resonance"), "Compass contact triggers resonance")
	var saved: Dictionary = _main.save_system.read_slot(0).data
	_check.call(saved.flags.has("flag_prologue_seal_obtained") and saved.equipped.size() == 2 and saved.gold == before + 80, "Seal and gear commit after town handoff")
	_check.call(GameState.progression("raine").exp == int(saved.party_exp) + 122 and GameState.progression("hilda").stats.level == 4, "Real handoff applies level and story EXP")
	_check.call("Lv.4" in _main.hud.party_label.text, "HUD reflects level 4 after handoff")
	_check.call(_world.entities_layer.has_node("Npc_npc_roland"), "Roland returns to the square")
	var jar: Interactable = _world.entities_layer.get_node("Obj_pickle_jar_01") as Interactable
	var jar_art: Dictionary = DataManager.get_interactable("pickle_jar_01")
	_check.call(jar_art.sprite_path != jar_art.sprite_variant.path and jar.prop_sprite.texture.resource_path == jar_art.sprite_variant.path and jar.prop_sprite.texture.resource_path.ends_with("/pan_jar.png"), "Pan replaces seal")
	_check.call("锅柄" in GameState.resolve_default_interaction("pickle_jar_01").entry.lines[0].text, "Pan revisit")
	var inspect: Dictionary = GameState.resolve_path_action("pickle_jar_01", "inspect")
	_check.call(inspect.success, "Jar inspection remains available")
	GameState.apply_actions_batch(inspect.actions)
	_check.call("codex_pickle_jar" in GameState.unlocked_codex, "Late jar codex")
	_world.load_room("room_old_windmill_ruin")
	await _tree.process_frame
	await _portal(Vector2(416, 151), "room_wind_cellar")
	_check.call(not _world.entities_layer.get_node("Enemy_cellar_star").visible, "No hare before three wins")
	for side: int in [-1, 1]:
		var x: int = 544 + 224 * side
		var wing: int = 544 + 400 * side
		_check.call(_ridge_path([Vector2(544, 687), Vector2(544, 727), Vector2(x, 727), Vector2(x, 156), Vector2(544, 156)]), "Continuous route to the north hall")
		_check.call(_ridge_path([Vector2(x, 344), Vector2(wing, 344), Vector2(wing, 202)]), "Both side patrols reachable")
		_check.call(_ridge_path([Vector2(x, 534), Vector2(544, 534), Vector2(544, 402)]), "Reach the lion")
	await _portal(Vector2(544, 750), "room_old_windmill_ruin")
	_check.call(_world.player.position == Vector2(416, 208) and GameState.can_player_move(), "Return to the safe side of the door")
	_world.load_room("room_windbell_road")
	await _tree.process_frame
	_check.call(not _main.dialogue_box.is_dialogue_active() and GameState.get_item_count("cartographer_goggles") == 1 and GameState.gold == before + 80, "No repeat payouts")


func _sign_register() -> void:
	var book: Passbook = _main.dialogue_box.register
	var shown: Array[int] = []
	for i: int in 48:
		if not _main.dialogue_box.is_dialogue_active():
			break
		if book.visible:
			shown.append(book.page)
			_press(GameConstants.ACTION_CANCEL)
			_check.call(book.visible and not GameState.has_flag("flag_prologue_completed"), "Cannot close unsigned register")
			if book.page in [GameConstants.Register.TOWN, GameConstants.Register.KITCHEN]:
				_press(GameConstants.ACTION_INTERACT)
				_check.call(book.wrong and book.visible, "Home address cannot sign the party")
				var y: int = 260 if book.page == GameConstants.Register.TOWN else 340
				var hover := InputEventMouseMotion.new()
				hover.position = Vector2(390, y)
				hover.relative = Vector2.RIGHT
				_main.get_viewport().push_input(hover, true)
				_check.call(book.choice == 1 and not book.wrong, "Hover previews the second address")
				book.pick(Vector2(300, y))
				_check.call(book.choice == 1 and not book.wrong, "Gap between addresses does not submit")
				_press(GameConstants.ACTION_MOVE_RIGHT)
			if book.page == GameConstants.Register.TITLE:
				_press(GameConstants.ACTION_INTERACT)
				_check.call(book.visible and not GameState.has_flag("flag_prologue_completed"), "Title plays before rewards")
				book._process(2.6)
		_press(GameConstants.ACTION_INTERACT)
	_check.call(shown == range(9), "Turn, fill destination, countersign and see title")


func _test_farewell() -> void:
	_check.call(GameState.equipped.get("windmill_badge") == "raine" and not GameState.equipped.has("cartographer_goggles"), "Handoff respects equipped accessory")
	_check.call(GameState.equip("cartographer_goggles", "raine") and not GameState.equipped.has("windmill_badge"), "Swap accessory without affecting resonance")
	var inventory: Dictionary = GameState.inventory.duplicate(true)
	await _portal(Vector2(473, 193), "room_west_border_gate")
	_check.call(_main.dialogue_box.is_dialogue_active() and _world._stage != null and not GameState.has_flag("flag_prologue_completed"), "Farewell begins before completion")
	var checkpoint: Dictionary = _main.save_system.read_slot(0).data
	_check.call(checkpoint.current_room_id == "room_west_border_gate" and not checkpoint.flags.has("flag_prologue_completed"), "Pre-farewell save")
	_sign_register()
	var saved: Dictionary = _main.save_system.read_slot(0).data
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	var book: BookReaderUI = _main.book_reader_ui
	book.journey_btn.pressed.emit()
	_check.call(book.list_vbox.get_child_count() == 10 and "回访" in book.detail_body.get_parsed_text(), "Goal and nine papers at the gate")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_check.call("第一条风信" in book.detail_title.text and "背地图筒" in book.detail_body.get_parsed_text(), "Signed page can be read in the journal")
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	_check.call(saved.flags.has("flag_prologue_completed") and GameState.inventory == inventory and GameState.can_player_move(), "Farewell saves without spending food")
	await _portal(Vector2(384, 490), "room_windbell_road")
	await _portal(Vector2(816, 190), "room_old_windmill_ruin")
	_world.player.restore_facing(GameConstants.DIRECTION_UP)
	await _move_to(Vector2(202, 529))
	_press(GameConstants.ACTION_INTERACT)
	if not _main.dialogue_box.choices_panel.visible:
		_press(GameConstants.ACTION_INTERACT)
	_check.call(_main.dialogue_box.choice_detail.visible, "Still solvable after farewell without surveying")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_dismiss_dialogue()
	_check.call(GameState.get_item_count("hawk_dividers") == 1 and GameState.equipped.get("cartographer_goggles") == "raine", "Late pickup respects existing goggles")
	_check.call(GameState.get_interactable_summary("ruin_survey_plate").is_exhausted and GameState.has_flag("flag_prologue_completed"), "First-try solution immediately changes the marker")
	await _portal(Vector2(416, 653), "room_windbell_road")
	await _portal(Vector2(423, 193), "room_west_border_gate")
	_check.call(not _main.dialogue_box.is_dialogue_active() and _world._stage == null, "Revisiting gate skips farewell")
	_world.entities_layer.get_node("Obj_gate_milestone").interact()
	_check.call(_main.dialogue_box.register.visible and _main.dialogue_box.register.page == GameConstants.Register.READ, "Signed page remains at gate")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.can_player_move() and GameState.get_item_count("cartographer_goggles") == 1, "Read-only revisit")
	var revisit: Dictionary = GameState.resolve_default_interaction("road_chest_01").entry
	_check.call("筷子" in revisit.lines.back().text and revisit.get("actions", []).is_empty(), "Chopsticks after taking provisions")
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
	_check.call(_main.title_screen.visible and not _main.save_menu.visible, "Gate checkpoint opens at the title")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_main.save_menu.visible and _main.save_menu.selected == 0, "Gate auto slot available on startup")
	_press(GameConstants.ACTION_INTERACT)
	for frame: int in range(6):
		await _tree.physics_frame
	_check.call(_main.dialogue_box.is_dialogue_active() and not GameState.has_flag("flag_prologue_completed"), "Loading gate checkpoint resumes farewell")
	_sign_register()
	_check.call(GameState.has_flag("flag_prologue_completed"), "Restored farewell completes exactly once")
	_check.call(GameState.study_plan("raine").left == 4, "Restored farewell grants one point")
	print("M4: wind dials, survey plate, hidden badge, physical bridge, guardian retry and west gate passed")
