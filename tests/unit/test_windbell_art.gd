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


func _foot_width(cell: Image) -> int:
	var left: int = cell.get_width()
	var right: int = 0
	for y: int in range(68, 77):
		for x: int in cell.get_width():
			if cell.get_pixel(x, y).a > 0.7:
				left = mini(left, x)
				right = maxi(right, x)
	return maxi(0, right - left + 1)


func _check_contacts(check: Callable, frames: SpriteFrames) -> void:
	for side: String in ["left", "right"]:
		for index: int in [4, 12]:
			var contact: Image = frames.get_frame_texture("walk_" + side, index).get_image()
			var passing: Image = frames.get_frame_texture("walk_" + side, index - 4).get_image()
			check.call(_foot_width(contact) > _foot_width(passing) + 8, "Both strides extend past passing stance " + side)
			var planted: Image = frames.get_frame_texture("run_" + side, index + 2).get_image()
			check.call(_foot_width(planted) > 0, "Sprint has a planted foot " + side)
			var flight: Image = frames.get_frame_texture("run_" + side, (index + 7) % 16).get_image()
			check.call(flight.get_pixel(40, 76).a8 == 96, "Shadow stays on the floor during flight")
			for x: int in flight.get_width():
				check.call(flight.get_pixel(x, 73).a < 0.5, "Neither boot touches ground during flight")


func _check_new_art(check: Callable) -> void:
	var dough: Image = DataManager.load_texture("res://assets/sprites/props/cat_dough_hd.png").get_image()
	check.call(dough.get_size() == Vector2i(64, 48) and dough.get_used_rect().size.x == 56, "Dough fits the town cat slot")
	for actor: String in ["mia", "eve", "miye", "xiaobai", "xuetuan"]:
		var walking: SpriteFrames = DataManager.load_sprite_frames("res://assets/sprites/windbell/field/%s.tres" % actor)
		var battle: SpriteFrames = DataManager.load_sprite_frames(GameConstants.BATTLE_POSES_PATH % actor)
		var animal: bool = actor in ["xiaobai", "xuetuan"]
		for direction: String in ["down", "left", "up", "right"]:
			var gait: String = "walk_" + direction
			check.call(walking.get_frame_count(gait) == 16 and walking.get_frame_count("run_" + direction) == 16, actor + " walk/run")
			if not animal:
				_check_cells(check, walking, [gait, "run_" + direction], 80, 32)
			else:
				var steps: Dictionary = {}
				for index: int in range(16):
					var frame: Image = walking.get_frame_texture(gait, index).get_image()
					check.call(frame.get_used_rect().size.y >= 20 and frame.get_size() == Vector2i(80, 80), actor + " animal scale")
					steps[hash(frame.get_data())] = true
				check.call(steps.size() == 16, actor + " complete stride " + direction)
		var tracks: Array[String] = []
		tracks.assign(battle.get_animation_names())
		check.call(battle.has_animation("attack") and battle.has_animation("victory"), actor + " battle tracks")
		_check_cells(check, battle, tracks, 96 if animal else 192, 8 if animal else 11)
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
	for key: String in ["bow", "shield", "axe", "wind", "fire", "ice", "dagger", "unknown", "guard", "broken", "bp", "boost"]:
		var mark: AtlasTexture = theme.get_icon(key, &"Combat") as AtlasTexture
		check.call(mark != null and mark.get_size() == Vector2(48, 48), "Battle emblem " + key)
		if mark != null:
			var art: Image = mark.get_image()
			check.call(art.get_used_rect().has_area(), "Visible battle emblem " + key)
			markers[hash(art.get_data())] = true
	check.call(markers.size() == 12, "Distinct weakness and status emblems")
	for enemy: Dictionary in DataManager.enemies.values():
		for weakness: String in enemy.weaknesses:
			check.call(theme.has_icon(weakness, &"Combat"), "Revealed weakness has an emblem " + weakness)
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
				var gear: bool = cell.atlas == preload("res://assets/sprites/ui/bindery_gear.png") or cell.atlas == preload("res://assets/sprites/ui/bindery_kit.png") or cell.atlas == preload("res://assets/sprites/ui/bindery_copper.svg") or cell.atlas == preload("res://assets/sprites/ui/chapter_gear.png") or cell.atlas == preload("res://assets/sprites/ui/arsenal_weapons.png")
				check.call(DataManager.items.has(id) and gear == DataManager.get_item(id).has("passive"), "Item matches equipment or inventory sheet " + id)
	for id: String in DataManager.items:
		check.call(theme.has_icon(id, &"Item"), "Inventory illustration for " + id)
	for id: String in DataManager.skills:
		check.call(theme.has_icon(id, &"Technique"), "Illustrated move " + id)
	for key: String in [GameConstants.TOAST_EXP, GameConstants.TOAST_LEVEL, GameConstants.TOAST_GOLD, GameConstants.TOAST_BOOK, GameConstants.TOAST_POINT, GameConstants.TOAST_CODEX, GameConstants.TOAST_SKIT]:
		check.call(theme.has_icon(key, &"Reward"), "Illustrated reward " + key)
	for actor: String in DataManager.characters:
		var hero: Dictionary = DataManager.get_character(actor)
		for id: String in hero.talents:
			check.call(theme.has_icon(id, &"Technique"), "Passive medal " + id)
		for id: String in HeroGrowth.courses(hero, DataManager.skills):
			check.call(theme.has_icon(id, &"Technique"), "Study medal for " + id)
	check.call(theme.has_icon(&"locked", &"Technique"), "Study lock badge")


func _check_sheet_cuts(check: Callable, folder: String) -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/%s/layout.json" % folder))
	var monsters: Dictionary = layout.get("foes", {})
	var sources: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/art/sources.json"))
	var library: String = OS.get_environment("WIND_ART_ROOT")
	if library.is_empty():
		library = OS.get_environment("HOME").path_join(".local/share/wind-caravan-art")
	var has_library: bool = DirAccess.dir_exists_absolute(library) or not OS.get_environment("WIND_ART_ROOT").is_empty()
	for key: String in layout:
		var spec: Dictionary = layout[key]
		if not spec.has("rows") or not spec.has("cols"):
			continue
		var name: String = "docs/%s/source/%s.png" % [folder, key]
		var entry: Dictionary = sources[name]
		var width: int = entry["size"][0]
		var height: int = entry["size"][1]
		var page: Image
		if has_library:
			page = Image.load_from_file(library.path_join(name))
			check.call(page != null and page.get_size() == Vector2i(width, height), name + " original dimensions")
		var rows: Array = layout[key].rows
		if monsters.has(key):
			check.call(rows.size() == monsters[key].size() + 1, key + " monster rows")
		var cols: Array = layout[key].cols
		check.call(rows[0] == 0 and rows.back() == height and cols.size() == rows.size() - 1, key + " full sheet height")
		for row: int in cols.size():
			var limits: Array = cols[row]
			var label: String = "%s row %d" % [key, row]
			if monsters.has(key):
				check.call(limits.size() == 5, label + " four monster poses")
			var top: int = rows[row]
			var bottom: int = rows[row + 1]
			check.call(limits[0] == 0 and limits.back() == width, label + " full sheet width")
			if row > 0:
				check.call(_gutter_clear(page, entry, Vector2i(0, top), Vector2i.RIGHT, width), label + " horizontal cut")
			for col: int in range(1, limits.size() - 1):
				check.call(_gutter_clear(page, entry, Vector2i(limits[col], top), Vector2i.DOWN, bottom - top), label + " vertical cut %d" % col)


func _gutter_clear(page: Image, entry: Dictionary, start: Vector2i, step: Vector2i, length: int) -> bool:
	var cut: String = "%d,%d,%d,%d" % [start.x, start.y, step.x * length, step.y * length]
	var peak: int = entry.cuts.get(cut, 255)
	if peak < 0 or peak / 255.0 >= 0.28:
		return false
	if page == null:
		return true
	var across := Vector2i(step.y, step.x)
	for i: int in length:
		var pixel: Vector2i = start + step * i
		if page.get_pixelv(pixel).a >= 0.28 or page.get_pixelv(pixel - across).a >= 0.28:
			return false
	return true


func run(check: Callable) -> void:
	_check_sheet_cuts(check, "windbell")
	_check_sheet_cuts(check, "market")
	_check_bindery(check)
	_check_family(check)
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
				check.call(frames.get_frame_count(gait + direction) == 16, id + gait + direction)
			_check_cells(check, frames, ["idle_" + direction, "walk_" + direction, "run_" + direction], 80, 36)
		if id in ["raine", "hilda"]:
			_check_contacts(check, frames)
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
		var profile: Dictionary = DataManager.get_character(id)
		var moves: Array = profile.skills.duplicate()
		for course: String in HeroGrowth.courses(profile, DataManager.skills):
			if DataManager.get_skill(course).get("learn_level") == 6:
				moves.append(course)
		for skill: String in moves:
			BattlePoses.act(hero, {}, {"action": GameConstants.BattleAction.SKILL, "id": skill, "effects": []})
			check.call(hero.animation == StringName(skill), id + " plays " + skill)
			poses.append(skill)
		if id == "raine":
			poses.append_array(["chart", "wind_shot"])
		if id == "hilda":
			poses.append_array(["cover", "griddle"])
		_check_cells(check, hero.sprite_frames, poses, 192, 19 if id in ["raine", "hilda"] else 11)
		BattlePoses.hurt(hero, true)
		check.call(hero.animation == &"guard", "Defending hero holds guard")
		BattlePoses.rest(hero, {"defending": false}, GameConstants.BattleOutcome.VICTORY)
		check.call(hero.animation == &"victory", "Victory pose")
		hero.free()
	for key: String in DataManager.npcs:
		var npc: Dictionary = DataManager.get_npc(key)
		var id: String = key.trim_prefix("npc_")
		var frames: SpriteFrames = DataManager.load_sprite_frames(npc.sprite_frames)
		_check_cells(check, frames, ["idle_down", "idle_left", "idle_up", "idle_right"], 80, 16)
		for direction: String in ["down", "left", "up", "right"]:
			var track: String = "walk_" + direction
			check.call(frames.has_animation(track), key + " missing " + track)
			if frames.has_animation(track):
				var feet: Dictionary = {}
				for index: int in frames.get_frame_count(track):
					var image: Image = frames.get_frame_texture(track, index).get_image()
					feet[hash(image.get_region(Rect2i(20, 64, 40, 14)).get_data())] = true
					check.call(Rect2i(1, 1, 78, 78).encloses(image.get_used_rect()), key + " walk padding")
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
			_check_monster_pose(check, cell, id + " pose " + str(frame))
			poses[hash(cell.get_data())] = true
		check.call(poses.size() == 3, id + " distinct charge, strike and break")
		BattlePoses.rest(foe, {"id": id, "shield": 1}, GameConstants.BattleOutcome.ACTIVE)
		check.call(foe.hframes == 1 and foe.get_rect().size == size, id + " recovers without size change")
		var idle: Image = foe.texture.get_image()
		_check_monster_pose(check, idle, id + " idle")
		check.call(not poses.has(hash(idle.get_data())), id + " separate idle")
		foe.free()


func _check_monster_pose(check: Callable, cell: Image, label: String) -> void:
	var bounds: Rect2i = cell.get_used_rect()
	check.call(bounds.has_area(), label + " visible enemy pose")
	check.call(Rect2i(Vector2i.ONE, cell.get_size() - Vector2i(2, 2)).encloses(bounds), label + " transparent edges")


func _check_family(check: Callable) -> void:
	for key: String in ["father", "young_raine"]:
		var path: String = "res://assets/sprites/portraits/%s.png" % key
		check.call(ResourceLoader.exists(path), "Memory portrait for " + key)
		if ResourceLoader.exists(path):
			_check_bust(check, load(path), key)
	var script: Script = MemoryArt
	var art: Dictionary = script.get_script_constant_map()
	var sheets: Dictionary = {}
	for role: String in ["RAINE", "YOUNG_RAINE", "FATHER"]:
		var texture: Texture2D = art.get(role)
		check.call(texture != null, "Prelude has a dedicated sheet for " + role)
		if texture == null:
			continue
		var image: Image = texture.get_image()
		var rows: int = 8 if role == "FATHER" else 4
		check.call(image.get_size() == Vector2i(2880, rows * 80), role + " idle, walking and running rows")
		sheets[hash(image.get_region(Rect2i(0, 0, 2880, 320)).get_data())] = true
		if role == "FATHER":
			check.call(image.get_region(Rect2i(0, 0, 2880, 320)).get_data() != image.get_region(Rect2i(0, 320, 2880, 320)).get_data(), "Father takes off boots")
		for row: int in rows:
			var poses: Dictionary = {}
			for frame: int in 36:
				var cell: Image = image.get_region(Rect2i(frame * 80, row * 80, 80, 80))
				var bounds: Rect2i = cell.get_used_rect()
				var height: int = 49 if role == "YOUNG_RAINE" else 60
				check.call(cell.get_pixel(40, 76).a8 == 96, role + " fixed field shadow")
				check.call(Rect2i(1, 1, 78, 78).encloses(bounds) and absi(bounds.position.y + height - 74) <= 5, "%s foot and height %d/%d" % [role, row, frame])
				poses[hash(cell.get_data())] = true
			check.call(poses.size() == 36, role + " distinct poses " + str(row))
	check.call(sheets.size() == 3, "Father, child and adult Raine have distinct artwork")
