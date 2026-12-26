class_name BattlePoses
extends RefCounted


static func configure(hero: AnimatedSprite2D, id: String) -> void:
	var path: String = GameConstants.BATTLE_POSES_PATH % id
	if ResourceLoader.exists(path):
		hero.sprite_frames = DataManager.load_sprite_frames(path)
	else:
		hero.sprite_frames = DataManager.load_sprite_frames(DataManager.get_character(id).sprite_frames)
		hero.scale = Vector2(3, 3)


static func rest(sprite: Node2D, unit: Dictionary, outcome: GameConstants.BattleOutcome) -> void:
	if sprite is Sprite2D:
		var foe: Sprite2D = sprite as Sprite2D
		if unit.shield == 0 and _foe_pose(foe, unit.id, 2):
			return
		foe.hframes = 1
		foe.texture = DataManager.load_texture(DataManager.get_enemy(unit.id).sprite_path)
	elif sprite is AnimatedSprite2D:
		var hero: AnimatedSprite2D = sprite as AnimatedSprite2D
		var pose: StringName = &"guard" if unit.defending else &"idle_left"
		if outcome == GameConstants.BattleOutcome.VICTORY:
			pose = &"victory"
		_play(hero, pose)


static func act(sprite: Node2D, unit: Dictionary, event: Dictionary) -> void:
	if sprite is Sprite2D:
		var foe: Sprite2D = sprite as Sprite2D
		_foe_pose(foe, unit.id, 0)
		return
	var hero: AnimatedSprite2D = sprite as AnimatedSprite2D
	match event.action:
		GameConstants.BattleAction.ATTACK:
			_play(hero, &"attack")
		GameConstants.BattleAction.DEFEND:
			_play(hero, &"guard")
		GameConstants.BattleAction.ITEM:
			_play(hero, &"support")
		GameConstants.BattleAction.SKILL:
			var clip: StringName = event.get("id", "")
			if not clip.is_empty() and hero.sprite_frames.has_animation(clip):
				_play(hero, clip)
				return
			for effect: Dictionary in event.effects:
				if effect.has("damage"):
					_play(hero, &"skill")
					return
			_play(hero, &"support")


static func strike(hero: AnimatedSprite2D, style: String, age: float, again: bool, phase: float, drawn: bool) -> void:
	var count: int = hero.sprite_frames.get_frame_count(hero.animation)
	if count < 4:
		return
	var frame: int = 0
	if style == "bow":
		if age >= -0.104:
			frame = 1 if drawn else 2
		if not again and age > 0.085 and count > 4:
			frame = 3
	elif style in ["leaf", "staff"]:
		if age >= -0.105:
			frame = 1
		if age >= -0.052:
			frame = 2
		if count > 4 and age >= 0.03:
			frame = 3
	elif age >= -0.038:
		frame = 1
		if again and phase > 0.32 and phase < 0.8:
			frame = 0
		elif age >= 0 and style != "shield":
			frame = 2
		if not again and count > 4 and age >= 0.035:
			frame = 3
		elif not again and style == "shield" and count == 4 and age >= 0.12:
			frame = 0
	if not again and age >= (0.24 if style == "shield" else 0.18):
		frame = count - 1
	hero.set_frame_and_progress(frame, 0.0)


static func hurt(hero: AnimatedSprite2D, defending: bool) -> void:
	_play(hero, &"guard" if defending else &"hurt")


static func _play(hero: AnimatedSprite2D, pose: StringName) -> void:
	hero.play(pose if hero.sprite_frames.has_animation(pose) else &"idle_left")


static func _foe_pose(foe: Sprite2D, id: String, frame: int) -> bool:
	var path: String = GameConstants.FOE_POSES_PATH % id
	if not ResourceLoader.exists(path):
		return false
	foe.texture = DataManager.load_texture(path)
	foe.hframes = 3
	foe.frame = frame
	return true
