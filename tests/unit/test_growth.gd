extends RefCounted

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	GameState.reset_new_game()
	_test_levels()
	_test_study()
	_test_gear()
	_test_persistence()
	_test_outfits()
	_test_quest_growth()
	GameState.reset_new_game()


func _test_levels() -> void:
	_check.call(GameState.progression("raine", 166).stats.level == 3, "Below first threshold")
	var next: Dictionary = GameState.progression("raine", 167)
	_check.call(next.stats.level == 4 and next.current == 0 and next.need == 256, "First threshold and next cost")
	_check.call(GameState.progression("hilda", 423).stats.max_sp == 37, "Fractional gains accumulate before flooring")
	var cap: Dictionary = GameState.progression("raine", 100000000)
	_check.call(cap.stats.level == 50 and cap.need == 0 and cap.current == 0 and cap.next_gains.is_empty(), "Capped progression")
	_check.call(not GameState.set_study("raine", {"familiar": 1}, []), "Study locked until handoff")
	var snapshot: Dictionary = GameState.to_save_dict()
	snapshot.party_exp = 45
	snapshot.vitals = {"raine": {"hp": 60, "sp": 12}, "hilda": {"hp": 140, "sp": 14}}
	for id: String in ["reed_bow", "riveted_shield", "iron_wrist", "quilt_band", "route_pin", "green_wind_seal"]:
		snapshot.inventory[id] = 1
	GameState.from_save_dict(snapshot)
	GameState.set_flag("flag_joe_letter_01_done")
	_check.call(GameState.study_plan("raine").left == 3, "Early quest credit retained")
	for i: int in range(2):
		GameState.apply_actions_batch([{"type": "set_flag", "key": "flag_prologue_seal_obtained"}])
		GameState.set_flag("flag_prologue_completed")
	var growth: Dictionary = GameState.progression("raine")
	_check.call(growth.exp == 167 and growth.stats.level == 4 and growth.points == 5, "Main route, letter and farewell only count once")
	_check.call(GameState.vitals.raine == {"hp": 80, "sp": 17} and GameState.vitals.hilda == {"hp": 170, "sp": 17}, "Level grants only the max HP/SP difference")
	_check.call(GameState.progression("raine", 28).current == 28 and GameState.progression("raine", 162).current == 162, "Tutorial and all-clear carry into Lv.4")


func _test_study() -> void:
	_check.call(not GameState.set_study("raine", {"ink": 1}, []), "Ink requires co-draw")
	_check.call(GameState.set_study("raine", {"co_draw": 1, "ink": 1}, ["ink"]), "Learn a connected branch")
	_check.call(not GameState.set_study("hilda", {"extra": 1}, []), "Additional portion requires apron")
	_check.call(not GameState.set_study("raine", {"skill_pan_flip": 1}, []), "No foreign skills")
	_check.call(not GameState.set_study("raine", {"skill_fork_arrow": 2, "ink": 2}, []), "Budget is enforced")
	_check.call(not GameState.set_study("raine", {"ink": 1, "co_draw": 1, "familiar": 1}, ["ink", "co_draw", "familiar"]), "Only two passive slots")
	_check.call(GameState.set_study("raine", {"skill_survey_eye": 2, "co_draw": 2}, ["co_draw"]), "Learn support skill and passive")
	_check.call(GameState.study_plan("hilda").left == 5 and GameState.study_plan("raine").left == 2, "Independent budgets")
	_check.call(GameState.set_study("hilda", {"skill_pan_flip": 1}, []), "Learn pan flip")
	var setup: Dictionary = GameState.get_battle_setup("windmill_guardian")
	_check.call(setup.skills.skill_survey_eye.sp_cost == 3 and DataManager.get_skill("skill_survey_eye").sp_cost == 4, "Rank only changes battle snapshot")
	var battle: BattleEngine = BattleEngine.new(setup, 4, true)
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_survey_eye")
	_check.call(battle.unit(2).marked, "Survey draws a mark")
	if battle.current_actor() == 2:
		battle.enemy_step()
	var before: int = battle.unit(1).hp
	var owner_hp: int = battle.unit(0).hp
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_pan_flip")
	_check.call(battle.unit(2).shield == 2 and not battle.unit(2).marked, "Ally consumes mark for an extra shield")
	_check.call(battle.unit(1).hp == before + 8 and battle.unit(0).hp == owner_hp + 7, "Pan and co-draw recover distinct allies")
	_check.call(GameState.set_study("raine", {}, []) and GameState.study_plan("raine").left == 5, "Free refund")
	_check.call(GameState.set_study("raine", {"skill_fork_arrow": 2, "familiar": 1}, ["familiar"]), "Spend full five points")
	setup = GameState.get_battle_setup("windbell_slimes")
	for foe: Dictionary in setup.foes:
		foe.weaknesses.append("bow")
	setup.known_weaknesses = {"wheat_slime": ["bow"]}
	battle = BattleEngine.new(setup, 3, true)
	var event: Dictionary = battle.act(GameConstants.BattleAction.SKILL, -1, "skill_fork_arrow")
	_check.call(not event.is_empty() and battle.unit(2).hp < battle.unit(2).max_hp and battle.unit(3).hp < battle.unit(3).max_hp, "New skill hits both targets")
	_check.call(is_equal_approx(battle.skill_info("skill_fork_arrow").power, 0.84) and battle.unit(0).sp == 12, "Rank II and one familiar payout per battle")


func _test_gear() -> void:
	_check.call(not GameState.equip("reed_bow", "hilda") and not GameState.equip("reed_bow", "raine", true), "Validate weapon user and slot")
	_check.call(GameState.equip("reed_bow", "raine") and GameState.equip("riveted_shield", "hilda"), "Equip both weapon types")
	_check.call(GameState.equip("iron_wrist", "raine") and GameState.equip("quilt_band", "raine", true), "Fill both accessory slots")
	_check.call(GameState.equip("green_wind_seal", "raine") and GameState.equip("route_pin", "raine", true), "Resonance and secondary swap")
	_check.call(not GameState.equipped.has("quilt_band") and GameState.secondary == ["route_pin"], "Secondary replaces only itself")
	var heroes: Array = GameState.get_battle_setup("windmill_guardian").heroes
	_check.call(heroes[0].stats.atk == 24 and heroes[0].stats.spd == 20 and heroes[1].stats.def == 23, "Growth and equipment apply exactly once")
	GameState.set_ui_mode(GameConstants.UIMode.BATTLE)
	_check.call(not GameState.equip("route_pin", "") and not GameState.set_study("raine", {}, []), "Battle locks loadout")
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)


func _test_persistence() -> void:
	var save: Dictionary = GameState.to_save_dict()
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(save)))
	_check.call(GameState.secondary == ["route_pin"] and GameState.study_plan("raine").left == 0 and GameState.study_plan("raine").worn == ["familiar"], "v6 JSON round trip")
	_check.call(GameState.get_battle_setup("windbell_slimes").heroes[0].bonuses.familiar == 1, "Loaded talent is active")
	save.training.raine = {"ranks": {"ink": 3, "familiar": -1, "missing": 1}, "worn": ["ink"]}
	GameState.from_save_dict(save)
	_check.call(GameState.study_plan("raine").left == 5 and GameState.study_plan("raine").worn.is_empty(), "Ignore unavailable ranks and stale passives")
	save.schema_version = 5
	save.erase("training")
	save.erase("secondary")
	save.equipped.erase("route_pin")
	GameState.from_save_dict(save)
	_check.call(GameState.equipped == save.equipped and GameState.secondary.is_empty() and GameState.training.is_empty(), "Preserve old equipment in v5")
	_check.call(GameState.progression("raine").stats.level == 4 and GameState.study_plan("hilda").left == 5, "Reconstruct earned credit from legacy flags")


func _test_outfits() -> void:
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	for id: String in ["reed_bow", "riveted_shield", "windmill_badge"]:
		save.inventory[id] = 1
	save.equipped.reed_bow = "raine"
	save.equipped.riveted_shield = "hilda"
	save.equipped.windmill_badge = "raine"
	GameState.from_save_dict(save)
	var battle: BattleEngine = BattleEngine.new(GameState.get_battle_setup("windmill_guardian"), 2, true)
	_check.call(GameState.equipped_stats("raine").spd == battle._units[0].stats.spd, "Equipped speed matches actual badge speed")
	var original: Dictionary = GameState.to_save_dict()
	var defense: Dictionary = GameState.equipment_preview("raine", "quilt_band", true)
	var offense: Dictionary = GameState.equipment_preview("hilda", "iron_wrist")
	_check.call(defense.pair == "reed_bow" and defense.before.def == 10 and defense.after.def == 12 and defense.after.spd == 20, "Preview both band bonuses alongside badge")
	_check.call(offense.pair == "riveted_shield" and offense.before.atk == 16 and offense.after.atk == 19, "Preview wrist and paired shield")
	_check.call(GameState.equipment_preview("raine", "riveted_shield").is_empty() and GameState.equipment_preview("raine", "reed_bow", true).is_empty(), "Preview follows weapon and slot rules")
	_check.call(GameState.equipment_preview("unknown", "iron_wrist").is_empty() and GameState.equipment_preview("raine", "missing").is_empty(), "Reject unknown preview input")
	_check.call(not GameState.equip("iron_wrist", "hilda") and original == GameState.to_save_dict(), "Preview unowned goods without granting them")
	save.inventory.iron_wrist = 1
	save.inventory.quilt_band = 1
	GameState.from_save_dict(save)
	_check.call(GameState.equip("quilt_band", "raine", true) and GameState.equip("iron_wrist", "hilda"), "Activate both pairs")
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(GameState.to_save_dict())))
	battle = BattleEngine.new(GameState.get_battle_setup("windmill_guardian"), 2, true)
	_check.call(battle._units[0].stats == defense.after and battle._units[1].stats == offense.after, "Reloaded combatants match shop forecasts")
	var move: Dictionary = GameState.equipment_preview("raine", "quilt_band")
	_check.call(move.replaced == "windmill_badge" and move.after.def == 12 and move.after.spd == 16, "Move between slots never stacks a pair")
	_check.call(GameState.equip("quilt_band", "raine") and GameState.equipped_stats("raine") == move.after, "Actual slot move matches forecast")
	var transfer: Dictionary = GameState.equipment_preview("raine", "iron_wrist")
	_check.call(transfer.lost_pair == "reed_bow" and transfer.after.def == 10 and transfer.after.atk == 21, "Replacing an accessory breaks the pair")
	_check.call(GameState.equip("iron_wrist", "raine") and GameState.equipped_stats("raine") == transfer.after and GameState.equipped_stats("hilda").atk == 16, "Transfer removes both old pair bonuses")
	_check.call(GameState.equip("quilt_band", "raine", true) and GameState.equip("reed_bow", "") and GameState.equipped_stats("raine").def == 11, "Removing a weapon keeps only the accessory")
	save.schema_version = 5
	save.erase("secondary")
	save.equipped.quilt_band = "raine"
	save.equipped.erase("windmill_badge")
	GameState.from_save_dict(save)
	_check.call(GameState.equipped_stats("raine").def == 12, "Legacy pair works without a separate bonus record")


func _test_quest_growth() -> void:
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	save.party_exp = 207
	save.flags = {"flag_prologue_seal_obtained": true, "flag_prologue_completed": true}
	save.vitals = {"raine": {"hp": 45, "sp": 2}, "hilda": {"hp": 50, "sp": 3}}
	GameState.from_save_dict(save)
	var prior: Dictionary = GameState.progression("hilda")
	_check.call(prior.exp == 329 and prior.current == 162 and prior.next_gains.max_sp == 4, "All fights before the bell")
	GameState.set_flag("flag_meadow_home")
	var growth: Dictionary = GameState.progression("hilda")
	_check.call(growth.stats.level == 5 and growth.current == 6 and growth.points == 5, "Meadow ending crosses Lv.5")
	_check.call(growth.battle_exp == 207 and growth.quest_exp == 222 and growth.exp == 429, "Separate battle and quest credit")
	for stat: String in prior.next_gains:
		_check.call(growth.stats[stat] == prior.stats[stat] + prior.next_gains[stat], "Exact next level " + stat)
	GameState.set_flag("flag_meadow_home")
	_check.call(GameState.vitals.raine == {"hp": 65, "sp": 7} and GameState.vitals.hilda == {"hp": 80, "sp": 7}, "Increase vitals once")
	save = GameState.to_save_dict()
	save.schema_version = 5
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(save)))
	_check.call(GameState.progression("hilda") == growth and GameState.vitals.hilda.sp == 7, "Old quest flags reconstruct without healing")
	GameState.set_flag("flag_returned_roland_kerchief")
	_check.call(GameState.progression("raine").exp == 459 and GameState.party_exp == 207, "Handover is not battle EXP")
