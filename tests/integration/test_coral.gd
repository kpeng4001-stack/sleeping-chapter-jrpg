extends "res://tests/integration/main_scene_suite.gd"

var _tree: SceneTree
var _world: WorldMap
var _box: DialogueBox
var _check: Callable


func run(parent: Node, check: Callable, saves: SaveSystem) -> void:
	_tree = parent.get_tree()
	_check = check
	GameState.reset_new_game()
	var old: Dictionary = GameState.to_save_dict()
	old.current_room_id = "room_frost_springs"
	old.flags = {"flag_ch2_completed": true, "flag_party_noah_joined": true}
	old.party_ids = ["raine", "hilda", "noah"]
	old.recruited_ids = ["raine", "hilda", "noah"]
	GameState.from_save_dict(old)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	_main.audio_path = saves._directory.path_join("test_audio.cfg")
	parent.add_child(_main)
	_world = _main.world_map
	_box = _main.dialogue_box
	await _tree.process_frame
	await _move(Vector2(448, 348))
	_check.call(GameState.current_room_id == "room_coral_harbor" and _box.is_dialogue_active(), "Arrive in Perla Harbor from Frost Springs")
	_read()
	_check.call(GameState.has_flag("flag_ch3_arrived") and "codex_coral_harbor" in GameState.unlocked_codex, "Harbor arrival sets flag and landmark codex")
	await _move(Vector2(112, 184))
	_check.call(GameState.current_room_id == "room_halfmoon_shop", "Enter Half-Moon Shop")
	var full_price: int = int(GameState.shop_quote("halfmoon_anvil", "fried_blue_crab", GameConstants.ShopAction.BUY).price)
	_check.call(full_price == 28, "Standard shop price before Fina joins")
	await _approach("Obj_halfmoon_counter")
	_read()
	_check.call(GameState.has_flag("flag_ch3_chalice_checked") and "book_coral_auction" in GameState.unlocked_books, "Appraise fake chalice and unlock auction book")
	await _move(Vector2(288, 420))
	_check.call(GameState.current_room_id == "room_coral_harbor", "Return to Perla Harbor")
	await _move(Vector2(288, 178))
	_check.call(GameState.current_room_id == "room_tide_auction" and _box.is_dialogue_active(), "Enter Tide Auction Hall and confront Bardo")
	_read()
	_check.call(GameState.has_flag("flag_ch3_auction_exposed") and "codex_bardo" in GameState.unlocked_codex, "Expose fake chalice and unlock Bardo codex")
	await _move(Vector2(288, 422))
	await _move(Vector2(456, 294))
	_check.call(GameState.current_room_id == "room_coral_lighthouse", "Pursue Barbosa to Coral Lighthouse")
	await _approach("Obj_lighthouse_prism")
	_read()
	_check.call(GameState.has_flag("flag_ch3_beacon_turned"), "Turn lighthouse beacon inward")
	_main._play_dialogue_by_id("dlg_coral_boss_intro", "coral_lighthouse_boss")
	_read()
	_check.call(GameState.has_flag("flag_ch3_boss_intro") and _main.battle_ui.visible, "Boss intro launches Captain Barbosa fight")
	var boss_engine: BattleEngine = _main.battle_ui.battle
	_check.call(boss_engine != null and boss_engine.result().encounter_id == "coral_lighthouse_boss", "Active battle is Captain Barbosa")
	boss_engine.outcome = GameConstants.BattleOutcome.VICTORY
	EventBus.battle_finished.emit(boss_engine)
	await _tree.process_frame
	_check.call(GameState.has_flag("flag_ch3_boss_defeated") and _box.is_dialogue_active(), "Victory triggers Tide Seal and Fina departure")
	var outro_text: String = _read()
	_check.call("第四位伙伴" in outro_text and GameState.has_flag("flag_ch3_seal_obtained") and GameState.get_item_count("tide_wind_seal") == 1, "Receive Tide Wind Seal and send grain ships")
	_check.call(GameState.has_flag("flag_party_fina_joined") and GameState.has_flag("flag_ch3_completed"), "Chapter 3 completes with Fina joining")
	_check.call(GameState.party_ids == ["raine", "hilda", "noah", "fina"] and GameState.recruited_ids == ["raine", "hilda", "noah", "fina"], "Four-hero active party formed")
	_check.call(_world._extra_followers.size() >= 2 and _world._extra_followers[1].visible, "Fourth party member trails behind in 4-hero train")
	_check.call(_main.hud.get_node("BottomBar/PartyPanel/Companion3Face").visible, "HUD displays fourth party member badge")
	var fina_bargain: Dictionary = GameState.resolve_path_action("lighthouse_anchor_post", "bargain")
	_check.call(fina_bargain.success and not fina_bargain.actions.is_empty(), "Fina immediately uses Bargain path action")
	var four_setup: Dictionary = GameState.get_battle_setup("coral_patrol_dock")
	var four_engine: BattleEngine = BattleEngine.new(four_setup, 88)
	_main.battle_ui.open(four_engine)
	await _tree.process_frame
	_check.call(_main.battle_ui._party_rows[3].portrait.visible and _main.battle_ui.cast._sprites.size() >= 4, "Battle UI cleanly renders all four active heroes")
	_main.battle_ui.hide()
	_main.battle_ui.battle = null
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	await _move(Vector2(288, 432))
	await _move(Vector2(112, 184))
	var discount_price: int = int(GameState.shop_quote("halfmoon_anvil", "fried_blue_crab", GameConstants.ShopAction.BUY).price)
	_check.call(discount_price == 23 and discount_price < full_price, "Fina's bargain passive applies 15% shop discount")
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _move(point: Vector2) -> void:
	await _tree.create_timer(0.61).timeout
	_world.player.reset_trail(point)
	for i: int in 5:
		await _tree.physics_frame


func _approach(id: String) -> void:
	var obj: Node2D = _world.entities_layer.get_node_or_null(id)
	_check.call(obj != null, "Find " + id)
	if obj == null:
		return
	_world.player.reset_trail(obj.position + Vector2(0, 28))
	for i: int in 4:
		await _tree.physics_frame
	_check.call(_world.player.try_interact(), "Talk to " + id)


func _read() -> String:
	var seen: String = ""
	for i: int in 64:
		if not _box.is_dialogue_active():
			return seen
		seen += _box._lines[_box._line_index].text
		_box.click_text()
	_check.call(false, "Coral conversation stalled")
	return seen
