extends "res://tests/integration/main_scene_suite.gd"

var _check: Callable
var _tree: SceneTree
var _book: BookReaderUI


func _test_reward_cards() -> void:
	var hud: HudOverlay = _main.hud
	hud.clear_notifications()
	hud.hide()
	GameState.apply_actions_batch([
		{"type": GameConstants.EFFECT_ADD_ITEM, "id": "slime_gel", "qty": 1},
		{"type": GameConstants.EFFECT_ADD_ITEM, "id": "slime_gel", "qty": 2},
		{"type": GameConstants.EFFECT_ADD_GOLD, "amount": 30},
	])
	EventBus.toast_requested.emit("委托完成  +30 EXP", GameConstants.TOAST_EXP)
	EventBus.toast_requested.emit("升级", GameConstants.TOAST_LEVEL)
	await _tree.process_frame
	_check.call(hud._cards.size() == 2 and hud.toast_vbox.get_child_count() == 0, "Hidden HUD holds awards for return from journal")
	hud.show()
	await _tree.process_frame
	var page: Node = hud.toast_vbox.get_child(0).get_child(0)
	_check.call(page.get_parent().size.x <= 490, "Short rewards leave both road signs clear")
	var margin: Vector2 = page.get_parent().size - page.size
	_check.call(page.position.y >= 12 and margin.y - page.position.y >= 14, "All three rewards clear both ribbon borders")
	for i: int in 3:
		var key: String = ["gold", "exp", "level"][i]
		_check.call(page.get_child(i).get_child(0).texture == hud.get_theme_icon(key, &"Reward"), "Reward emblem " + key)
	hud.hide()
	_check.call(not hud._toast_tween.is_running(), "Stop the timer while a menu covers a receipt")
	hud.show()
	hud._toast_tween.custom_step(6)
	await _tree.process_frame
	await _tree.process_frame
	_check.call(hud.toast_vbox.get_child_count() == 1 and hud._cards.is_empty(), "One more receipt after fading out")
	if hud.toast_vbox.get_child_count() == 1:
		var row: Node = hud.toast_vbox.get_child(0).get_child(0).get_child(0)
		_check.call(row.get_child(0).texture == hud.get_theme_icon("slime_gel", &"Item") and "×3" in row.get_child(1).text, "Combine repeated item quantities by ID")
	hud.clear_notifications()
	_check.call(hud.toast_vbox.get_child_count() == 0 and hud._cards.is_empty(), "Loading removes old rewards")
	GameState.set_flag("flag_returned_roland_kerchief")
	await _tree.process_frame
	var card: Control = hud.toast_vbox.get_child(0)
	var story: Control = card.get_child(0).get_child(0)
	_check.call(card.size.x <= 490 and story.get_child(0).texture == hud.get_theme_icon("skit", &"Reward") and story.get_child(1).text.ends_with("《" + DataManager.skits.skit_cape.title + "》"), "Camp notice keeps the title together and the exit marker clear")
	hud.clear_notifications()


func _test_level_cards() -> void:
	var hud: HudOverlay = _main.hud
	GameState.reset_new_game()
	var near: Dictionary = GameState.to_save_dict()
	near.party_exp = 329
	GameState.from_save_dict(near)
	hud.clear_notifications()
	hud.hide()
	GameState.set_flag("flag_meadow_home")
	GameState.set_flag("flag_meadow_home")
	await _tree.process_frame
	_check.call(hud._cards.size() == 2 and hud.toast_vbox.get_child_count() == 0, "One team promotion and one quest receipt held while hidden")
	hud.show()
	await _tree.process_frame
	var card: LevelCelebration = hud.toast_vbox.get_child(0) as LevelCelebration
	_check.call(card != null and card._changes.size() == 2, "Both upgraded members share a single card")
	if card:
		var change: Dictionary = card._changes[0]
		_check.call(change.after.stats.atk - change.before.stats.atk == 5 and "初露锋芒" in card._caption, "Milestone included in displayed growth")
		_check.call(change.after.current == 28 and card.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Carry EXP and allow continued exploration")
		_check.call(change.after.points - change.before.points == 2 and "技艺点 +1" in card._caption, "Show both level and milestone credit")
		hud.hide()
		_check.call(not hud._toast_tween.is_running(), "Pause upgrade animation with the HUD")
		hud.show()
		hud._toast_tween.custom_step(4.0)
		await _tree.process_frame
		await _tree.process_frame
		_check.call(hud.toast_vbox.get_child_count() == 1 and hud._cards.is_empty(), "Next receipt follows the level animation")
	hud.clear_notifications()
	near.party_exp = 346873
	GameState.from_save_dict(near)
	GameState.set_flag("flag_meadow_home")
	await _tree.process_frame
	card = hud.toast_vbox.get_child(0) as LevelCelebration
	_check.call(card != null and "风信传奇" in card._caption and card._changes[0].after.need == 0, "Final card does not require another level")
	hud.clear_notifications()
	GameState.from_save_dict(GameState.to_save_dict())
	await _tree.process_frame
	_check.call(hud.toast_vbox.get_child_count() == 0 and hud._cards.is_empty(), "No celebration replay on load")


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
	_check.call("乔" in GameState.tracked_goal() and "35 G" in _book.detail_body.get_parsed_text() and "追踪中" in _book.detail_meta.text, "Keyboard tracking and rewards")
	_check.call(_book.detail_body.get_parsed_text().count("任务报酬") == 1, "Tracking refresh does not append a second receipt")
	var pinned: Button = _book.list_vbox.get_child(_book._row)
	_check.call(pinned.icon != null and pinned.icon == _book._illustration.texture and pinned.icon == _book.get_theme_icon("tracked", "Quest"), "List and paper share the tracking seal")
	var tasks: Dictionary = GameState.quest_log()
	_book._show_task("kerchief", tasks.kerchief)
	var receipt: String = _book.detail_body.get_parsed_text()
	_check.call("赤铜烤肉串 ×2" in receipt and "40 G" in receipt and "30 EXP" in receipt and "稻草人" not in receipt, "All illustrated entries replace the previous task")
	for id: String in DataManager.items:
		var gear: Dictionary = DataManager.items[id]
		if not gear.has("awakening"):
			continue
		var trial := QuestLog.weapon_entry(gear, 0, true)
		trial["tracked"] = false
		_check.call(trial.get("reward_icons", []) == [id] and _book.has_theme_icon(id, &"Item"), "Awakening shows the matching weapon " + id)
		_book._show_task("weapon_" + id, trial)
		_check.call(trial.reward in _book.detail_body.get_parsed_text(), "Keep full EX description " + id)
	var plain: Dictionary = tasks.kerchief.duplicate()
	plain.erase("reward_icons")
	_book._show_task("kerchief", plain)
	_check.call(plain.reward in _book.detail_body.get_parsed_text(), "Unillustrated rewards keep the full text")
	_book._show_task("main", tasks.main)
	_check.call("任务报酬" not in _book.detail_body.get_parsed_text(), "No residual rewards on the main objective")
	_book._show_task("letter", tasks.letter)
	_check.call(_book.tasks_btn.get_global_rect().end.x <= 1080 and _book._tabs.get_global_rect().position.x >= 0, "Eight tabs fit")
	_check.call(_book._selected_task == "letter" and "乔" in _main.hud.room_sub_label.text, "Keep focus and update HUD")
	_book.action_btn.pressed.emit()
	_check.call(GameState.tracked_goal().is_empty(), "Mouse untrack")
	_book.action_btn.pressed.emit()
	GameState.set_flag("flag_joe_letter_01_started")
	var letter: Dictionary = GameState.quest_log().letter
	_check.call(letter.note != DataManager.journey.quests.letter.note, "After pickup the letter has a new journal entry")
	_check.call("巴顿" in GameState.tracked_goal(), "Objective advances without repinning")
	GameState.set_flag("flag_joe_letter_01_done")
	_check.call(not _book.action_btn.visible and "已完成" in _book.detail_meta.text and GameState.tracked_goal().is_empty(), "Completion clears tracker")
	_press(GameConstants.ACTION_CANCEL)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.can_player_move(), "Leave tasks via index")
	_test_board(saves)
	await _test_reward_cards()
	await _test_level_cards()
	_test_camp()
	await _test_tales(saves)
	_main.queue_free()
	await _tree.process_frame
	_test_progress(saves)
	_test_rotation()
	_test_craft_and_hunt()
	_test_story_followups()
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
	save.erase("commissions")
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
	_check.call(tasks.kerchief.goal.is_empty() and "罗兰" in tasks.kerchief.note, "A returned handkerchief has a record instead of another handoff")
	_check.call(tasks.seventh_bell.note == DataManager.journey.quests.seventh_bell.note, "A later victory does not skip the unanswered questions")
	tasks.kerchief.reward_icons.clear()
	_check.call(GameState.quest_log().kerchief.reward_icons == ["roast_skewer", "gold", "exp"], "Receipt icons do not alias the source table")
	tasks.kerchief.reward = "changed"
	_check.call(GameState.quest_log().kerchief.reward != "changed", "Task snapshots isolated")


func _read_object(id: String) -> void:
	_main.world_map.entities_layer.get_node("Obj_" + id).interact()
	for step: int in range(24):
		if not _main.dialogue_box.is_dialogue_active():
			return
		_press(GameConstants.ACTION_INTERACT)


func _test_board(saves: SaveSystem) -> void:
	_check.call(not GameState.open_commissions("inn_display") and not GameState.open_commissions("town_well"), "Only local contacts")
	_read_object("town_well")
	_read_object("notice_board_01")
	_check.call("jobs" in GameState.lesson_index().entries and "pay" not in GameState.lesson_index().entries, "Reading the board opens the acceptance page before hand-in")
	_check.call(GameState.at_commission_board() and "skit_noah_lost" in GameState.unlocked_skits, "Board follows original skit")
	_check.call(_book.list_vbox.get_child_count() == 4 and _book.action_btn.text == "接取委托  [Z]", "Three offers plus the chain")
	_check.call("朵莉" in _book.detail_body.get_parsed_text() and "交差后的回信" not in _book.detail_body.get_parsed_text(), "Signed notice hides the reply")
	_press(GameConstants.ACTION_INTERACT)
	_check.call("pay" in GameState.lesson_index().entries, "An accepted job opens the hand-in lesson")
	_check.call(GameState.quest_log().daily_well.tracked and not GameState.quest_log().daily_well.ready, "First acceptance pins, no retroactive credit")
	_check.call(not GameState.accept_commission("daily_well") and not GameState.accept_commission("daily_mill"), "Reject duplicate and later offers")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_book.action_btn.pressed.emit()
	_check.call(not GameState.claim_commission("daily_bread") and not GameState.claim_commission("daily_well"), "Cannot claim early")
	_press(GameConstants.ACTION_CANCEL)
	var saved: Dictionary = saves.read_slot(GameConstants.AUTO_SLOT).data
	_check.call(saved.commissions.active.size() == 2 and GameState.can_player_move(), "Board accepts autosave and X exits")
	GameState.from_save_dict(saved)
	_check.call("委托" in GameState.get_interactable_summary("town_well").display_name and "眨眼" in _dialogue("town_well"), "Reopen an exhausted object for the scene")
	_read_object("town_well")
	_check.call(GameState.quest_log().daily_well.ready and "领取" in GameState.tracked_goal(), "Normal inspection changes goal")
	_check.call("乔" in GameState.tracked_goal() and "驿站" in GameState.tracked_goal(), "Collection goal also names both alternate contacts")
	_check.call("委托" not in GameState.get_interactable_summary("town_well").display_name and "眨眼" not in _dialogue("town_well"), "Read the well scene just once")
	_book.open_journal(GameConstants.QUEST_TAB)
	_check.call(_book._tabs.visible and not GameState.claim_commission("daily_well") and not GameState.accept_commission("daily_grass"), "No remote board actions")
	_book.close_journal()
	_main.path_action_menu.open_for_target(GameState.get_interactable_summary("npc_postman_joe"))
	_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.at_commission_board() and _book.action_btn.text == "领取报酬  [Z]", "Joe offers local claim")
	var prior: int = GameState.gold
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.gold == prior + 9 and GameState.tracked_goal().is_empty() and not GameState.claim_commission("daily_well"), "Pay once and clear pin")
	_check.call(saves.read_slot(GameConstants.AUTO_SLOT).data.commissions.claimed.has("daily_well"), "Receipt autosaved")
	_check.call(_book._illustration.visible and _book._illustration.texture == _book.get_theme_icon("done", "Quest"), "Claim replaces the offer seal with a completion mark")
	_check.call("交差后的回信" in _book.detail_body.get_parsed_text() and "布鸟" in _book.detail_body.get_parsed_text() and _book.detail_body.get_parsed_text().count("9 G") == 1, "Show reply and reward once at claim")
	_check.call("天黑一次" in _dialogue("npc_dolly"), "Personal thanks the same day")
	_test_delivery()


func _test_delivery() -> void:
	GameState.apply_actions_batch([{"type": "add_item", "id": "wheat_roll", "qty": 2}])
	_check.call(GameState.quest_log().daily_bread.ready, "Delivery checks bag")
	var task: Dictionary = GameState.quest_log(true).daily_bread
	_book._show_task("daily_bread", task)
	var body: String = _book.detail_body.get_parsed_text()
	_check.call("交付盐花麦包 × 2" in body and body.find(task.goal) < body.find(task.note), "Show the item and quantity above the letter")
	GameState.consume_item("wheat_roll")
	_check.call(not GameState.claim_commission("daily_bread") and GameState.get_item_count("wheat_roll") == 1, "Recheck stock at handoff")
	_book.close_journal()
	GameState.set_current_room(DataManager.get_interactable("inn_west_bed").room)
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	_check.call(GameState.trade("inn_west_bed", "", GameConstants.ShopAction.REST, 2) and GameState.trade("inn_west_bed", "", GameConstants.ShopAction.REST, 0), "Rest until tomorrow morning")
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	_check.call(not GameState.open_commissions("inn_display"), "Ledger unavailable upstairs")
	GameState.set_current_room(DataManager.get_interactable("inn_display").room)
	_check.call(GameState.commission_day() == 1 and GameState.open_commissions("inn_display"), "Next day's ledger")
	_check.call("daily_well" not in GameState.quest_log(true) and "daily_mill" in GameState.quest_log(true), "New notices after rest")
	_check.call("天黑一次" not in _dialogue("npc_dolly"), "Old thanks expire at midnight")
	GameState.apply_actions_batch([{"type": "add_item", "id": "wheat_roll", "qty": 2}])
	var prior: int = GameState.gold
	_check.call(GameState.claim_commission("daily_bread") and GameState.gold == prior + 23, "Yesterday's delivery remains valid")
	_check.call(GameState.get_item_count("wheat_roll") == 1 and not GameState.claim_commission("daily_bread"), "Deduct exact stock once")
	_book.close_journal()
	GameState.from_save_dict(GameState.to_save_dict())
	_check.call(GameState.quest_log().daily_bread.done and not GameState.at_commission_board(), "Restore receipt without board session")


func _dialogue(id: String) -> String:
	var visible: PackedStringArray = []
	for line: Dictionary in GameState.resolve_default_interaction(id).entry.lines:
		if GameState.evaluate_condition(line.get("condition", {}), id):
			visible.append(line.text)
	return "\n".join(visible)


func _test_story_followups() -> void:
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	save.current_room_id = DataManager.get_interactable("forge_display").room
	save.flags = {"flag_prologue_seal_obtained": true, "flag_prologue_completed": true, "flag_ex_supper": true, "flag_ex_banquet": true, "flag_ex_rope": true}
	save.commissions = {"active": {"forge_fire": 0}, "claimed": {"forge_sand": 0}}
	GameState.from_save_dict(save)
	GameState.record_default_inspection("forge_display")
	_check.call("EX" in GameState.get_interactable_summary("forge_display").display_name and not GameState.quest_log().forge_fire.ready, "Training takes priority over a shield inspection")
	GameState.set_flag("flag_ex_bulwark")
	var lines: String = _dialogue("forge_display")
	_check.call("给下一位送信的人" in lines and "一捺" in lines and "马蹄铁" not in lines, "Read the shield instead of the horseshoe")
	GameState.record_default_inspection("forge_display")
	_check.call(GameState.quest_log().forge_fire.ready and "马蹄铁" in _dialogue("forge_display"), "Ordinary forge text returns")
	save.commissions = {"active": {}, "claimed": {"forge_sand": 0, "forge_fire": 0, "forge_road": 0}}
	save.current_room_id = GameConstants.TOWN_ROOM_ID
	save.world_minutes = 600
	GameState.from_save_dict(save)
	_check.call("六次" in _dialogue("npc_piper") and "一捺" in GameState.quest_log().forge_road.reply, "Read the last letter and meet Piper")
	save.current_room_id = "room_home_post"
	save.world_minutes = 1300
	GameState.from_save_dict(save)
	_check.call("六次" not in _dialogue("npc_piper"), "Household conversations keep priority")
	save.current_room_id = GameConstants.TOWN_ROOM_ID
	save.world_minutes = 600 + GameConstants.DAY_MINUTES
	GameState.from_save_dict(save)
	_check.call("六次" not in _dialogue("npc_piper") and "一捺" in GameState.quest_log().forge_road.reply, "Chain letters remain in the journal")
	GameState.record_default_inspection("npc_postman_joe")
	GameState.set_flag("flag_joe_letter_01_started")
	_check.call("红袜子" in _dialogue("npc_postman_joe"), "Joe can take the drawing while the letter is on its way")
	GameState.set_flag("flag_joe_letter_01_done")
	var reply: String = _dialogue("npc_postman_joe")
	_check.call("红袜子" in reply and "巴顿" in reply and "还转" in reply, "A completed delivery keeps both replies")
	GameState.set_flag(GameConstants.SIGNED_PASS, false)
	_check.call("红袜子" not in _dialogue("npc_postman_joe"), "The reply waits until the friends sign at the pass")


func _test_rotation() -> void:
	var board := CommissionBoard.new(DataManager.journey.commissions)
	var weekly: Dictionary = {}
	for day: int in 7:
		var offers: Dictionary = board.entries(day, {}, true)
		_check.call(offers.size() == 4, "A full board every day")
		weekly.merge(offers)
	_check.call(weekly.size() == 22 and not board.accept("forge_fire", 0), "All 21 notices and only the first chain stage")
	_check.call(board.accept("forge_sand", 0), "Begin chain")
	_check.call(board.claim("forge_sand", 0, {"iron_sand": 1}, func(_id: String, _qty: int) -> bool: return false) == 0, "Failed deduction cannot pay")
	_check.call(board.claim("forge_sand", 0, {"iron_sand": 1}, func(_id: String, _qty: int) -> bool: return true) == 21, "Advance chain")
	_check.call(board.accept("forge_fire", 0), "Next stage available immediately")
	board.record(CommissionBoard.INSPECT, "forge_display")
	board.restore(board.snapshot(8), 8)
	_check.call(board.claim("forge_fire", 8, {}, Callable()) == 12 and board.accept("forge_road", 8), "Chain survives weeks")
	board.record(CommissionBoard.HUNT, "road_thicket")
	_check.call(board.claim("forge_road", 8, {}, Callable()) == 36 and board.entries(9, {}, true).size() == 3, "Chain cannot repeat")
	board.restore({"active": {"daily_well": 20, "forge_road": 1, "missing": 1}, "claimed": {"daily_mill": 4, "forge_fire": 0}}, 1)
	_check.call(board.entries(1, {}, false).is_empty() and not CommissionBoard.valid({"active": {"a": -1}, "claimed": {}}), "Filter invalid progress and skipped chain stages")
	_check.call(board.accept("daily_well", 0) and not board.accept("daily_well", 7), "No duplicate active on reroll")
	board.record(CommissionBoard.INSPECT, "town_well")
	_check.call(board.claim("daily_well", 7, {}, Callable()) == 9 and not board.accept("daily_well", 7) and board.accept("daily_well", 14), "Renew after a later rotation")


func _test_craft_and_hunt() -> void:
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	save.current_room_id = DataManager.get_interactable("npc_orio").room
	save.party_exp = 500
	save.world_minutes = 630
	save.commissions.active = {"daily_salve": 0, "daily_grass": 0}
	GameState.from_save_dict(save)
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	var brew: GameConstants.ShopAction = GameConstants.ShopAction.ALCHEMY
	_check.call(not GameState.trade("npc_orio", "gel_salve_3", brew) and not GameState.quest_log().daily_salve.ready, "Failed alchemy gives no credit")
	GameState.apply_actions_batch([{"type": "add_item", "id": "slime_gel", "qty": 1}])
	_check.call(GameState.trade("npc_orio", "gel_salve_3", brew) and GameState.quest_log().daily_salve.ready, "Only a successful brew counts")
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	GameState.set_current_room("room_windbell_road")
	var battle: BattleEngine = GameState.begin_battle("road_grass", 1)
	_check.call(not GameState.finish_battle(battle) and not GameState.quest_log().daily_grass.ready, "No credit before victory")
	for turn: int in 24:
		if battle.outcome != GameConstants.BattleOutcome.ACTIVE:
			break
		var actor: Dictionary = battle.unit(battle.current_actor())
		if actor.enemy:
			battle.enemy_step()
		else:
			battle.act(GameConstants.BattleAction.ATTACK, 2, "", actor.bp)
	_check.call(GameState.finish_battle(battle) and GameState.quest_log().daily_grass.ready and not GameState.finish_battle(battle), "Patrol victory counts once")


func _test_camp() -> void:
	GameState.reset_new_game()
	GameState.record_default_inspection("raine_window")
	GameState.set_flag("flag_prologue_completed")
	GameState.set_flag("flag_prologue_completed")
	_check.call(GameState.unlocked_skits == ["skit_lost"], "No early window memory or duplicate")
	_press(GameConstants.ACTION_OPEN_SKIT)
	_check.call(_main.dialogue_box.is_dialogue_active() and GameState.watched_skits.is_empty(), "H opens a story without marking it yet")
	for i: int in 18:
		if _main.dialogue_box.is_dialogue_active():
			_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.watched_skits == ["skit_lost"], "Finish story via normal dialogue")
	var legacy: Dictionary = GameState.to_save_dict()
	legacy.inspect_counts.cat_dough = 1
	legacy.flags.flag_returned_roland_kerchief = true
	GameState.from_save_dict(legacy)
	_check.call("skit_cat" in GameState.unlocked_skits and "skit_cape" in GameState.unlocked_skits and "skit_lamp" not in GameState.unlocked_skits, "Recover prior visits but require a return trip")
	GameState.record_default_inspection("raine_window")
	_check.call("skit_lamp" in GameState.unlocked_skits and "skit_lost" not in GameState.get_unwatched_skits(), "Back home after signing")
	GameState.set_current_room(DataManager.get_interactable("npc_nella").room)
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	_check.call(GameState.trade("npc_nella", "wheat_roll", GameConstants.ShopAction.BUY) and not GameState.unlocked_skits.has("skit_feed"), "One roll is not two")
	_check.call(GameState.trade("npc_nella", "wheat_roll", GameConstants.ShopAction.BUY) and GameState.unlocked_skits.has("skit_feed"), "Pair of meals")
	GameState.set_current_room(DataManager.get_interactable("inn_west_bed").room)
	_check.call(not GameState.trade("inn_west_bed", "", GameConstants.ShopAction.REST, -1) and "skit_watch" not in GameState.unlocked_skits, "No rest story on refusal")
	_check.call(GameState.trade("inn_west_bed", "", GameConstants.ShopAction.REST), "Rest for the watch story")
	GameState.from_save_dict(GameState.to_save_dict())
	_check.call("skit_watch" in GameState.unlocked_skits and GameState.watched_skits == ["skit_lost"], "Preserve watched and queued stories")
	_book.open_journal(3)
	for row: Button in _book.list_vbox.get_children():
		if row.get_meta("id") == "skit_lost":
			row.pressed.emit()
			break
	_check.call(_book._selected_skit_id == "skit_lost" and "重温" in _book.action_btn.text, "Pick watched skit in unlocked list")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(_main.dialogue_box.is_dialogue_active(), "Replay watched camp story from journal")
	for i: int in 18:
		if _main.dialogue_box.is_dialogue_active():
			_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.watched_skits == ["skit_lost"], "Replay is idempotent")


func _test_tales(saves: SaveSystem) -> void:
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_flag("flag_prologue_seal_obtained")
	_check.call("raine_green" not in GameState.quest_log() and "hilda_green" not in GameState.quest_log(), "Wait for both signatures")
	GameState.record_default_inspection("home_kettle")
	var old: Dictionary = GameState.to_save_dict()
	old.flags[GameConstants.SIGNED_PASS] = true
	for branch: int in 2:
		GameState.from_save_dict(old.duplicate(true))
		_check.call(GameState.quest_log().raine_green.progress == "0 / 4 幕" and not GameState.get_interactable_summary("home_kettle").is_exhausted, "Signed saves reopen earlier visits")
		_check.call("raine_green" not in GameState.quest_log(true) and GameState.get_interactable_summary("charts_display").tale.is_empty(), "No early shortcuts or board entries")
		_check.call("水草那条路" not in _dialogue("npc_dolly") and "土豆馅" not in _dialogue("home_kettle"), "No early epilogue")
		var route: Array[String] = ["raine_green", "hilda_green"]
		if branch == 1:
			route.reverse()
		for id: String in route:
			await _play_tale(id, branch, saves)
		_check.call("水草那条路" in _dialogue("npc_dolly") and "土豆馅" in _dialogue("home_kettle"), "Dolly and the basket remember the journey")
		_check.call(GameState.quest_log().main.done and GameState.unlocked_skits.count("skit_low_map") == 1 and GameState.unlocked_skits.count("skit_spoon") == 1, "Independent endings and camp stories")
		_check.call("upstairs" not in GameState.quest_log() and "late_supper" not in GameState.quest_log(), "No canyon tales before supper")
		GameState.set_flag("flag_ch1_arrived")
		GameState.set_flag("flag_ch1_completed")
		for id: String in route:
			await _play_tale("upstairs" if id == "raine_green" else "late_supper", branch, saves)
		_check.call("小葵" in _dialogue("npc_mia") and "排的班" in _dialogue("npc_mia"), "Mia remembers both endings")


func _play_tale(id: String, branch: int, saves: SaveSystem) -> void:
	var quest: Dictionary = DataManager.journey.quests[id]
	var pick: Dictionary = quest.steps[1].choices[branch]
	var other: Dictionary = quest.steps[1].choices[1 - branch]
	_book.open_journal(GameConstants.QUEST_TAB)
	_book.list_vbox.get_child(GameState.quest_log().keys().find(id)).pressed.emit()
	_check.call("人物支线" in _book.detail_meta.text and pick.journal not in _book.detail_body.get_parsed_text(), "No spoilers in " + id)
	_press(GameConstants.ACTION_INTERACT)
	_book.close_journal()
	for i: int in quest.steps.size():
		var step: Dictionary = quest.steps[i]
		var target: String = step.object
		_main.world_map.load_room(DataManager.get_interactable(target).room)
		await _tree.process_frame
		if target == "town_mailbox" and branch == 0:
			var shared: Dictionary = GameState.to_save_dict()
			shared.commissions.active = {"daily_post": 0}
			GameState.from_save_dict(shared)
			_check.call("委托" in GameState.get_interactable_summary(target).display_name, "Handle the letterbox commission first")
			_read_object(target)
			_check.call(GameState.quest_log().daily_post.ready and not GameState.has_flag(step.flag), "The same inspection cannot clear two scenes")
		var count: int = GameState.get_inspect_count(target)
		_check.call(GameState.get_interactable_summary(target).tale == id and GameState.tracked_goal() == step.goal, "Focus next scene " + target)
		var prop: Node2D = _main.world_map.entities_layer.get_node("Obj_" + target)
		_check.call(_main.world_map.restore_player([prop.position.x, prop.position.y + 32], "up"), "Stand by " + target)
		for frame: int in 4:
			await _tree.physics_frame
		_check.call(_main.world_map.player.try_interact(), "Reach story prop " + target)
		var box: DialogueBox = _main.dialogue_box
		_check.call(box.is_dialogue_active() and quest.title in box.stage_badge.text and not GameState.has_flag(step.flag), "Start scene before writing " + target)
		if id == "upstairs" and i == 0:
			_check.call(("沟盖" if branch == 0 else "拓车辙") in str(box._lines) and ("拓车辙" if branch == 0 else "沟盖") not in str(box._lines), "Recall only the chosen survey")
		if id == "late_supper" and i == 1:
			_check.call(("厚纸" if branch == 0 else "纸兜") in str(box._lines) and ("纸兜" if branch == 0 else "厚纸") not in str(box._lines), "Recall only the tested wrapper")
		if i >= 2:
			_check.call(pick.flag in str(box._lines) and other.flag not in str(box._lines), "Only the chosen path is recalled")
		for j: int in 30:
			if not box.is_dialogue_active():
				break
			if box.choices_panel.visible:
				await _tree.process_frame
				_check.call(box.choices_panel.get_global_rect().end.y <= box.stage_badge.get_global_rect().position.y, "Keep choices above the conversation")
				if branch == 1:
					_press(GameConstants.ACTION_MOVE_DOWN)
			_press(GameConstants.ACTION_INTERACT)
		_check.call(GameState.can_player_move() and GameState.has_flag(step.flag) and count == GameState.get_inspect_count(target), "Preserve the ordinary inspection " + target)
		var saved: Dictionary = saves.read_slot(GameConstants.AUTO_SLOT).data
		_check.call(saved.flags.get(step.flag, false), "Autosave each scene " + step.flag)
		GameState.from_save_dict(saved)
		if i == 1:
			_check.call(GameState.has_flag(pick.flag) and not GameState.has_flag(other.flag), "Keep just one choice after reload")
	var entry: Dictionary = GameState.quest_log()[id]
	_check.call(entry.done and GameState.tracked_goal().is_empty() and pick.journal in entry.note and other.journal not in entry.note, "Clear tracking and keep the chosen account")
	_check.call(not GameState.resolve_default_interaction(quest.steps.back().object).has("tale"), "Restore normal text after the ending")
