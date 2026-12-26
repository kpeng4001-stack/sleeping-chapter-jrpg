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
		if _foe_pose(foe, unit.id, 0):
			var attack: Tween = foe.create_tween()
			attack.tween_interval(0.12)
			attack.tween_callback(_release.bind(foe))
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


static func _release(foe: Sprite2D) -> void:
	if foe.hframes == 3 and foe.frame == 0:
		foe.frame = 1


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
