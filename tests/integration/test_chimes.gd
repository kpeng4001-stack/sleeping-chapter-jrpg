extends RefCounted

const ROOM: String = "room_bell_meadow"
const FIGHTS: Array[String] = ["meadow_flock", "meadow_orchard", "meadow_mail", "meadow_nest"]

var _check: Callable


func run(parent: Node, check: Callable) -> void:
	_check = check
	GameState.reset_new_game()
	GameState.set_current_room(ROOM)
	var map: WorldMap = preload("res://scenes/world/world_map.tscn").instantiate()
	parent.add_child(map)
	await parent.get_tree().physics_frame
	var progress: int = GameState.get_region_progress("greenfield")
	for id: String in ["lina", "mira", "finn", "tov"]:
		var npc: String = "npc_" + id
		_check.call(map.entities_layer.has_node("Npc_" + npc), "Meadow NPC " + id)
		var spec: Dictionary = DataManager.get_npc(npc)
		var frames: SpriteFrames = DataManager.load_sprite_frames(spec.sprite_frames)
		for dir: String in ["down", "up", "left", "right"]:
			_check.call(frames.has_animation("idle_" + dir), "Meadow idle " + id + dir)
		_check.call(DataManager.get_portrait_texture(id).resource_path == spec.portrait, "Portrait " + id)
		_check.call(GameState.resolve_default_interaction(npc).stage_index == 0, "First meeting " + id)
		var result: Dictionary = GameState.resolve_path_action(npc, "inspect")
		_check.call(result.success, "Inspect " + id)
		GameState.apply_actions_batch(result.actions)
		_check.call("codex_" + id in GameState.unlocked_codex, "Inspect reveals " + id)
	_check.call(GameState.get_region_progress("greenfield") == progress, "Side story preserves exploration budget")
	for fight: String in FIGHTS:
		_check.call(map.entities_layer.has_node("Enemy_" + fight), "Field marker " + fight)
		for seed_id: int in range(16):
			var battle: BattleEngine = BattleEngine.new(GameState.get_battle_setup(fight), seed_id)
			_win(battle, fight)
	map.queue_free()
	await parent.get_tree().process_frame
	_play_branch(0)
	_play_branch(1)
	GameState.reset_new_game()
	print("Chimes: four encounters x 16 seeds, both endings and reload passed")


func _win(battle: BattleEngine, fight: String) -> void:
	for turn: int in range(48):
		if battle.outcome != GameConstants.BattleOutcome.ACTIVE:
			break
		var actor: Dictionary = battle.unit(battle.current_actor())
		if actor.enemy:
			battle.enemy_step()
			continue
		var target: int = 2 if battle.unit(2).hp > 0 else 3
		if actor.id == "raine" and actor.sp >= 6 and battle.unit(target).shield >= 2:
			battle.act(GameConstants.BattleAction.SKILL, target, "skill_gale_shot")
		else:
			battle.act(GameConstants.BattleAction.ATTACK, target, "", actor.bp)
	_check.call(battle.outcome == GameConstants.BattleOutcome.VICTORY, "Defeat " + fight)


func _play_branch(branch: int) -> void:
	GameState.reset_new_game()
	GameState.set_current_room(ROOM)
	var order: Array = FIGHTS.duplicate()
	if branch == 1:
		order.reverse()
	for fight: String in order:
		var battle: BattleEngine = GameState.begin_battle(fight, branch)
		_check.call(battle != null, "Encounter starts " + fight)
		if battle == null:
			return
		_win(battle, fight)
		_check.call(GameState.finish_battle(battle), "Settle " + fight)
		_check.call(GameState.begin_battle(fight, 0) == null, "No duplicate " + fight)
		for foe: String in DataManager.get_encounter(fight).enemies:
			_check.call(DataManager.get_enemy(foe).codex_id in GameState.unlocked_codex, "Register " + foe)
	for npc: String in ["npc_finn", "npc_mira", "npc_lina"]:
		_check.call(not GameState.resolve_default_interaction("npc_tov").entry.has("choices"), "Wait for testimony")
		var entry: Dictionary = GameState.resolve_default_interaction(npc).entry
		GameState.apply_actions_batch(entry.get("actions", []))
		_check.call(not GameState.resolve_default_interaction(npc).entry.has("actions"), "Single reward " + npc)
	var ending: Dictionary = GameState.resolve_default_interaction("npc_tov").entry
	_check.call(ending.get("choices", []).size() == 2, "Two ways to hang the bell")
	if not ending.has("choices"):
		return
	var before: int = GameState.gold
	GameState.apply_actions_batch(ending.actions + ending.choices[branch].actions)
	GameState.from_save_dict(JSON.parse_string(JSON.stringify(GameState.to_save_dict())))
	var growth: Dictionary = GameState.progression("raine")
	_check.call(growth.exp == 234 and growth.stats.level == 4 and not growth.unlocked, "Both endings grant 100 EXP, study waits for seal")
	_check.call(GameState.gold == before + 35 and GameState.has_flag("flag_meadow_home"), "Keep ending")
	_check.call(GameState.has_flag("flag_meadow_high") == (branch == 0) and GameState.has_flag("flag_meadow_low") == (branch == 1), "Exclusive bell location")
	_check.call(not GameState.resolve_default_interaction("npc_tov").entry.has("actions"), "No duplicate ending reward")
	_check.call(GameState.resolve_default_interaction("road_signpost_01").stage_index == 0, "Road sign responds")
	_check.call("skit_hoof_print" in GameState.unlocked_skits and "skit_seventh_note" in GameState.unlocked_skits, "Camp stories")
	_check.call(not GameState.has_flag("flag_boss_windmill_defeated"), "Keep main story independent")
