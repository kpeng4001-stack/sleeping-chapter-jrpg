extends "res://tests/integration/main_scene_suite.gd"

var _tree: SceneTree
var _check: Callable
var _world: WorldMap
var _sketches: Array[String] = []


func run(parent: Node, check: Callable, saves: SaveSystem) -> void:
	_tree = parent.get_tree()
	_check = check
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	save.party_exp = 45
	save.vitals = {"raine": {"hp": 1, "sp": 0}, "hilda": {"hp": 6, "sp": 1}}
	save.current_room_id = "room_copper_forge"
	for flag: String in [GameConstants.INTRO_DONE_FLAG, GameConstants.TOWN_INTRO_DONE_FLAG, "flag_prologue_seal_obtained", GameConstants.SIGNED_PASS]:
		save.flags[flag] = true
	GameState.from_save_dict(save)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	_main.audio_path = saves._directory.path_join("test_audio.cfg")
	parent.add_child(_main)
	_world = _main.world_map
	await _tree.process_frame
	_check.call(GameState.quest_log().main.done and "工坊" in GameState.journey_progress().goal, "Old signed saves point to the workshop")
	_expect_profiles("过路簿", "砸瘪", "embarrassed")
	var sound: SfxPlayer = _main.sound
	_check.call(sound.music.current_id == "canyon" and sound.ambience.current_id == "furnace", "Signed save starts in the foundry soundscape")
	var voice: int = sound.music._active
	await _move(Vector2(63, 305))
	_check.call(sound.music._active == voice and sound.ambience.current_id == "pipes", "Shift room keeps the tune and replaces the furnace with distant pipes")
	_check.call(GameState.current_room_id == "room_red_shift" and _main.dialogue_box.is_dialogue_active(), "Workshop leads to Mia")
	_expect_stage(false)
	_read()
	_check.call(_sketches == ["lunchbox"], "Mia recognizes the drawing on the gate copy")
	_expect_field()
	_check.call(GameState.journey_progress().current == "lunchboxes" and not GameState.quest_log().main.done, "Start chapter at the shift room")
	_expect_profiles("过路簿", "门轴", "embarrassed")
	await _move(Vector2(70, 258))
	_check.call(GameState.current_room_id == "room_red_shift" and _main.dialogue_box.is_dialogue_active(), "Count the boxes first")
	_read()
	await _talk("Obj_canyon_boxes", "flag_ch1_boxes")
	await _move(Vector2(70, 258))
	_check.call(GameState.current_room_id == "room_iron_pot", "Tavern opens")
	var pot: Node2D = _world.entities_layer.get_node("Obj_canyon_pot")
	var glow: Array[Node] = _world.lights_layer.get_children()
	_check.call(glow.any(func(lamp: PointLight2D) -> bool: return lamp.position.distance_to(pot.position) < 20.0), "Light falls at the soup pot")
	await _talk("Obj_canyon_valve")
	await _move(Vector2(70, 258))
	_check.call(GameState.current_room_id == "room_iron_pot" and _main.dialogue_box.is_dialogue_active(), "No steam vent before hearing the signal")
	_read()
	var taps: Array[String] = []
	var collect: Callable = func(key: String, _db: float) -> void:
		if key in ["pipe_call", "pipe_last", "lid_reply"]:
			taps.append(key)
	EventBus.sfx_requested.connect(collect)
	await _talk("Obj_canyon_pot", "flag_ch1_signal")
	EventBus.sfx_requested.disconnect(collect)
	_check.call(taps == ["pipe_call", "pipe_last", "lid_reply"], "Read through both triples, seventh knock and reply once")
	_check.call(GameState.vitals.is_empty(), "Soup restores the injured party before going underground")
	await _move(Vector2(70, 258))
	_check.call(GameState.current_room_id == "room_iron_pot" and "左下角" in _main.dialogue_box.text_label.get_parsed_text(), "After the signal, direct a blocked player to the valve")
	_read()
	var before: int = GameState.get_item_count("roast_skewer")
	await _talk("Obj_canyon_valve", "flag_ch1_valve")
	await _talk("Obj_canyon_valve")
	_check.call(GameState.get_item_count("roast_skewer") == before + 5, "Issue the rescue supplies only once")
	await _move(Vector2(70, 258))
	await _ride()
	_expect_field()
	_check.call(GameState.has_flag("flag_ch1_track") and GameState.get_region_progress("red_canyon") == 60, "Track scene and three milestones")
	_check.call(saves.read_slot(GameConstants.AUTO_SLOT).data.flags.get("flag_ch1_track", false), "Autosave after crossing")
	_main._resume_room_story()
	_check.call(not _main.dialogue_box.is_dialogue_active(), "Restoring the hall after crossing skips the switch")
	await _rescue(saves)
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _expect_profiles(raine: String, hilda: String, mood: String) -> void:
	var book: BookReaderUI = _main.book_reader_ui
	book.open_journal(GameConstants.STATUS_PAGE)
	var status: HeroStatus = book._status
	_check.call(status.is_visible_in_tree() and raine in status._bio and "塞恩" not in status._bio, "Raine records only known clues " + raine)
	status._turn(1)
	_check.call(hilda in status._bio and status._portrait == DataManager.get_portrait_texture("hilda", mood), "Hilda recalls " + hilda)
	_check.call(GameState.has_flag("flag_ch1_arrived") or "米娅" not in status._bio, "The signature shows the dent before Mia explains it")
	_check.call(("后门" in status._bio) == GameState.has_flag("flag_ch1_completed"), "Mia's overnight wait stays private until supper")
	_check.call("后门" not in DataManager.characters.hilda.bio, "Showing a profile preserves the initial biography")
	book.close_journal()


func _expect_codex() -> void:
	var book: BookReaderUI = _main.book_reader_ui
	book.open_journal(1)
	book._show_codex_detail("codex_mia")
	_check.call(book._illustration.is_visible_in_tree() and book._illustration.texture == DataManager.get_portrait_texture("mia"), "Mia has her own portrait")
	_check.call("23 岁" in book.detail_meta.text and "红烟堡" in book.detail_meta.text and "七口锅" in book.detail_meta.text, "Her profile accompanies the original subtitle")
	book._show_codex_detail("codex_blaze_seal")
	_check.call(not book._illustration.visible and book._illustration.texture == null and "23 岁" not in book.detail_meta.text, "Non-person entries clear portrait and biography")
	book.close_journal()


func _ride() -> void:
	var scene: Node2D = _world._stage
	_check.call(scene != null and scene.has_node("railcar/raine") and scene.has_node("railcar/hilda") and scene.has_node("saen"), "Two riders meet the masked operator")
	if scene == null or not scene.has_node("railcar"):
		_read()
		return
	var car: Node2D = scene.get_node("railcar")
	var rider: AnimatedSprite2D = car.get_node("hilda")
	var seat: Vector2 = rider.position
	var box: DialogueBox = _main.dialogue_box
	var speeches: int = 0
	for i: int in 36:
		if not box.is_dialogue_active() or box._sketch == "tickets":
			break
		if not box._is_typing and box.speaker_label.text == "白瓷面具":
			speeches += 1
			var face: Texture2D = DataManager.get_portrait_texture("saen", "serious" if speeches == 1 else "sweat")
			_check.call(box.portrait_rect.texture == face and box.portrait_rect.flip_h, "Mask changes expression on the far side")
			if speeches == 2:
				var lever: Node2D = scene.get_node("points")
				_check.call(lever.position.x < 192 and car.position.y < lever.position.y, "Even on fast-forward the turnout clears before the cart")
		_check.call("塞恩" not in box.speaker_label.text, "Keep the operator anonymous until Frost")
		box.click_text()
	_check.call(speeches == 2 and box._sketch == "tickets", "See the operator twice before the tickets fall")
	await _tree.create_timer(0.75).timeout
	var points: Node2D = scene.get_node("points")
	_check.call(points.position.x < 192 and car.position.y > points.position.y and rider.position == seat, "Open turnout and carry both riders through rapid page turns")
	_check.call(not GameState.has_flag("flag_ch1_track"), "Wait for the last line before completing the descent")
	_read()
	_check.call(_sketches == ["tickets"], "Find three stubs on the rescue cart")


func _expect_stage(mia_enters: bool) -> void:
	var scene: Node2D = _world._stage
	_check.call(scene != null and not _world.player.anim_sprite.visible and not _world.follower.anim_sprite.visible, "Replace both travelers for staging")
	if scene != null:
		_check.call(scene.has_node("raine") and scene.has_node("hilda"), "Both travelers appear in the scene")
		_check.call(scene.has_node("npc_mia") == mia_enters, "Only bring Mia downstairs after the pressure falls")


func _expect_field() -> void:
	_check.call(_world._stage == null and _world.player.anim_sprite.visible and _world.follower.anim_sprite.visible, "Restore both travelers and release the stage")


func _move(point: Vector2) -> void:
	await _tree.create_timer(0.61).timeout
	_world.player.reset_trail(point)
	for i: int in 5:
		await _tree.physics_frame


func _read(expect_loan: bool = false) -> void:
	var initial: Node2D = _world._stage
	var loan_pending: bool = expect_loan
	_sketches.clear()
	var box: DialogueBox = _main.dialogue_box
	for i: int in 50:
		if not box.is_dialogue_active():
			if expect_loan:
				_check.call(not loan_pending, "The loan follows the seven rescues")
				_check.call(_sketches == ["prints"], "Seven prints appear when the shift record is corrected")
			return
		if not box._sketch.is_empty() and not box._is_typing:
			_sketches.append(box._sketch)
		if loan_pending and _world._stage != initial:
			_expect_stage(true)
			loan_pending = false
		_press(GameConstants.ACTION_INTERACT)
	_check.call(false, "Conversation stalled")


func _talk(id: String, flag: String = "") -> void:
	var obj: Node2D = _world.entities_layer.get_node_or_null(id)
	_check.call(obj != null, "Object exists " + id)
	if obj == null:
		return
	_world.player.reset_trail(obj.position + Vector2(0, 29))
	for i: int in 4:
		await _tree.physics_frame
	_check.call(_world.player.try_interact(), "Reach " + id)
	if flag == "flag_ch1_completed":
		_expect_stage(true)
		_check.call(not obj.visible, "Supper replaces the standing guard with the staged captain")
	_read()
	if flag == "flag_ch1_completed":
		_expect_field()
		_check.call(obj.visible, "Mia returns to duty after supper")
	if not flag.is_empty():
		_check.call(_main.save_system.read_slot(GameConstants.AUTO_SLOT).data.flags.get(flag, false), "Autosave " + flag)


func _fight(battle: BattleEngine) -> bool:
	for i: int in 40:
		if battle.outcome != GameConstants.BattleOutcome.ACTIVE:
			break
		var slot: int = battle.current_actor()
		var actor: Dictionary = battle.unit(slot)
		if actor.enemy:
			battle.enemy_step()
			continue
		var skill: String = "skill_gale_shot" if slot == 0 else "skill_iron_bash"
		var target: int = 2 if battle.unit(2).hp > 0 else 3
		var boost: int = mini(3, actor.bp) if battle.unit(target).shield == 0 else 0
		if battle.act(GameConstants.BattleAction.SKILL, target, skill, boost).is_empty():
			battle.act(GameConstants.BattleAction.ATTACK, target, "", boost)
	return battle.outcome == GameConstants.BattleOutcome.VICTORY


func _rescue(saves: SaveSystem) -> void:
	for id: String in ["canyon_bells", "canyon_kiln", "canyon_rail"]:
		_check.call(not _world.entities_layer.has_node("Enemy_" + id) and GameState.begin_battle(id, 0) == null, "Keep the rescue route clear of " + id)
	var setup: Dictionary = GameState.get_battle_setup("ember_colossus")
	_check.call(setup.heroes.size() == 2 and setup.heroes[0].stats.level == 4 and setup.foes[0].max_shield == 6, "Minimum route with two heroes and no optional fights")
	for i: int in 64:
		_check.call(_fight(BattleEngine.new(setup, i)), "Break with bow then boost, seed %d" % i)
	await _move(Vector2(284, 246))
	_expect_stage(false)
	_read()
	_expect_field()
	var ui: BattleUI = _main.battle_ui
	_check.call(ui.visible and GameState.has_flag("flag_ch1_brace"), "Meet the colossus")
	_check.call(_main.sound.music.current_id == "colossus" and _main.sound.ambience.current_id.is_empty(), "Colossus march replaces the furnace")
	if not ui.visible:
		return
	if not await _retry_colossus(saves, ui):
		return
	var checkpoint: Dictionary = saves.read_slot(GameConstants.AUTO_SLOT).data
	_check.call(checkpoint.flags.get("flag_ch1_giant", false) and not checkpoint.flags.has("flag_ch1_seal_obtained"), "Victory saved before the loan")
	_expect_stage(false)
	_read(true)
	_expect_field()
	_check.call(_main.sound.music.current_id == "canyon" and _main.sound.ambience.current_id == "furnace", "Restore the hall after the loan")
	_check.call(_main.sound.music._wanted == 1, "Borrowing the seal unlocks the canyon percussion")
	_check.call(GameState.has_flag("flag_ch1_seal_obtained") and not GameState.has_flag("flag_ch1_completed"), "Supper remains a separate visit")
	_check.call(GameState.get_item_count("blaze_wind_seal") == 1 and "codex_blaze_seal" in GameState.unlocked_codex and "codex_steam_colossus" in GameState.unlocked_codex, "Loan grants blaze wind seal and codex entries")
	GameState.from_save_dict(checkpoint)
	_world.load_room("room_ember_hall")
	await _tree.process_frame
	_main._resume_room_story()
	_expect_stage(false)
	_read(true)
	_expect_field()
	_check.call(GameState.has_flag("flag_ch1_seal_obtained") and GameState.get_item_count("blaze_wind_seal") == 1 and GameState.gold == checkpoint.gold and GameState.get_region_progress("red_canyon") == 80, "Reload completes the loan without second payout")
	_expect_profiles("道岔", "三十六班", "serious")
	await _move(Vector2(506, 258))
	await _talk("Obj_canyon_rolls")
	_check.call(_sketches == ["tickets"], "Compare the unclaimed stubs at the bread rack")
	await _move(Vector2(506, 258))
	_check.call(GameState.current_room_id == "room_red_shift" and "upstairs" not in GameState.quest_log(), "Return to Mia")
	await _talk("Npc_npc_mia", "flag_ch1_completed")
	await _talk("Npc_npc_mia")
	_check.call(GameState.vitals.is_empty(), "Shared supper restores both heroes")
	_check.call("codex_mia" in GameState.unlocked_codex and "skit_rail_grill" in GameState.unlocked_skits, "Chapter 1 completion unlocks Mia codex and rail grill skit")
	_expect_profiles("辣油", "头一站", "happy")
	_expect_codex()
	var tasks: Dictionary = GameState.quest_log()
	_check.call(tasks.main.done and "upstairs" in tasks and "late_supper" in tasks and "letter_canyon" in tasks and GameState.get_region_progress("red_canyon") == 100, "Supper opens both tales and Joe's second letter without Greenfield prerequisites")
	await _test_canyon_collections()
	_check.call(GameState.journey_progress().papers.size() == 12 and GameState.party_ids.size() == 2, "Three keepsakes, Mia stays on duty")
	await _move(Vector2(506, 258))
	_check.call(GameState.current_room_id == "room_copper_forge", "Workshop remains accessible")
	_world.load_room("room_ember_hall")
	await _tree.process_frame
	_check.call(_world.entities_layer.has_node("Enemy_canyon_bells") and not _world.entities_layer.has_node("Enemy_ember_colossus"), "Revisits offer repeatable trials without replaying the boss")
	var after_supper: Dictionary = GameState.to_save_dict()
	var moves: Dictionary = {"canyon_kiln": ["valve_snap", "slag_splash"], "canyon_rail": ["rail_rush", "crystal_roll"]}
	for id: String in moves:
		_check.call(_world.entities_layer.has_node("Enemy_" + id), "Visible after supper " + id)
		var field: FieldEnemy = _world.entities_layer.get_node("Enemy_" + id)
		field.hide()
		field.advance(0.1, Vector2(441, 258))
		_check.call(field._members.size() == 2 and field._members[0].flip_h and field._members[1].flip_h, "Both foundry foes face east " + id)
		field.advance(10.0, Vector2(441, 258))
		field.advance(0.1, Vector2(441, 258))
		_check.call(not field._members[0].flip_h and not field._members[1].flip_h, "Both turn west " + id)
		var pair: BattleEngine = GameState.begin_battle(id, 17)
		_check.call(pair != null and pair.enemy_intent(2) == moves[id][0] and pair.enemy_intent(3) == moves[id][1], "Distinct intent " + id)
		if pair != null:
			var cast: BattleCast = _main.battle_ui.cast
			cast.setup(pair)
			for slot: int in [2, 3]:
				var foe: Sprite2D = cast._sprites[slot] as Sprite2D
				_check.call(not foe.flip_h, "Left-facing foundry sprite must face the party: " + pair.unit(slot).id)
			var sand: int = GameState.get_item_count("iron_sand")
			_check.call(_fight(pair) and GameState.finish_battle(pair), "Win patrol " + id)
			_check.call(not GameState.encounter_ready(id) and GameState.encounter_ready("canyon_bells") and GameState.get_item_count("iron_sand") > sand, "Independent cooldown and loot " + id)
		GameState.from_save_dict(after_supper)
	var patrol: BattleEngine = GameState.begin_battle("canyon_bells", 5)
	_check.call(patrol != null and patrol.unit(2).shield > 0, "Patrol available after supper")
	if patrol != null:
		_test_failed_checkpoint(patrol, saves)
		_check.call(not GameState.encounter_ready("canyon_bells") and GameState.has_flag("flag_ch1_completed"), "Revisit patrol has its own cooldown")


func _play_colossus(ui: BattleUI, defend: bool) -> bool:
	for i: int in 160:
		if ui.menu == GameConstants.BattleMenu.RESULT:
			return ui.battle.outcome == (GameConstants.BattleOutcome.DEFEAT if defend else GameConstants.BattleOutcome.VICTORY)
		if ui.menu == GameConstants.BattleMenu.RESOLVING:
			ui._process(0.83)
			continue
		if ui.menu != GameConstants.BattleMenu.COMMAND:
			return false
		if defend:
			for row: int in GameConstants.BATTLE_COMMANDS.find(GameConstants.BattleAction.DEFEND):
				_key(KEY_DOWN)
			_key(KEY_Z)
			continue
		var actor: Dictionary = ui.battle.unit(ui.battle.current_actor())
		var skill: Dictionary = ui.battle.skill_info(actor.skills.front())
		if actor.sp >= skill.sp_cost:
			_key(KEY_DOWN)
			_key(KEY_Z)
		_key(KEY_Z)
		if ui.battle.unit(2).shield == 0:
			for bp: int in mini(3, actor.bp):
				_key(KEY_E)
		_key(KEY_Z)
	return false


func _return_to_hall() -> bool:
	for destination: String in ["room_windbell_road", "room_west_border_gate", "room_copper_forge", "room_red_shift", "room_iron_pot", "room_ember_hall"]:
		var room: Dictionary = DataManager.get_room(GameState.current_room_id)
		for portal: Dictionary in room.portals:
			if portal.target_room == destination:
				await _move(Vector2(portal.pos[0], portal.pos[1]))
				break
		_check.call(GameState.current_room_id == destination and GameState.can_player_move(), "Resume the rescue route after defeat " + destination)
		if GameState.current_room_id != destination or not GameState.can_player_move():
			return false
	await _move(Vector2(284, 246))
	return _main.battle_ui.visible and not _main.dialogue_box.is_dialogue_active()


func _retry_colossus(saves: SaveSystem, ui: BattleUI) -> bool:
	var before: int = GameState.gold
	var fee: int = GameState.defeat_fee()
	var exp_before: int = GameState.party_exp
	var loss: BattleEngine = ui.battle
	_key(KEY_F5)
	_key(KEY_F9)
	_check.call(not _main.save_menu.visible and ui.visible and not GameState.finish_battle(loss), "No manual save, load or settlement during the fight")
	var defeated: bool = _play_colossus(ui, true)
	_check.call(defeated, "Defending until the party falls reaches a playable result")
	if not defeated:
		return false
	var text: String = ui.get_node("Finish/Panel/Details").text
	var destination: String = DataManager.get_room(GameConstants.TOWN_ROOM_ID).name
	var goal: String = GameState.journey_progress().goal
	_check.call("救援费 %d G" % fee in text and "剩余 %d G" % (before - fee) in text, "Rescue cost and remaining balance match the checkpoint")
	_check.call(destination in text and not goal.is_empty() and goal in text, "Loss identifies the destination and current retry objective")
	_check.call(destination in ui.get_node("Finish/Panel/Close").text, "Result button names the return destination")
	_key(KEY_Z)
	await _tree.process_frame
	var revive: Dictionary = saves.read_slot(GameConstants.AUTO_SLOT).data
	_check.call(revive.current_room_id == GameConstants.TOWN_ROOM_ID and revive.vitals.is_empty() and revive.gold == before - fee and revive.party_exp == exp_before, "Revive autosave charges one fee and awards no experience")
	_check.call(revive.flags.has("flag_ch1_brace") and not revive.flags.has("flag_ch1_giant") and not GameState.finish_battle(loss), "The rescue intro survives, the undefeated boss remains")
	_key(KEY_F9)
	_check.call(_main.save_menu.visible and _main.save_menu.loading and _main.save_menu.selected == GameConstants.AUTO_SLOT, "F9 opens on the rescue autosave")
	_key(KEY_Z)
	_key(KEY_RIGHT)
	_key(KEY_Z)
	_check.call(_main._restoring and _main.save_menu.busy, "Confirming the checkpoint starts a load")
	for i: int in 7:
		await _tree.physics_frame
	_check.call(not _main.save_menu.visible and GameState.can_player_move() and GameState.gold == before - fee and GameState.current_room_id == GameConstants.TOWN_ROOM_ID, "F9 restores the rescue checkpoint")
	var ready: bool = await _return_to_hall()
	_check.call(ready, "Retry skips the rescue intro")
	if not ready:
		return false
	var win: BattleEngine = ui.battle
	var won: bool = _play_colossus(ui, false)
	_check.call(won, "Retry with real command input wins in the hall")
	if not won:
		return false
	_check.call(destination not in ui.get_node("Finish/Panel/Close").text, "Victory clears the previous return destination")
	var reward: Dictionary = win.result().rewards
	_key(KEY_Z)
	var settled: Dictionary = saves.read_slot(GameConstants.AUTO_SLOT).data
	EventBus.battle_finished.emit(win)
	_check.call(_main.dialogue_box.is_dialogue_active() and GameState.gold == before - fee + reward.gold and GameState.party_exp == exp_before + reward.exp, "Duplicate result leaves the handoff and one payout intact")
	_check.call(settled == saves.read_slot(GameConstants.AUTO_SLOT).data, "Duplicate settlement leaves the pre-loan checkpoint untouched")
	return true


class BlockedAutoSave extends SaveSystem:
	var attempts: int = 0

	func write_slot(slot: int, _snapshot: Dictionary) -> Error:
		if slot == GameConstants.AUTO_SLOT:
			attempts += 1
		return ERR_FILE_CANT_WRITE


func _test_failed_checkpoint(patrol: BattleEngine, saves: SaveSystem) -> void:
	var prior: Dictionary = saves.read_slot(GameConstants.AUTO_SLOT).data
	var gold: int = GameState.gold
	var experience: int = GameState.party_exp
	var warnings: Array[String] = []
	var collect: Callable = func(message: String, _accent: String) -> void:
		if "自动保存失败" in message:
			warnings.append(message)
	var blocked := BlockedAutoSave.new(saves._directory)
	_main.save_system = blocked
	var ui: BattleUI = _main.battle_ui
	ui.open(patrol)
	_check.call(_fight(patrol), "Win the repeatable canyon battle")
	ui._next_turn()
	EventBus.toast_requested.connect(collect)
	_key(KEY_Z)
	EventBus.battle_finished.emit(patrol)
	EventBus.toast_requested.disconnect(collect)
	_main.save_system = saves
	var reward: Dictionary = patrol.result().rewards
	_check.call(warnings.size() == 1 and blocked.attempts == 1 and GameState.can_player_move() and not ui.visible, "Failed autosave explains the issue and releases control once")
	_check.call(GameState.gold == gold + reward.gold and GameState.party_exp == experience + reward.exp, "A failed checkpoint cannot replay rewards")
	_check.call(saves.read_slot(GameConstants.AUTO_SLOT).data == prior, "Prior checkpoint remains intact on write failure")
	_main._autosave()
	var expected: Dictionary = GameState.inventory.duplicate()
	var recovered: Dictionary = saves.read_slot(GameConstants.AUTO_SLOT).data
	GameState.from_save_dict(recovered)
	_check.call(GameState.gold == gold + reward.gold and GameState.party_exp == experience + reward.exp and GameState.inventory == expected, "The next working save persists exactly one payout")


func _test_canyon_collections() -> void:
	var before_collections: Dictionary = GameState.to_save_dict()
	for target: String in ["canyon_lift", "canyon_route", "canyon_pot"]:
		var res: Dictionary = GameState.resolve_path_action(target, "inspect")
		_check.call(bool(res.get("success", false)), "Raine inspect book source " + target)
		GameState.apply_actions_batch(res.get("actions", []))
	for book_id: String in ["book_canyon_elevator", "book_red_forge_history", "book_shield_cooking"]:
		_check.call(book_id in GameState.unlocked_books, "Unlock Red Canyon book " + book_id)
	var cat_inspect: Dictionary = GameState.resolve_path_action("cat_soot", "inspect")
	_check.call(bool(cat_inspect.get("success", false)), "Inspect iron-grey mine cat")
	GameState.apply_actions_batch(cat_inspect.get("actions", []))
	_check.call("codex_cat_soot" in GameState.unlocked_codex, "Mine cat codex unlocked")
	var sand_before: int = GameState.get_item_count("iron_sand")
	var fish_before: int = GameState.get_item_count("baked_small_fish")
	var cat_treat: Dictionary = GameState.resolve_path_action("cat_soot", "treat")
	_check.call(bool(cat_treat.get("success", false)), "Treat mine cat with baked small fish")
	GameState.apply_actions_batch(cat_treat.get("actions", []))
	_check.call(GameState.has_flag("flag_fed_cat_soot") and GameState.get_item_count("iron_sand") == sand_before + 2 and GameState.get_item_count("baked_small_fish") == fish_before - 1, "Mine cat exchanges fish for iron sand once")
	GameState.record_default_inspection("npc_postman_joe")
	var joe_second: Dictionary = GameState.resolve_default_interaction("npc_postman_joe")
	GameState.apply_actions_batch(joe_second.get("entry", {}).get("actions", []))
	_check.call(GameState.has_flag("flag_joe_letter_02_started"), "Joe hands over second letter after Chapter 1")
	var gold_before: int = GameState.gold
	var counter: Dictionary = GameState.resolve_default_interaction("tavern_counter")
	GameState.apply_actions_batch(counter.get("entry", {}).get("actions", []))
	_check.call(GameState.has_flag("flag_joe_letter_02_done") and GameState.get_item_count("ember_stew") == 2 and GameState.gold == gold_before + 45, "Delivering second letter pays stew and gold once")
	_check.call("codex_tavern_recipe" in GameState.unlocked_codex and "codex_raine_father" in GameState.unlocked_codex, "Second letter unlocks tavern recipe and father codex")
	var counter_repeat: Dictionary = GameState.resolve_default_interaction("tavern_counter")
	_check.call((counter_repeat.get("entry", {}).get("actions", []) as Array).is_empty(), "Second letter cannot pay out twice")
	_check.call(GameState.quest_log().letter_canyon.done, "Second letter marked done in quest log")
	var uncle_post: Dictionary = GameState.resolve_default_interaction("npc_uncle_ba")
	_check.call("炽风之印" in String(uncle_post.entry.lines[0].text), "Uncle Ba reacts to Chapter 1 completion")
	GameState.from_save_dict(before_collections)
