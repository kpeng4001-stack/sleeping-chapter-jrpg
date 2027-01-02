extends RefCounted

var _check: Callable
var _slimes: Dictionary
var _boss: Dictionary


func run(check: Callable) -> void:
	_check = check
	var original: Dictionary = GameState.to_save_dict()
	_slimes = GameState.get_battle_setup("windbell_slimes")
	_boss = GameState.get_battle_setup("windmill_guardian")
	_boss.inventory = {"herb_broth": 2, "roast_skewer": 1}
	_check.call(GameState.get_battle_setup("unknown").is_empty(), "Reject unknown encounter")
	_test_assists()
	_test_elements()
	_test_keepsake_traits()
	_test_time_of_day()
	_test_isolation()
	_test_drop_limit()
	_test_intent()
	_test_break_and_order()
	_test_boost_and_guard()
	_test_late_break_and_dead_targets()
	_test_invalid_commands()
	_test_healing_and_items()
	_test_recovery_preview()
	_test_damage_edges()
	_test_meal_critical()
	_test_combat_stats()
	_test_defeat_and_escape()
	_test_encounters()
	_test_direct_route()
	_test_survey_opening()
	_test_passives()
	_test_course_actions()
	_test_course_talents()
	_test_signatures()
	_test_companion_effects()
	_test_frost_ward_and_spirit()
	_test_tide_flow_and_barbosa()
	_test_forest_bloom_and_tree_guard()
	_test_sand_gale_and_construct()
	_test_star_island_final_bosses()
	_test_boss_mechanics_and_companion_ex()
	var equipped: Dictionary = _slimes.duplicate(true)
	equipped.heroes[1].passives = {GameConstants.PASSIVE_SWIFT_START: DataManager.get_item("windmill_badge").passive}
	var badge: BattleEngine = BattleEngine.new(equipped, 9, true)
	_check.call(badge.current_actor() == 1 and badge._units[1].stats.spd == _slimes.heroes[1].stats.spd + 4, "Badge starts first and adds four speed")
	equipped.heroes[1].stats.spd = 1
	badge = BattleEngine.new(equipped, 9, true)
	_check.call(badge.current_actor() == 1 and badge.next_order().front() == 0, "Badge priority lasts only one round")
	_check.call(original == GameState.to_save_dict(), "Simulations must leave GameState untouched")


func _test_assists() -> void:
	var setup: Dictionary = _slimes.duplicate(true)
	setup.foes.append(_slimes.foes[0].duplicate(true))
	setup.foes[0].assist = {"type": "guard"}
	setup.foes[0].max_shield = 4
	setup.foes[1].assist = {"type": "mend", "value": 12}
	setup.foes[1].spd = 3
	setup.heroes[1].stats.spd = 10
	setup.foes[2].assist = {"type": "rally", "value": 20}
	setup.known_weaknesses = {"wheat_slime": ["wind"]}
	var fight := BattleEngine.new(setup, 7, true)
	var preview: Dictionary = fight.shield_preview(3, "skill_gale_shot")
	_check.call(preview.get("guard") == 2 and preview == fight.shield_preview(3, "skill_gale_shot"), "Interception preview is repeatable")
	var shot: Dictionary = fight.act(GameConstants.BattleAction.SKILL, 3, "skill_gale_shot")
	_check.call(shot.effects[0].target == 2 and shot.effects[1].target == 2 and fight.unit(3).hp == 68, "Guardian takes the whole volley")
	_check.call(not fight.shield_preview(3).has("guard"), "Guard has one interception per round")
	fight.act(GameConstants.BattleAction.ATTACK, 4)
	_check.call(fight.unit(4).hp < 68, "Second attack reaches the third enemy")
	var hp: int = fight.unit(2).hp
	for step: int in 3:
		if fight.round_number != 1:
			break
		fight.enemy_step()
	_check.call(fight.unit(2).hp == hp + 12 and fight.shield_preview(4).get("guard") == 2, "Mend the most injured companion, reset guard")
	setup.foes[0].max_shield = 2
	fight = BattleEngine.new(setup, 7, true)
	fight.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(not fight.shield_preview(3).has("guard"), "Break switches off protection")
	fight.act(GameConstants.BattleAction.ATTACK, 2)
	for step: int in 3:
		if fight.round_number != 1:
			break
		fight.enemy_step()
	_check.call(fight.unit(2).hp == 0, "Healing never revives a defeated companion")
	setup.heroes[0].skills.append("skill_fork_arrow")
	fight = BattleEngine.new(setup, 7, true)
	fight.act(GameConstants.BattleAction.SKILL, -1, "skill_fork_arrow")
	_check.call(fight.unit(2).hp < 68 and fight.unit(3).hp < 68 and fight.unit(4).hp < 68, "Group attacks bypass interception")
	setup.foes[0].spd = 100
	fight = BattleEngine.new(setup, 7, true)
	var boosted: int = fight.enemy_step().effects[0].damage
	var broken := BattleEngine.new(setup, 7, true)
	broken._units[4].broken_until = 2
	setup.foes[2].erase("assist")
	var plain := BattleEngine.new(setup, 7, true)
	var normal: int = plain.enemy_step().effects[0].damage
	_check.call(boosted > normal and broken.enemy_step().effects[0].damage == normal, "Rally depends on an unbroken supporter")


func _test_drop_limit() -> void:
	var setup: Dictionary = GameState.get_battle_setup("road_grass")
	setup.foes[0].max_hp = 1
	setup.rules.field_loot.chance = 0.0
	for misses: int in range(5):
		setup.gear_misses = misses
		var battle: BattleEngine = BattleEngine.new(setup, 8, true)
		battle.act(GameConstants.BattleAction.ATTACK, 2)
		var rewards: Dictionary = battle.result().rewards
		if misses < 4:
			_check.call(not rewards.has("gear") and rewards.get("gear_remaining") == 4 - misses, "Show wins until a guaranteed drop")
		else:
			_check.call(rewards.drops.get("wheat_pendant") == 1 and rewards.drops.iron_sand == 1 and not rewards.has("gear_remaining"), "A fifth win grants gear and the usual iron")
	setup.inventory.wheat_pendant = 1
	var owned: BattleEngine = BattleEngine.new(setup, 8, true)
	owned.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(not owned.result().rewards.has("gear") and not owned.result().rewards.has("gear_remaining"), "Owned gear has no guaranteed salvage")


func _test_elements() -> void:
	var source: Dictionary = GameState.get_battle_setup("ridge_watch")
	source.heroes[0].basic_element = "light"
	var battle: BattleEngine = BattleEngine.new(source, 3, true)
	_check.call(battle.shield_preview(2).points == 0, "Unknown light weakness stays hidden")
	var event: Dictionary = battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(event.effects[0].damage == 32 and battle.result().known_weaknesses.key_owl == ["light"], "Light discovers and breaks without a bow weakness")
	source.known_weaknesses = {"key_owl": ["light"]}
	battle = BattleEngine.new(source, 3, true)
	_check.call(battle.shield_preview(2, "", 1).points == 2, "Known elemental weakness previews boosted basic hits")
	source.heroes[0].basic_element = "dark"
	source.foes[0].weaknesses = ["bow", "dark"]
	battle = BattleEngine.new(source, 3, true)
	event = battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(event.effects[0].damage == 32 and battle.unit(2).shield == 2, "Bow and dark share one multiplier and one shield loss")
	source.foes[0].weaknesses = ["dark"]
	battle = BattleEngine.new(source, 3, true)
	event = battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(not event.effects[0].weak and battle.unit(2).shield == 3, "Wind skill keeps its own element")
	source.foes[0].spd = 99
	source.heroes.resize(1)
	source.heroes[0].basic_element = "wind"
	battle = BattleEngine.new(source, 3, true)
	var resisted: Dictionary = battle.enemy_step()
	source.heroes[0].basic_element = "light"
	battle = BattleEngine.new(source, 3, true)
	var full: Dictionary = battle.enemy_step()
	_check.call(resisted.effects[0].damage < full.effects[0].damage and resisted.effects[1].damage == resisted.effects[0].damage, "Matching wind resists each strike")


func _token_fight(id: String, owner: int = 0) -> BattleEngine:
	var setup: Dictionary = _boss.duplicate(true)
	setup.heroes[owner].keepsake_trait = id
	setup.heroes[owner].stats.spd = 99
	return BattleEngine.new(setup, 7, true)


func _test_keepsake_traits() -> void:
	var battle: BattleEngine = _token_fight("relay")
	battle._units[2].shield = 1
	var event: Dictionary = battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(battle.unit(1).bp == 2 and event.get("keepsake") == "relay", "Breaking passes BP to a companion")
	battle._units[2].shield = 1
	battle._units[2].broken_until = 0
	battle.act(GameConstants.BattleAction.ATTACK, 2)
	battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(battle.unit(1).bp == 3, "Relay only fires on the first break")
	battle = _token_fight("siphon")
	battle._units[0].sp = 5
	battle._units[2].shield = 1
	battle.act(GameConstants.BattleAction.ATTACK, 2, "", 1)
	_check.call(battle.unit(0).sp == 5, "Multi-hit break is not an attack on an already broken foe")
	battle.act(GameConstants.BattleAction.ATTACK, 2)
	battle.act(GameConstants.BattleAction.ATTACK, 2, "", 0)
	_check.call(battle.unit(0).sp == 8, "Exploit a broken foe to recover SP")
	battle = _token_fight("tailwind")
	battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(battle.unit(0).priority_round == 2, "Weakness grants next-round priority")
	battle = _token_fight("kindle")
	battle.act(GameConstants.BattleAction.ATTACK, 2, "", 1)
	var hp: int = battle.unit(2).hp
	_check.call(battle.unit(2).burn_ticks == 2, "Boosted basic sets a surviving target alight")
	battle.enemy_step()
	_check.call(battle.unit(2).hp < hp and battle.unit(2).burn_ticks == 1, "Burn ticks after enemy action")
	battle = _token_fight("frost")
	battle._units[1].hp = 50
	battle.act(GameConstants.BattleAction.DEFEND)
	_check.call(battle.unit(1).barrier == 22 and battle.unit(0).barrier == 0, "Defend shields the lowest HP fraction")
	battle = _token_fight("charge")
	battle.act(GameConstants.BattleAction.ATTACK, 2, "", 1)
	_check.call(battle.unit(0).charged and battle.unit(2).shield == 2, "Charge is saved for a future attack")
	battle.enemy_step()
	battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(battle.shield_preview(2).points == 2 and battle.shield_preview(2).charged and not battle.shield_preview(2).route, "Preview distinguishes charge from route")
	battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(battle.unit(2).shield == 0 and not battle.unit(0).charged, "Charge consumed once")
	battle = _token_fight("herb")
	battle._units[0].hp = 20
	battle.act(GameConstants.BattleAction.ITEM, 0, "herb_broth")
	_check.call(battle.unit(0).hp == 86, "Item also restores ten percent of the target's max HP")
	battle = _token_fight("guide")
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_survey_eye")
	_check.call(battle.unit(1).follow_up, "Survey sets up a companion follow-up")
	battle.enemy_step()
	event = battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(event.effects.back().get("status") == "追击" and not battle.unit(1).follow_up, "Companion uses the follow-up once")
	battle = _token_fight("serving", 1)
	battle._units[0].sp = 10
	battle.act(GameConstants.BattleAction.SKILL, -1, "skill_skillet_feast")
	_check.call(battle.unit(0).sp == 12, "First hot meal shares SP")
	battle = _token_fight("stoke", 1)
	battle._units[1].data.trait = GameConstants.TRAIT_EMBERS
	battle.act(GameConstants.BattleAction.DEFEND)
	_check.call(battle.unit(1).heat == 2, "Stoke adds an extra ember on defense")


func _test_isolation() -> void:
	var source: Dictionary = GameState.get_battle_setup("windbell_slimes")
	var battle: BattleEngine = BattleEngine.new(source, 7, true)
	source.foes[0].max_hp = 1
	source.skills.skill_gale_shot.power = 100
	source.rules.damage_boost[0] = 50
	var fresh: Dictionary = GameState.get_battle_setup("windbell_slimes")
	_check.call(fresh == _slimes and source.foes[1].max_hp == 68, "Defensive setup copies per enemy slot")
	var event: Dictionary = battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(event.effects.size() == 2 and event.effects[0].damage == 22, "Gale shot power is shared across hits")
	_check.call(battle.unit(2).hp == 24 and battle.unit(3).hp == 68, "Duplicate enemies have separate HP")
	_check.call(battle.unit(0).sp == 39 and battle.result().known_weaknesses.wheat_slime == ["wind"], "Gale shot SP and weakness")
	var report: Dictionary = battle.result()
	report.known_weaknesses.wheat_slime.clear()
	_check.call(battle.result().known_weaknesses.wheat_slime == ["wind"], "Result is a snapshot")


func _test_intent() -> void:
	var seen: BattleEngine = BattleEngine.new(_boss, 31)
	var blind: BattleEngine = BattleEngine.new(_boss, 31)
	_check.call(seen.enemy_intent(-1) == "" and seen.enemy_intent(0) == "" and seen.enemy_intent(99) == "", "Only pending enemy slots have intent")
	for id: String in ["heavy_sweep", "wind_gust"]:
		for i: int in 6:
			_check.call(seen.enemy_intent(2) == id, "Preview does not rotate the upcoming move")
		for i: int in 2:
			if seen.current_actor() == 2:
				break
			seen.act(GameConstants.BattleAction.DEFEND)
			blind.act(GameConstants.BattleAction.DEFEND)
		var event: Dictionary = seen.enemy_step()
		_check.call(event.id == id and event == blind.enemy_step(), "Preview matches execution without drawing targets or damage")
		_check.call(seen.result() == blind.result(), "Preview leaves combat and rewards unchanged")
		if id == "heavy_sweep":
			_check.call(seen.enemy_intent(2) == "", "Acted foe has no pending move")
			seen.act(GameConstants.BattleAction.DEFEND)
			blind.act(GameConstants.BattleAction.DEFEND)
	var broken: BattleEngine = BattleEngine.new(_slimes, 7)
	broken.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(broken.enemy_intent(2) == "" and broken.enemy_intent(3) == "slime_bump", "Breaking one duplicate foe cancels only its own warning")


func _test_break_and_order() -> void:
	var source: Dictionary = _slimes.duplicate(true)
	source.foes.resize(1)
	var battle: BattleEngine = BattleEngine.new(source, 7, true)
	_check.call(battle.turn_order() == [0, 1, 2], "Sort initiative by SPD")
	var shot: Dictionary = battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(not shot.effects[0]["break"] and shot.effects[1]["break"], "Second weak hit triggers Break")
	_check.call(battle.turn_order() == [1] and battle.next_order() == [0, 1], "Cancel current and next actions")
	battle.act(GameConstants.BattleAction.DEFEND)
	_check.call(battle.round_number == 2 and battle.turn_order() == [1, 0], "Defender acts first")
	_check.call(battle.unit(2).shield == 0 and battle.unit(2).actions_taken == 0, "No early recovery")
	battle.act(GameConstants.BattleAction.DEFEND)
	var predicted: Array[int] = battle.next_order()
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_survey_eye")
	_check.call(battle.round_number == 3 and battle.unit(2).shield == 2, "Full shield at turn +2")
	_check.call(battle.turn_order() == predicted and battle.unit(2).actions_taken == 0, "Correct next turn forecast")
	_check.call(battle.result().known_weaknesses.wheat_slime == ["fire", "wind"], "Survey reveals all weaknesses")


func _test_boost_and_guard() -> void:
	var battle: BattleEngine = BattleEngine.new(_boss, 4, true)
	_check.call(battle.unit(0).bp == 1 and battle.turn_order() == [0, 2, 1], "Opening BP and order")
	var attack: Dictionary = battle.act(GameConstants.BattleAction.ATTACK, 2, "", 1)
	_check.call(attack.effects.size() == 2 and battle.unit(2).hp == 258, "Boosted bow repeats full hits")
	_check.call(battle.unit(2).shield == 2 and battle.unit(0).bp == 0, "Weak attack removes one shield per hit")
	battle.enemy_step()
	battle.act(GameConstants.BattleAction.DEFEND)
	_check.call(battle.unit(0).bp == 0 and battle.unit(1).bp == 2, "Spending blocks exactly next recovery")
	battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(not battle.unit(1).defending, "Guard expires at next action")
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(battle.round_number == 3 and battle.unit(0).bp == 1, "BP recovers after abstaining")
	var source: Dictionary = _boss.duplicate(true)
	source.foes[0].atk = 1
	var guarded: BattleEngine = BattleEngine.new(source, 4, true)
	for i: int in range(20):
		if guarded.current_actor() == 2:
			guarded.enemy_step()
		else:
			guarded.act(GameConstants.BattleAction.DEFEND)
	_check.call(guarded.unit(0).bp == 5 and guarded.unit(1).bp == 5, "BP cap")


func _test_late_break_and_dead_targets() -> void:
	var source: Dictionary = _boss.duplicate(true)
	source.foes[0].max_shield = 1
	var battle: BattleEngine = BattleEngine.new(source, 7, true)
	battle.act(GameConstants.BattleAction.DEFEND)
	battle.enemy_step()
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash")
	_check.call(battle.turn_order() == [0, 1], "A late Break still cancels the next round")
	battle.act(GameConstants.BattleAction.DEFEND)
	battle.act(GameConstants.BattleAction.DEFEND)
	_check.call(battle.unit(2).actions_taken == 1 and battle.unit(2).shield == 1, "Late Break expires on schedule")
	source = _slimes.duplicate(true)
	source.foes[0].max_hp = 1
	battle = BattleEngine.new(source, 7, true)
	var event: Dictionary = battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(event.effects.size() == 1 and event.effects[0].damage == 1, "Stop on lethal hit")
	_check.call(battle.turn_order() == [1, 3] and battle.act(GameConstants.BattleAction.ATTACK, 2).is_empty(), "Remove dead slots")


func _test_invalid_commands() -> void:
	var source: Dictionary = _boss.duplicate(true)
	source.heroes[0].stats.max_sp = 5
	source.skills.skill_iron_bash.sp_cost = 0
	var battle: BattleEngine = BattleEngine.new(source, 42)
	var actor: Dictionary = battle.unit(0)
	var before: Dictionary = battle.result()
	_check.call(battle.act(GameConstants.BattleAction.ESCAPE).is_empty(), "Boss escape is forbidden")
	_check.call(battle.act(GameConstants.BattleAction.ATTACK, -1).is_empty(), "Missing target")
	_check.call(battle.act(GameConstants.BattleAction.ATTACK, 1).is_empty(), "No friendly fire")
	_check.call(battle.act(GameConstants.BattleAction.ATTACK, 2, "", 2).is_empty(), "Insufficient BP")
	_check.call(battle.act(GameConstants.BattleAction.ATTACK, 2, "", -1).is_empty(), "Negative BP")
	_check.call(battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot", 1).is_empty(), "Insufficient SP")
	_check.call(battle.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash").is_empty(), "Wrong skill")
	_check.call(battle.act(GameConstants.BattleAction.ITEM, 1, "sage_tea").is_empty(), "Missing item")
	_check.call(battle.act(GameConstants.BattleAction.ITEM, 2, "herb_broth").is_empty(), "Wrong item target")
	_check.call(battle.act(GameConstants.BattleAction.ITEM, 0, "roast_skewer").is_empty(), "A meal is never a battle command")
	_check.call(battle.enemy_step().is_empty(), "Enemy cannot act early")
	_check.call(actor == battle.unit(0) and before == battle.result() and battle.current_actor() == 0, "Invalid actions must be atomic")


func _test_healing_and_items() -> void:
	var battle: BattleEngine = BattleEngine.new(_boss, 3, true)
	_check.call(battle.act(GameConstants.BattleAction.SKILL, -1, "skill_skillet_feast").is_empty(), "Raine cannot cook Hilda's meal")
	var stock: Dictionary = battle.result().inventory.duplicate()
	battle.act(GameConstants.BattleAction.DEFEND)
	var sweep: Dictionary = battle.enemy_step()
	_check.call(sweep.effects[0].damage == 22 and sweep.effects[1].damage == 37, "Guard halves 47 and blocks one, the other hero uses her own DEF")
	var heal: Dictionary = battle.act(GameConstants.BattleAction.SKILL, -1, "skill_skillet_feast", 1)
	_check.call(battle.result().inventory == stock, "Hilda cooks with SP without spending items")
	_check.call(heal.effects[0].heal_hp == 22 and heal.effects[1].heal_hp == 37, "Party healing caps at max HP")
	_check.call(battle.unit(1).sp == 21 and battle.unit(1).bp == 0, "Healing costs charged once")
	var source: Dictionary = _boss.duplicate(true)
	source.foes[0].atk = 45
	var injured: BattleEngine = BattleEngine.new(source, 3, true)
	injured.act(GameConstants.BattleAction.ATTACK, 2)
	injured.enemy_step()
	heal = injured.act(GameConstants.BattleAction.SKILL, -1, "skill_skillet_feast", 1)
	_check.call(heal.effects[0].heal_hp == 74 and heal.effects[1].heal_hp == 74, "Healing uses the separate boost curve")
	var fish: BattleEngine = BattleEngine.new(_slimes, 1, true)
	fish.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	var item: Dictionary = fish.act(GameConstants.BattleAction.ITEM, 0, "sage_tea")
	_check.call(item.effects[0].heal_sp == 6 and fish.result().inventory.sage_tea == 1, "Restore SP, spend one item")


func _test_recovery_preview() -> void:
	var setup: Dictionary = _slimes.duplicate(true)
	setup.heroes[1].stats.spd = 90
	setup.heroes[1].bonuses = {"ember": 2, "warmth": 6, "simmer": 9, "extra": 5, "apron": 10, "poultice": 15}
	setup.heroes[1].affixes = {"supper": 1, "broth": 4}
	setup.rules.bp_initial = 3
	setup.inventory = {"sage_tea": 1, "herb_broth": 1}
	for id: String in ["skill_share", "skill_soup", "ex_banquet"]:
		setup.heroes[1].skills.append(id)
		setup.skills[id] = DataManager.get_skill(id).duplicate(true)
	setup.skills.skill_share.merge({"rank": 5, "alternate": false})
	for id: String in ["skill_skillet_feast", "skill_share", "skill_soup", "ex_banquet", "sage_tea", "herb_broth"]:
		var item: bool = setup.inventory.has(id)
		var target: int = -1 if id in ["skill_skillet_feast", "ex_banquet"] else 0
		var boost: int = 0 if item else 3
		var action: GameConstants.BattleAction = GameConstants.BattleAction.ITEM if item else GameConstants.BattleAction.SKILL
		var fight := BattleEngine.new(setup, 5)
		var control := BattleEngine.new(setup, 5)
		for engine: BattleEngine in [fight, control]:
			engine._units[0].hp = 9
			engine._units[0].sp = 1
			engine._units[1].hp = 44
			engine._units[1].guards = 2
		var before: Dictionary = fight.result()
		var estimate: Dictionary = fight.recovery_preview(id, target, boost)
		var trial: Dictionary = fight.recovery_preview(id, target, boost)
		_check.call(not estimate.is_empty() and estimate == trial and before == fight.result(), "Read-only repeatable recovery forecast " + id)
		trial.gains.clear()
		var outcome: Dictionary = fight.act(action, target, id, boost)
		var expected: Dictionary = control.act(action, target, id, boost)
		_check.call(not outcome.is_empty() and outcome == expected and fight.result() == control.result(), "No item, heat, charge or passive consumed by a forecast " + id)
		for slot: int in estimate.gains:
			var diff: Dictionary = estimate.gains[slot]
			var member: Dictionary = fight.unit(slot)
			_check.call(member.hp == before.units[slot].hp + diff.hp and member.barrier == before.units[slot].barrier + diff.barrier, "Actual heal and barrier equal forecast " + id)
			if item:
				_check.call(member.sp == before.units[slot].sp + diff.sp, "First-use item bonus and SP preview " + id)
		_check.call(estimate.heat == fight.unit(1).heat, "Projected heat after " + id)
		if id == "skill_soup":
			_check.call(estimate.soup == fight._units[0].soup and estimate.turns == 3, "Soup forecasts only future turns without a poultice bonus")
	var invalid := BattleEngine.new(setup, 5)
	_check.call(invalid.recovery_preview("skill_iron_bash", 2).is_empty() and invalid.recovery_preview("missing", 0).is_empty(), "No projected healing from unknown or offensive actions")
	_check.call(invalid.recovery_preview("ex_banquet", -1, 1).is_empty() and invalid.recovery_preview("sage_tea", 0, 1).is_empty(), "Reject boosts that cannot be used")
	invalid._units[0].hp = 0
	_check.call(invalid.recovery_preview("skill_share", 0).is_empty() and invalid.recovery_preview("herb_broth", 0).is_empty(), "No healing projection onto a downed ally")
	_check.call(invalid.recovery_preview("skill_share", 1).gains.keys() == [1], "No phantom second serving")
	var mist: BattleEngine = _course_fight("amu", {"poultice": 16})
	mist._units[1].hp = 2
	_check.call(mist.recovery_preview("skill_herb_mist", -1).gains[1].hp == 86, "A non-cooking party heal includes its learned bonus")


func _test_damage_edges() -> void:
	var source: Dictionary = _boss.duplicate(true)
	source.foes[0].def = 10000
	var wall: BattleEngine = BattleEngine.new(source, 3, true)
	var event: Dictionary = wall.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(event.effects[0].damage == 1 and event.effects[1].damage == 1, "High DEF minimum per hit")
	source.rules.critical_chance = 1
	source.foes[0].max_shield = 1
	wall = BattleEngine.new(source, 3)
	wall.act(GameConstants.BattleAction.ATTACK, 2)
	event = wall.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash", 1)
	_check.call(event.effects[0].critical and event.effects[0].damage == 1, "Apply minimum after crit, Boost, weakness and Break")
	source = _boss.duplicate(true)
	source.foes[0].max_shield = 1
	source.foes[0].weaknesses = ["wind", "bow"]
	var broken: BattleEngine = BattleEngine.new(source, 3, true)
	event = broken.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(event.effects[0].damage == 17 and event.effects[1].damage == 26, "Weakness applies once; Break buffs subsequent hits")
	source.rules.critical_chance = 1
	source.rules.variance = 0
	var crit: BattleEngine = BattleEngine.new(source, 3)
	event = crit.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(event.effects[0].critical and event.effects[0].damage == 42, "Critical damage multiplier")


func _test_combat_stats() -> void:
	var source: Dictionary = _boss.duplicate(true)
	var bonus: Dictionary = source.heroes[0].specialties
	bonus.spell = 3
	source.heroes[0].basic_element = "wind"
	var battle := BattleEngine.new(source, 3, true)
	var event: Dictionary = battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(event.effects[0].damage == 31, "Elemental basic attacks still use physical attack")
	battle = BattleEngine.new(source, 3, true)
	event = battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(event.effects[0].damage == 22, "Elemental skill uses spell attack on every hit")
	bonus.penetration = 2
	bonus.ward = 3
	bonus.focus = 2
	battle = BattleEngine.new(source, 3, true)
	event = battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(event.effects[0].damage == 33, "Penetration removes two defense before weakness")
	var hero: BattleUnit = battle._units[0]
	var foe: BattleUnit = battle._units[2]
	var physical: float = battle._base_damage(foe, hero, source.skills.heavy_sweep)
	_check.call(battle._base_damage(foe, hero, source.skills.wind_gust) == physical - 3.0, "Ward only resists elemental skills")
	battle = BattleEngine.new(source, 3, true)
	battle._units[0].sp = 5
	battle.act(GameConstants.BattleAction.DEFEND)
	_check.call(battle.unit(0).sp == 8, "Defending recovers SP from intelligence and accessories")
	bonus.crit_power = 10
	source.rules.critical_chance = 1
	source.rules.variance = 0
	battle = BattleEngine.new(source, 3)
	event = battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(battle.unit(0).combat.crit == 100 and event.effects[0].damage == 48, "Cap critical chance and apply critical power separately")


func _test_meal_critical() -> void:
	var source: Dictionary = _boss.duplicate(true)
	source.rules.critical_chance = 0
	source.heroes[0].meal_crit = 100
	source.foes[0]["meal_crit"] = 100
	var battle: BattleEngine = BattleEngine.new(source, 3)
	var event: Dictionary = battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(event.effects[0].critical, "Meals can raise the hero's critical chance")
	if battle.current_actor() == 1:
		battle.act(GameConstants.BattleAction.DEFEND)
	event = battle.enemy_step()
	_check.call(not event.effects[0].critical, "Enemies never use meal bonuses")
	battle = BattleEngine.new(source, 3, true)
	event = battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(not event.effects[0].critical, "Fixed damage ignores all critical chance")


func _test_defeat_and_escape() -> void:
	var source: Dictionary = _boss.duplicate(true)
	source.foes[0].atk = 1000
	var wipe: BattleEngine = BattleEngine.new(source, 5, true)
	wipe.act(GameConstants.BattleAction.DEFEND)
	wipe.enemy_step()
	_check.call(wipe.outcome == GameConstants.BattleOutcome.DEFEAT and wipe.current_actor() == -1, "Party wipe ends battle")
	_check.call(wipe.unit(0).hp == 0 and wipe.unit(1).hp == 0 and wipe.result().rewards.gold == 0, "No negative HP or payout")
	source = _slimes.duplicate(true)
	var normal: BattleEngine = BattleEngine.new(source, 5)
	_check.call(is_equal_approx(normal.escape_chance(), 0.71), "Escape uses living average SPD")
	source.rules.escape_max = 0
	source.rules.escape_min = 0
	var failed: BattleEngine = BattleEngine.new(source, 5)
	failed.act(GameConstants.BattleAction.ESCAPE)
	_check.call(failed.current_actor() == 1, "Failed escape spends turn")
	source.rules.escape_max = 1
	source.rules.escape_min = 1
	var escaped: BattleEngine = BattleEngine.new(source, 5)
	escaped.act(GameConstants.BattleAction.ESCAPE)
	_check.call(escaped.outcome == GameConstants.BattleOutcome.ESCAPED and escaped.result().rewards.exp == 0 and escaped.result().rewards.drops.is_empty(), "No escape rewards")


func _test_encounters() -> void:
	var first: Array[Dictionary] = _simulate(true, 99, false)
	_check.call(first == _simulate(true, 99, false), "Seeded actions and rewards must replay exactly")
	for boss: bool in [false, true]:
		var fixed: Array[Dictionary] = _simulate(boss, 0, true)
		var summary: Dictionary = fixed.back()
		if boss:
			_check.call(fixed[1].id == "heavy_sweep" and fixed[4].id == "wind_gust", "Rotate enemy skills on actual actions")
			_check.call(fixed[7].effects[0].damage == 116 and fixed[8].effects[0].damage == 63, "Only Hilda adds 3% to boosted hits in Break")
		else:
			_check.call(summary.round == 2, "Two tutorial turns at nominal damage")
		var shortest: int = int(summary.round)
		var longest: int = shortest
		for battle_seed: int in range(64):
			var history: Array[Dictionary] = _simulate(boss, battle_seed, false)
			shortest = mini(shortest, int(history.back().round))
			longest = maxi(longest, int(history.back().round))
		print("Battle %s | fixed %d rounds | seeds 0..63: %d..%d rounds" % [
			"windmill_guardian" if boss else "windbell_slimes", summary.round, shortest, longest])


func _simulate(boss: bool, battle_seed: int, fixed: bool) -> Array[Dictionary]:
	var setup: Dictionary = _boss if boss else _slimes
	var battle: BattleEngine = BattleEngine.new(setup, battle_seed, fixed)
	var history: Array[Dictionary] = []
	var context: String = "boss=%s seed=%d fixed=%s" % [boss, battle_seed, fixed]
	var breaks: int = 0
	var boosted: bool = false
	for step: int in range(32):
		if battle.outcome != GameConstants.BattleOutcome.ACTIVE:
			break
		var event: Dictionary
		if battle.current_actor() >= 2:
			event = battle.enemy_step()
		elif boss:
			event = _boss_action(battle)
		else:
			var target: int = 2 if battle.unit(2).hp > 0 else 3
			var skill: String = "skill_gale_shot" if battle.current_actor() == 0 else "skill_iron_bash"
			event = battle.act(GameConstants.BattleAction.SKILL, target, skill)
		if event.is_empty():
			_check.call(false, "Simulation stalled: " + context)
			break
		history.append(event)
		for effect: Dictionary in event.effects:
			if effect.get("break", false):
				breaks += 1
			_check.call(effect.get("hp", 0) >= 0 and effect.get("shield", 0) >= 0, "HP/shield bounds: " + context)
		boosted = boosted or event.boost > 0
	_check.call(battle.outcome == GameConstants.BattleOutcome.VICTORY and breaks > 0, "Must break and win: " + context)
	var summary: Dictionary = battle.result()
	history.append(summary)
	if boss:
		_check.call(boosted and summary.round >= 4 and summary.round <= 8, "Boss pacing: " + context)
		_check.call(summary.rewards == {"exp": 45, "gold": 80, "drops": {"old_gear": 1}}, "Boss rewards: " + context)
		_check.call(summary.inventory.herb_broth == 1, "Exactly one HP supply spent: " + context)
	else:
		_check.call(summary.rewards.drops.get("slime_gel") == 2, "One material for each defeated slime")
		_check.call(summary.round <= 4 and summary.rewards.exp == 28 and summary.rewards.gold == 32, "Slime pacing and rewards: " + context)
		for slot: int in [0, 1]:
			_check.call(battle.unit(slot).hp * 2 >= battle.unit(slot).max_hp, "Tutorial HP floor: " + context)
	_check.call(battle.act(GameConstants.BattleAction.DEFEND).is_empty() and battle.enemy_step().is_empty(), "Terminal action rejected")
	_check.call(summary == battle.result() and battle.next_order().is_empty(), "Terminal state and loot are stable")
	return history


func _boss_action(battle: BattleEngine) -> Dictionary:
	var raine: bool = battle.current_actor() == 0
	match battle.round_number:
		1:
			if raine:
				return battle.act(GameConstants.BattleAction.SKILL, 2, "skill_survey_eye")
			return battle.act(GameConstants.BattleAction.ITEM, 0, "herb_broth")
		2:
			return battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot" if raine else "skill_iron_bash")
		3:
			if raine:
				return battle.act(GameConstants.BattleAction.ATTACK, 2)
			return battle.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash", 2)
		_:
			if raine and battle.unit(0).bp >= 3:
				return battle.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot", 3)
			return battle.act(GameConstants.BattleAction.ATTACK, 2)


func _test_passives() -> void:
	var source: Dictionary = _slimes.duplicate(true)
	source.heroes[0].passives = {
		GameConstants.PASSIVE_OPENING_SURVEY: DataManager.get_item("cartographer_goggles").passive,
		GameConstants.PASSIVE_BREAK_PRIORITY: DataManager.get_item("green_wind_seal").passive,
	}
	source.known_weaknesses = {"wheat_slime": ["wind"]}
	var fight: BattleEngine = BattleEngine.new(source, 15, true)
	_check.call(fight.opening_reveal == "fire" and fight.result().known_weaknesses.wheat_slime.size() == 2, "Goggles reveal one unknown weakness")
	_check.call(source.known_weaknesses.wheat_slime == ["wind"], "Survey does not change source")
	source.known_weaknesses = fight.result().known_weaknesses
	var complete: BattleEngine = BattleEngine.new(source, 15, true)
	_check.call(complete.opening_reveal.is_empty(), "No duplicated discoveries")
	var hit: Dictionary = fight.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot", 1)
	_check.call(hit.get("resonance", false) and fight.unit(0).bp == 1, "Break refunds BP after Boost")
	fight.act(GameConstants.BattleAction.DEFEND)
	_check.call(fight.next_order().front() == 0, "Seal outranks defender in forecast")
	fight.enemy_step()
	_check.call(fight.current_actor() == 0 and fight.unit(0).bp == 1, "Seal priority and no normal recovery after Boost")
	source.foes.resize(1)
	source.foes[0].max_hp = 9999
	source.foes[0].max_shield = 1
	source.rules.bp_initial = source.rules.bp_cap
	fight = BattleEngine.new(source, 42, true)
	for step: int in range(20):
		if fight.round_number > 5:
			break
		if fight.current_actor() == 0:
			var turn: int = fight.round_number
			var event: Dictionary = fight.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
			_check.call(event.get("resonance", false) == (turn in [1, 3]), "Seal triggers only on first two breaks")
		else:
			fight.act(GameConstants.BattleAction.DEFEND)
	_check.call(fight.round_number == 6 and fight.unit(0).resonance_uses == 2 and fight.unit(0).bp == source.rules.bp_cap, "Two uses, BP cap and third break")
	_check.call(fight.current_actor() == 1, "No persistent priority after limit")
	var blaze_base: Dictionary = _slimes.duplicate(true)
	blaze_base.foes.resize(1)
	blaze_base.foes[0].max_hp = 9999
	blaze_base.foes[0].max_shield = 4
	blaze_base.rules.bp_initial = 3
	var blaze_source: Dictionary = blaze_base.duplicate(true)
	blaze_source.heroes[0].passives = {
		GameConstants.PASSIVE_BOOST_BLAZE: DataManager.get_item("blaze_wind_seal").passive,
	}
	blaze_source.heroes[1].passives = {
		GameConstants.PASSIVE_BOOST_BLAZE: DataManager.get_item("blaze_wind_seal").passive,
	}
	var base_1bp: BattleEngine = BattleEngine.new(blaze_base, 42, true)
	var blaze_1bp: BattleEngine = BattleEngine.new(blaze_source, 42, true)
	var base_ev1: Dictionary = base_1bp.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot", 1)
	var blaze_ev1: Dictionary = blaze_1bp.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot", 1)
	_check.call(not blaze_ev1.get("resonance", false) and blaze_ev1.effects[0].damage == base_ev1.effects[0].damage and blaze_1bp.unit(2).burn_ticks == 0, "Blaze seal ignores 1 BP attacks")
	var base_2bp: BattleEngine = BattleEngine.new(blaze_base, 42, true)
	var blaze_2bp: BattleEngine = BattleEngine.new(blaze_source, 42, true)
	var base_ev2: Dictionary = base_2bp.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot", 2)
	var blaze_ev2: Dictionary = blaze_2bp.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot", 2)
	var expected_2bp: int = floori(float(32) * 1.15 * 1.9 * 1.2 * 1.18 / 2.0)
	var ignite_count: int = blaze_ev2.effects.filter(func(e: Dictionary) -> bool: return e.get("status") == "点燃").size()
	_check.call(blaze_ev2.get("resonance", false) and blaze_ev2.get("resonance_name") == "炽风共鸣", "Blaze seal triggers on 2 BP skill attack")
	_check.call(blaze_ev2.effects[0].damage == expected_2bp and blaze_ev2.effects[0].damage > base_ev2.effects[0].damage, "Blaze seal adds +18% damage on 2 BP skill")
	_check.call(blaze_2bp.unit(2).burn_ticks == 2 and ignite_count == 1, "Blaze seal applies 2-turn burn once per target")
	var heal_ev: Dictionary = blaze_2bp.act(GameConstants.BattleAction.SKILL, -1, "skill_skillet_feast", 2)
	_check.call(not heal_ev.get("resonance", false), "Blaze seal does not trigger on 2 BP healing skill")
	var foe_hp_before_burn: int = blaze_2bp.unit(2).hp
	var foe_step: Dictionary = blaze_2bp.enemy_step()
	var burn_tick_dmg: int = maxi(1, floori(float(blaze_source.heroes[0].stats.atk) * 0.4))
	_check.call(blaze_2bp.unit(2).burn_ticks == 1 and foe_hp_before_burn - blaze_2bp.unit(2).hp == burn_tick_dmg and not foe_step.effects.is_empty(), "Blaze burn deals 40% ATK damage after foe acts")
	var basic_base: BattleEngine = BattleEngine.new(blaze_base, 42, true)
	var basic_blaze: BattleEngine = BattleEngine.new(blaze_source, 42, true)
	var basic_ev0: Dictionary = basic_base.act(GameConstants.BattleAction.ATTACK, 2, "", 2)
	var basic_ev1: Dictionary = basic_blaze.act(GameConstants.BattleAction.ATTACK, 2, "", 2)
	var basic_ignites: int = basic_ev1.effects.filter(func(e: Dictionary) -> bool: return e.get("status") == "点燃").size()
	_check.call(basic_ev1.get("resonance", false) and basic_ev1.effects[0].damage == floori(32.0 * 1.18) and basic_ev1.effects[0].damage > basic_ev0.effects[0].damage, "Blaze seal boosts 2 BP basic attack hits")
	_check.call(basic_blaze.unit(2).burn_ticks == 2 and basic_ignites == 1, "Blaze seal burns basic attack target once across 3 hits")
	var aoe_base: Dictionary = _slimes.duplicate(true)
	aoe_base.rules.bp_initial = 3
	for foe: Dictionary in aoe_base.foes:
		foe.max_hp = 9999
		foe.max_shield = 6
	aoe_base.heroes[0].skills = ["ex_skyline"]
	aoe_base.skills["ex_skyline"] = DataManager.get_skill("ex_skyline")
	var aoe_source: Dictionary = aoe_base.duplicate(true)
	aoe_source.heroes[0].passives = {
		GameConstants.PASSIVE_BOOST_BLAZE: DataManager.get_item("blaze_wind_seal").passive,
	}
	var aoe_base_fight: BattleEngine = BattleEngine.new(aoe_base, 42, true)
	var aoe_fight: BattleEngine = BattleEngine.new(aoe_source, 42, true)
	var aoe_base_ev: Dictionary = aoe_base_fight.act(GameConstants.BattleAction.SKILL, -1, "ex_skyline", 3)
	var aoe_ev: Dictionary = aoe_fight.act(GameConstants.BattleAction.SKILL, -1, "ex_skyline", 3)
	_check.call(aoe_ev.get("resonance", false) and aoe_ev.effects[0].damage > aoe_base_ev.effects[0].damage and aoe_fight.unit(2).burn_ticks == 2 and aoe_fight.unit(3).burn_ticks == 2, "Blaze seal triggers on 3 BP EX AoE and burns all living foes")
	var cap_source: Dictionary = blaze_source.duplicate(true)
	cap_source.heroes[0].skills = ["skill_flare"]
	cap_source.heroes[0]["trait"] = GameConstants.TRAIT_EMBERS
	cap_source.heroes[0]["bonuses"] = {GameConstants.TALENT_EMBER: 2}
	cap_source.skills["skill_flare"] = DataManager.get_skill("skill_flare")
	var cap_fight: BattleEngine = BattleEngine.new(cap_source, 42, true)
	var cap_ev: Dictionary = cap_fight.act(GameConstants.BattleAction.SKILL, -1, "skill_flare", 2)
	var expected_cap: int = floori(float(32) * 1.35 * 1.9 * 1.2 * 1.45)
	_check.call(cap_ev.get("resonance", false) and cap_ev.effects[0].damage == expected_cap, "Blaze seal respects +45% extra damage cap")
	var lethal_source: Dictionary = blaze_source.duplicate(true)
	lethal_source.foes[0].max_hp = 1
	var lethal_fight: BattleEngine = BattleEngine.new(lethal_source, 42, true)
	var lethal_ev: Dictionary = lethal_fight.act(GameConstants.BattleAction.ATTACK, 2, "", 2)
	var dead_ignites: int = lethal_ev.effects.filter(func(e: Dictionary) -> bool: return e.get("status") == "点燃").size()
	_check.call(lethal_ev.get("resonance", false) and lethal_fight.unit(2).hp == 0 and dead_ignites == 0, "Blaze seal does not attach burn to defeated target")


func _test_survey_opening() -> void:
	var longest: int = 0
	for battle_seed: int in range(64):
		var fight: BattleEngine = BattleEngine.new(_boss, battle_seed, false)
		fight.act(GameConstants.BattleAction.SKILL, 2, "skill_survey_eye")
		fight.enemy_step()
		fight.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash")
		_check.call(fight.unit(2).shield == 3, "Fire strips one shield after survey")
		fight.act(GameConstants.BattleAction.ATTACK, 2, "", 2)
		_check.call(fight.unit(2).shield == 0 and fight.current_actor() == 1, "Three arrows break before the second sweep")
		fight.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash", 2)
		for step: int in range(6):
			if fight.outcome != GameConstants.BattleOutcome.ACTIVE:
				break
			if fight.current_actor() == 2:
				fight.enemy_step()
			else:
				fight.act(GameConstants.BattleAction.ATTACK, 2)
		longest = maxi(longest, fight.round_number)
		_check.call(fight.outcome == GameConstants.BattleOutcome.VICTORY and fight.unit(2).actions_taken == 1, "Survey and boost pacing, seed %d" % battle_seed)
	_check.call(longest <= 4, "Survey opener needs at most four rounds")
	print("Survey opener 64 seeds: guardian at most %d rounds" % longest)


func _test_direct_route() -> void:
	var shortest: int = 99
	var longest: int = 0
	var lowest: int = 999
	var most_actions: int = 0
	for battle_seed: int in range(64):
		var boss: Dictionary = _boss.duplicate(true)
		for setup: Dictionary in [_slimes, boss]:
			var fight: BattleEngine = BattleEngine.new(setup, battle_seed, false)
			for step: int in range(32):
				if fight.outcome != GameConstants.BattleOutcome.ACTIVE:
					break
				var slot: int = fight.current_actor()
				if slot >= 2:
					fight.enemy_step()
					continue
				var hero: Dictionary = fight.unit(slot)
				var skill: String = hero.skills[0]
				var target: int = 2 if fight.unit(2).hp > 0 else 3
				var boost: int = mini(2, hero.bp) if fight.round_number >= 3 else 0
				if hero.sp >= fight.skill_info(skill).sp_cost:
					fight.act(GameConstants.BattleAction.SKILL, target, skill, boost)
				else:
					fight.act(GameConstants.BattleAction.ATTACK, target, "", boost)
			_check.call(fight.outcome == GameConstants.BattleOutcome.VICTORY, "Direct route seed %d" % battle_seed)
			if setup.id == _slimes.id:
				for i: int in [0, 1]:
					boss.heroes[i].vitals = {"hp": fight.unit(i).hp, "sp": fight.unit(i).sp}
			else:
				shortest = mini(shortest, fight.round_number)
				longest = maxi(longest, fight.round_number)
				lowest = mini(lowest, mini(fight.unit(0).hp, fight.unit(1).hp))
				most_actions = maxi(most_actions, fight.unit(2).actions_taken)
	_check.call(shortest >= 2 and longest <= 5, "Reward breaking the guardian on the direct route")
	print("Direct route 64 seeds: guardian %d..%d rounds, lowest HP %d, at most %d enemy actions" % [shortest, longest, lowest, most_actions])


func _course_fight(key: String, bonuses: Dictionary = {}) -> BattleEngine:
	var party: Array[String] = [key, "raine" if key == "hilda" else "hilda"]
	var setup: Dictionary = DataManager.get_battle_setup("windbell_slimes", party)
	var hero: Dictionary = setup.heroes[0]
	hero.stats.spd = 90
	hero.stats.atk = 50
	hero.bonuses = bonuses
	hero.skills.append(hero.advanced.back() if hero.has("advanced") else hero.study_skill)
	for foe: Dictionary in setup.foes:
		foe.max_hp = 2000
		foe.def = 0
		foe.max_shield = 4
		foe.weaknesses = [hero.weapon_type, "shield"]
	return BattleEngine.new(setup, 4, true)


func _test_course_actions() -> void:
	var battle := _course_fight("raine", {"relay": 2, "rangefinder": 12})
	battle._units[1].sp = 0
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_tailwind")
	_check.call(battle.next_order().front() == 1 and battle.unit(1).priority_round == 2, "Tailwind gives companion priority next round")
	battle = _course_fight("raine", {"relay": 2})
	battle._units[1].sp = 0
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_survey_eye")
	battle.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(battle.unit(1).sp == 2 and battle.unit(2).shield == 2, "Relay returns SP to the mark consumer")
	battle = _course_fight("raine", {"rangefinder": 12})
	battle._units[2].broken_until = 2
	battle._units[2].shield = 0
	battle._units[1].hp = 0
	var shot: Dictionary = battle.act(GameConstants.BattleAction.SKILL, 2, "skill_tailwind")
	_check.call(shot.effects.size() == 1 and shot.effects[0].damage == 201, "Damage bonus against broken target and no priority for fallen ally")
	battle = _course_fight("hilda", {"banked": 3, "warmth": 6})
	battle._units[0].hp = 10
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_stoke")
	_check.call(battle.unit(0).heat == 1 and battle.unit(2).shield == 2 and battle.unit(0).hp == 10, "Stoke gains heat only once across two hits")
	battle._order.assign([0, 1, 2, 3])
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_iron_bash")
	_check.call(battle.unit(0).hp == 21 and battle.unit(0).heat == 0, "Spending heat restores six percent")
	for turn: int in 2:
		battle._order.assign([0, 1, 2, 3])
		_check.call(battle.unit(0).defend_sp == (4 if turn == 0 else 1), "Previewing defense does not consume the first-use passive")
		battle.act(GameConstants.BattleAction.DEFEND)
		_check.call(battle.unit(0).sp == 21 + turn, "Every defense restores one SP and only the first adds three from Banked")


func _test_course_talents() -> void:
	var battle := _course_fight("noah", {"zenith": 10, "chart": 4})
	var comet: Dictionary = battle.act(GameConstants.BattleAction.SKILL, 2, "skill_comet")
	_check.call(comet.effects[0].damage == 206 and battle.unit(0).sp == 69, "Ice comet at full health with first weakness refund")
	battle._units[0].hp -= 1
	battle._order.assign([0, 1, 2, 3])
	comet = battle.act(GameConstants.BattleAction.SKILL, 2, "skill_comet")
	_check.call(comet.effects[0].damage == 187 and battle.unit(0).sp == 62, "Injury removes zenith and chart never pays twice")
	battle = _course_fight("fina", {"bid": 8, "change": 4})
	battle._units[3].hp = 1
	battle.act(GameConstants.BattleAction.SKILL, -1, "skill_silk")
	_check.call(battle.unit(2).hp == 1884 and battle.unit(3).hp == 0 and battle.unit(0).sp == 47, "Early sweep hits both targets and refunds a kill")
	battle = _course_fight("amu", {"poultice": 16, "dew": 3})
	battle._units[0].hp = 20
	battle._units[1].hp = 2
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_briar")
	_check.call(battle.unit(0).hp == 32 and battle.unit(0).sp == 63, "Briar heals only the caster without using dew")
	battle._order.assign([0, 1, 2, 3])
	battle.act(GameConstants.BattleAction.SKILL, -1, "skill_herb_mist")
	_check.call(battle.unit(1).hp == 88 and battle.unit(0).sp == 58, "Poultice boosts the party heal and dew pays once")
	battle = _course_fight("kasim", {"ballast": 6, "squall": 16})
	battle._units[0].hp = 105
	battle.act(GameConstants.BattleAction.SKILL, 2, "skill_tack")
	_check.call(battle.unit(2).shield == 2 and battle.unit(2).hp == 1838, "Two elemental sword hits gain squall at exactly half health")
	battle._order.assign([0, 1, 2, 3])
	battle.act(GameConstants.BattleAction.DEFEND)
	_check.call(battle.unit(0).hp == 117, "Ballast restores health on defense")


func _test_time_of_day() -> void:
	var original: Dictionary = GameState.to_save_dict()
	var clock: Dictionary = original.duplicate(true)
	for minute: int in [0, 299, 300, 1139, 1140, 1439]:
		clock.world_minutes = minute
		GameState.from_save_dict(clock)
		var night: bool = minute < 300 or minute >= 1140
		_check.call(GameState.evaluate_condition({"time_of_day": "night"}, "") == night, "Night event boundary %d" % minute)
		_check.call(GameState.evaluate_condition({"time_of_day": "day"}, "") != night, "Day event boundary %d" % minute)
		for id: String in DataManager.encounters:
			var setup: Dictionary = GameState.get_battle_setup(id)
			var roaming: bool = DataManager.encounters[id].has("respawn_minutes")
			var factor: float = (1.1 if night else 0.9) if roaming else 1.0
			for foe: Dictionary in setup.foes:
				var base: Dictionary = DataManager.get_enemy(foe.id)
				var expected: Dictionary = base.duplicate(true)
				if roaming:
					expected.max_hp = roundi(base.max_hp * factor)
					expected.atk = roundi(base.atk * factor)
				if roaming and night:
					expected.exp_reward = roundi(base.exp_reward * 1.2)
				_check.call(foe == expected, "Time scaling %d / %s / %s" % [minute, id, foe.id])
			_check.call(setup.foes == GameState.get_battle_setup(id).foes, "No cumulative scaling " + id)
	clock.world_minutes = 1140
	GameState.from_save_dict(clock)
	var hunt: Dictionary = GameState.get_battle_setup("road_grass")
	var experience: int = 0
	for foe: Dictionary in hunt.foes:
		foe.max_hp = 1
		experience += roundi(DataManager.get_enemy(foe.id).exp_reward * 1.2)
	hunt.heroes[0].skills.append("skill_fork_arrow")
	var battle := BattleEngine.new(hunt, 8, true)
	GameState.from_save_dict(original)
	battle.act(GameConstants.BattleAction.SKILL, -1, "skill_fork_arrow")
	_check.call(battle.result().rewards.exp == experience, "Night rewards locked at encounter")


func _play(fight: BattleEngine, move: String, target: int = 2) -> Dictionary:
	fight._order.assign([0, 1, 2, 3])
	var event: Dictionary = fight.act(GameConstants.BattleAction.SKILL, target, move)
	_check.call(not event.is_empty(), "Resolved " + move)
	return event


func _test_companion_effects() -> void:
	var fight := _course_fight("kasim")
	var speed: int = fight._units[1].speed()
	fight._units[0].bp = 1
	var chant: Dictionary = fight.act(GameConstants.BattleAction.SKILL, -1, "skill_captain_shanty", 1)
	_check.call(not chant.is_empty() and fight.unit(1).get("song_until") == 3, "Boost extends song for both allies")
	_check.call(fight._units[1].speed() > speed and fight._attack_bonus(fight._units[1], fight._units[2], []) > 0.0, "Song raises speed and damage")
	fight._units[1].begin_round(4, DataManager.battle_rules)
	_check.call(fight._units[1].speed() == speed, "Song expires")
	fight = _course_fight("amu")
	_play(fight, "skill_lullaby_spore")
	_check.call(fight.enemy_intent(2).is_empty(), "Sleeping foe hides intent")
	fight.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(fight.current_actor() == 2 and not fight.enemy_intent(2).is_empty(), "Direct damage wakes one foe")
	fight.enemy_step()
	_check.call(fight.round_number == 2 and fight._units[3].actions_taken == 0, "Other sleeper misses one action")
	fight = _course_fight("fina")
	fight._units[2].data.drops = [{"id": "slime_gel", "chance": 1.0}]
	fight._units[3].data.drops = []
	fight._units[2].shield = 1
	_play(fight, "skill_pocket_check")
	_check.call(fight.unit(2).get("price_tag") == "slime_gel", "Cannot claim a fresh tag")
	_play(fight, "skill_pocket_check")
	_play(fight, "skill_pocket_check")
	_check.call(fight.result().rewards.drops.is_empty() and fight.unit(2).get("price_tag") == "", "Claim once and wait for victory")
	fight._units[2].hp = 1
	fight._units[3].hp = 0
	_play(fight, "skill_pocket_check")
	_check.call(fight.result().rewards.drops.get("slime_gel") == 2, "Extra loot awarded once")


func _test_signatures() -> void:
	var fight := _course_fight("mia", {"spares": 3})
	_play(fight, "skill_valve")
	var before: Dictionary = fight.result()
	fight._order.assign([0, 1, 2, 3])
	_check.call(fight.act(GameConstants.BattleAction.SKILL, 2, "skill_spikes").is_empty() and fight.result() == before, "No strike or cost against watched target")
	_play(fight, "skill_spikes", 3)


func _test_frost_ward_and_spirit() -> void:
	var setup: Dictionary = GameState.get_battle_setup("frost_sanctum_boss")
	setup.heroes[0].passives = {GameConstants.PASSIVE_FROST_WARD: DataManager.get_item("frost_wind_seal").passive}
	setup.heroes[0].vitals = {"hp": int(setup.heroes[0].stats.max_hp), "sp": 1}
	var fight: BattleEngine = BattleEngine.new(setup, 42, true)
	fight._order.assign([0, 1, 2])
	var def_ev: Dictionary = fight.act(GameConstants.BattleAction.DEFEND)
	_check.call(def_ev.get("resonance", false) and def_ev.get("resonance_name") == "霜风共鸣", "Frost Wind Seal triggers on defend")
	_check.call(fight.unit(0).barrier > 0 and fight.unit(0).sp >= 4, "Frost Wind Seal grants barrier and SP")
	var wins: int = 0
	var party_setup: Dictionary = DataManager.get_battle_setup("frost_sanctum_boss", ["raine", "hilda"])
	var g_state: Dictionary = GameState.to_save_dict()
	var sim_save: Dictionary = g_state.duplicate(true)
	sim_save.party_exp = 1600
	sim_save.flags["flag_prologue_seal_obtained"] = true
	sim_save.inventory = {"cable_bow": 1, "vent_shield": 1, "herb_broth": 4, "sage_tea": 2}
	GameState.from_save_dict(sim_save)
	GameState.equip("cable_bow", "raine")
	GameState.equip("vent_shield", "hilda")
	var tuned: Dictionary = GameState.get_battle_setup("frost_sanctum_boss")
	GameState.from_save_dict(g_state)
	for seed_idx: int in 64:
		var sim: BattleEngine = BattleEngine.new(tuned, 300 + seed_idx)
		var guard_rounds: int = 0
		while sim.outcome == GameConstants.BattleOutcome.ACTIVE and guard_rounds < 80:
			guard_rounds += 1
			var slot: int = sim.current_actor()
			var u: Dictionary = sim.unit(slot)
			if u.enemy:
				sim.enemy_step()
			elif u.hp * 2 <= u.max_hp and sim.result().inventory.get("herb_broth", 0) > 0:
				sim.act(GameConstants.BattleAction.ITEM, slot, "herb_broth")
			elif u.id == "hilda" and sim.unit(0).hp * 2 <= sim.unit(0).max_hp and u.sp >= 7:
				sim.act(GameConstants.BattleAction.SKILL, -1, "skill_skillet_feast", mini(1, u.bp))
			elif u.id == "raine":
				var spend: int = u.bp if sim.unit(2).shield == 0 else mini(2, u.bp)
				sim.act(GameConstants.BattleAction.ATTACK, 2, "", spend)
			else:
				var h_spend: int = u.bp if sim.unit(2).shield == 0 else mini(1, u.bp)
				sim.act(GameConstants.BattleAction.ATTACK, 2, "", h_spend)
		if sim.outcome == GameConstants.BattleOutcome.VICTORY:
			wins += 1
	_check.call(party_setup.foes[0].id == "frost_mirror_spirit" and wins >= 56, "Frost Mirror Spirit 64-seed balance (%d/64 wins)" % wins)
	fight = _course_fight("eve", {"den": 3})
	var mark: Dictionary = _play(fight, "skill_snowtrail")
	var recall: Dictionary = _play(fight, "skill_homing")
	_check.call(mark.effects.filter(_damage).size() == 1 and recall.effects.filter(_damage).size() == 2, "Snowball only pursues after tracking")
	_check.call(fight.unit(0).sp == fight.unit(0).max_sp - 8, "Recall bonus")
	fight = _course_fight("roland", {"courtesy": 8})
	_play(fight, "skill_glove")
	fight._order.assign([2, 1, 3, 0])
	fight.enemy_step()
	_check.call(_play(fight, "skill_salute").effects.filter(_damage).size() == 2, "Challenge earns one double salute")
	_check.call(_play(fight, "skill_salute").effects.filter(_damage).size() == 1, "Salute spent")
	fight = _course_fight("viola", {"grand_guest": 7})
	fight._units[0].hp = 1
	_play(fight, "skill_auction")
	fight.act(GameConstants.BattleAction.ATTACK, 2)
	fight._order.assign([0, 1, 2, 3])
	_check.call(fight.skill_info("skill_sold").power > 1.2, "Ally weapon raises bid")
	_check.call(fight.unit(0).hp > 1, "Duo can fill all bidding slots")
	_play(fight, "skill_sold")
	_check.call(fight.skill_info("skill_sold").power < 1.1, "Auction closes once")
	fight = _course_fight("finn", {"sentry_meal": 7})
	_play(fight, "skill_rollcall")
	_play(fight, "skill_whistle")
	fight._units[0].hp = 40
	fight._order.assign([2, 1, 3, 0])
	fight.enemy_step()
	_check.call(fight.unit(0).hp > 40 and fight.unit(0).signature.is_empty(), "Patrol ends on actual action")
	fight = _course_fight("tov", {"overtone": 3})
	_play(fight, "skill_chime")
	var hp: int = fight.unit(2).hp
	fight.act(GameConstants.BattleAction.DEFEND)
	_check.call(fight.unit(2).hp == hp, "One beat remains")
	_play(fight, "skill_redirect_chime", 3)
	_check.call(fight.unit(2).hp == hp and fight.unit(0).signature.is_empty(), "Redirected echo clears")
	fight = _course_fight("mira")
	_play(fight, "skill_swarm")
	_play(fight, "skill_migrate", 3)
	fight._units[1].hp = 1
	_play(fight, "skill_nectar")
	_check.call(fight.unit(1).hp > 1, "Nectar goes to lowest ally")
	fight = _course_fight("saen")
	fight._units[1].burn_ticks = 2
	fight._units[1].burn = 6
	_play(fight, "skill_inhale", 1)
	_play(fight, "skill_exhale")
	_check.call(fight.unit(1).burn_ticks == 0 and fight.unit(2).burn_ticks == 2, "Burn transfers once")
	fight = _course_fight("moss", {"paper": 7})
	fight._units[0].hp = 1
	_play(fight, "skill_gather")
	_play(fight, "skill_roast")
	_play(fight, "skill_grind")
	_check.call(fight.unit(0).hp > 1 and fight.unit(0).signature == "赤根", "Oldest herb consumed")
	fight = _course_fight("postman_joe")
	fight._inventory = {"herb_broth": 1}
	fight._units[1].hp = 1
	_play(fight, "skill_post", 1)
	_check.call(fight.unit(1).hp > 1 and fight.result().inventory.herb_broth == 0, "One delivery before recipient acts")
	fight = _course_fight("postman_joe")
	fight._inventory = {"herb_broth": 1}
	_play(fight, "skill_express", 0)
	_check.call(fight.result().reserved == "herb_broth" and fight.act(GameConstants.BattleAction.ITEM, 1, "herb_broth").is_empty(), "Cannot spend reserved item")
	fight.act(GameConstants.BattleAction.ESCAPE)
	_check.call(fight.result().reserved == "" and fight.result().inventory.herb_broth == 1, "Unclaimed parcel returns intact")
	fight = _course_fight("miye")
	_check.call(fight.act(GameConstants.BattleAction.SKILL, 2, "skill_rebound").is_empty(), "Ringing needs a hidden bell")
	_play(fight, "skill_pounce")
	_play(fight, "skill_prowl")
	_check.call(_play(fight, "skill_rebound").effects.filter(_damage).size() == 2, "Wall move preserves the bell")


func _damage(hit: Dictionary) -> bool:
	return hit.has("damage")


func _test_tide_flow_and_barbosa() -> void:
	var setup: Dictionary = GameState.get_battle_setup("coral_lighthouse_boss")
	setup.heroes[0].passives = {GameConstants.PASSIVE_TIDE_FLOW: DataManager.get_item("tide_wind_seal").passive}
	setup.heroes[0].vitals = {"hp": int(setup.heroes[0].stats.max_hp), "sp": 2}
	var fight: BattleEngine = BattleEngine.new(setup, 55, true)
	fight._order.assign([0, 1, 2])
	var ev: Dictionary = fight.act(GameConstants.BattleAction.ATTACK, 2, "", 1)
	_check.call(ev.get("resonance", false) and ev.get("resonance_name") == "潮风共鸣", "Tide Wind Seal triggers on boosted strike")
	_check.call(fight.unit(0).sp >= 6 and fight.unit(0).bp >= 1, "Tide Wind Seal restores SP and refunds BP")
	var wins: int = 0
	var g_state: Dictionary = GameState.to_save_dict()
	var sim_save: Dictionary = g_state.duplicate(true)
	sim_save.party_exp = 3400
	sim_save.party_ids = ["raine", "hilda", "noah"]
	sim_save.recruited_ids = ["raine", "hilda", "noah"]
	sim_save.flags["flag_prologue_seal_obtained"] = true
	sim_save.inventory = {"snow_bow": 1, "frost_shield": 1, "herb_broth": 4, "sage_tea": 2}
	GameState.from_save_dict(sim_save)
	GameState.equip("snow_bow", "raine")
	GameState.equip("frost_shield", "hilda")
	var tuned: Dictionary = GameState.get_battle_setup("coral_lighthouse_boss")
	GameState.from_save_dict(g_state)
	for seed_idx: int in 64:
		var sim: BattleEngine = BattleEngine.new(tuned, 400 + seed_idx)
		var guard_rounds: int = 0
		while sim.outcome == GameConstants.BattleOutcome.ACTIVE and guard_rounds < 80:
			guard_rounds += 1
			var slot: int = sim.current_actor()
			var u: Dictionary = sim.unit(slot)
			if u.enemy:
				sim.enemy_step()
			elif u.hp * 2 <= u.max_hp and sim.result().inventory.get("herb_broth", 0) > 0:
				sim.act(GameConstants.BattleAction.ITEM, slot, "herb_broth")
			elif u.id == "noah" and u.sp >= 8:
				sim.act(GameConstants.BattleAction.SKILL, 3, "skill_arc_spark", mini(1, u.bp))
			elif u.id == "raine":
				var spend: int = u.bp if sim.unit(3).shield == 0 else mini(2, u.bp)
				sim.act(GameConstants.BattleAction.ATTACK, 3, "", spend)
			else:
				var h_spend: int = u.bp if sim.unit(3).shield == 0 else mini(1, u.bp)
				sim.act(GameConstants.BattleAction.ATTACK, 3, "", h_spend)
		if sim.outcome == GameConstants.BattleOutcome.VICTORY:
			wins += 1
	_check.call(tuned.foes[0].id == "captain_barbosa" and wins >= 56, "Captain Barbosa 64-seed balance (%d/64 wins)" % wins)


func _test_forest_bloom_and_tree_guard() -> void:
	var setup: Dictionary = GameState.get_battle_setup("forest_root_boss")
	setup.heroes[0].passives = {GameConstants.PASSIVE_FOREST_BLOOM: DataManager.get_item("forest_wind_seal").passive}
	setup.heroes[0].vitals = {"hp": 20, "sp": 2}
	var fight: BattleEngine = BattleEngine.new(setup, 61, true)
	fight._order.assign([0, 1, 2])
	var ev: Dictionary = fight.act(GameConstants.BattleAction.DEFEND)
	_check.call(ev.get("resonance", false) and ev.get("resonance_name") == "森风共鸣", "Forest Wind Seal triggers on defend")
	_check.call(fight.unit(0).hp > 20 and fight.unit(0).sp >= 5, "Forest Wind Seal heals HP and restores SP")
	var wins: int = 0
	var g_state: Dictionary = GameState.to_save_dict()
	var sim_save: Dictionary = g_state.duplicate(true)
	sim_save.party_exp = 6200
	sim_save.party_ids = ["raine", "hilda", "noah", "fina"]
	sim_save.recruited_ids = ["raine", "hilda", "noah", "fina"]
	sim_save.flags["flag_prologue_seal_obtained"] = true
	sim_save.inventory = {"tide_bow": 1, "tide_shield": 1, "herb_broth": 4, "sage_tea": 2}
	GameState.from_save_dict(sim_save)
	GameState.equip("tide_bow", "raine")
	GameState.equip("tide_shield", "hilda")
	var tuned: Dictionary = GameState.get_battle_setup("forest_root_boss")
	GameState.from_save_dict(g_state)
	for seed_idx: int in 64:
		var sim: BattleEngine = BattleEngine.new(tuned, 500 + seed_idx)
		var guard_rounds: int = 0
		while sim.outcome == GameConstants.BattleOutcome.ACTIVE and guard_rounds < 80:
			guard_rounds += 1
			var slot: int = sim.current_actor()
			var u: Dictionary = sim.unit(slot)
			if u.enemy:
				sim.enemy_step()
			elif u.hp * 2 <= u.max_hp and sim.result().inventory.get("herb_broth", 0) > 0:
				sim.act(GameConstants.BattleAction.ITEM, slot, "herb_broth")
			elif u.id == "raine" and u.sp >= 6:
				sim.act(GameConstants.BattleAction.SKILL, 4, "skill_gale_shot", mini(1, u.bp))
			elif u.id == "hilda" and u.sp >= 7:
				sim.act(GameConstants.BattleAction.SKILL, 4, "skill_iron_bash", mini(1, u.bp))
			elif u.id == "fina" and u.sp >= 6:
				sim.act(GameConstants.BattleAction.SKILL, 4, "skill_double_nick", mini(1, u.bp))
			else:
				var spend: int = u.bp if sim.unit(4).shield == 0 else mini(1, u.bp)
				sim.act(GameConstants.BattleAction.ATTACK, 4, "", spend)
		if sim.outcome == GameConstants.BattleOutcome.VICTORY:
			wins += 1
	_check.call(tuned.foes[0].id == "ancient_tree_guard" and wins >= 56, "Ancient Tree Guard 64-seed balance (%d/64 wins)" % wins)


func _test_sand_gale_and_construct() -> void:
	var setup: Dictionary = GameState.get_battle_setup("sand_riverbed_boss")
	setup.heroes[0].passives = {GameConstants.PASSIVE_SAND_GALE: DataManager.get_item("sand_wind_seal").passive}
	setup.heroes[0].vitals = {"hp": int(setup.heroes[0].stats.max_hp), "sp": 10}
	var fight: BattleEngine = BattleEngine.new(setup, 71, true)
	_check.call(fight.unit(0).bp == int(DataManager.battle_rules.bp_initial) + 1, "Sand Wind Seal grants +1 opening BP")
	fight._units[2].shield = 1
	fight._order.assign([0, 1, 2])
	var ev: Dictionary = fight.act(GameConstants.BattleAction.SKILL, 2, "skill_gale_shot")
	_check.call(ev.get("resonance", false) and ev.get("resonance_name") == "沙风共鸣", "Sand Wind Seal triggers on break")
	_check.call(fight.unit(0).barrier > 0 and fight.unit(0).sp >= 8, "Sand Wind Seal restores SP and grants barrier on break")
	var wins: int = 0
	var g_state: Dictionary = GameState.to_save_dict()
	var sim_save: Dictionary = g_state.duplicate(true)
	sim_save.party_exp = 10400
	sim_save.party_ids = ["raine", "hilda", "noah", "amu"]
	sim_save.recruited_ids = ["raine", "hilda", "noah", "fina", "amu"]
	sim_save.flags["flag_prologue_seal_obtained"] = true
	sim_save.inventory = {"forest_bow": 1, "forest_shield": 1, "herb_broth": 4, "sage_tea": 2}
	GameState.from_save_dict(sim_save)
	GameState.equip("forest_bow", "raine")
	GameState.equip("forest_shield", "hilda")
	var tuned: Dictionary = GameState.get_battle_setup("sand_riverbed_boss")
	GameState.from_save_dict(g_state)
	for seed_idx: int in 64:
		var sim: BattleEngine = BattleEngine.new(tuned, 600 + seed_idx)
		var guard_rounds: int = 0
		while sim.outcome == GameConstants.BattleOutcome.ACTIVE and guard_rounds < 80:
			guard_rounds += 1
			var slot: int = sim.current_actor()
			var u: Dictionary = sim.unit(slot)
			if u.enemy:
				sim.enemy_step()
			elif u.id == "amu" and (sim.unit(0).hp * 2 <= sim.unit(0).max_hp or sim.unit(1).hp * 2 <= sim.unit(1).max_hp) and u.sp >= 8:
				sim.act(GameConstants.BattleAction.SKILL, -1, "skill_herb_mist", mini(1, u.bp))
			elif u.hp * 2 <= u.max_hp and sim.result().inventory.get("herb_broth", 0) > 0:
				sim.act(GameConstants.BattleAction.ITEM, slot, "herb_broth")
			elif u.id == "raine" and u.sp >= 6:
				sim.act(GameConstants.BattleAction.SKILL, 4, "skill_gale_shot", mini(1, u.bp))
			elif u.id == "noah" and u.sp >= 10:
				sim.act(GameConstants.BattleAction.SKILL, -1, "skill_star_frost", mini(1, u.bp))
			else:
				var spend: int = u.bp if sim.unit(4).shield == 0 else mini(1, u.bp)
				sim.act(GameConstants.BattleAction.ATTACK, 4, "", spend)
		if sim.outcome == GameConstants.BattleOutcome.VICTORY:
			wins += 1
	_check.call(tuned.foes[0].id == "sand_construct" and wins >= 56, "Sand Construct 64-seed balance (%d/64 wins)" % wins)


func _test_star_island_final_bosses() -> void:
	var g_state: Dictionary = GameState.to_save_dict()
	var sim_save: Dictionary = g_state.duplicate(true)
	sim_save.party_exp = 18500
	sim_save.party_ids = ["raine", "hilda", "noah", "amu"]
	sim_save.recruited_ids = ["raine", "hilda", "noah", "fina", "amu", "kasim"]
	sim_save.flags["flag_prologue_seal_obtained"] = true
	sim_save.inventory = {"sun_bow": 1, "sun_shield": 1, "sand_wind_seal": 1, "herb_broth": 4, "sage_tea": 2}
	GameState.from_save_dict(sim_save)
	GameState.equip("sun_bow", "raine")
	GameState.equip("sun_shield", "hilda")
	GameState.equip("sand_wind_seal", "raine")
	var august_setup: Dictionary = GameState.get_battle_setup("star_august_boss")
	var final_setup: Dictionary = GameState.get_battle_setup("star_final_boss")
	GameState.from_save_dict(g_state)
	var august_wins: int = 0
	for seed_idx: int in 64:
		var sim: BattleEngine = BattleEngine.new(august_setup, 700 + seed_idx)
		var guard_rounds: int = 0
		while sim.outcome == GameConstants.BattleOutcome.ACTIVE and guard_rounds < 80:
			guard_rounds += 1
			var slot: int = sim.current_actor()
			var u: Dictionary = sim.unit(slot)
			if u.enemy:
				sim.enemy_step()
			elif u.id == "amu" and (sim.unit(0).hp * 2 <= sim.unit(0).max_hp or sim.unit(1).hp * 2 <= sim.unit(1).max_hp) and u.sp >= 8:
				sim.act(GameConstants.BattleAction.SKILL, -1, "skill_herb_mist", mini(1, u.bp))
			elif u.hp * 2 <= u.max_hp and sim.result().inventory.get("herb_broth", 0) > 0:
				sim.act(GameConstants.BattleAction.ITEM, slot, "herb_broth")
			elif u.id == "hilda" and u.sp >= 7:
				sim.act(GameConstants.BattleAction.SKILL, 4, "skill_iron_bash", mini(1, u.bp))
			elif u.id == "raine" and u.sp >= 6:
				sim.act(GameConstants.BattleAction.SKILL, 4, "skill_gale_shot", mini(1, u.bp))
			else:
				var spend: int = u.bp if sim.unit(4).shield == 0 else mini(1, u.bp)
				sim.act(GameConstants.BattleAction.ATTACK, 4, "", spend)
		if sim.outcome == GameConstants.BattleOutcome.VICTORY:
			august_wins += 1
	_check.call(august_setup.foes[0].id == "august_guard" and august_wins >= 56, "High Priest August 64-seed balance (%d/64 wins)" % august_wins)
	var final_wins: int = 0
	for seed_idx: int in 64:
		var sim: BattleEngine = BattleEngine.new(final_setup, 800 + seed_idx)
		var guard_rounds: int = 0
		while sim.outcome == GameConstants.BattleOutcome.ACTIVE and guard_rounds < 80:
			guard_rounds += 1
			var slot: int = sim.current_actor()
			var u: Dictionary = sim.unit(slot)
			if u.enemy:
				sim.enemy_step()
			elif u.id == "amu" and (sim.unit(0).hp * 2 <= sim.unit(0).max_hp or sim.unit(1).hp * 2 <= sim.unit(1).max_hp) and u.sp >= 8:
				sim.act(GameConstants.BattleAction.SKILL, -1, "skill_herb_mist", mini(1, u.bp))
			elif u.hp * 2 <= u.max_hp and sim.result().inventory.get("herb_broth", 0) > 0:
				sim.act(GameConstants.BattleAction.ITEM, slot, "herb_broth")
			elif u.id == "noah" and u.sp >= 8:
				sim.act(GameConstants.BattleAction.SKILL, 4, "skill_arc_spark", mini(1, u.bp))
			elif u.id == "raine" and u.sp >= 6:
				sim.act(GameConstants.BattleAction.SKILL, 4, "skill_gale_shot", mini(1, u.bp))
			else:
				var spend: int = u.bp if sim.unit(4).shield == 0 else mini(1, u.bp)
				sim.act(GameConstants.BattleAction.ATTACK, 4, "", spend)
		if sim.outcome == GameConstants.BattleOutcome.VICTORY:
			final_wins += 1
	_check.call(final_setup.foes[0].id == "final_astrolabe" and final_wins >= 56, "Final Astrolabe 64-seed balance (%d/64 wins)" % final_wins)


func _test_boss_mechanics_and_companion_ex() -> void:
	var p2_setup: Dictionary = DataManager.get_battle_setup("frost_sanctum_boss", ["raine", "hilda"])
	p2_setup.heroes[0].stats.atk = 220
	p2_setup.heroes[0].stats.spd = 90
	p2_setup.foes[0].max_hp = 540
	var p2_fight: BattleEngine = BattleEngine.new(p2_setup, 11, true)
	_check.call(p2_fight.unit(2).boss_phase == 1 and p2_fight.unit(2).max_shield == 6, "Frost Mirror Spirit opens in phase 1 with 6 shields")
	var p2_ev: Dictionary = p2_fight.act(GameConstants.BattleAction.ATTACK, 2)
	_check.call(p2_ev.has("phase_line") and p2_fight.unit(2).boss_phase == 2 and p2_fight.unit(2).max_shield == 7 and p2_fight.unit(2).barrier == 65, "Crossing 50% HP triggers phase 2, bonus shield and barrier")
	var ch_setup: Dictionary = DataManager.get_battle_setup("frost_sanctum_boss", ["raine", "hilda"])
	ch_setup.foes[0].max_hp = 9999
	ch_setup.foes[0].spd = 99
	ch_setup.heroes[0].stats.max_hp = 999
	ch_setup.heroes[1].stats.max_hp = 999
	ch_setup.heroes[0].vitals = {"hp": 999, "sp": 50}
	ch_setup.heroes[1].vitals = {"hp": 999, "sp": 50}
	var ch_fight: BattleEngine = BattleEngine.new(ch_setup, 12, true)
	var normal_winter_dmg: int = 0
	var charge_ev: Dictionary = {}
	for _step: int in 12:
		if ch_fight.current_actor() == 2:
			var step_ev: Dictionary = ch_fight.enemy_step()
			if step_ev.get("skill") == "winter_bell" and not step_ev.get("charging_prep", false):
				normal_winter_dmg = int(step_ev.effects[0].damage)
			if step_ev.get("charging_prep", false):
				charge_ev = step_ev
				break
		else:
			ch_fight.act(GameConstants.BattleAction.DEFEND)
	_check.call(charge_ev.get("charging_prep", false) and not String(charge_ev.get("charge_line", "")).is_empty() and ch_fight.unit(2).charging, "Boss telegraphs charge on interval turn")
	var release_fight: BattleEngine = BattleEngine.new(ch_setup, 12, true)
	var charged_dmg: int = 0
	for _step: int in 18:
		if release_fight.current_actor() == 2:
			var was_charging: bool = release_fight.unit(2).charging
			var step_ev: Dictionary = release_fight.enemy_step()
			if was_charging and not step_ev.get("charging_prep", false):
				charged_dmg = int(step_ev.effects[0].damage)
				break
		else:
			release_fight.act(GameConstants.BattleAction.DEFEND)
	_check.call(charged_dmg > normal_winter_dmg and not release_fight.unit(2).charging, "Unbroken charged boss skill deals amplified damage and clears charge")
	ch_fight._units[2].shield = 1
	ch_fight._units[0].bp = 0
	ch_fight._order.assign([0, 1, 2])
	var cancel_ev: Dictionary = ch_fight.act(GameConstants.BattleAction.ATTACK, 2)
	var interrupted: bool = cancel_ev.effects.any(func(e: Dictionary) -> bool: return e.get("status") == "蓄力打断！")
	_check.call(interrupted and not ch_fight.unit(2).charging and ch_fight.unit(0).bp == 1, "Breaking a charging boss cancels charge and awards +1 BP")
	var astro_setup: Dictionary = DataManager.get_battle_setup("star_final_boss", ["raine", "hilda", "noah", "amu"])
	astro_setup.heroes[0].stats.atk = 520
	astro_setup.heroes[0].stats.spd = 95
	var astro: BattleEngine = BattleEngine.new(astro_setup, 13, true)
	_check.call(astro.unit(4).stance_name == "春·生风" and astro.unit(4).weaknesses == ["bow", "lightning", "wind"], "Final Astrolabe opens in Spring stance")
	var shift_ev: Dictionary = astro.act(GameConstants.BattleAction.ATTACK, 4)
	_check.call(shift_ev.has("phase_line") and astro.unit(4).boss_phase == 2 and astro.unit(4).stance_name == "夏·烈阳" and astro.unit(4).weaknesses == ["ice", "bow", "sword"], "Phase 2 rotates Astrolabe into Summer stance")
	astro._known["final_astrolabe"] = ["bow", "ice", "sword"]
	astro._units[4].shield = 0
	astro._units[4].broken_until = astro.round_number
	astro._order.assign([3])
	var rec_ev: Dictionary = astro.act(GameConstants.BattleAction.DEFEND)
	_check.call(astro.unit(4).stance_name == "秋·霜露" and astro.unit(4).weaknesses == ["fire", "wind", "dagger"] and rec_ev.effects.any(func(e: Dictionary) -> bool: return e.get("status") == "律动·秋·霜露"), "Break recovery rotates Astrolabe into Autumn stance")
	astro._units[4].shield = 0
	astro._units[4].broken_until = astro.round_number
	astro._order.assign([3])
	astro.act(GameConstants.BattleAction.DEFEND)
	_check.call(astro.unit(4).stance_name == "冬·封冰" and astro.unit(4).weaknesses == ["fire", "lightning", "shield"], "Next break recovery rotates Astrolabe into Winter stance")
	astro._units[4].hp = 1
	astro._units[4].barrier = 0
	astro._order.assign([0])
	astro.act(GameConstants.BattleAction.ATTACK, 4)
	_check.call(astro.outcome == GameConstants.BattleOutcome.VICTORY and astro.result().known_weaknesses.final_astrolabe == ["bow"], "Victory cleans transient stance weaknesses from bestiary export")
	var flags_all: Dictionary = {"flag_prologue_seal_obtained": true, "flag_ch2_completed": true, "flag_ch3_completed": true, "flag_ch4_completed": true, "flag_ch5_completed": true}
	for check_pair: Array in [["noah", "ex_polar_stars"], ["fina", "ex_halfmoon_gavel"], ["amu", "ex_canopy_bloom"], ["kasim", "ex_sandship_gale"]]:
		var hero_cfg: Dictionary = DataManager.get_character(String(check_pair[0]))
		var unlocked: Dictionary = HeroGrowth.progress(hero_cfg, DataManager.battle_rules.growth, 6000, flags_all)
		var plan: Dictionary = HeroGrowth.plan(hero_cfg, DataManager.skills, DataManager.battle_rules.growth, unlocked, {})
		_check.call(plan.ex == String(check_pair[1]) and String(check_pair[1]) in plan.available, String(check_pair[0]) + " unlocks EX " + String(check_pair[1]))
	var ex_setup: Dictionary = DataManager.get_battle_setup("windbell_slimes", ["noah", "fina", "amu", "kasim"])
	ex_setup.rules.bp_initial = 3
	for h: Dictionary in ex_setup.heroes:
		var cid: String = String(h.id)
		var ex_id: String = String(DataManager.get_character(cid).ex_skills[0])
		h.skills.append(ex_id)
		ex_setup.skills[ex_id] = DataManager.get_skill(ex_id)
		h.stats.max_hp = 200
		h.stats.max_sp = 60
		h.stats.atk = 60
		h.vitals = {"hp": 90, "sp": 40}
	ex_setup.heroes[0].stats.spd = 90
	ex_setup.heroes[1].stats.spd = 85
	ex_setup.heroes[2].stats.spd = 80
	ex_setup.heroes[3].stats.spd = 75
	ex_setup.foes[0].max_hp = 2000
	ex_setup.foes[0].max_shield = 4
	ex_setup.foes[0].def = 40
	ex_setup.foes[0].weaknesses = ["ice"]
	ex_setup.foes[1].max_hp = 2000
	ex_setup.foes[1].max_shield = 4
	ex_setup.foes[1].def = 40
	ex_setup.foes[1].weaknesses = ["lightning"]
	ex_setup.known_weaknesses = {ex_setup.foes[0].id: ["ice", "lightning"]}
	var ex_fight: BattleEngine = BattleEngine.new(ex_setup, 14, true)
	_check.call(ex_fight.shield_preview(4, "ex_polar_stars", 3).points == 1 and ex_fight.shield_preview(5, "ex_polar_stars", 3).points == 1, "Polar Stars preview scores ice and lightning independently")
	var noah_ev: Dictionary = ex_fight.act(GameConstants.BattleAction.SKILL, -1, "ex_polar_stars", 3)
	var foe0_hits: Array = noah_ev.effects.filter(func(e: Dictionary) -> bool: return e.get("target") == 4 and e.has("damage"))
	var foe1_hits: Array = noah_ev.effects.filter(func(e: Dictionary) -> bool: return e.get("target") == 5 and e.has("damage"))
	_check.call(foe0_hits.size() == 2 and foe0_hits[0].weak and not foe0_hits[1].weak, "Polar Stars hits ice on strike 1 only")
	_check.call(foe1_hits.size() == 2 and not foe1_hits[0].weak and foe1_hits[1].weak, "Polar Stars hits lightning on strike 2 only")
	var no_tag_fight: BattleEngine = BattleEngine.new(ex_setup, 14, true)
	no_tag_fight._order.assign([1, 2, 3, 4, 5])
	var gavel_plain: Dictionary = no_tag_fight.act(GameConstants.BattleAction.SKILL, 4, "ex_halfmoon_gavel", 3)
	ex_fight._units[4].price_tag = "iron_sand"
	var gavel_tagged: Dictionary = ex_fight.act(GameConstants.BattleAction.SKILL, 4, "ex_halfmoon_gavel", 3)
	var plain_hits: Array = gavel_plain.effects.filter(func(e: Dictionary) -> bool: return e.has("damage"))
	var tagged_hits: Array = gavel_tagged.effects.filter(func(e: Dictionary) -> bool: return e.has("damage"))
	_check.call(tagged_hits.size() == 3 and plain_hits.size() == 3 and int(tagged_hits[0].damage) > int(plain_hits[0].damage) and ex_fight._units[4].claimed == "iron_sand", "Halfmoon Gavel claims price tag for +25% bonus and ignores 25% DEF")
	ex_fight._units[0].burn_ticks = 2
	ex_fight._units[0].sp = 10
	ex_fight._units[1].sp = 10
	var amu_ev: Dictionary = ex_fight.act(GameConstants.BattleAction.SKILL, -1, "ex_canopy_bloom", 3)
	_check.call(amu_ev.effects.size() > 0 and ex_fight.unit(0).hp > 90 and ex_fight.unit(0).burn_ticks == 0 and ex_fight.unit(0).barrier == 40 and ex_fight.unit(0).sp == 14, "Canopy Bloom heals, cleanses burn, grants 20% barrier and +4 SP")
	ex_fight._units[0].bp = 0
	var kasim_ev: Dictionary = ex_fight.act(GameConstants.BattleAction.SKILL, -1, "ex_sandship_gale", 3)
	_check.call(kasim_ev.effects.any(func(e: Dictionary) -> bool: return e.get("status") == "战歌") and ex_fight._units[0].song_until >= 3 and ex_fight.unit(0).bp == 1, "Sandship Gale deals wind sword AoE, grants War Song and transfers +1 BP")
