extends "res://tests/integration/main_scene_suite.gd"

var _check: Callable
var _world: WorldMap
var _tree: SceneTree


func run(parent: Node, check: Callable, saves: SaveSystem) -> void:
	_check = check
	_tree = parent.get_tree()
	GameState.reset_new_game()
	GameState.set_flag(GameConstants.INTRO_DONE_FLAG)
	GameState.set_flag(GameConstants.TOWN_INTRO_DONE_FLAG)
	GameState.set_current_room(GameConstants.TOWN_ROOM_ID)
	var snapshot: Dictionary = GameState.to_save_dict()
	snapshot.vitals = {"raine": {"hp": 2, "sp": 0}}
	GameState.from_save_dict(snapshot)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	parent.add_child(_main)
	_world = _main.world_map
	await _tree.process_frame
	await _tree.process_frame
	_press(GameConstants.ACTION_TOWN_GUIDE)
	_check.call(_main.town_guide.visible and not GameState.can_player_move(), "Town guide pauses exploration")
	_check.call(_main.town_guide.destination == "pickle_jar_01", "Town guide highlights the jar before departure")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	var turn: AtlasMotion = _main.town_guide.get_node("AtlasMotion")
	_check.call(_main.town_guide.roster and turn.cue == AtlasMotion.Cue.FOCUS and not turn.reverse, "Residents open before the page settles")
	_press(GameConstants.ACTION_MOVE_LEFT)
	_check.call(not _main.town_guide.roster and turn.reverse, "Immediate reversal reuses the same guide highlight")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(not _main.town_guide.visible and GameState.can_player_move() and not turn.is_processing(), "Closing guide cancels the highlight")
	await _test_hud_width()
	await _check_routes()
	await _test_homes()
	await _test_floors()
	await _test_trade()
	await _test_forge()
	await _test_transfers()
	await _test_reforge()
	await _test_counters()
	await _test_services()
	await _test_alchemy()
	await _test_letter_revisit()
	await _test_kerchief()
	await _test_party_pages()
	await _test_personal_quests()
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()


func _read_dialogue(node_name: String) -> String:
	var obj: Interactable = _world.entities_layer.get_node(node_name) as Interactable
	obj.interact()
	return _finish_dialogue(node_name)


func _finish_dialogue(node_name: String) -> String:
	var dialogue: DialogueBox = _main.dialogue_box
	var pages: PackedStringArray = []
	for i: int in range(16):
		if not dialogue.is_dialogue_active():
			break
		pages.append(dialogue.text_label.text)
		_press(GameConstants.ACTION_INTERACT)
		_press(GameConstants.ACTION_INTERACT)
	_check.call(not pages.is_empty() and GameState.can_player_move(), "Read and close " + node_name)
	return "\n".join(pages)


func _test_kerchief() -> void:
	_world.load_room(GameConstants.TOWN_ROOM_ID)
	await _tree.process_frame
	var gold: int = GameState.gold
	var food: int = GameState.get_item_count("roast_skewer")
	var before: Dictionary = GameState.to_save_dict()
	_read_dialogue("Obj_town_haystack")
	_check.call(GameState.get_item_count("roland_kerchief") == 0, "First look only reveals the cloth")
	_read_dialogue("Obj_town_haystack")
	var early: String = _read_dialogue("Npc_npc_roland")
	_check.call(GameState.get_item_count("roland_kerchief") == 1 and GameState.gold == gold, "Keep cloth before the seal")
	GameState.set_flag("flag_prologue_seal_obtained")
	_choose_kerchief(false)
	_check.call(GameState.get_item_count("roland_kerchief") == 1 and GameState.gold == gold and not GameState.has_flag("flag_returned_roland_kerchief"), "Deferred return stays open")
	_choose_kerchief(true)
	_check_payment(gold, food)
	var saves: SaveSystem = _main.save_system
	_check.call(saves.write_slot(1, GameState.to_save_dict()) == OK, "Save after handover")
	GameState.from_save_dict(saves.read_slot(1).data)
	_read_dialogue("Obj_town_haystack")
	var revisit: String = _read_dialogue("Npc_npc_roland")
	_check.call(revisit != early, "New Roland dialogue after reload")
	_check_payment(gold, food)
	GameState.from_save_dict(before)
	GameState.set_flag("flag_prologue_seal_obtained")
	GameState.set_flag("flag_prologue_completed")
	var hint: String = _read_dialogue("Npc_npc_roland")
	_check.call(hint != early and hint != revisit, "Distinct lead for players without the cloth after farewell")
	GameState.from_save_dict(before)
	GameState.set_flag("flag_prologue_seal_obtained")
	GameState.set_flag("flag_prologue_completed")
	_read_dialogue("Obj_town_haystack")
	_read_dialogue("Obj_town_haystack")
	_choose_kerchief(true)
	_check_payment(gold, food)
	_check.call(GameState.has_flag("flag_prologue_completed") and GameState.region_progress == before.region_progress, "Return after farewell does not affect progress")


func _choose_kerchief(give: bool) -> void:
	var roland: Interactable = _world.entities_layer.get_node("Npc_npc_roland") as Interactable
	var choices: Array = GameState.resolve_default_interaction("npc_roland").entry.get("choices", [])
	roland.interact()
	for i: int in range(16):
		if _main.dialogue_box.choices_panel.visible or not _main.dialogue_box.is_dialogue_active():
			break
		_press(GameConstants.ACTION_INTERACT)
	_check.call(choices.size() == 2 and _main.dialogue_box.choices_panel.visible, "Return or keep the cloth")
	if not give:
		_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.get_item_count("roland_kerchief") == 1 and not GameState.has_flag("flag_returned_roland_kerchief"), "No handover until final line")
	var lines: String = _finish_dialogue("kerchief choice")
	_check.call(choices.size() == 2 and lines.begins_with(choices[0 if give else 1].lines[0].text), "Read the selected branch")


func _check_payment(gold: int, food: int) -> void:
	_check.call(GameState.has_flag("flag_returned_roland_kerchief") and GameState.get_item_count("roland_kerchief") == 0, "Consume kerchief and complete quest")
	_check.call(GameState.get_item_count("roast_skewer") == food + 2 and GameState.gold == gold + 40, "Pay two skewers and forty coins exactly once")
	_check.call(GameState.progression("raine").quest_exp == 152, "Return adds exactly 30 quest EXP on either route")
	_check.call("codex_roland_cape" in GameState.unlocked_codex, "Roland codex can unlock on first handover")


func _test_letter_revisit() -> void:
	_world.load_room(GameConstants.TOWN_ROOM_ID)
	await _tree.process_frame
	var gold: int = GameState.gold
	_read_dialogue("Obj_town_mailbox")
	var previous_mail: String = _read_dialogue("Obj_town_mailbox")
	_read_dialogue("Npc_npc_postman_joe")
	_check.call(_read_dialogue("Obj_town_mailbox") != previous_mail, "Mailbox changes after accepting the letter")
	_world.load_room("room_windbell_inn")
	await _tree.process_frame
	var before: String = _read_dialogue("Obj_inn_display")
	_world.load_room(GameConstants.TOWN_ROOM_ID)
	await _tree.process_frame
	_read_dialogue("Npc_npc_mayor_barton")
	_world.load_room("room_windbell_inn")
	await _tree.process_frame
	GameState.from_save_dict(GameState.to_save_dict())
	var after: String = _read_dialogue("Obj_inn_display")
	_check.call(after != before and _read_dialogue("Obj_inn_display") == after, "Delivery unlocks repeatable ledger pages after loading")
	_check.call(GameState.gold == gold + 35, "Only the letter pays a reward")


func _travel(point: Vector2, destination: String) -> void:
	await _tree.create_timer(0.55).timeout
	_world.player.reset_trail(point)
	for i: int in range(5):
		await _tree.physics_frame
	_check.call(GameState.current_room_id == destination, "Portal arrival at " + destination)


func _visit(pos: Array, id: String) -> void:
	_check.call(_world.restore_player(pos, "up"), "Walkable service point for " + id)
	for i: int in range(4):
		await _tree.physics_frame
	_check.call(_world.player.try_interact(), "Reach " + id)
	for i: int in range(12):
		if not _main.dialogue_box.is_dialogue_active():
			break
		_press(GameConstants.ACTION_INTERACT)
	_check.call(_main.shop_menu.visible and _main.shop_menu.keeper == id, "Service after dialogue at " + id)


func _read_fixture(id: String) -> String:
	var fixture: Interactable = _world.entities_layer.get_node("Obj_" + id) as Interactable
	_check.call(_world.restore_player([fixture.position.x, fixture.position.y + 32], "up"), "Approach " + id)
	for i: int in range(4):
		await _tree.physics_frame
	_check.call(_world.player.get_current_target_summary().get("id") == id, "Target the correct fixture " + id)
	_press(GameConstants.ACTION_INTERACT)
	return _finish_dialogue(id)


func _test_stove() -> void:
	var before: Dictionary = GameState.to_save_dict()
	var memory: String = await _read_fixture("inn_stove_01")
	_check.call(memory.count("\n") > 0, "Read the stove memory")
	var ledger: String = await _read_fixture("inn_display")
	_check.call(ledger != memory, "Ledger remains separate from stove")
	GameState.from_save_dict(GameState.to_save_dict())
	var replay: String = await _read_fixture("inn_stove_01")
	_check.call(memory == replay and GameState.get_inspect_count("inn_stove_01") == 2, "Stove is replayable after load")
	_check.call(GameState.inventory == before.inventory and GameState.gold == before.gold and GameState.flags == before.flags and GameState.region_progress == before.region_progress, "No quest or reward attached to stove")


func _test_homes() -> void:
	var before: Dictionary = GameState.to_save_dict()
	var town: Dictionary = DataManager.get_room(GameConstants.TOWN_ROOM_ID)
	var clock: Dictionary = before.duplicate(true)
	clock.world_minutes = 1250.0
	GameState.from_save_dict(clock)
	_world.load_room(GameConstants.TOWN_ROOM_ID)
	await _tree.physics_frame
	_press(GameConstants.ACTION_TOWN_GUIDE)
	_press(GameConstants.ACTION_MOVE_LEFT)
	_check.call(_main.town_guide._page == TownGuide.Page.HOMES, "Left from the map opens households")
	_press(GameConstants.ACTION_CANCEL)
	var visits: int = 0
	for portal: Dictionary in town.portals:
		var visit: Dictionary = DataManager.town.visit(portal.target_room, GameState.day_minute())
		if visit.is_empty():
			continue
		visits += 1
		await _travel(Vector2(portal.pos[0], portal.pos[1]), portal.target_room)
		var room: Dictionary = DataManager.get_room(portal.target_room)
		for host: String in visit.hosts:
			_check.call(_world.entities_layer.has_node("Npc_" + host), "Host present: " + host)
			var talk: String = _read_dialogue("Npc_" + host)
			_check.call(talk == DataManager.town.period(host, GameState.day_minute()).remark, "Household line for " + host)
			_check.call(not _main.shop_menu.visible and not GameState.shop_open(host), "No shop at home: " + host)
		for item: Dictionary in room.interactables:
			var text: String = await _read_fixture(item.id)
			_check.call(text.count("\n") > 0, "Two pages of family history at " + item.id)
		var exit_pos: Array = room.portals[0].pos
		await _travel(Vector2(exit_pos[0], exit_pos[1]), GameConstants.TOWN_ROOM_ID)
		var expected: Array = town.spawn_points[room.portals[0].target_spawn]
		_check.call(_world.player.position == Vector2(expected[0], expected[1]), "Return to the right house")
	_check.call(visits == 4 and GameState.flags == before.flags and GameState.gold == before.gold, "Visits are optional")
	_check.call(GameState.get_inspect_count("npc_postman_joe") == 0, "Home chat preserves first delivery")
	GameState.from_save_dict(before)
	_world.load_room(GameConstants.TOWN_ROOM_ID)
	_check.call("actions" in GameState.resolve_default_interaction("npc_postman_joe").entry, "Joe still offers the letter")
	for portal: Dictionary in town.portals:
		if portal.target_room == "room_home_post":
			await _travel(Vector2(portal.pos[0], portal.pos[1]), GameConstants.TOWN_ROOM_ID)
	_world.load_room(GameConstants.TOWN_ROOM_ID)
	await _tree.physics_frame


func _test_floors() -> void:
	await _travel(Vector2(288, 256), "room_raine_living")
	await _travel(Vector2(460, 166), "room_raine_house")
	await _travel(Vector2(248, 396), "room_raine_living")
	await _travel(Vector2(288, 428), GameConstants.TOWN_ROOM_ID)
	await _travel(Vector2(248, 540), "room_windbell_inn")
	await _test_stove()
	await _travel(Vector2(460, 166), "room_inn_upstairs")
	var gold: int = GameState.gold
	for id: String in ["inn_west_bed", "inn_east_bed"]:
		var bed: Interactable = _world.entities_layer.get_node("Obj_" + id) as Interactable
		var center: Array = [bed.position.x, bed.position.y - 42]
		_check.call(not _world.restore_player(center, "up"), "Cannot walk into " + id)
		await _visit([bed.position.x, bed.position.y + 39], id)
		_press(GameConstants.ACTION_INTERACT)
		if id == "inn_west_bed":
			_press(GameConstants.ACTION_CANCEL)
			_check.call(GameState.vitals.raine.hp == 2, "Cancel before rest leaves HP unchanged")
			_press(GameConstants.ACTION_INTERACT)
		_press(GameConstants.ACTION_INTERACT)
		_press(GameConstants.ACTION_CANCEL)
	var auto: Dictionary = _main.save_system.read_slot(0).get("data", {})
	for actor: String in GameState.party_ids:
		var stats: Dictionary = DataManager.get_character(actor).stats
		var saved: Dictionary = auto.get("vitals", {}).get(actor, {})
		_check.call(saved.get("hp") == stats.max_hp and saved.get("sp") == stats.max_sp, "Rest saves full vitals for " + actor)
	_check.call(GameState.gold == gold, "Inn beds are free")
	await _travel(Vector2(288, 428), "room_windbell_inn")
	await _travel(Vector2(288, 428), GameConstants.TOWN_ROOM_ID)


func _confirm_trade(cue: String) -> void:
	var cues: Array[String] = []
	var listen: Callable = func(key: String, _db: float) -> void:
		cues.append(key)
	EventBus.sfx_requested.connect(listen)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(cues.is_empty(), "Preview stays quiet before " + cue)
	_press(GameConstants.ACTION_INTERACT)
	EventBus.sfx_requested.disconnect(listen)
	_check.call(cues == [cue], "One completion sound for " + cue)


func _test_trade() -> void:
	_check.call(GameState.shop_quote("npc_brann", "iron_wrist", GameConstants.ShopAction.BUY).is_empty(), "Remote shop denied")
	await _travel(Vector2(208, 1632), "room_red_anvil")
	var gold: int = GameState.gold
	_check.call(not GameState.trade("npc_brann", "iron_wrist", GameConstants.ShopAction.BUY), "No transaction outside shop")
	await _visit([216, 271], "npc_brann")
	var detail: Label = _main.shop_menu.get_node("Board/Detail")
	var caption: Label = _main.shop_menu.get_node("Board/Caption")
	var message: Label = _main.shop_menu.get_node("Board/Message")
	var before: Dictionary = GameState.to_save_dict()
	await _tree.process_frame
	_check.call("铆钉" in caption.text and caption.get_rect().end.y <= 600, "Accessory affix fits the shop caption")
	_check.call("莱恩试穿Ⅰ　攻 18→19" in detail.text and "希尔达试穿Ⅰ　攻 16→17" in detail.text and "铆铜锅盾" in caption.text, "Shop previews both wearers and the matching weapon")
	for i: int in range(3):
		_check.call(detail.get_rect().end.y <= message.position.y, "Equipment preview fits above the trade prompt")
		_press(GameConstants.ACTION_MOVE_DOWN)
		await _tree.process_frame
		if i == 0:
			_check.call("莱恩试穿" in detail.text and "希尔达试穿" not in detail.text and "夹棉护带" in caption.text, "Only show eligible weapon users")
	_check.call(GameState.to_save_dict() == before, "Browsing gear neither spends gold nor equips items")
	_check.call(not GameState.trade("npc_brann", "wheat_roll", GameConstants.ShopAction.BUY), "Reject foreign merchandise")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.gold == gold, "First press previews cost")
	_press(GameConstants.ACTION_INTERACT)
	var auto: Dictionary = _main.save_system.read_slot(0).get("data", {})
	_check.call(auto.get("gold") == gold - 38 and auto.get("inventory", {}).get("iron_wrist") == 1, "Save purchased equipment")
	_check.call(not GameState.trade("npc_brann", "iron_wrist", GameConstants.ShopAction.BUY), "No duplicate equipment")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.equip("iron_wrist", "raine"), "Equip a purchase")
	var base: int = DataManager.get_character("raine").stats.atk
	for i: int in range(2):
		_check.call(GameState.get_battle_setup("windbell_slimes").heroes[0].stats.atk == base + 1, "Apply one craft bonus per battle")
	_check.call(DataManager.get_character("raine").stats.atk == base, "Unchanged character template")
	await _visit([216, 271], "npc_brann")
	_check.call("莱恩正在使用" in detail.text, "Shop shows equipped owner")
	_check.call(not GameState.trade("npc_brann", "iron_wrist", GameConstants.ShopAction.SELL), "Reject sale while equipped")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.equip("iron_wrist", ""), "Unequip before selling")
	await _visit([216, 271], "npc_brann")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_confirm_trade("coin")
	_check.call(GameState.gold == gold - 19 and GameState.get_item_count("iron_wrist") == 0, "Sell once for half price")
	_check.call(not GameState.trade("npc_brann", "iron_wrist", GameConstants.ShopAction.SELL), "Cannot sell missing stock")
	_check.call(not GameState.trade("npc_brann", "iron_wrist", GameConstants.ShopAction.BUY), "Insufficient gold")
	_press(GameConstants.ACTION_CANCEL)


func _test_forge() -> void:
	var before: Dictionary = GameState.to_save_dict()
	var save: Dictionary = GameState.to_save_dict()
	save.gold = 130
	save.inventory = {"thorn_bow": 1, "reed_bow": 1, "riveted_shield": 1, "honey_shield": 1, "iron_sand": 12}
	save.equipped = {"thorn_bow": "raine"}
	save.grades = {"thorn_bow": 2}
	GameState.from_save_dict(save)
	var service: GameConstants.ShopAction = GameConstants.ShopAction.SERVICE
	_check.call(not GameState.trade("npc_brann", "thorn_bow", service), "Requires an open counter")
	await _visit([216, 271], "npc_brann")
	_press(GameConstants.ACTION_MOVE_LEFT)
	var menu: ShopMenu = _main.shop_menu
	_check.call(menu.action == service and menu.goods.size() == 4, "Smith offers all owned weapons")
	_check_wallet(menu.get_node("Board/Wallet"))
	var detail: Label = menu.get_node("Board/Detail")
	_check.call("攻 +5 → +6" in detail.text and "持有 12 / 需要 2" in detail.text, "Grade and forging cost preview")
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.gold == 130 and GameState.get_item_count("iron_sand") == 12, "Cancel forge before spending")
	_press(GameConstants.ACTION_MOVE_UP)
	_check.call(menu.selected == 3 and "蜂蜡圆盾" in menu._rows[0].text, "Fourth weapon reachable")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_check.call(not GameState.trade("npc_brann", "iron_sand", service) and not GameState.trade("npc_iris", "thorn_bow", service), "No invalid smithing")
	for level: int in range(1, 4):
		_confirm_trade("forge")
		var auto: Dictionary = _main.save_system.read_slot(0).data
		_check.call(auto.enhancements.thorn_bow == level and GameState.equipped_stats("raine").atk == 23 + level, "Save and apply forge rank %d" % level)
	_check.call(GameState.gold == 0 and not GameState.inventory.has("iron_sand"), "Spend exactly the scheduled costs")
	_check_wallet(menu.get_node("Board/Wallet"))
	_check.call(not GameState.trade("npc_brann", "thorn_bow", service) and menu.get_node("Board/Trade").disabled, "Enforce maximum enhancement")
	_press(GameConstants.ACTION_CANCEL)
	GameState.from_save_dict(_main.save_system.read_slot(0).data)
	_check.call(GameState.get_battle_setup("windmill_guardian").heroes[0].stats.atk == 26, "Rare +3 weapon survives reload")
	var panel: PartyPanel = _main.book_reader_ui.party_panel
	panel.render(false)
	_check.call(panel._wear.visible and "追风" in panel._wear.text, "Forged weapon offers alternate path")
	panel._wear.pressed.emit()
	_check.call(GameState.item_info("thorn_bow").temper == "pursuit" and GameState.gold == 0, "Retemper equipped weapon for free")
	save.enhancements = {"reed_bow": 1, "iron_sand": 1, "thorn_bow": 5}
	save.inventory.iron_sand = 1
	GameState.from_save_dict(save)
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	_check.call(GameState.to_save_dict().enhancements == {"reed_bow": 1}, "Ignore invalid saved enhancements")
	_check.call(not GameState.trade("npc_brann", "reed_bow", service) and GameState.gold == 130, "No gold loss without materials")
	_check.call(GameState.trade("npc_brann", "reed_bow", GameConstants.ShopAction.SELL) and GameState.trade("npc_brann", "reed_bow", GameConstants.ShopAction.BUY), "Sell and replace a weapon")
	_check.call(GameState.item_info("reed_bow").enhancement == 0, "Repurchase clears old rank")
	save.gold = 0
	save.inventory.iron_sand = 4
	GameState.from_save_dict(save)
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	_check.call(not GameState.trade("npc_brann", "reed_bow", service) and GameState.get_item_count("iron_sand") == 4, "No material loss without gold")
	GameState.from_save_dict(before)


func _test_counters() -> void:
	for keeper: String in DataManager.shops:
		if DataManager.get_shop(keeper).rest:
			continue
		var room: String = DataManager.get_interactable(keeper).room
		_world.load_room(room)
		for i: int in range(4):
			await _tree.physics_frame
		for npc: Dictionary in DataManager.get_room(room).npcs:
			if npc.npc_id == keeper:
				await _visit([npc.pos[0], npc.pos[1] + 49], keeper)
				_press(GameConstants.ACTION_CANCEL)
				_check.call(GameState.can_player_move(), "Leave " + keeper)
		for item: Dictionary in DataManager.get_room(room).interactables:
			if item.id.ends_with("_display") and item.id != "inn_display":
				var description: String = await _read_fixture(item.id)
				_check.call(not description.is_empty(), "Examine the shop display at " + keeper)


func _test_services() -> void:
	var before: Dictionary = GameState.to_save_dict()
	var menu: ShopMenu = _main.shop_menu
	var visited: int = 0
	for keeper: String in DataManager.shops:
		var shop: Dictionary = DataManager.get_shop(keeper)
		if not shop.has("service"):
			continue
		visited += 1
		_world.load_room(DataManager.get_interactable(keeper).room)
		await _tree.process_frame
		for key: String in shop.service.offers:
			var offer: Dictionary = shop.service.offers[key]
			var save: Dictionary = GameState.to_save_dict()
			save.gold = 200
			save.world_minutes = 630
			save.inventory = offer.costs.duplicate()
			save.known_weaknesses = {}
			save.vitals = {"raine": {"hp": 1, "sp": 0}, "hilda": {"hp": 175, "sp": 29}}
			GameState.from_save_dict(save)
			menu.open(keeper)
			_check.call(menu.visible, "Daytime service " + keeper)
			if key == "supplies":
				_test_shelves(menu)
			_press(GameConstants.ACTION_MOVE_LEFT)
			for index: int in shop.service.offers.keys().find(key):
				_press(GameConstants.ACTION_MOVE_DOWN)
			_check.call(menu.action == GameConstants.ShopAction.SERVICE and menu.goods[menu.selected] == key, "Choose service " + key)
			await _tree.process_frame
			var products: Array = offer.get("items", {}).keys()
			var row: Button = menu._rows[menu.selected % menu._rows.size()]
			if products.size() == 1:
				_check.call(row.icon == menu.get_theme_icon(products.front(), &"Item"), "Show the product of " + key)
			else:
				_check.call(row.icon == null, "No arbitrary item icon for " + key)
			var detail: Label = menu.get_node("Board/Detail")
			_check.call(detail.get_rect().end.y <= menu.get_node("Board/Message").position.y, "Trade preview fits " + key)
			var prior: Dictionary = GameState.to_save_dict()
			_press(GameConstants.ACTION_INTERACT)
			_press(GameConstants.ACTION_CANCEL)
			_check.call(GameState.to_save_dict() == prior and menu.visible, "Cancel service " + key)
			_press(GameConstants.ACTION_INTERACT)
			_press(GameConstants.ACTION_INTERACT)
			var auto: Dictionary = _main.save_system.read_slot(0).data
			_check.call(auto.gold == 200 - offer.price and auto.world_minutes == 630, "Charge once without skipping time " + key)
			for id: String in offer.costs:
				_check.call(not auto.inventory.has(id), "Consume ingredient " + id)
			if offer.has("items"):
				_check.call(auto.inventory == offer.items, "Receive the exact bundle or order " + key)
				if offer.costs:
					_check.call(not GameState.trade(keeper, key, menu.action), "No missing ingredient trades " + key)
			elif offer.has("survey"):
				var tags: Array = DataManager.get_enemy(offer.survey).weaknesses
				_check.call(auto.known_weaknesses[offer.survey] == [tags[0]], "Survey saved for next fight " + key)
				for i: int in range(1, tags.size()):
					_check.call(GameState.trade(keeper, key, menu.action), "Next unknown weakness")
				_check.call(not GameState.trade(keeper, key, menu.action) and GameState.known_weaknesses[offer.survey] == tags, "No charge for known information")
			else:
				_check.call(auto.vitals.raine.hp == 1 + offer.restore.hp and auto.vitals.hilda.hp == 185 and auto.vitals.hilda.sp == 30, "Meal recovery is capped")
			_press(GameConstants.ACTION_CANCEL)
	_check.call(visited == 10, "Every non-smith vendor has a specialty")
	_test_order_checks()
	GameState.from_save_dict(before)


func _test_shelves(menu: ShopMenu) -> void:
	_check.call(menu.goods.size() == 9, "Grocer has three full shelves")
	for i: int in range(3):
		_press(GameConstants.ACTION_MOVE_DOWN)
	_check.call(menu.goods[menu.selected] == "iron_sand" and "铁砂" in menu._rows[0].text, "Buy material from second shelf")
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.get_item_count("iron_sand") == 1 and GameState.gold == 186, "Material purchase")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.gold == 193 and GameState.get_item_count("iron_sand") == 0, "Resell on same shelf")
	_press(GameConstants.ACTION_CANCEL)
	var save: Dictionary = GameState.to_save_dict()
	save.gold = 200
	GameState.from_save_dict(save)
	menu.open("npc_nella")


func _test_order_checks() -> void:
	var save: Dictionary = GameState.to_save_dict()
	save.current_room_id = "room_blue_stitch"
	save.inventory = {"linen": 2, "iron_sand": 2, "linen_cape": 1}
	save.gold = 100
	GameState.from_save_dict(save)
	var service: GameConstants.ShopAction = GameConstants.ShopAction.SERVICE
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	_check.call(not GameState.trade("npc_iris", "cloak", service) and GameState.inventory == save.inventory, "Duplicate crafting consumes nothing")
	save.inventory.erase("linen_cape")
	GameState.from_save_dict(save)
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	_check.call(GameState.shop_quote("npc_iris", "cloak", service).reason == "", "Valid quote with enough ingredients")
	GameState.consume_item("iron_sand")
	_check.call(not GameState.trade("npc_iris", "cloak", service) and GameState.get_item_count("linen") == 2 and GameState.gold == 100, "Recheck all costs before deducting")
	save.current_room_id = "room_windbell_inn"
	save.vitals = {}
	GameState.from_save_dict(save)
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	_check.call(not GameState.trade("npc_maud", "soup", service) and GameState.gold == 100, "No charge at full health")


func _test_alchemy() -> void:
	var before: Dictionary = GameState.to_save_dict()
	_world.load_room("room_mint_leaf")
	await _tree.process_frame
	var save: Dictionary = GameState.to_save_dict()
	save.world_minutes = 630
	save.gold = 500
	save.inventory = {"tough_fiber": 20, "slime_gel": 20, "honey_wax": 20, "wind_dust": 20, "iron_sand": 2}
	GameState.from_save_dict(save)
	var brew: GameConstants.ShopAction = GameConstants.ShopAction.ALCHEMY
	var menu: ShopMenu = _main.shop_menu
	menu.open("npc_orio")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_check.call(menu.action == brew and menu.goods.size() == 9, "Three pages of alchemy at the pharmacy")
	var prior: Dictionary = GameState.to_save_dict()
	_check.call(not GameState.trade("npc_orio", "gale_bow_4", brew) and not GameState.trade("npc_orio", "wind_draught_4", brew), "No skipping tiers or levels")
	_check.call(not GameState.trade("npc_orio", "missing", brew) and not GameState.trade("npc_iris", "gale_bow_3", brew), "Reject unknown or remote recipes")
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.to_save_dict() == prior, "No cost for previews, locked recipes or cancellation")
	for i: int in range(9):
		var key: String = menu.goods[i]
		var quote: Dictionary = GameState.shop_quote("npc_orio", key, brew)
		if i in [3, 6]:
			_press(GameConstants.ACTION_CANCEL)
			save = GameState.to_save_dict()
			save.party_exp = 167 if i == 3 else 423
			GameState.from_save_dict(save)
			if i == 3:
				_check.call(GameState.equip("gale_bow", "raine") and GameState.equip("amber_shield", "hilda"), "Equip both crafted weapons")
				GameState.set_current_room("room_red_anvil")
				GameState.set_ui_mode(GameConstants.UIMode.SHOP)
				_check.call(GameState.trade("npc_brann", "gale_bow", GameConstants.ShopAction.SERVICE), "Smith can enhance crafted weapons")
				GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
				GameState.set_current_room("room_mint_leaf")
			else:
				_check.call(GameState.shop_quote("npc_orio", key, brew).price == 80, "Regular fee without catalyst")
				save.inventory.old_gear = 1
				GameState.from_save_dict(save)
				_check.call(GameState.shop_quote("npc_orio", key, brew).price == 40, "Reusable gear halves the final fee")
			menu.open("npc_orio")
			_press(GameConstants.ACTION_MOVE_RIGHT)
			_press(GameConstants.ACTION_MOVE_RIGHT)
			for step: int in i:
				_press(GameConstants.ACTION_MOVE_DOWN)
			quote = GameState.shop_quote("npc_orio", key, brew)
		await _tree.process_frame
		var product: Button = menu._rows[i % menu._rows.size()]
		_check.call(product.icon == menu.get_theme_icon(quote.product, &"Item"), "Recipe shows product " + key)
		var frame: TextureRect = product.get_node_or_null("Quality")
		if quote.has("tier"):
			_check.call(frame != null and frame.visible and frame.texture == menu.get_theme_icon("tier_%d" % quote.tier, &"Quality"), "Crafting previews the result tier " + key)
		else:
			_check.call(frame == null or not frame.visible, "Potions have no equipment grade")
		var detail: Label = menu.get_node("Board/Detail")
		_check.call(detail.get_rect().end.y <= menu.get_node("Board/Message").position.y and "材料" in detail.text, "Recipe fits above confirmation " + key)
		prior = GameState.to_save_dict()
		for ingredient: String in quote.costs:
			_check.call(DataManager.get_item(ingredient).source in menu.get_node("Board/Caption").text, "Show material source " + ingredient)
		_confirm_trade("alchemy")
		var auto: Dictionary = _main.save_system.read_slot(0).data
		_check.call(auto.gold == prior.gold - quote.price and auto.inventory.get(quote.product) == 1, "Auto-save correct recipe " + key)
		for ingredient: String in quote.costs:
			_check.call(auto.inventory.get(ingredient, 0) == prior.inventory[ingredient] - quote.costs[ingredient], "Exact alchemy ingredients " + key)
		if quote.has("tier"):
			_check.call(not GameState.trade("npc_orio", key, brew) and auto.grades.get(quote.product, 0) == quote.tier, "No duplicate weapon " + key)
		else:
			_check.call(GameState.trade("npc_orio", key, brew) and GameState.get_item_count(quote.product) == 2, "Repeat potion " + key)
		_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_CANCEL)
	save = _main.save_system.read_slot(0).data
	GameState.from_save_dict(save)
	var setup: Dictionary = GameState.get_battle_setup("windmill_guardian")
	_check.call(GameState.get_item_count("old_gear") == 1 and setup.heroes[0].stats.atk == 32 and setup.heroes[1].stats.def == 30, "Keep catalyst, owner, grade and enhancement through reload")
	_check.call(GameState.item_info("gale_bow").enhancement == 1 and GameState.item_info("amber_shield").quality == "稀有", "Alchemy keeps forging and quality")
	setup.heroes[0].vitals = {"hp": 1, "sp": 0}
	for potion: String in ["gel_salve", "wind_draught", "amber_elixir"]:
		var fight: BattleEngine = BattleEngine.new(setup, 2, true)
		var result: Dictionary = fight.act(GameConstants.BattleAction.ITEM, 0, potion)
		var effect: Dictionary = DataManager.get_item(potion).battle_effect
		_check.call(result.effects[0][effect.type] == effect.value and fight.result().inventory[potion] == 1, "Use alchemy product in battle " + potion)
	save.inventory.erase("slime_gel")
	save.inventory.erase("amber_shield")
	GameState.from_save_dict(save)
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	prior = GameState.to_save_dict()
	_check.call(not GameState.trade("npc_orio", "amber_shield_3", brew) and not GameState.trade("npc_orio", "amber_shield_5", brew) and GameState.to_save_dict() == prior, "No partial ingredient loss or bypass at high level")
	GameState.from_save_dict(before)


func _check_routes() -> void:
	var town: Dictionary = DataManager.get_room(GameConstants.TOWN_ROOM_ID)
	var rooms: Array[String] = ["room_raine_house", "room_inn_upstairs"]
	for door: Dictionary in town.portals:
		if not door.has("requires_flag"):
			rooms.append(door.target_room)
	rooms.append(GameConstants.TOWN_ROOM_ID)
	for id: String in rooms:
		_world.load_room(id)
		await _tree.physics_frame
		await _tree.physics_frame
		var room: Dictionary = DataManager.get_room(id)
		var reached: Dictionary = _reachable(room)
		for portal: Dictionary in room.portals:
			var p: Vector2i = Vector2i(portal.pos[0], portal.pos[1])
			var nearest: Vector2i = p.snapped(Vector2i(8, 8))
			_check.call(reached.has(nearest), "Walk from spawn to " + portal.id)
		for prop: Dictionary in room.interactables:
			if id == "room_raine_house" or prop.id.begins_with("home_") or prop.id.begins_with("keepsake_") or prop.id.ends_with("_display") or prop.id in ["inn_west_bed", "inn_east_bed", "home_kettle", "inn_stove_01"]:
				var access: Vector2i = Vector2i(prop.pos[0], prop.pos[1] + 32).snapped(Vector2i(8, 8))
				_check.call(reached.has(access), "Reach interaction: " + prop.id)
		for npc: Dictionary in room.npcs:
			if DataManager.shops.has(npc.npc_id):
				var point: Vector2i = Vector2i(npc.pos[0], npc.pos[1] + 47).snapped(Vector2i(8, 8))
				_check.call(reached.has(point), "Walk to counter at " + npc.npc_id)


func _reachable(room: Dictionary) -> Dictionary:
	var area: Rect2i = Rect2i(0, 0, room.width_tiles * room.tile_size, room.height_tiles * room.tile_size)
	var origin: Vector2i = Vector2i(_world.player.position).snapped(Vector2i(8, 8))
	var stack: Array[Vector2i] = [origin]
	var reached: Dictionary = {}
	var pose: Transform2D = _world.player.global_transform
	while not stack.is_empty():
		var point: Vector2i = stack.pop_back()
		if reached.has(point):
			continue
		reached[point] = true
		pose.origin = _world.map_root.to_global(Vector2(point))
		for step: Vector2i in [Vector2i(8, 0), Vector2i(-8, 0), Vector2i(0, 8), Vector2i(0, -8)]:
			var next: Vector2i = point + step
			if area.has_point(next) and not reached.has(next) and not _world.player.test_move(pose, Vector2(step)):
				stack.append(next)
	return reached


func _test_paging(book: BookReaderUI) -> void:
	_press(GameConstants.ACTION_PATH_ACTION)
	var panel: AtlasMotion = book._tabs.get_node("AtlasMotion")
	_check.call(book._active_tab == 0 and panel.cue == AtlasMotion.Cue.BOOKMARK, "Tab immediately opens the shelf")
	var first: String = book._selected_book_id
	await _tree.process_frame
	await _tree.process_frame
	var spread: Rect2 = book._leaf._left.get_global_rect()
	_press(GameConstants.ACTION_MOVE_DOWN)
	var paper: BookLeaf = book._leaf
	_check.call(book._selected_book_id != first and not panel.is_processing() and paper.is_processing() and not paper.reverse, "Switch books mid-fold")
	await _tree.process_frame
	await _tree.process_frame
	_check.call(paper._left.get_global_rect() == spread, "Long title keeps the spine in place")
	for page: PanelContainer in paper._copies:
		_check.call(page.size == spread.size, "Turning sheet has room for footnotes")
	_press(GameConstants.ACTION_MOVE_UP)
	_check.call(book._selected_book_id == first and paper.reverse and paper._paper.gui_disable_input, "Reversing uses an input-free copy")
	await _tree.create_timer(0.32).timeout
	_check.call(not paper.is_processing() and book._selected_book_id == first, "Real pages remain after turning")
	_press(GameConstants.ACTION_MOVE_DOWN)
	for step: int in 16:
		_press(GameConstants.ACTION_PATH_ACTION)
		_check.call(book._active_tab == (step + 1) % 8, "Every tab applies in the same frame")
	_check.call(not paper.is_processing() and panel.is_processing(), "Tab change stops page turning and moves bookmark")
	await _tree.create_timer(0.28).timeout
	_check.call(not panel.is_processing() and panel.cue == AtlasMotion.Cue.REST, "Bookmark stops processing instead of looping")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(book.atlas.visible, "Return before opening equipment")


func _test_hud_width() -> void:
	var original: Dictionary = GameState.to_save_dict()
	var busy: Dictionary = original.duplicate(true)
	busy.gold = 999999
	busy.current_room_id = "room_red_anvil"
	busy.world_minutes = 1330
	busy.unlocked_skits.assign(DataManager.skits.keys())
	GameState.from_save_dict(busy)
	_main.hud._refresh_all()
	await _tree.process_frame
	await _tree.process_frame
	var top: HBoxContainer = _main.hud.get_node("TopBar")
	_check.call("已打烊" in _main.hud.room_sub_label.text and _main.hud.skit_btn.visible, "Closed hours and unseen skits are displayed together")
	_check.call(top.get_combined_minimum_size().x <= _main.hud.size.x - 36, "Hours and six-digit balance fit inside HUD margins")
	_check_wallet(top.get_node("StatsPanel/StatsHBox/Wallet"))
	GameState.from_save_dict(original)
	_main.hud._refresh_all()


func _check_wallet(wallet: HBoxContainer) -> void:
	_check.call(wallet.get_node("Coin").texture == wallet.get_theme_icon("gold", &"Reward") and wallet.get_node("Gold").text == "%d G" % GameState.gold, "Current balance and currency icon in " + str(wallet.get_path()))


func _check_inventory_rows(book: BookReaderUI) -> void:
	book.open_journal(2)
	_check_wallet(book.get_node("CenterContainer/ModalPanel/MainVBox/HeaderHBox/Wallet"))
	await _tree.process_frame
	await _tree.process_frame
	_check.call(book.list_vbox.get_child_count() == DataManager.items.size(), "Every item is listed")
	for row: Button in book.list_vbox.get_children():
		var id: String = row.get_meta("id")
		var item: Dictionary = GameState.item_info(id)
		var frame: TextureRect = row.get_node_or_null("Quality")
		_check.call((frame != null) == item.has("quality"), "Only graded equipment has a frame " + id)
		if frame:
			_check.call(frame.texture == book.get_theme_icon("tier_%d" % item.tier, &"Quality") and row.get_global_rect().encloses(frame.get_global_rect()), "Frame fits " + id)
		var font: Font = row.get_theme_font("font")
		var width: float = font.get_string_size(row.text, HORIZONTAL_ALIGNMENT_LEFT, -1, row.get_theme_font_size("font_size")).x
		width += row.get_theme_stylebox("normal").get_minimum_size().x
		width += row.get_theme_constant("icon_max_width") + row.get_theme_constant("h_separation")
		_check.call(row.icon == book.get_theme_icon(id, &"Item") and width <= row.size.x, "Icon, name and quantity fit " + id)
		book._show_item_detail(id)
		var detail: String = book.detail_body.get_parsed_text()
		_check.call(item.description in detail and item.roast in detail, "Item keeps its effect and flavor " + id)
		if item.has("quality"):
			_check.call(item.quality in detail and (PartyPanel.STATS[item.passive.stat] + " +%d" % item.passive.value) in detail, "Inspect the actual quality bonus " + id)
		if item.get("craft", ""):
			_check.call(item.craft in detail, "Keep regional craft beside the bonus " + id)
		if item.has("awakening"):
			_check.call(item.trial_hint in detail and detail.find("EX · ") < detail.find(item.roast), "Awakening comes before flavor " + id)
	book._show_item_detail("reed_bow")
	book._show_item_detail("reed_bow")
	_check.call(book.detail_body.get_parsed_text().count("搭配夹棉护带") == 1, "One pair hint on repeated inspection")
	book._show_item_detail("roast_skewer")
	_check.call("EX ·" not in book.detail_body.get_parsed_text() and "搭配夹棉护带" not in book.detail_body.get_parsed_text(), "Food clears weapon details")
	book.close_journal()


func _test_status(book: BookReaderUI) -> void:
	var before: Dictionary = GameState.to_save_dict()
	for step: int in 4:
		_press(GameConstants.ACTION_MOVE_UP)
	_press(GameConstants.ACTION_INTERACT)
	var status: HeroStatus = book.get_node("HeroStatus")
	_check.call(status.is_visible_in_tree() and status._hero.id == "raine" and status._page == 0, "Open status from atlas")
	_check.call(status._stats == GameState.equipped_stats("raine") and status._growth.milestone_exp == 226, "Status uses actual combat stats and EXP")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_check.call(status._hero.id == "hilda" and "分锅" in status._learning(10), "Switch to partner and see her study thresholds")
	_press(GameConstants.ACTION_INTERACT)
	_check.call(status._page == 1 and "3 阶" in status._learning(5), "Show stat bonuses beside rank thresholds")
	status.get_node("Prev").pressed.emit()
	_check.call(status._page == 1 and status._hero.id == "raine" and "牵制射击" in status._learning(10), "Same milestone page when comparing heroes")
	var pages: int = ceili(float(DataManager.battle_rules.growth.milestones.size()) / HeroStatus.PAGE_SIZE)
	for i: int in pages:
		_check.call(status._page == i + 1, "Read milestone page %d" % i)
		status.get_node("Flip").pressed.emit()
	_check.call(status._page == 0 and GameState.to_save_dict() == before, "Reading status never mutates a save")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(book.atlas.visible, "Status returns to atlas")
	for step: int in 4:
		_press(GameConstants.ACTION_MOVE_DOWN)


func _test_party_pages() -> void:
	var snapshot: Dictionary = GameState.to_save_dict()
	var full_bag: Dictionary = snapshot.duplicate(true)
	for id: String in DataManager.items:
		full_bag.inventory[id] = 1
	GameState.from_save_dict(full_bag)
	await _check_inventory_rows(_main.book_reader_ui)
	snapshot.party_exp = 45
	snapshot.unlocked_books.assign(DataManager.books.keys())
	snapshot.inventory = {"reed_bow": 1, "iron_wrist": 1}
	GameState.from_save_dict(snapshot)
	var book: BookReaderUI = _main.book_reader_ui
	_press(GameConstants.ACTION_OPEN_JOURNAL)
	_check.call(book.atlas.is_visible_in_tree(), "Journal opens on illustrated index")
	_check_wallet(book.atlas.get_node("Clock/Wallet"))
	_test_status(book)
	await _test_paging(book)
	_press(GameConstants.ACTION_INTERACT)
	await _tree.process_frame
	_check.call(book.party_panel.is_visible_in_tree(), "Open equipment tab")
	var level: HBoxContainer = book.party_panel.get_node("Profile/Column/Level")
	_check.call(level.get_node("Book").texture == book.get_theme_icon("exp", &"Reward") and "EXP" in level.get_node("Progress").text, "Character level pairs the journey book with EXP")
	var summary: String = book.party_panel.get_node("Build/Column/Trait").text
	_check.call("战斗 45 EXP" in summary and "任务 152 EXP" in summary and "距升级 226 EXP" in summary and "HP +20" in summary, "Show quest and combat credit with next level gains")
	var rows: VBoxContainer = book.party_panel._rows
	var first: Button = rows.get_child(0)
	var second: Button = rows.get_child(1)
	var rect: Rect2 = second.get_global_rect()
	var hover: InputEventMouseMotion = InputEventMouseMotion.new()
	hover.position = rect.get_center()
	hover.relative = Vector2.DOWN
	_main.get_viewport().push_input(hover, true)
	_check.call(book.party_panel._cursor == 1 and second.get_global_rect() == rect, "Hover during page turn keeps the original hit area")
	_press(GameConstants.ACTION_MOVE_UP)
	_check.call(first == rows.get_child(0) and book.party_panel._cursor == 0, "Keyboard takes over without rebuilding equipment slots")
	_press(GameConstants.ACTION_INTERACT)
	var gear_text: Label = book.party_panel.get_node("Build/Column/Text")
	_check.call("搭配夹棉护带" in gear_text.text and "攻  21 → 23" in gear_text.text, "Journal previews paired gear and actual post-level attack")
	_check.call(book.party_panel._ids == ["reed_bow"] and GameState.equipped.is_empty(), "Weapon slot filters compatible candidates and previews before equip")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(book.party_panel._picking == -1 and not book.atlas.visible, "Cancel returns to slots")
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.equipped.get("reed_bow") == "raine" and "iron_wrist" in GameState.secondary, "Choose weapon and second accessory slot")
	_check.call((book.party_panel._rows.get_child(2) as Button).icon == book.get_theme_icon("iron_wrist", &"Item"), "Second slot shows equipped item icon")
	_check.call(AtlasMotion.on(rows.get_child(2)).cue == AtlasMotion.Cue.EQUIP, "Feedback belongs to the newly equipped row")
	_press(GameConstants.ACTION_BOOST_DEC)
	_check.call(not GameState.equipped.has("iron_wrist") and AtlasMotion.on(rows.get_child(2)).cue == AtlasMotion.Cue.REMOVE, "Q replaces equip feedback immediately")
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_PATH_ACTION)
	await _tree.process_frame
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	var accent: AtlasMotion = book.party_panel._tree.get_node("AtlasMotion")
	_check.call(GameState.study_plan("raine").ranks.get("skill_fork_arrow") == 1 and accent.cue == AtlasMotion.Cue.LEARN and accent._path.size() == 4, "Learn by keyboard with prerequisite trace")
	_press(GameConstants.ACTION_BOOST_DEC)
	_check.call(accent.cue == AtlasMotion.Cue.REFUND and not GameState.study_plan("raine").ranks.has("skill_fork_arrow"), "Refund interrupts the same medal")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.study_plan("raine").worn == ["familiar"], "Automatically equip first passive")
	_press(GameConstants.ACTION_OPEN_SKIT)
	_check.call(GameState.study_plan("raine").worn.is_empty(), "H toggles learned passive in journal")
	_press(GameConstants.ACTION_MOVE_DOWN)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(not GameState.study_plan("raine").ranks.has("ink") and accent.cue == AtlasMotion.Cue.POINT, "Locked leaf never shows success")
	_press(GameConstants.ACTION_MOVE_LEFT)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.study_plan("raine").ranks.has("ink"), "Learn the branch in order")
	_press(GameConstants.ACTION_MOVE_LEFT)
	_press(GameConstants.ACTION_BOOST_DEC)
	_check.call(GameState.study_plan("raine").ranks.has("co_draw"), "Cannot orphan a learned skill")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_BOOST_DEC)
	_press(GameConstants.ACTION_MOVE_LEFT)
	_press(GameConstants.ACTION_BOOST_DEC)
	_press(GameConstants.ACTION_BOOST_INC)
	_press(GameConstants.ACTION_INTERACT)
	_check.call(GameState.study_plan("hilda").ranks.get("skill_iron_bash") == 2, "Switch actor before upgrade")
	var reset: Button = book.party_panel.get_node("Build/Column/Actions/Reset")
	reset.pressed.emit()
	_check.call(not GameState.study_plan("hilda").ranks.is_empty(), "Reset asks for confirmation")
	reset.pressed.emit()
	_check.call(GameState.study_plan("hilda").ranks.is_empty() and GameState.study_plan("raine").ranks == {"familiar": 1}, "Reset only this actor")
	_press(GameConstants.ACTION_TOWN_GUIDE)
	_press(GameConstants.ACTION_INTERACT)
	var tree: StudyTree = book.party_panel._tree
	_check.call(not tree._blocked("skill_cover") and tree._blocked("skill_share") and tree._blocked("skill_soup"), "Learned, level-gated and quest-gated medals differ")
	_check.call("skill_cover" in GameState.study_plan("hilda").active, "Learn cover on advanced page")
	_press(GameConstants.ACTION_OPEN_SKIT)
	_check.call("skill_cover" not in GameState.study_plan("hilda").active, "Unequip without refund")
	_press(GameConstants.ACTION_TOWN_GUIDE)
	_check.call(tree._blocked("ex_banquet") and tree._blocked("rescue"), "Unavailable EX and high-level passive show a lock")
	_check.call(book.party_panel._accept.disabled and "大铁灶" in book.party_panel._column.get_node("Trait").text, "Locked EX shows a destination")
	_press(GameConstants.ACTION_CANCEL)
	_check.call(book.atlas.is_visible_in_tree() and not accent.is_processing(), "Return to index cancels skill effects")
	_press(GameConstants.ACTION_CANCEL)
	await _tree.process_frame
	_check.call(GameState.can_player_move(), "Leave build pages")
	_check.call(_main.save_system.write_slot(2, GameState.to_save_dict()) == OK, "Write v6 loadout")
	var restored: Dictionary = _main.save_system.read_slot(2).get("data", {})
	GameState.from_save_dict(restored)
	_check.call(GameState.study_plan("raine").ranks == {"familiar": 1} and GameState.secondary == ["iron_wrist"] and GameState.equipped.get("reed_bow") == "raine", "Read back study and gear")


func _test_personal_quests() -> void:
	var learned: Array[String] = []
	var collect: Callable = func(message: String, _accent: String) -> void:
		if "习得 EX" in message:
			learned.append(message)
	EventBus.toast_requested.connect(collect)
	GameState.set_flag("flag_prologue_seal_obtained")
	for phase: int in 2:
		if phase == 1:
			GameState.set_flag("flag_prologue_completed")
		for actor: String in ["raine", "hilda"]:
			for step: int in 2:
				var goal: Dictionary = GameState.progression(actor).objective
				var info: Dictionary = DataManager.get_interactable(goal.object)
				_world.load_room(info.room)
				await _tree.process_frame
				var fixture: Interactable = _world.entities_layer.get_node("Obj_" + goal.object)
				var before: int = GameState.get_inspect_count(goal.object)
				fixture.interact()
				for i: int in 12:
					if _main.dialogue_box.choices_panel.visible:
						break
					_press(GameConstants.ACTION_INTERACT)
				_check.call(_main.dialogue_box.choices_panel.visible, "Choose how to handle " + goal.object)
				if not info.quest.choices[0].has("actions"):
					_press(GameConstants.ACTION_MOVE_DOWN)
				_press(GameConstants.ACTION_INTERACT)
				_check.call(not GameState.has_flag(goal.complete_flag), "Wait for final line")
				_finish_dialogue(goal.object)
				_check.call(GameState.has_flag(goal.complete_flag) and GameState.get_inspect_count(goal.object) == before, "Keep regular inspection on " + goal.object)
			_check.call(GameState.study_plan(actor).available.size() == phase + 1, "Unlock one EX per story stage")
			var skill: String = DataManager.get_character(actor).ex_skills[phase]
			_check.call(DataManager.get_skill(skill).name in str(learned), "Announce learned technique outside dialogue")
			GameState.set_flag(DataManager.get_skill(skill).unlock_flag)
	EventBus.toast_requested.disconnect(collect)
	_check.call(learned.size() == 4, "Announce each EX only once")


func _test_transfers() -> void:
	var original: Dictionary = GameState.to_save_dict()
	var save: Dictionary = original.duplicate(true)
	save.current_room_id = "room_red_anvil"
	save.world_minutes = 630
	save.inventory = {"reed_bow": 1, "gale_bow": 1, "honey_shield": 1, "iron_wrist": 1}
	save.equipped = {"reed_bow": "raine"}
	save.enhancements = {"reed_bow": 3, "gale_bow": 1}
	save.grades = {"gale_bow": 2}
	save.tempered = ["reed_bow"]
	GameState.from_save_dict(save)
	_world.load_room("room_red_anvil")
	await _tree.process_frame
	var options: Array[Dictionary] = GameState.forge_pairs("npc_brann")
	_check.call(options.size() == 1 and GameState.forge_pairs("npc_iris").is_empty(), "Only same-type owned weapon pairs at the smith")
	var pair: Dictionary = options[0]
	_check.call(not GameState.transfer_forge("npc_brann", pair), "Transfer requires open shop")
	var menu: ShopMenu = _main.shop_menu
	menu.open("npc_brann")
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_press(GameConstants.ACTION_MOVE_RIGHT)
	_check.call(menu.action == GameConstants.ShopAction.TRANSFER and "→" in menu.get_node("Board/Detail").text, "Transfer tab previews both changes")
	var frame: TextureRect = menu._rows[0].get_node_or_null("Quality")
	_check.call(frame != null and frame.visible and frame.texture == menu.get_theme_icon("tier_0", &"Quality") and menu._rows[0].icon == menu.get_theme_icon(pair.left, &"Item"), "Transfer reuses the first weapon's own quality")
	var before: Dictionary = GameState.to_save_dict()
	for id: String in ["reed_bow", "honey_shield", "iron_wrist", "thorn_bow"]:
		var forged: Dictionary = pair.duplicate()
		forged.right = id
		_check.call(not GameState.transfer_forge("npc_brann", forged), "Reject invalid target " + id)
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(before == GameState.to_save_dict(), "Cancelled transfer preserves both weapons")
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_INTERACT)
	var auto: Dictionary = _main.save_system.read_slot(0).data
	_check.call(not GameState.transfer_forge("npc_brann", pair), "Stale quote cannot reverse transaction")
	_press(GameConstants.ACTION_CANCEL)
	GameState.from_save_dict(auto)
	var loaded: Dictionary = GameState.to_save_dict()
	_check.call(loaded.enhancements == {"reed_bow": 1, "gale_bow": 3} and loaded.tempered == ["gale_bow"], "Exchange both ranks and move alternate +3 branch")
	_check.call(loaded.equipped == before.equipped and loaded.grades == before.grades and loaded.inventory == before.inventory and loaded.gold == before.gold, "No cost, item change, grade loss or unequip")
	_check.call(GameState.item_info("gale_bow").temper == "pursuit", "Transferred branch survives disk reload")
	save.enhancements = {"reed_bow": 2}
	GameState.from_save_dict(save)
	menu.open("npc_brann")
	_check.call(GameState.transfer_forge("npc_brann", GameState.forge_pairs("npc_brann")[0]), "Transfer onto unenhanced weapon")
	_check.call(GameState.to_save_dict().enhancements == {"gale_bow": 2}, "No zero-level entry is saved")
	_press(GameConstants.ACTION_CANCEL)
	GameState.from_save_dict(original)
	_world.load_room(original.current_room_id)
	await _tree.process_frame


func _test_reforge() -> void:
	var original: Dictionary = GameState.to_save_dict()
	var save: Dictionary = original.duplicate(true)
	save.current_room_id = "room_red_anvil"
	save.world_minutes = 630
	save.gold = 220
	save.flags.erase("flag_prologue_seal_obtained")
	save.inventory = {"reed_bow": 1, "honey_shield": 1, "iron_wrist": 1, "iron_sand": 4, "charcoal": 2}
	save.equipped = {"reed_bow": "raine", "honey_shield": "hilda"}
	save.enhancements = {"reed_bow": 3, "honey_shield": 3}
	save.grades = {"reed_bow": 2}
	save.tempered = ["reed_bow"]
	GameState.from_save_dict(save)
	var action: GameConstants.ShopAction = GameConstants.ShopAction.REFORGE
	_check.call(GameState.shop_entries("npc_brann", action).is_empty(), "Reforge hidden in prologue")
	_world.load_room("room_west_border_gate")
	await _travel(Vector2(384, 220), "room_west_border_gate")
	_check.call("过路簿" in _finish_dialogue("canyon gate"), "Unsigned gate refuses passage")
	save.flags.flag_prologue_seal_obtained = true
	save.flags.flag_prologue_completed = true
	save.weapon_trials = {"honey_shield": 2}
	GameState.from_save_dict(save)
	_check.call(GameState.shop_quote("npc_brann", "reed_bow", action).is_empty(), "Signature alone grants no craft")
	GameState.record_default_inspection("copper_bellows")
	_check.call(GameState.get_inspect_count("copper_bellows") == 0, "Cannot learn bellows remotely")
	_world.load_room("room_west_border_gate")
	await _travel(Vector2(384, 220), "room_copper_forge")
	_check.call(GameState.shop_entries("copper_anvil", action).is_empty(), "Read bellows instructions first")
	var tasks: Dictionary = GameState.quest_log()
	_check.call("weapon_reed_bow" in tasks and "风箱" in tasks.forge_red_canyon.goal, "Canyon combat opens the bow trial alongside the workshop")
	await _read_fixture("copper_bellows")
	_check.call("旧武器" in GameState.quest_log().forge_red_canyon.goal, "First heat asks for an old weapon")
	await _visit([288, 257], "copper_anvil")
	var menu: ShopMenu = _main.shop_menu
	_check.call(menu.get_node("Board/Tabs/Reforge").visible, "Unlock reforge only at copper workshop")
	_press(GameConstants.ACTION_MOVE_LEFT)
	_check.call(menu.action == action and menu.goods == ["reed_bow", "honey_shield"], "Reforge owned weapons only")
	_check.call("攻击 +7 → +12" in menu.get_node("Board/Detail").text and "免费" in menu.get_node("Board/Trade").text, "First reforge preview includes quality and enhancement")
	var before: Dictionary = GameState.to_save_dict()
	_press(GameConstants.ACTION_INTERACT)
	_press(GameConstants.ACTION_CANCEL)
	_check.call(GameState.to_save_dict() == before, "Cancel preserves free use")
	_confirm_trade("forge")
	var auto: Dictionary = _main.save_system.read_slot(0).data
	_check.call(auto.reforged == {"reed_bow": "red_canyon"} and auto.crafts == ["red_canyon"] and auto.gold == 220, "First reforge saved at no cost")
	_check.call(not GameState.trade("copper_anvil", "reed_bow", action) and not GameState.trade("copper_anvil", "iron_wrist", action), "Reject repeated reforge and accessory")
	_press(GameConstants.ACTION_CANCEL)
	GameState.from_save_dict(auto)
	_check.call(GameState.quest_log().forge_red_canyon.done and GameState.item_info("reed_bow").temper == "pursuit" and GameState.item_info("reed_bow").passive.value == 12, "Quality, temper and enhancement survive")
	_check.call(GameState.get_battle_setup("windmill_guardian").heroes[0].stats.atk == GameState.progression("raine").stats.atk + 12, "Battle and quote use identical stat")
	await _travel(Vector2(288, 428), "room_west_border_gate")
	_world.load_room("room_red_anvil")
	await _tree.process_frame
	menu.open("npc_brann")
	var quote: Dictionary = GameState.shop_quote("npc_brann", "honey_shield", action)
	_check.call(quote.price == 40 and quote.costs == {"iron_sand": 2, "charcoal": 1}, "Remote forge uses known recipe")
	_check.call(GameState.trade("npc_brann", "honey_shield", action) and GameState.gold == 180 and GameState.get_item_count("iron_sand") == 2 and GameState.get_item_count("charcoal") == 1, "Deduct exactly one recipe")
	_check.call(GameState.get_battle_setup("windmill_guardian").heroes[1].affixes.has("hive"), "Keep awakened shield on wearer")
	_press(GameConstants.ACTION_CANCEL)
	GameState.from_save_dict(original)
	_world.load_room(original.current_room_id)
	await _tree.process_frame
