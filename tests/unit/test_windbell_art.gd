extends RefCounted


func run(check: Callable) -> void:
	for id: String in ["raine", "hilda"]:
		var frames: SpriteFrames = DataManager.load_sprite_frames(DataManager.get_character(id).sprite_frames)
		for direction: String in ["up", "down", "left", "right"]:
			check.call(frames.has_animation("idle_" + direction), id + " idle " + direction)
			for gait: String in ["walk_", "run_"]:
				check.call(frames.get_frame_count(gait + direction) == 8, id + gait + direction)
		for mood: String in GameConstants.VALID_MOODS:
			var face: Texture2D = DataManager.load_texture(GameConstants.EXPRESSION_PATH % [id, mood])
			check.call(face.get_size() == Vector2(360, 360), id + " face " + mood)
		var hero: AnimatedSprite2D = AnimatedSprite2D.new()
		BattlePoses.configure(hero, id)
		for pose: String in ["idle_left", "attack", "skill", "guard", "support", "hurt", "victory"]:
			check.call(hero.sprite_frames.has_animation(pose), id + " " + pose)
		BattlePoses.hurt(hero, true)
		check.call(hero.animation == &"guard", "Defending hero holds guard")
		BattlePoses.rest(hero, {"defending": false}, GameConstants.BattleOutcome.VICTORY)
		check.call(hero.animation == &"victory", "Victory pose")
		hero.free()
	for id: String in ["wheat_slime", "windmill_golem"]:
		var foe: Sprite2D = Sprite2D.new()
		BattlePoses.rest(foe, {"id": id, "shield": 0}, GameConstants.BattleOutcome.ACTIVE)
		check.call(foe.hframes == 3 and foe.frame == 2, id + " broken pose")
		var size: Vector2 = foe.get_rect().size
		BattlePoses.rest(foe, {"id": id, "shield": 1}, GameConstants.BattleOutcome.ACTIVE)
		check.call(foe.hframes == 1 and foe.get_rect().size == size, id + " recovers without size change")
		foe.free()
