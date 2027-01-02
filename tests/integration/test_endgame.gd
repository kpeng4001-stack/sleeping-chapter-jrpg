extends "res://tests/integration/main_scene_suite.gd"

var _tree: SceneTree
var _check: Callable


func run(parent: Node, check: Callable, saves: SaveSystem) -> void:
	_tree = parent.get_tree()
	_check = check
	GameState.reset_new_game()
	var old: Dictionary = GameState.to_save_dict()
	old.current_room_id = "room_wheat_town"
	old.party_ids = ["raine", "hilda", "noah", "kasim"]
	old.recruited_ids = ["raine", "hilda", "noah", "fina", "amu", "kasim"]
	old.inspect_counts = {"npc_postman_joe": 1}
	old.flags = {
		"flag_prologue_seal_obtained": true,
		"flag_meadow_mail": true,
		"flag_meadow_orchard": true,
		"flag_meadow_lina": true,
		"flag_meadow_mira": true,
		"flag_meadow_finn": true,
		"flag_meadow_nest": true,
		"flag_meadow_home": true,
		"flag_ch1_completed": true,
		"flag_ch2_completed": true,
		"flag_ch3_seal_obtained": true,
		"flag_ch3_completed": true,
		"flag_ch4_completed": true,
		"flag_ch5_completed": true,
		"flag_compass_recalibrated": true,
		"flag_game_cleared": true,
	}
	old.inventory = {
		"roast_skewer": 5,
		"blue_wind_seal": 1,
		"frost_wind_seal": 1,
		"forest_wind_seal": 1,
		"sand_wind_seal": 1,
	}
	GameState.from_save_dict(old)
	_main = preload("res://scenes/main.tscn").instantiate()
	_main.save_system = saves
	_main.audio_path = saves._directory.path_join("test_audio.cfg")
	parent.add_child(_main)
	await _tree.process_frame
	var choice_recruits: Array[Array] = [
		["npc_roland", "roland"],
		["npc_finn", "finn"],
		["npc_tov", "tov"],
		["npc_mira", "mira"],
		["npc_postman_joe", "postman_joe"],
		["npc_eve", "eve"],
		["npc_viola", "viola"],
		["npc_miye", "miye"],
		["npc_moss", "moss"],
		["npc_saen", "saen"],
	]
	for pair: Array in choice_recruits:
		var npc_id: String = String(pair[0])
		var actor_id: String = String(pair[1])
		var res: Dictionary = GameState.resolve_default_interaction(npc_id)
		var choices: Array = res.get("entry", {}).get("choices", [])
		_check.call(choices.size() == 2, "Recruit offer available at " + npc_id)
		if not choices.is_empty():
			GameState.apply_actions_batch(choices[0].get("actions", []))
		_check.call(actor_id in GameState.recruited_ids and GameState.has_flag("flag_recruit_" + actor_id), "Recruited optional companion " + actor_id)
	var mia_treat: Dictionary = GameState.resolve_path_action("npc_mia", "treat")
	_check.call(mia_treat.success and not mia_treat.actions.is_empty(), "Hilda treats Mia to invite her into the troupe")
	GameState.apply_actions_batch(mia_treat.actions)
	_check.call("mia" in GameState.recruited_ids and GameState.has_flag("flag_recruit_mia"), "Recruited Mia via treat")
	_check.call(GameState.recruited_ids.size() == 17, "All 17 characters recruited into the troupe")
	var book: BookReaderUI = _main.book_reader_ui
	book.open_journal(4)
	await _tree.process_frame
	var panel: PartyPanel = book.party_panel
	_check.call(panel._profile.get_node("Members").get_child_count() == 17, "PartyPanel renders all 17 companions in 4-column grid")
	_check.call(PartyPanel.active_slots().size() == 7 and panel._rows.get_child_count() == 7, "Dual Resonance Seal slots unlock after 4 seals")
	_check.call(GameState.equip("frost_wind_seal", "raine", 0) and GameState.equip("forest_wind_seal", "raine", 1), "Equip two Resonance Seals simultaneously on Raine")
	_check.call(GameState.equipped_item("raine", GameConstants.SLOT_RESONANCE, 0) == "frost_wind_seal" and GameState.equipped_item("raine", GameConstants.SLOT_RESONANCE, 1) == "forest_wind_seal", "Both Resonance slots resolve independently")
	book.open_journal(GameConstants.STATUS_PAGE)
	await _tree.process_frame
	_check.call(book._status._gear.size() == 7, "HeroStatus displays all 7 equipment slots")
	book.close_journal()
	await _tree.process_frame
	var saved: Dictionary = GameState.to_save_dict()
	GameState.reset_new_game()
	GameState.from_save_dict(saved)
	_check.call(GameState.recruited_ids.size() == 17 and GameState.equipped_item("raine", GameConstants.SLOT_RESONANCE, 0) == "frost_wind_seal" and GameState.equipped_item("raine", GameConstants.SLOT_RESONANCE, 1) == "forest_wind_seal", "Save/load roundtrip preserves all 17 companions and dual Resonance Seals")
	var dual_setup: Dictionary = GameState.get_battle_setup("windbell_slimes")
	dual_setup.heroes[0].vitals = {"hp": 40, "sp": 2}
	var dual_fight: BattleEngine = BattleEngine.new(dual_setup, 99, true)
	dual_fight._order.assign([0, 1, 2, 3])
	dual_fight.act(GameConstants.BattleAction.DEFEND)
	_check.call(dual_fight.unit(0).barrier > 0 and dual_fight.unit(0).hp > 40 and dual_fight.unit(0).sp >= 8, "Both Frost Ward and Forest Bloom trigger together on Defend")
	var optional_targets: Dictionary = {
		"mia": ["canyon_valve", "service"],
		"eve": ["ice_mirror_center", "trail_sign"],
		"roland": ["gate_milestone", "salute_flag"],
		"viola": ["halfmoon_counter", "appraise"],
		"finn": ["road_signpost_01", "patrol_round"],
		"tov": ["abbey_snow_rulers", "listen_bell"],
		"mira": ["herbs_glow_patch", "pollinate"],
		"saen": ["oasis_sundial", "prayer"],
		"moss": ["forest_mortar", "identify"],
		"postman_joe": ["town_mailbox", "postmark"],
		"miye": ["lighthouse_prism", "night_watch"],
	}
	for actor_id: String in optional_targets:
		_check.call(GameState.set_active_party(["raine", "hilda", "noah", actor_id]), "Swap optional companion into active squad: " + actor_id)
		var spec: Array = optional_targets[actor_id]
		var pa_res: Dictionary = GameState.resolve_path_action(String(spec[0]), String(spec[1]))
		_check.call(pa_res.success and not pa_res.actions.is_empty(), "Execute optional companion path action: %s (%s)" % [actor_id, String(spec[1])])
	var covered_actions: Dictionary = {}
	for obj: Dictionary in DataManager.interactables.values():
		for action_id: String in obj.get("path_actions", {}).keys():
			covered_actions[action_id] = true
	_check.call(covered_actions.size() == DataManager.path_actions.size(), "All 17 path actions have live field interactions")
	_check.call(DataManager.books.size() == 18 and DataManager.skits.size() == 31 and DataManager.REGION_DIRS.size() == 7, "All 18 books, 31 skits and 7 regions complete")
	_main.queue_free()
	await _tree.process_frame
	GameState.reset_new_game()
