extends RefCounted

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	GameState.reset_new_game()
	_test_milestones()
	_test_levels()
	_test_study()
	_test_gear()
	_test_persistence()
	_test_outfits()
	_test_quest_growth()
	_test_loadouts()
	_test_ex()
	_test_tactics()
	_test_fields()
	_test_weapon_paths()
	_test_specializations()
	_test_awakening_route()
	_test_awakened_weapons()
	_test_reforge_limits()
	_test_reforge_curve()
	GameState.reset_new_game()


func _test_levels() -> void:
	_check.call(GameState.progression("raine", 166).stats.level == 3, "Below first threshold")
	var next: Dictionary = GameState.progression("raine", 167)
	_check.call(next.stats.level == 4 and next.current == 0 and next.need == 256, "First threshold and next cost")
	_check.call(GameState.progression("hilda", 423).stats.max_sp == 37, "Fractional gains accumulate before flooring")
	var cap: Dictionary = GameState.progression("raine", 100000000)
	_check.call(cap.stats.level == 80 and cap.need == 0 and cap.current == 0 and cap.next_gains.is_empty(), "Capped progression")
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


func _test_milestones() -> void:
	var rookie: Dictionary = GameState.progression("raine")
	_check.call(rookie.next_milestone.level == 5 and rookie.milestone_exp == 423, "First bonus shows remaining EXP across levels")
	var before: Dictionary = GameState.progression("raine", 422)
	_check.call(before.milestone_exp == 1 and before.stats.atk == 21 and before.next_gains.atk == 4, "Forecast includes the first milestone once")
	var save: Dictionary = GameState.to_save_dict()
	save.party_exp = 423
	GameState.from_save_dict(save)
	var trained: Dictionary = GameState.progression("raine")
	_check.call(trained.stats.atk == 25 and trained.bonuses == {"atk": 1} and trained.next_milestone.level == 8, "Battle EXP crosses threshold")
	_check.call(GameState.get_battle_setup("road_grass").heroes[0].stats.atk == 25, "Bonus included in combat")
	GameState.from_save_dict(GameState.to_save_dict())
	_check.call(GameState.progression("raine") == trained, "No duplicate bonus after reload")
	var former_cap: Dictionary = GameState.progression("raine", 251811 - GameState.party_exp)
	_check.call(former_cap.stats.level == 50 and former_cap.need > 0 and former_cap.next_milestone.level == 55, "Keep first 50 levels unchanged")
	var edge: Dictionary = GameState.progression("raine", 867098 - GameState.party_exp)
	_check.call(edge.stats.level == 79 and edge.milestone_exp == 1 and edge.next_gains.atk == 11, "Last EXP includes the cap bonus")
	var prior: Dictionary = trained
	while prior.need:
		var after: Dictionary = GameState.progression("raine", prior.exp - GameState.party_exp + prior.need - prior.current)
		for stat: String in prior.next_gains:
			_check.call(after.stats[stat] == prior.stats[stat] + prior.next_gains[stat], "Growth forecast at Lv.%d for %s" % [after.stats.level, stat])
		prior = after
	_check.call(prior.exp == 867099 and prior.points == 79, "Original curve reaches Lv.80")
	_check.call(prior.next_milestone.is_empty() and prior.milestone_exp == 0 and prior.bonuses.atk == 25, "Cap includes all attack milestones")
	GameState.reset_new_game()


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


func _trained_party(exp_total: int = 45) -> void:
	GameState.reset_new_game()
	var save: Dictionary = GameState.to_save_dict()
	save.party_exp = exp_total
	save.flags = {"flag_prologue_seal_obtained": true}
	GameState.from_save_dict(save)


func _quest(actor: String, steps: int) -> void:
	for i: int in steps:
		var objective: Dictionary = GameState.progression(actor).objective
		var entry: Dictionary = GameState.resolve_default_interaction(objective.object).entry
		_check.call(entry.choices.size() == 2 and not GameState.get_interactable_summary(objective.object).is_exhausted, "EX objective overrides exhausted props")
		GameState.record_default_inspection(objective.object)
		for choice: Dictionary in entry.choices:
			if not choice.has("actions"):
				GameState.apply_actions_batch([])
				_check.call(GameState.progression(actor).objective == objective, "Incorrect clue can be retried")
		for choice: Dictionary in entry.choices:
			if choice.has("actions"):
				GameState.apply_actions_batch(choice.actions)
		GameState.from_save_dict(JSON.parse_string(JSON.stringify(GameState.to_save_dict())))
		_check.call(GameState.has_flag(objective.complete_flag) and GameState.get_inspect_count(objective.object) == 0, "Quest advances without spending ordinary inspection")
		_check.call(GameState.resolve_default_interaction(objective.object).entry != entry, "Quest reward cannot repeat")


func _test_loadouts() -> void:
	_trained_party()
	_check.call(GameState.study_plan("raine").ex == "", "Handoff alone grants no EX")
	GameState.set_ui_mode(GameConstants.UIMode.JOURNAL)
	_check.call(GameState.track_quest("ex_raine") and "罗盘" in GameState.tracked_goal(), "Track EX in task log")
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	_quest("raine", 2)
	_check.call("署名" in GameState.tracked_goal() and "ex_raine" not in GameState.quest_log(true), "Reload personal task outside commission board")
	_check.call(GameState.study_plan("raine").ex == "ex_skyline" and not GameState.study_plan("hilda").ex, "Each personal quest unlocks its own EX")
	_check.call(not GameState.set_study("raine", {}, [], {"ex": "ex_return"}), "Second quest required for alternate EX")
	_check.call(not GameState.set_study("hilda", {"skill_cover": 1}, [], {"active": ["skill_cover", "skill_cover"]}), "Reject duplicate skills")
	_check.call(not GameState.set_study("raine", {"skill_gale_shot": 3}, []), "Rank III requires level five")
	_trained_party(100000000)
	_check.call(GameState.study_plan("raine").available.is_empty(), "Max level cannot bypass EX quest")
	GameState.set_flag("flag_prologue_completed")
	_quest("raine", 4)
	_quest("hilda", 4)
	_check.call(GameState.set_study("hilda", {}, [], {"ex": "ex_bulwark"}), "Select second guard EX")
	var plan: Dictionary = {"active": ["skill_gale_shot", "skill_promise"], "ex": "ex_return", "alternate": ["skill_gale_shot"]}
	_check.call(GameState.set_study("raine", {"skill_gale_shot": 5, "skill_promise": 1}, [], plan), "Choose alternate mastery and EX")
	var save: Dictionary = GameState.to_save_dict()
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(save)))
	var setup: Dictionary = GameState.get_battle_setup("windmill_guardian")
	_check.call(setup.heroes[0].skills == ["skill_gale_shot", "skill_promise", "ex_return"] and setup.skills.skill_gale_shot.alternate, "Mastery and loadout survive JSON")
	save.training.raine.active = ["skill_cover", 7]
	save.training.raine.ex = "ex_banquet"
	save.training.raine.alternate = ["skill_promise"]
	GameState.from_save_dict(save)
	var clean: Dictionary = GameState.study_plan("raine")
	_check.call(clean.active == DataManager.get_character("raine").skills and clean.ex == "ex_skyline" and clean.alternate.is_empty(), "Scrub illegal loadout")


func _test_ex() -> void:
	_trained_party()
	_quest("raine", 2)
	_quest("hilda", 2)
	var setup: Dictionary = GameState.get_battle_setup("windmill_guardian")
	var fight: BattleEngine = BattleEngine.new(setup, 7, true)
	_check.call(fight.act(GameConstants.BattleAction.SKILL, -1, "ex_skyline", 1).is_empty(), "Cannot underpay for EX")
	setup.rules.bp_initial = 5
	fight = BattleEngine.new(setup, 7, true)
	var before: Dictionary = fight.result()
	_check.call(fight.act(GameConstants.BattleAction.SKILL, -1, "ex_return", 3).is_empty() and before == fight.result(), "Unequipped EX rejected atomically")
	var event: Dictionary = fight.act(GameConstants.BattleAction.SKILL, -1, "ex_skyline", 3)
	_check.call(event.effects.size() == 2 and fight.unit(0).bp == 2 and fight.unit(0).sp == 36 and fight.unit(0).ex_used, "EX pays both resources exactly once")
	_check.call(fight.unit(2).hp > 180 and fight.unit(2).shield == 2, "No second boost multiplier")
	fight.enemy_step()
	fight.act(GameConstants.BattleAction.SKILL, -1, "ex_banquet", 3)
	_check.call(fight.unit(1).ex_used and fight.unit(1).sp == 17, "Separate EX uses")
	for step: int in 6:
		if fight.current_actor() == 0 and fight.round_number >= 3:
			break
		if fight.current_actor() == 2:
			fight.enemy_step()
		else:
			fight.act(GameConstants.BattleAction.DEFEND)
	_check.call(fight.current_actor() == 0 and fight.unit(0).bp >= 3 and fight.act(GameConstants.BattleAction.SKILL, -1, "ex_skyline", 3).is_empty(), "Cannot repeat after BP recovery")


func _test_tactics() -> void:
	_trained_party()
	_quest("hilda", 2)
	_quest("raine", 2)
	_check.call(not GameState.progression("raine").objective.has("object"), "Second EX waits for the passbook")
	GameState.set_flag("flag_prologue_completed")
	_quest("hilda", 2)
	_quest("raine", 2)
	_check.call(GameState.set_study("hilda", {"skill_cover": 1}, [], {"ex": "ex_bulwark"}), "Equip protection")
	_check.call(GameState.set_study("raine", {"skill_promise": 1}, [], {"ex": "ex_return"}), "Equip route")
	var setup: Dictionary = GameState.get_battle_setup("windmill_guardian")
	setup.rules.bp_initial = 3
	setup.foes[0].skills = ["honey_sting"]
	setup.foes[0].spd = 1
	var blocked: int = 0
	for seed_value: int in 32:
		var fight: BattleEngine = BattleEngine.new(setup, seed_value, true)
		fight.act(GameConstants.BattleAction.SKILL, -1, "ex_return", 3)
		_check.call(fight.unit(1).route == 1, "Route includes companion")
		_check.call(fight.act(GameConstants.BattleAction.SKILL, 1, "skill_cover").is_empty(), "Cannot cover oneself")
		fight.act(GameConstants.BattleAction.SKILL, 0, "skill_cover")
		var event: Dictionary = fight.enemy_step()
		_check.call(event.effects[0].target == 1 and event.effects[1].target == 1 and fight.unit(1).heat == 1, "Whole multi-hit move grants heat only once")
		blocked += int(fight.unit(1).guards)
		_check.call(fight.shield_preview(2).points == 1, "Route forecasts only guaranteed shield loss while bow weakness hidden")
		fight.act(GameConstants.BattleAction.ATTACK, 2)
		_check.call(fight.unit(2).shield == 2 and fight.unit(0).route == 0, "One extra route shield")
		fight.act(GameConstants.BattleAction.SKILL, -1, "ex_bulwark", 3)
		fight.enemy_step()
		if fight.unit(1).guards == 2:
			_check.call(fight.unit(1).awakened, "Two rescues awaken guard")
	_check.call(blocked > 0 and blocked < 32, "Both natural and redirected targets")
	setup.heroes[0].vitals = {"hp": 1, "sp": 40}
	setup.foes[0].skills = ["heavy_sweep"]
	var battle: BattleEngine = BattleEngine.new(setup, 3, true)
	battle.act(GameConstants.BattleAction.SKILL, 0, "skill_promise")
	battle.act(GameConstants.BattleAction.DEFEND)
	battle.enemy_step()
	_check.call(battle.unit(0).hp == 1 and not battle.unit(0).promise, "Promise stops one lethal blow")
	_check.call(battle.unit(1).heat == 2, "Defend and enemy move fill heat")
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash")
	_check.call(battle.unit(2).burn_ticks == 2 and battle.unit(1).heat == 0, "Bash spends both embers")
	battle.act(GameConstants.BattleAction.DEFEND)
	var hp: int = battle.unit(2).hp
	battle.enemy_step()
	_check.call(battle.unit(2).hp < hp and battle.unit(2).burn_ticks == 1, "Burn ticks after action")


func _test_fields() -> void:
	_trained_party()
	_quest("raine", 2)
	_quest("hilda", 2)
	for id: String in ["road_grass", "road_thicket", "meadow_breeze", "meadow_swarm", "meadow_nest"]:
		var setup: Dictionary = GameState.get_battle_setup(id)
		for use_ex: bool in [false, true]:
			var slow: int = 0
			var fast: int = 10
			var releases: int = 0
			for seed_value: int in 64:
				var battle: BattleEngine = BattleEngine.new(setup, seed_value)
				for step: int in 36:
					if battle.outcome != GameConstants.BattleOutcome.ACTIVE:
						break
					var actor: Dictionary = battle.unit(battle.current_actor())
					if actor.enemy:
						battle.enemy_step()
						continue
					var target: int = 2 if battle.unit(2).hp else 3
					if use_ex and actor.slot == 0 and actor.bp >= 3 and not actor.ex_used:
						battle.act(GameConstants.BattleAction.SKILL, -1, "ex_skyline", 3)
						releases += 1
					elif actor.slot == 0 and battle.round_number == 1:
						battle.act(GameConstants.BattleAction.SKILL, target, "skill_survey_eye")
					else:
						battle.act(GameConstants.BattleAction.ATTACK, target, "", 3 if not use_ex and actor.bp >= 3 else 0)
				_check.call(battle.outcome == GameConstants.BattleOutcome.VICTORY and battle.round_number <= 5, "Town EX balance " + id)
				fast = mini(fast, battle.round_number)
				slow = maxi(slow, battle.round_number)
			_check.call(releases == (64 if use_ex and id in ["road_thicket", "meadow_swarm", "meadow_nest"] else 0), "Room for EX on longer encounters")
			print("Wheat Town Lv.4 %s %s 64 seeds: %d..%d rounds, EX %d" % [id, "EX" if use_ex else "normal", fast, slow, releases])


func _test_weapon_paths() -> void:
	_trained_party()
	var save: Dictionary = GameState.to_save_dict()
	save.inventory = {"reed_bow": 1, "riveted_shield": 1, "iron_wrist": 1, "route_pin": 1}
	save.equipped = {"reed_bow": "raine", "riveted_shield": "hilda", "iron_wrist": "hilda", "route_pin": "raine"}
	save.enhancements = {"reed_bow": 2, "riveted_shield": 3}
	save.tempered = ["iron_wrist", "reed_bow", "missing"]
	GameState.from_save_dict(save)
	_check.call(not GameState.switch_temper("reed_bow") and GameState.to_save_dict().tempered.is_empty(), "Filter missing, accessory and unfinished branches")
	var setup: Dictionary = GameState.get_battle_setup("windmill_guardian")
	_check.call(setup.heroes[0].affixes.volley == 16 and setup.heroes[1].affixes.furnace == 1, "Second forge improves trait and third gives path")
	_check.call(GameState.switch_temper("riveted_shield"), "Switch equipped max shield")
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(GameState.to_save_dict())))
	setup = GameState.get_battle_setup("windmill_guardian")
	_check.call(not setup.heroes[1].affixes.has("furnace") and setup.heroes[1].affixes.refuge == 1, "Only chosen path persists")
	GameState.set_ui_mode(GameConstants.UIMode.BATTLE)
	_check.call(not GameState.switch_temper("riveted_shield"), "No mid-battle tempering")
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	setup.foes[0].weaknesses = ["bow"]
	setup.foes[0].spd = 1
	var battle: BattleEngine = BattleEngine.new(setup, 1, true)
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_survey_eye")
	var state: Dictionary = battle.result()
	_check.call(battle.shield_preview(2).points == 1 and battle.shield_preview(2).rivet and state == battle.result(), "Rivet forecast consumes nothing")
	var hit: Dictionary = battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(not hit.effects[0].weak and battle.unit(2).shield == 3 and not battle.unit(2).marked, "Rivet consumes red mark for exactly one shield without faking weakness")
	_quest("raine", 2)
	setup = GameState.get_battle_setup("windmill_guardian")
	setup.rules.bp_initial = 3
	battle = BattleEngine.new(setup, 2, true)
	battle.act(GameConstants.BattleAction.SKILL, -1, "ex_skyline", 3)
	_check.call(battle.unit(0).bp == 1 and battle.unit(0).ex_used, "Echo returns BP without another EX")


func _test_specializations() -> void:
	_trained_party(100000000)
	_quest("raine", 2)
	_check.call(GameState.set_study("raine", {"skill_gale_shot": 5}, []), "Max level allows mastery")
	var setup: Dictionary = GameState.get_battle_setup("windmill_guardian")
	setup.known_weaknesses = {"windmill_golem": ["bow"]}
	setup.foes[0].max_hp = 10000
	var fight: BattleEngine = BattleEngine.new(setup, 0, true)
	var forecast: Dictionary = fight.shield_preview(2, "skill_gale_shot")
	_check.call(forecast.points == 3 and forecast.mastery and fight.shield_preview(-1).is_empty(), "Forecast includes mastery, rejects invalid slot")
	var before: int = fight.unit(0).sp
	fight.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(fight.unit(2).shield == 1 and fight.unit(0).sp == before - 4, "Mastery preview matches hits and Lv.40 refund")
	_check.call(GameState.set_study("raine", {"skill_gale_shot": 5}, [], {"alternate": ["skill_gale_shot"]}), "Switch without spending points")
	setup = GameState.get_battle_setup("windmill_guardian")
	setup.foes[0].max_hp = 10000
	setup.foes[0].max_shield = 1
	fight = BattleEngine.new(setup, 1, true)
	fight.act(GameConstants.BattleAction.ATTACK, 2)
	fight.act(GameConstants.BattleAction.ATTACK, 2)
	var event: Dictionary = fight.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(event.effects.filter(func(hit: Dictionary) -> bool: return hit.has("damage")).size() == 3, "Pursuit adds one hit to a broken target")


func _test_awakening_route() -> void:
	_trained_party()
	var save: Dictionary = GameState.to_save_dict()
	save.current_room_id = "room_mint_leaf"
	save.inventory = {"honey_shield": 1, "riveted_shield": 1, "reed_bow": 1}
	save.equipped = {"honey_shield": "hilda", "reed_bow": "raine"}
	save.enhancements = {"honey_shield": 3, "reed_bow": 3}
	GameState.from_save_dict(save)
	GameState.record_default_inspection("herbs_display")
	_check.call("weapon_honey_shield" not in GameState.quest_log() and GameState.to_save_dict().weapon_trials.is_empty(), "No awakening before signing")
	GameState.set_flag("flag_prologue_completed")
	_check.call("weapon_reed_bow" not in GameState.quest_log() and "weapon_honey_shield" not in GameState.quest_log(true), "Hide later regions and keep trials off the board")
	GameState.set_ui_mode(GameConstants.UIMode.JOURNAL)
	_check.call(GameState.track_quest("weapon_honey_shield") and "分药柜" in GameState.tracked_goal(), "Pin shield trial")
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	GameState.equip("honey_shield", "")
	GameState.record_default_inspection("herbs_display")
	GameState.equip("honey_shield", "hilda")
	GameState.set_current_room("room_bell_meadow")
	GameState.record_default_inspection("herbs_display")
	_check.call(GameState.to_save_dict().weapon_trials.is_empty(), "Inspect with equipped shield in correct room")
	GameState.set_current_room("room_mint_leaf")
	_check.call(not GameState.get_interactable_summary("herbs_display").is_exhausted, "Reopen previously inspected cabinet for awakening")
	GameState.record_default_inspection("herbs_display")
	_check.call(GameState.get_interactable_summary("herbs_display").is_exhausted, "Cabinet returns to ordinary state")
	GameState.record_default_inspection("herbs_display")
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(GameState.to_save_dict())))
	_check.call("锅盖借你" in GameState.tracked_goal() and GameState.to_save_dict().weapon_trials == {"honey_shield": 1}, "One step survives reload")
	_check.call(GameState.set_study("hilda", {"skill_cover": 1}, []), "Learn cover for trial")
	GameState.set_current_room("room_bell_meadow")
	var prior: Dictionary = GameState.to_save_dict()
	_trial_bees(false)
	_check.call(not GameState.quest_log().weapon_honey_shield.done, "Winning without cover does not awaken")
	GameState.from_save_dict(prior)
	_trial_bees(true)
	_check.call(GameState.quest_log().weapon_honey_shield.done and not GameState.tracked_goal() and GameState.to_save_dict().weapon_trials == {"honey_shield": 2}, "Only local shield awakens")
	save = GameState.to_save_dict()
	save.current_room_id = "room_red_anvil"
	save.world_minutes = 630
	save.weapon_trials.unknown = 2
	save.weapon_trials.reed_bow = 1.5
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(save)))
	_check.call(GameState.get_battle_setup("windmill_guardian").heroes[1].affixes.has("hive"), "Completed EX applies on reload")
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	for active: bool in [false, true]:
		_check.call(GameState.transfer_forge("npc_brann", GameState.forge_pairs("npc_brann")[0]), "Swap shield levels")
		_check.call(GameState.get_battle_setup("windmill_guardian").heroes[1].affixes.has("hive") == active and GameState.to_save_dict().weapon_trials == {"honey_shield": 2}, "Rank gates effect without moving qualification")
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)


func _trial_bees(cover: bool) -> void:
	var fight: BattleEngine = GameState.begin_battle("meadow_swarm", 7)
	_check.call(fight != null, "Meadow encounter can be revisited")
	if fight == null:
		return
	for step: int in 40:
		if fight.outcome != GameConstants.BattleOutcome.ACTIVE:
			break
		if fight.current_actor() >= 2:
			fight.enemy_step()
		elif cover and fight.current_actor() == 1 and fight.round_number == 1:
			fight.act(GameConstants.BattleAction.SKILL, 0, "skill_cover")
		else:
			fight.act(GameConstants.BattleAction.ATTACK, 2 if fight.unit(2).hp else 3)
	_check.call(fight.outcome == GameConstants.BattleOutcome.VICTORY and GameState.finish_battle(fight) and not GameState.finish_battle(fight), "Meadow victory settles once")


func _test_awakened_weapons() -> void:
	_trained_party()
	_quest("hilda", 1)
	_quest("raine", 2)
	GameState.set_flag("flag_prologue_completed")
	var save: Dictionary = GameState.to_save_dict()
	for id: String in ["honey_shield", "riveted_shield", "amber_shield", "reed_bow", "thorn_bow", "gale_bow"]:
		save.inventory[id] = 1
		save.enhancements[id] = 3
		save.weapon_trials[id] = 2
		for step: Dictionary in DataManager.get_item(id).awakening.steps:
			var source: String = step.get("object", step.get("encounter", ""))
			_check.call(QuestLog.trial_matches(step, step.region, [step.feat], source) and not QuestLog.trial_matches(step, "wrong", [step.feat], source) and not QuestLog.trial_matches(step, step.region, [], source), "Region and feat required for " + id)
			if source:
				_check.call(not QuestLog.trial_matches(step, step.region, [step.feat], "wrong"), "Trial source required")
	GameState.from_save_dict(save)
	GameState.equip("reed_bow", "raine")
	GameState.equip("honey_shield", "hilda")
	GameState.set_study("hilda", {"skill_cover": 1}, [])
	var setup: Dictionary = _trial_setup()
	setup.heroes[0].vitals = {"hp": 60, "sp": 40}
	var rescued: bool = false
	for seed_value: int in 24:
		var fight: BattleEngine = BattleEngine.new(setup, seed_value, true)
		fight.act(GameConstants.BattleAction.SKILL, 2, "skill_survey_eye")
		fight.act(GameConstants.BattleAction.SKILL, 0, "skill_cover")
		fight.enemy_step()
		if fight.unit(1).guards:
			rescued = true
			_check.call(fight.unit(0).hp == 74, "One heal per redirected multi-hit attack")
		var shot: Dictionary = fight.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
		_check.call(shot.effects.size() == 3 and fight.unit(2).shield == 2 and "marked_gale" in fight.unit(0).feats and "survey" in fight.unit(0).feats, "Marked gale adds damage only")
	_check.call(rescued, "Cover succeeded in sample")
	GameState.equip("riveted_shield", "hilda")
	GameState.switch_temper("riveted_shield")
	GameState.equip("thorn_bow", "raine")
	setup = _trial_setup()
	setup.heroes[0].skills.append("skill_delay")
	setup.skills.skill_delay = DataManager.get_skill("skill_delay")
	setup.foes[0].spd = 14
	var delayed: BattleEngine = BattleEngine.new(setup, 1, true)
	delayed.act(GameConstants.BattleAction.SKILL, 2, "skill_delay")
	_check.call(delayed.current_actor() == 1 and "delay" in delayed.unit(0).feats, "Actually move foe behind ally")
	setup = _trial_setup()
	setup.foes[0].max_shield = 1
	setup.foes[0].weaknesses = ["bow"]
	var battle: BattleEngine = BattleEngine.new(setup, 1, true)
	battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call("break" in battle.unit(0).feats, "Break recorded on attacker")
	battle.act(GameConstants.BattleAction.DEFEND)
	battle.act(GameConstants.BattleAction.DEFEND)
	battle.act(GameConstants.BattleAction.ATTACK, 2, "", 1)
	_check.call("broken_hit" in battle.unit(0).feats and battle.unit(0).bp == 4, "First broken hit returns BP once")
	_check.call(battle.unit(1).barrier == 25 and "full_heat" in battle.unit(1).feats, "Heat cap grants kiln barrier")
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash")
	_check.call("ignite" in battle.unit(1).feats, "Spending heat on surviving target")
	GameState.equip("amber_shield", "hilda")
	GameState.equip("gale_bow", "raine")
	_check.call(GameState.set_study("hilda", {"skill_soup": 1}, [], {"active": ["skill_skillet_feast", "skill_soup"]}), "Equip both support skills")
	setup = _trial_setup()
	battle = BattleEngine.new(setup, 2, true)
	battle.act(GameConstants.BattleAction.SKILL, -1, "ex_skyline", 3)
	battle.act(GameConstants.BattleAction.SKILL, -1, "skill_skillet_feast")
	_check.call(battle.unit(0).barrier == 21 and "overflow" in battle.unit(1).feats and "skyline" in battle.unit(0).feats, "Overheal barrier capped per ally")
	battle.enemy_step()
	battle.act(GameConstants.BattleAction.DEFEND)
	battle.act(GameConstants.BattleAction.SKILL, 0, "skill_soup")
	_check.call(battle.unit(1).follow_up and "soup" in battle.unit(1).feats, "Support preserves ally follow-up")
	battle.enemy_step()
	battle.act(GameConstants.BattleAction.DEFEND)
	var attack: Dictionary = battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(attack.effects.size() == 2 and not battle.unit(1).follow_up, "Next attack consumes exactly one follow-up")


func _trial_setup() -> Dictionary:
	var setup: Dictionary = GameState.get_battle_setup("windmill_guardian")
	setup.foes[0].skills = ["honey_sting"]
	setup.foes[0].max_hp = 2000
	setup.foes[0].spd = 1
	setup.rules.bp_initial = 3
	return setup


func _test_reforge_limits() -> void:
	_trained_party()
	var save: Dictionary = GameState.to_save_dict()
	save.current_room_id = "room_red_anvil"
	save.world_minutes = 630
	save.flags.flag_prologue_completed = true
	save.inventory = {"reed_bow": 1, "gale_bow": 1, "iron_sand": 6, "charcoal": 3, "vent_shield": 1}
	save.equipped = {"reed_bow": "raine", "vent_shield": "hilda"}
	save.enhancements = {"reed_bow": 3, "vent_shield": 3}
	save.weapon_trials = {"vent_shield": 2}
	save.gold = 320
	save.crafts = ["red_canyon", "white_sand", "white_sand", "unknown"]
	save.reforged = {"reed_bow": "red_canyon", "iron_sand": "white_sand", "gale_bow": "coral_port", "vent_shield": "red_canyon"}
	var action: GameConstants.ShopAction = GameConstants.ShopAction.REFORGE
	for shortage: String in ["gold", "charcoal", "iron_sand"]:
		var limited: Dictionary = save.duplicate(true)
		if shortage == "gold":
			limited.gold -= 1
		else:
			limited.inventory[shortage] -= 1
		GameState.from_save_dict(limited)
		GameState.set_ui_mode(GameConstants.UIMode.SHOP)
		var prior: Dictionary = GameState.to_save_dict()
		_check.call(not GameState.trade("npc_brann", "reed_bow", action) and prior == GameState.to_save_dict(), "Atomic reforge shortage " + shortage)
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(save)))
	var clean: Dictionary = GameState.to_save_dict()
	_check.call(clean.crafts == ["red_canyon", "white_sand"] and clean.reforged == {"reed_bow": "red_canyon"} and clean.weapon_trials.is_empty(), "Filter invalid crafts, original stage and trial records")
	_check.call(not GameState.trade("npc_brann", "reed_bow", action), "Require shop mode")
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	_check.call(not GameState.trade("copper_anvil", "reed_bow", action) and not GameState.trade("npc_brann", "thorn_bow", action), "Reject remote or missing weapon")
	_check.call(GameState.trade("npc_brann", "reed_bow", action) and GameState.gold == 0 and GameState.get_item_count("iron_sand") == 0 and GameState.get_item_count("charcoal") == 0, "Pay only for target stage")
	_check.call(GameState.item_info("reed_bow").passive.value == 36 and GameState.transfer_forge("npc_brann", GameState.forge_pairs("npc_brann")[0]), "Direct copper to sun")
	_check.call(GameState.item_info("reed_bow").passive.value == 33 and GameState.item_info("gale_bow").passive.value == 7, "Transfer cannot move reforge")
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	GameState.equip("gale_bow", "raine")
	var battle_data: Dictionary = _trial_setup()
	battle_data.foes[0].weaknesses = ["fire"]
	var fight: BattleEngine = BattleEngine.new(battle_data, 7, true)
	fight.act(GameConstants.BattleAction.SKILL, 2, "skill_survey_eye")
	var before: int = fight.unit(1).sp
	fight.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash")
	_check.call(fight.unit(1).sp == before - 5 and not fight.unit(2).marked, "Gale bow refunds the ally consuming a red mark")
	save.crafts = []
	save.reforged = {}
	save.inventory.gale_bow = 1
	save.current_room_id = "room_copper_forge"
	save.inspect_counts = {"copper_bellows": 1}
	GameState.from_save_dict(save)
	GameState.set_ui_mode(GameConstants.UIMode.SHOP)
	_check.call(GameState.trade("copper_anvil", "gale_bow", action), "Reforge crafted weapon")
	GameState.set_ui_mode(GameConstants.UIMode.EXPLORE)
	GameState.set_current_room(DataManager.get_interactable("npc_orio").room)
	var recipe: Dictionary = GameState.shop_quote("npc_orio", "gale_bow_4", GameConstants.ShopAction.ALCHEMY)
	_check.call(recipe.value == 8, "Alchemy preview preserves craft")


func _test_reforge_curve() -> void:
	var rules: Array = DataManager.battle_rules.reforge
	var levels: Array[int] = [4, 8, 14, 20, 27, 35]
	_check.call(rules.size() + 1 == levels.size(), "One step after each region beyond the prologue")
	for index: int in levels.size():
		var level: int = levels[index]
		var stage: Dictionary = {} if index == 0 else rules[index - 1]
		var region: String = stage.get("region", "greenfield")
		var old: Dictionary = _sample_loadout(_curve_setup(index, level, stage, false), level)
		var fresh: Dictionary = _sample_loadout(_curve_setup(index, level, stage, true), level)
		var potential: Dictionary = old
		if index >= 2:
			potential = _sample_loadout(_curve_setup(index, level, stage, false, true), level)
		print("Reforge %s Lv.%d old/new opening %.2f/%.2f four %.2f/%.2f EX %.2f sting %.2f/%.2f" % [region, level, old.first, fresh.first, old.total, fresh.total, potential.total, old.taken, fresh.taken])
		_check.call(old.total >= fresh.total * 0.90 and old.total <= fresh.total * 1.10, "Unawakened bow stays within 10 percent in " + region)
		if index > 0:
			_check.call(fresh.first > old.first * 1.10 and fresh.taken < old.taken * 0.90, "Native gear wins opening and multi-hit defense in " + region)
		if index >= 2:
			_check.call(potential.total > fresh.total and potential.total < fresh.total * 1.30, "Mark synergy rewards old bow in " + region)


func _sample_loadout(source: Dictionary, level: int) -> Dictionary:
	var first: int = 0
	var total: int = 0
	var taken: int = 0
	var guard: Dictionary = source.duplicate(true)
	guard.heroes.remove_at(0)
	guard.foes[0].spd = 999
	guard.foes[0].atk = 15 + 3 * level
	source.heroes.remove_at(1)
	for rng_seed: int in 64:
		var battle: BattleEngine = BattleEngine.new(source, rng_seed)
		for turn: int in 4:
			var skill: String = "skill_survey_eye" if turn == 1 else "skill_gale_shot"
			var move: Dictionary = battle.act(GameConstants.BattleAction.SKILL, 1, skill)
			_check.call(not move.is_empty(), "Valid four-turn cycle")
			if turn == 0:
				first += battle.unit(1).max_hp - battle.unit(1).hp
			if battle.current_actor() == 1:
				battle.enemy_step()
		total += battle.unit(1).max_hp - battle.unit(1).hp
		var defense: BattleEngine = BattleEngine.new(guard, rng_seed)
		defense.enemy_step()
		taken += defense.unit(0).max_hp - defense.unit(0).hp
	return {"first": first / 64.0, "total": total / 64.0, "taken": taken / 64.0}


func _curve_setup(index: int, level: int, stage: Dictionary, fresh: bool, awakened: bool = false) -> Dictionary:
	_trained_party()
	var save: Dictionary = GameState.to_save_dict()
	save.flags.flag_prologue_completed = true
	var progress: Dictionary = GameState.progression("raine")
	while progress.stats.level < level:
		save.party_exp += progress.need - progress.current
		progress = GameState.progression("raine", save.party_exp - GameState.party_exp)
	var bow: String = "reed_bow"
	var shield: String = "riveted_shield"
	if fresh:
		bow = "gale_bow" if index == 0 else "cable_bow"
		shield = "honey_shield" if index == 0 else "vent_shield"
	else:
		if index:
			save.crafts = [stage.region]
			save.reforged = {bow: stage.region, shield: stage.region}
		if awakened:
			save.weapon_trials = {bow: 2, shield: 2}
	save.inventory = {bow: 1, shield: 1}
	save.equipped = {bow: "raine", shield: "hilda"}
	save.enhancements = {bow: 3, shield: 3}
	GameState.from_save_dict(save)
	var setup: Dictionary = _trial_setup()
	if fresh and index > 1:
		setup.heroes[0].stats.atk += int(stage.bow) + 1 - int(DataManager.get_item(bow).passive.value)
		setup.heroes[1].stats.def += int(stage.shield) + 1 - int(DataManager.get_item(shield).passive.value)
	if not fresh and index > 0:
		_check.call(GameState.item_info(bow).passive.value == int(stage.bow) + 3 and GameState.item_info(shield).passive.value == int(stage.shield) + 3, "Enhancement stacks once at " + stage.region)
	_check.call(setup.heroes[0].stats.level == level and setup.heroes[1].stats.level == level, "Use region level")
	setup.foes[0].max_hp = 10000
	setup.foes[0].max_shield = 8
	setup.foes[0].def = 5 + 2 * level
	setup.foes[0].atk = 1
	setup.foes[0].weaknesses = ["bow"]
	return setup
