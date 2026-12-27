extends RefCounted


func _check_bust(check: Callable, texture: Texture2D, label: String) -> void:
	var image: Image = texture.get_image()
	var bounds: Rect2i = image.get_used_rect()
	check.call(image.get_size() == Vector2i(360, 360), label + " square")
	check.call(bounds.size.y >= 300 and Rect2i(2, 2, 356, 356).encloses(bounds), label + " full silhouette with transparent margins")


func _check_cells(check: Callable, frames: SpriteFrames, tracks: Array[String], size: int, expected: int) -> void:
	var cells: Dictionary = {}
	for track: String in tracks:
		for index: int in range(frames.get_frame_count(track)):
			var cell: Image = frames.get_frame_texture(track, index).get_image()
			var bounds: Rect2i = cell.get_used_rect()
			var label: String = "%s %s[%d]" % [frames.resource_path, track, index]
			check.call(cell.get_size() == Vector2i(size, size), label + " cell size")
			check.call(bounds.size.y > size / 2 and Rect2i(1, 1, size - 2, size - 2).encloses(bounds), label + " silhouette and padding")
			cells[hash(cell.get_data())] = true
	check.call(cells.size() == expected, frames.resource_path + " distinct poses for " + tracks[0])


func _check_new_art(check: Callable) -> void:
	for actor: String in ["mia", "eve", "miye", "xiaobai", "xuetuan"]:
		var walking: SpriteFrames = DataManager.load_sprite_frames("res://assets/sprites/windbell/field/%s.tres" % actor)
		var battle: SpriteFrames = DataManager.load_sprite_frames(GameConstants.BATTLE_POSES_PATH % actor)
		var animal: bool = actor in ["xiaobai", "xuetuan"]
		for direction: String in ["down", "left", "up", "right"]:
			var gait: String = "walk_" + direction
			check.call(walking.get_frame_count(gait) == 8 and walking.get_frame_count("run_" + direction) == 8, actor + " walk/run")
			if not animal:
				_check_cells(check, walking, [gait], 64, 6)
			else:
				var steps: Dictionary = {}
				for index: int in range(8):
					var frame: Image = walking.get_frame_texture(gait, index).get_image()
					check.call(frame.get_used_rect().size.y >= 16 and frame.get_size() == Vector2i(64, 64), actor + " animal scale")
					steps[hash(frame.get_data())] = true
				check.call(steps.size() == 6, actor + " six distinct steps " + direction)
		var tracks: Array[String] = []
		tracks.assign(battle.get_animation_names())
		check.call(battle.has_animation("attack") and battle.has_animation("victory"), actor + " battle tracks")
		_check_cells(check, battle, tracks, 96 if animal else 192, 8)
	var signals: SpriteFrames = DataManager.load_sprite_frames(GameConstants.BATTLE_POSES_PATH % "party_signals")
	for clip: String in ["mark_draw", "mark_hold", "mark_relay", "mark_cancel", "fire_empty", "fire_one", "fire_full", "fire_used", "cover_set", "cover_hold", "cover_hit", "cover_cancel"]:
		check.call(signals.has_animation(clip), "Status cue " + clip)
	var signals_seen: Dictionary = {}
	for track: String in signals.get_animation_names():
		for index: int in range(signals.get_frame_count(track)):
			var cell: Image = signals.get_frame_texture(track, index).get_image()
			check.call(cell.get_size() == Vector2i(48, 48) and cell.get_used_rect().has_area(), "Visible cue " + track)
			signals_seen[hash(cell.get_data())] = true
	check.call(signals_seen.size() == 12, "Independent status symbols")


func _check_bindery(check: Callable) -> void:
	var theme: Theme = preload("res://assets/themes/jrpg_theme.tres")
	var markers: Dictionary = {}
	for key: String in ["bow", "shield", "axe", "wind", "fire", "unknown", "guard", "broken", "bp", "boost"]:
		var mark: AtlasTexture = theme.get_icon(key, &"Combat") as AtlasTexture
		check.call(mark != null and mark.get_size() == Vector2(48, 48), "Battle emblem " + key)
		if mark != null:
			var art: Image = mark.get_image()
			check.call(art.get_used_rect().has_area(), "Visible battle emblem " + key)
			markers[hash(art.get_data())] = true
	check.call(markers.size() == 10, "Distinct weakness and status emblems")
	check.call(theme.has_icon(&"gold", &"Reward") and theme.has_icon(&"exp", &"Reward"), "Currency and experience illustrations")
	for tier: int in DataManager.battle_rules.field_loot.grades.size():
		check.call(theme.has_icon("tier_%d" % tier, &"Quality"), "Frame for every gear quality")
	for group: StringName in [&"Technique", &"Item", &"Reward", &"Quality"]:
		var regions: Dictionary = {}
		for id: String in theme.get_icon_list(group):
			var cell: AtlasTexture = theme.get_icon(id, group) as AtlasTexture
			check.call(cell != null and cell.atlas != null, "Missing atlas for " + id)
			if cell == null or cell.atlas == null:
				continue
			check.call(cell.region.size == Vector2(96, 96) and Rect2(Vector2.ZERO, cell.atlas.get_size()).encloses(cell.region), "Icon cell bounds " + id)
			var location: String = "%s:%s" % [cell.atlas.resource_path, cell.region]
			check.call(not regions.has(location), "Distinct icon for " + id)
			regions[location] = true
			check.call(cell.get_image().get_used_rect().has_area(), "Visible icon for " + id)
			if group == &"Item":
				var gear: bool = cell.atlas == preload("res://assets/sprites/ui/bindery_gear.png") or cell.atlas == preload("res://assets/sprites/ui/bindery_kit.png") or cell.atlas == preload("res://assets/sprites/ui/bindery_copper.svg")
				check.call(DataManager.items.has(id) and gear == DataManager.get_item(id).has("passive"), "Item matches equipment or inventory sheet " + id)
	for id: String in DataManager.items:
		check.call(theme.has_icon(id, &"Item"), "Inventory illustration for " + id)
	for id: String in DataManager.skills:
		check.call(theme.has_icon(id, &"Technique"), "Illustrated move " + id)
	for key: String in [GameConstants.TOAST_EXP, GameConstants.TOAST_LEVEL, GameConstants.TOAST_GOLD, GameConstants.TOAST_BOOK, GameConstants.TOAST_POINT, GameConstants.TOAST_CODEX, GameConstants.TOAST_SKIT]:
		check.call(theme.has_icon(key, &"Reward"), "Illustrated reward " + key)
	for actor: String in ["raine", "hilda"]:
		var hero: Dictionary = DataManager.get_character(actor)
		for id: String in hero.talents:
			check.call(theme.has_icon(id, &"Technique"), "Passive medal " + id)
		for id: String in HeroGrowth.courses(hero, DataManager.skills):
			check.call(theme.has_icon(id, &"Technique"), "Study medal for " + id)
	check.call(theme.has_icon(&"locked", &"Technique"), "Study lock badge")


func run(check: Callable) -> void:
	_check_bindery(check)
	_check_new_art(check)
	var narrator: Texture2D = DataManager.load_texture(GameConstants.DEFAULT_PORTRAIT_PATH)
	check.call(DataManager.get_portrait_texture("", GameConstants.MOOD_HAPPY) == narrator, "Empty speaker")
	check.call(DataManager.get_portrait_texture("unknown_actor", GameConstants.MOOD_HAPPY) == narrator, "Unknown speaker")
	check.call(DataManager.get_portrait_texture(GameConstants.DEFAULT_PORTRAIT_PATH, GameConstants.MOOD_HAPPY) == narrator, "Explicit portrait")
	for id: String in DataManager.characters:
		var frames: SpriteFrames = DataManager.load_sprite_frames(DataManager.get_character(id).sprite_frames)
		for direction: String in ["up", "down", "left", "right"]:
			check.call(frames.has_animation("idle_" + direction), id + " idle " + direction)
			for gait: String in ["walk_", "run_"]:
				check.call(frames.get_frame_count(gait + direction) == 8, id + gait + direction)
			_check_cells(check, frames, ["walk_" + direction], 64, 6)
		var expressions: Dictionary = {}
		for mood: String in GameConstants.VALID_MOODS:
			var face: Texture2D = DataManager.get_portrait_texture(id, mood)
			_check_bust(check, face, id + " face " + mood)
			var pixels: PackedByteArray = face.get_image().get_data()
			expressions[hash(pixels)] = true
			if mood == GameConstants.MOOD_NEUTRAL:
				var portrait: Texture2D = DataManager.load_texture(DataManager.get_character(id).portrait)
				check.call(face == portrait and portrait.get_image().get_data() == pixels, id + " default portrait matches neutral")
			else:
				check.call(face.resource_path == GameConstants.EXPRESSION_PATH % [id, mood], id + " expression " + mood)
		check.call(expressions.size() == 8, id + " distinct expressions")
		var hero: AnimatedSprite2D = AnimatedSprite2D.new()
		BattlePoses.configure(hero, id)
		var poses: Array[String] = ["idle_left", "attack", "skill", "guard", "support", "hurt", "victory"]
		for pose: String in poses:
			check.call(hero.sprite_frames.has_animation(pose), id + " " + pose)
		_check_cells(check, hero.sprite_frames, poses, 192, 8)
		for skill: String in DataManager.get_character(id).skills:
			BattlePoses.act(hero, {}, {"action": GameConstants.BattleAction.SKILL, "id": skill, "effects": []})
			check.call(hero.animation == StringName(skill), id + " plays " + skill)
			poses.append(skill)
		if id == "raine":
			poses.append_array(["chart", "wind_shot"])
		if id == "hilda":
			poses.append_array(["cover", "griddle"])
		_check_cells(check, hero.sprite_frames, poses, 192, 18 if id in ["raine", "hilda"] else 10)
		BattlePoses.hurt(hero, true)
		check.call(hero.animation == &"guard", "Defending hero holds guard")
		BattlePoses.rest(hero, {"defending": false}, GameConstants.BattleOutcome.VICTORY)
		check.call(hero.animation == &"victory", "Victory pose")
		hero.free()
	for key: String in DataManager.npcs:
		var npc: Dictionary = DataManager.get_npc(key)
		var id: String = key.trim_prefix("npc_")
		var frames: SpriteFrames = DataManager.load_sprite_frames(npc.sprite_frames)
		_check_cells(check, frames, ["idle_down", "idle_left", "idle_up", "idle_right"], 64, 4)
		for direction: String in ["down", "left", "up", "right"]:
			var track: String = "walk_" + direction
			check.call(frames.has_animation(track), key + " missing " + track)
			if frames.has_animation(track):
				var feet: Dictionary = {}
				for index: int in frames.get_frame_count(track):
					var image: Image = frames.get_frame_texture(track, index).get_image()
					feet[hash(image.get_region(Rect2i(16, 51, 32, 11)).get_data())] = true
					check.call(Rect2i(1, 1, 62, 62).encloses(image.get_used_rect()), key + " walk padding")
				check.call(feet.size() >= 4, key + " alternating foot poses " + direction)
		var portrait: Texture2D = DataManager.load_texture(npc.portrait)
		var expressions: Dictionary = {}
		for mood: String in GameConstants.VALID_MOODS:
			var path: String = GameConstants.EXPRESSION_PATH % [id, mood]
			var face: Texture2D = DataManager.get_portrait_texture(id, mood)
			if mood == GameConstants.MOOD_NEUTRAL or ResourceLoader.exists(path):
				var pixels: PackedByteArray = face.get_image().get_data()
				_check_bust(check, face, key + " face " + mood)
				expressions[mood] = hash(pixels)
				if mood == GameConstants.MOOD_NEUTRAL:
					check.call(face == portrait and pixels == portrait.get_image().get_data(), key + " portrait matches neutral")
				else:
					check.call(face.resource_path == path, key + " expression " + mood)
			else:
				check.call(face == portrait, key + " missing mood falls back to portrait")
		check.call(expressions.has("neutral") and expressions.has("happy") and expressions.neutral != expressions.happy, key + " neutral and happy")
	for id: String in DataManager.enemies:
		var foe: Sprite2D = Sprite2D.new()
		BattlePoses.rest(foe, {"id": id, "shield": 0}, GameConstants.BattleOutcome.ACTIVE)
		check.call(foe.hframes == 3 and foe.frame == 2, id + " broken pose")
		var size: Vector2 = foe.get_rect().size
		var atlas: Image = foe.texture.get_image()
		var poses: Dictionary = {}
		for frame: int in range(3):
			var cell: Image = atlas.get_region(Rect2i(Vector2i(int(size.x) * frame, 0), Vector2i(size)))
			check.call(cell.get_used_rect().has_area(), id + " visible enemy pose")
			poses[hash(cell.get_data())] = true
		check.call(poses.size() == 3, id + " distinct charge, strike and break")
		BattlePoses.rest(foe, {"id": id, "shield": 1}, GameConstants.BattleOutcome.ACTIVE)
		check.call(foe.hframes == 1 and foe.get_rect().size == size, id + " recovers without size change")
		foe.free()
