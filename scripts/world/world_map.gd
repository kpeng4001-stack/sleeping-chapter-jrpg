class_name WorldMap
extends Node2D

const INTERACTABLE_SCENE: PackedScene = preload("res://scenes/entities/interactable.tscn")
const FOLLOWER_SCENE: PackedScene = preload("res://scenes/entities/follower.tscn")
const ENEMY_SCENE: PackedScene = preload("res://scenes/entities/field_enemy.tscn")
const PORTAL_SCENE: PackedScene = preload("res://scenes/entities/portal.tscn")
const WIND_SWAY_SHADER: Shader = preload("res://assets/shaders/wind_sway.gdshader")
const LIGHT_RADIAL_TEX_PATH: String = "res://assets/sprites/effects/light_radial_soft.png"

@onready var world_modulate: CanvasModulate = $WorldModulate
@onready var map_root: Node2D = $MapRoot
@onready var backdrop_sprite: Sprite2D = $MapRoot/BackdropSprite
@onready var ground_layer: TileMapLayer = $MapRoot/GroundLayer
@onready var wall_layer: TileMapLayer = $MapRoot/WallLayer
@onready var collision_bodies: Node2D = $MapRoot/CollisionBodies
@onready var decor_back_layer: Node2D = $MapRoot/DecorBack
@onready var overhead_layer: TileMapLayer = $MapRoot/OverheadLayer
@onready var decor_front_layer: Node2D = $MapRoot/DecorFront
@onready var cloud_shadow_overlay: ColorRect = $MapRoot/CloudShadowOverlay
@onready var lights_layer: Node2D = $MapRoot/LightsLayer
@onready var entities_layer: Node2D = $MapRoot/Entities
@onready var portals_layer: Node2D = $MapRoot/Portals
@onready var ambience_particles: CPUParticles2D = $MapRoot/AmbienceParticles
@onready var player: Player = $MapRoot/Entities/Player
@onready var follower: Follower = $MapRoot/Entities/Follower

var _assets := RoomAssets.new()
var _scenery: RoomScenery
var _friend: Interactable
var _follower_id: String
var _extra_followers: Array[Follower] = []
var _extra_follower_ids: Array[String] = []
var _stored: Dictionary[String, RoomScenery] = {}
var _window_views: Array[Sprite2D] = []
var _street_lamps: Array[Dictionary] = []
var _booths: Dictionary = {}
var _town_cast: Array[Dictionary] = []
var _patrols: Dictionary = {}
var _roamers: Array[FieldEnemy] = []
var _room_id: String
var _bounds: Rect2
var _ambient: Color
var _outdoor: bool
var _last_minute: float = -1.0
var _tint: Color
var _sun: Vector2
var _from_tint: Color
var _from_sun: Vector2
var _fade: float = 1.0
var _bridge: Dictionary = {}
var _convoy: Node2D
var _stage: Node2D
var _staged_locals: Array[Interactable] = []
var _staged_props: Array[Interactable] = []
var _stage_moves: Array[Tween] = []
var _arrival_facing: Dictionary[AnimatedSprite2D, String] = {}
var shake_enabled: bool = true
var _bubbles: Array[Node2D] = []
var _shake_time: float = 0.0
var _shake_power: float = 0.0
var _camera_home: Vector2
var _rotating_props: Array[Dictionary] = []
var _ambience_mode: String = ""
var _ambience_region: String = ""
var _ambience_night: bool = false
var _glow_material: CanvasItemMaterial


func _ready() -> void:
	if DataManager.town == null:
		return
	EventBus.town_minute_changed.connect(_update_town)
	EventBus.state_changed.connect(_update_bridge)
	EventBus.state_changed.connect(_sync_company)
	EventBus.stage_motion.connect(_move_stage)
	EventBus.stage_cue.connect(_apply_stage_cue)
	EventBus.dialogue_started.connect(_stage_dialogue)
	EventBus.dialogue_finished.connect(_clear_stage)
	map_root.scale = Vector2.ONE
	load_room(GameState.current_room_id, GameConstants.DEFAULT_SPAWN_KEY)


func _exit_tree() -> void:
	_clear_bubbles()
	_assets.discard()
	for room: RoomScenery in _stored.values():
		room.discard()
	_stored.clear()


func _well_stage() -> Dictionary:
	var friend: Dictionary = GameState.waiting_friend()
	var basket: Dictionary = friend.basket
	var gap: float = clampf(absf(basket.offset[0]), 26.0, 32.0)
	return {
		"focus": [gap, 32],
		"actors": [
			{"id": friend.actor, "pos": [0, 0], "facing": "right"},
			{"id": GameState.party_ids[0], "pos": [2 * gap, 4], "facing": "left"},
		],
		"props": [{"sprite_path": basket.path, "pos": [gap, basket.offset[1]], "scale": basket.scale}],
	}


func _mailbox_stage() -> Dictionary:
	return {
		"focus": [12, 18],
		"actors": [
			{"id": GameState.party_ids[0], "pos": [-16, 30], "facing": "right"},
			{"id": "npc_postman_joe", "pos": [38, 30], "facing": "left"},
		],
	}


func _stage_dialogue(payload: Dictionary) -> void:
	var config: Dictionary = payload.get("staging", {})
	var offset: Vector2 = MapGeometry.vector(payload.get("stage_offset"))
	var meta: Dictionary = payload.get("meta", {})
	if _friend != null and meta.get("interactable_id") == _friend.interactable_id:
		offset = _friend.position
		config = _well_stage()
		_friend.hide()
	elif meta.get("morning") == "letter" and meta.get("interactable_id") == "town_mailbox":
		var box: Node2D = entities_layer.get_node_or_null("Obj_town_mailbox") as Node2D
		if box != null:
			offset = box.position
			config = _mailbox_stage()
	if config.is_empty():
		return
	if is_instance_valid(_convoy):
		_convoy.hide()
	_stage = RailDescent.new() if config.has("railcar") else Node2D.new()
	_stage.position = offset
	_stage.y_sort_enabled = true
	_stage.z_index = 23 if _stage is RailDescent else 1
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_root.add_child(_stage)
	_populate_stage(_stage, config)
	if _stage is RailDescent:
		_stage.board(config.railcar)
	player.anim_sprite.hide()
	follower.anim_sprite.hide()
	for extra: Follower in _extra_followers:
		extra.anim_sprite.hide()
	_camera_home = player.camera.position
	player.camera.position = MapGeometry.vector(config.focus, player.position) + offset - player.position
	player.camera.reset_smoothing()


func _populate_stage(group: Node2D, config: Dictionary, roadside: bool = false) -> void:
	for prop: Dictionary in config.get("props", []):
		var sprite := Sprite2D.new()
		sprite.texture = DataManager.load_texture(prop.sprite_path)
		sprite.position = MapGeometry.vector(prop.pos)
		sprite.scale = Vector2.ONE * float(prop.get("scale", 1.0))
		sprite.offset.y = -sprite.texture.get_height() * 0.5
		sprite.name = "prop%d" % group.get_child_count()
		group.add_child(sprite)
	for actor: Dictionary in config.actors:
		if roadside and actor.id in GameState.party_ids:
			continue
		var source: Dictionary = DataManager.get_character(actor.id)
		if source.is_empty():
			source = DataManager.get_npc(actor.id)
			var local: Interactable = entities_layer.get_node_or_null("Npc_" + actor.id) as Interactable
			if not roadside and local != null and local.visible:
				_staged_locals.append(local)
				local.hide()
		var figure := AnimatedSprite2D.new()
		figure.name = actor.id
		figure.sprite_frames = DataManager.load_sprite_frames(source.sprite_frames)
		figure.position = MapGeometry.vector(actor.pos)
		MapGeometry.fit_person(figure)
		figure.play("idle_" + String(actor.facing))
		group.add_child(figure)


func _move_stage(targets: Dictionary) -> void:
	if _stage == null:
		return
	for previous: Tween in _stage_moves:
		if previous.is_valid():
			previous.custom_step(1.0)
	_stage_moves.clear()
	for key: String in targets:
		var point: Vector2 = MapGeometry.vector(targets[key])
		if key == "camera":
			player.camera.position = point + _stage.position - player.position
			player.camera.reset_smoothing()
			continue
		var actor: Node2D = _stage.get_node_or_null(key) as Node2D
		if actor == null or actor.position.is_equal_approx(point):
			continue
		var move: Tween = actor.create_tween()
		_stage_moves.append(move)
		if actor is AnimatedSprite2D:
			_arrival_facing[actor as AnimatedSprite2D] = ""
			move.tween_method(_step_actor.bind(actor, actor.position, point), 0.0, 1.0, 0.65).set_trans(Tween.TRANS_SINE)
		else:
			move.tween_property(actor, "position", point, 0.65).set_trans(Tween.TRANS_SINE)


func _step_actor(t: float, actor: AnimatedSprite2D, origin: Vector2, point: Vector2) -> void:
	actor.position = origin.lerp(point, t)
	TownPatrol.step(actor, point - origin, actor.position.distance_to(origin))
	if t >= 1.0:
		var facing: String = _arrival_facing.get(actor, "")
		_arrival_facing.erase(actor)
		actor.play(actor.animation.replace("walk_", "idle_") if facing.is_empty() else "idle_" + facing)


func _clear_stage(_meta: Dictionary) -> void:
	_clear_bubbles()
	_reset_shake()
	if _stage == null:
		return
	if _friend != null:
		_friend.show()
	if is_instance_valid(_convoy):
		_convoy.show()
	for local: Interactable in _staged_locals:
		if is_instance_valid(local):
			local.show()
	_staged_locals.clear()
	for prop: Interactable in _staged_props:
		if is_instance_valid(prop):
			prop.preview_variant = false
	_staged_props.clear()
	_stage.hide()
	for move: Tween in _stage_moves:
		if move.is_valid():
			move.kill()
	_stage_moves.clear()
	_arrival_facing.clear()
	_stage.queue_free()
	_stage = null
	player.anim_sprite.show()
	follower.anim_sprite.show()
	for extra: Follower in _extra_followers:
		extra.anim_sprite.show()
	player.camera.position = _camera_home
	player.camera.reset_smoothing()


func _apply_stage_cue(cue: Dictionary) -> void:
	_clear_bubbles()
	if cue.is_empty():
		_reset_shake()
		return
	if _stage != null and cue.has("show_variant"):
		var prop: Interactable = entities_layer.get_node_or_null("Obj_" + String(cue.show_variant)) as Interactable
		if prop != null and prop not in _staged_props:
			_staged_props.append(prop)
			prop.preview_variant = true
	var faces: Variant = cue.get("face")
	if faces is Dictionary:
		for actor_id: Variant in faces:
			_face_actor(String(actor_id), String(faces[actor_id]))
	var emotes: Variant = cue.get("emote")
	if emotes is Dictionary:
		for actor_id: Variant in emotes:
			_spawn_bubble(String(actor_id), String(emotes[actor_id]))
	var shake: Variant = cue.get("shake")
	if shake_enabled and (shake is int or shake is float):
		_shake_power = clampf(float(shake), 0.5, 6.0)
		_shake_time = 0.28


func _clear_bubbles() -> void:
	for bubble: Node2D in _bubbles:
		if is_instance_valid(bubble):
			bubble.queue_free()
	_bubbles.clear()


func _reset_shake() -> void:
	_shake_time = 0.0
	_shake_power = 0.0
	if is_instance_valid(player) and is_instance_valid(player.camera):
		player.camera.offset = Vector2.ZERO


func _resolve_cue_actor(actor_id: String) -> Node2D:
	if actor_id == "player":
		actor_id = GameState.get_leader_id()
	elif actor_id == "follower":
		actor_id = GameState.get_follower_id()
	if actor_id.is_empty():
		return null
	if _stage != null:
		var staged: Node2D = _stage.get_node_or_null(actor_id) as Node2D
		if staged != null:
			return staged
		if _stage is RailDescent:
			var car: Node2D = _stage.get_node_or_null("railcar") as Node2D
			if car != null:
				var rider: Node2D = car.get_node_or_null(actor_id) as Node2D
				if rider != null:
					return rider
	if actor_id == GameState.get_leader_id():
		return player
	if actor_id == GameState.get_follower_id() and follower.visible:
		return follower
	for i: int in _extra_follower_ids.size():
		if _extra_follower_ids[i] == actor_id and i < _extra_followers.size() and _extra_followers[i].visible:
			return _extra_followers[i]
	var npc: Node2D = entities_layer.get_node_or_null("Npc_" + actor_id) as Node2D
	if npc != null and npc.visible:
		return npc
	return entities_layer.get_node_or_null("Obj_" + actor_id) as Node2D


func _face_actor(actor_id: String, direction: String) -> void:
	if not GameConstants.FACING_VECTORS.has(direction):
		return
	var target: Node2D = _resolve_cue_actor(actor_id)
	if target == null:
		return
	if target is AnimatedSprite2D:
		var sprite: AnimatedSprite2D = target
		if _arrival_facing.has(sprite):
			_arrival_facing[sprite] = direction
		else:
			sprite.play("idle_" + direction)
	elif target == player:
		player.restore_facing(direction)
	elif target == follower:
		follower.anim_sprite.play("idle_" + direction)
	elif target is Interactable:
		var prop: Interactable = target
		if prop.anim_sprite.visible:
			prop.anim_sprite.play("idle_" + direction)


func _spawn_bubble(actor_id: String, kind: String) -> void:
	var target: Node2D = _resolve_cue_actor(actor_id)
	if target == null:
		return
	var bubble := Node2D.new()
	bubble.z_index = 40
	bubble.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bubble.position = Vector2(0.0, -58.0)
	bubble.scale = Vector2(0.35, 0.35)
	bubble.draw.connect(_draw_bubble.bind(bubble, kind))
	target.add_child(bubble)
	_bubbles.append(bubble)
	var pop: Tween = bubble.create_tween()
	pop.tween_property(bubble, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw_bubble(node: Node2D, kind: String) -> void:
	var ink := Color("271923")
	var fill := Color("fff5d8")
	var edge := Color("d2b482")
	var accent := Color("b63322")
	node.draw_rect(Rect2(-11.0, -17.0, 22.0, 15.0), ink)
	node.draw_rect(Rect2(-12.0, -16.0, 24.0, 13.0), ink)
	node.draw_rect(Rect2(-10.0, -16.0, 20.0, 13.0), fill)
	node.draw_rect(Rect2(-11.0, -15.0, 22.0, 11.0), fill)
	node.draw_rect(Rect2(-10.0, -4.0, 20.0, 1.0), edge)
	node.draw_colored_polygon(PackedVector2Array([Vector2(-4.0, -2.0), Vector2(4.0, -2.0), Vector2(0.0, 3.0)]), ink)
	node.draw_colored_polygon(PackedVector2Array([Vector2(-2.0, -3.0), Vector2(2.0, -3.0), Vector2(0.0, 1.0)]), fill)
	match kind:
		"!":
			node.draw_rect(Rect2(-1.5, -14.0, 3.0, 6.0), accent)
			node.draw_rect(Rect2(-1.5, -7.0, 3.0, 2.0), accent)
		"?":
			var navy := Color("1d5c6b")
			node.draw_rect(Rect2(-3.0, -14.0, 6.0, 2.0), navy)
			node.draw_rect(Rect2(1.0, -12.0, 2.0, 2.0), navy)
			node.draw_rect(Rect2(-1.0, -10.0, 3.0, 2.0), navy)
			node.draw_rect(Rect2(-1.0, -7.0, 2.0, 2.0), navy)
		"...":
			for x: float in [-5.0, 0.0, 5.0]:
				node.draw_rect(Rect2(x - 1.0, -10.5, 2.0, 2.0), ink)
		"sweat":
			var drop := Color("4ba3e3")
			node.draw_colored_polygon(PackedVector2Array([Vector2(0.0, -14.0), Vector2(3.5, -8.5), Vector2(0.0, -5.5), Vector2(-3.5, -8.5)]), drop)
			node.draw_rect(Rect2(-1.5, -10.0, 1.5, 2.0), Color.WHITE)
		"angry":
			for side_x: float in [-1.0, 1.0]:
				for side_y: float in [-1.0, 1.0]:
					var p := Vector2(side_x * 2.0, -9.5 + side_y * 2.0)
					node.draw_line(p, p + Vector2(side_x * 3.0, 0.0), accent, 1.8)
					node.draw_line(p, p + Vector2(0.0, side_y * 3.0), accent, 1.8)


func _process(delta: float) -> void:
	_assets.advance(player.position)
	_advance_sky(delta)
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		if _shake_time <= 0.0:
			player.camera.offset = Vector2.ZERO
		else:
			var decay: float = _shake_time / 0.28
			var phase: float = _shake_time * 75.0
			player.camera.offset = Vector2(roundf(sin(phase) * _shake_power * decay), roundf(cos(phase * 1.3) * _shake_power * 0.65 * decay))
	for entry in _rotating_props:
		var node: Node2D = entry["node"] as Node2D
		if is_instance_valid(node):
			node.rotation += float(entry["speed"]) * delta


func load_room(room_id: String, spawn_key: String = GameConstants.DEFAULT_SPAWN_KEY) -> void:
	_clear_bubbles()
	_reset_shake()
	var cfg: Dictionary = DataManager.rooms.get(room_id, {})
	if cfg.is_empty():
		push_error("[WorldMap] Room config not found: %s" % room_id)
		return

	build_layout(cfg, spawn_key)
	GameState.set_current_room(room_id)
	_assets.approach(room_id, player.position)
	EventBus.room_loaded.emit(room_id)


func build_layout(cfg: Dictionary, spawn_key: String) -> void:
	if not cfg.is_read_only():
		_assets.discard()
	_change_scenery(cfg)
	_room_id = cfg.id
	_outdoor = DataManager.town.outdoors(_room_id)
	_bridge = cfg.get("wind_puzzle", {}).get("bridge", {})
	map_root.position = MapGeometry.vector(cfg.get("origin"))

	var tile_size: int = int(cfg.get("tile_size", 32))
	var room_w_px: int = int(cfg.get("width_tiles", 18)) * tile_size
	var room_h_px: int = int(cfg.get("height_tiles", 14)) * tile_size
	_bounds = Rect2(0, 0, room_w_px, room_h_px)

	_spawn_npcs(cfg.get("npcs", []))
	_spawn_encounters(cfg.get("encounters", []))
	_apply_atmosphere_and_lights(cfg, room_w_px, room_h_px)
	_ambient = world_modulate.color
	_apply_ambience(cfg)
	_update_town(GameState.day_minute(), true)

	var spawns: Dictionary = cfg.get("spawn_points", {})
	var spawn_raw: Variant = spawns.get(spawn_key, cfg.get("player_spawn", [96, 96]))
	var spawn_pos: Vector2 = MapGeometry.vector(spawn_raw, Vector2(96.0, 96.0))
	player.configure_character(GameState.get_leader_id())
	player.reset_trail(spawn_pos)
	player.configure_camera_limits(room_w_px, room_h_px)
	_set_follower()


func _set_follower() -> void:
	_follower_id = GameState.get_follower_id()
	follower.configure_character(_follower_id, player, GameConstants.FOLLOWER_TRAIL_SPACING)
	var extras: Array[String] = GameState.get_follower_ids()
	if not extras.is_empty():
		extras.remove_at(0)
	_extra_follower_ids = extras
	while _extra_followers.size() < extras.size():
		var slot: Follower = FOLLOWER_SCENE.instantiate() as Follower
		slot.name = "ExtraFollower%d" % _extra_followers.size()
		entities_layer.add_child(slot)
		_extra_followers.append(slot)
	for i: int in _extra_followers.size():
		var slot: Follower = _extra_followers[i]
		slot.follow_distance = GameConstants.FOLLOWER_FOLLOW_DIST + 34.0 * (i + 1)
		slot.configure_character(extras[i] if i < extras.size() else "", player, GameConstants.FOLLOWER_TRAIL_SPACING)


func _sync_company() -> void:
	if GameState.current_room_id != _room_id:
		return
	var current_extras: Array[String] = GameState.get_follower_ids()
	if not current_extras.is_empty():
		current_extras.remove_at(0)
	if _follower_id != GameState.get_follower_id() or _extra_follower_ids != current_extras:
		_set_follower()
	if _room_id != GameConstants.TOWN_ROOM_ID:
		return
	for cfg: Dictionary in _town_cast:
		if not cfg.has("absent_after"):
			continue
		var scheduled: bool = DataManager.town.period(cfg.npc_id, GameState.day_minute()).get("room") == _room_id
		if _patrols.has(cfg.npc_id) != (scheduled and not _away_on_duty(cfg)):
			_update_town(GameState.day_minute())
			break
	var person: Dictionary = GameState.waiting_friend()
	if _friend != null and person.is_empty():
		if _friend.is_targeted():
			player.reset_trail(player.position)
			follower.position = _friend.position
		entities_layer.remove_child(_friend)
		_friend.queue_free()
		_friend = null
	elif _friend == null and not person.is_empty():
		_friend = INTERACTABLE_SCENE.instantiate() as Interactable
		_friend.name = "Npc_" + person.id
		_friend.position = MapGeometry.vector(person.pos)
		_friend.setup_from_room_config(person, DataManager.characters[person.actor])
		var tray := Sprite2D.new()
		tray.texture = DataManager.load_texture(person.basket.path)
		tray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tray.position = MapGeometry.vector(person.basket.offset)
		tray.scale = Vector2.ONE * float(person.basket.scale)
		if tray.texture != null:
			tray.offset.y = -tray.texture.get_height() * 0.5
		_friend.add_child(tray)
		entities_layer.add_child(_friend)


func _change_scenery(cfg: Dictionary) -> void:
	var saved: RoomScenery = _stored.get(cfg.id)
	_stored.erase(cfg.id)
	if saved != null and not is_same(saved.source, cfg):
		saved.discard()
		saved = null
	if _scenery != null:
		_scenery.park([entities_layer, portals_layer, decor_back_layer, decor_front_layer, collision_bodies], entities_layer)
		if _stored.size() >= RoomScenery.MAX_ROOMS or _scenery.source.id == cfg.id:
			_scenery.discard()
		else:
			_stored[_scenery.source.id] = _scenery
	elif saved != null:
		for layer: TileMapLayer in [ground_layer, wall_layer, overhead_layer]:
			map_root.remove_child(layer)
			layer.queue_free()
	_clear_dynamic_nodes()
	if saved != null:
		backdrop_sprite.visible = false
		backdrop_sprite.texture = null
		_scenery = saved
		ground_layer = saved.terrain[0]
		wall_layer = saved.terrain[1]
		overhead_layer = saved.terrain[2]
		saved.restore()
		_window_views.assign(saved.windows)
		_rotating_props.assign(saved.rotations)
		_booths.merge(saved.booths)
		return
	if _scenery != null:
		ground_layer = _new_layer("GroundLayer", -5, false)
		wall_layer = _new_layer("WallLayer", -4, true)
		overhead_layer = _new_layer("OverheadLayer", 15, false)
	_scenery = null
	_build_scenery(cfg)
	if RoomScenery.reusable(cfg):
		_scenery = RoomScenery.new()
		_scenery.source = cfg
		_scenery.terrain = [ground_layer, wall_layer, overhead_layer]
		_scenery.windows.assign(_window_views)
		_scenery.rotations.assign(_rotating_props)
		_scenery.booths = _booths.duplicate()


func _new_layer(label: String, depth: int, solid: bool) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = label
	layer.z_index = depth
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.collision_enabled = solid
	map_root.add_child(layer)
	return layer


func _build_scenery(cfg: Dictionary) -> void:
	for layer: TileMapLayer in [ground_layer, wall_layer, overhead_layer]:
		layer.clear()

	var backdrop_path: String = String(cfg.get("backdrop_path", ""))
	if backdrop_path != "":
		var bd_tex: Texture2D = DataManager.load_texture(backdrop_path)
		backdrop_sprite.texture = bd_tex
		backdrop_sprite.visible = bd_tex != null
		var bd_scale: float = float(cfg.get("backdrop_scale", 1.0))
		backdrop_sprite.scale = Vector2(bd_scale, bd_scale)
		backdrop_sprite.position = MapGeometry.vector(cfg.get("backdrop_offset"))
	else:
		backdrop_sprite.visible = false
		backdrop_sprite.texture = null
		var tileset_path: String = String(cfg.get("tileset", ""))
		var tileset: TileSet = DataManager.load_tileset(tileset_path)
		for layer: TileMapLayer in [ground_layer, wall_layer, overhead_layer]:
			layer.tile_set = tileset
		var legend: Dictionary = cfg.get("legend", {})
		_paint_layer(ground_layer, cfg.get("ground_grid", []), legend)
		_paint_layer(wall_layer, cfg.get("wall_grid", []), legend)
		_paint_layer(overhead_layer, cfg.get("overhead_grid", []), legend)
	wall_layer.update_internals()

	_spawn_collision_rects(cfg.get("collision_rects", []))
	_spawn_decorations(cfg.get("decorations", []))
	_spawn_interactables(cfg.get("interactables", []))
	_spawn_portals(cfg.get("portals", []))


func _update_bridge() -> void:
	if _bridge.is_empty() or not GameState.has_flag(_bridge.flag):
		return
	var rect: Array = _bridge.rect
	var tile: Vector2 = Vector2(wall_layer.tile_set.tile_size)
	var origin := Vector2i(int(rect[0]), int(rect[1]))
	var span := Vector2i(int(rect[2]), int(rect[3]))
	for x: int in range(span.x):
		for y: int in range(span.y):
			wall_layer.erase_cell(origin + Vector2i(x, y))
	wall_layer.update_internals()
	var deck := Sprite2D.new()
	deck.texture = DataManager.load_texture(_bridge.sprite_path)
	deck.position = (Vector2(origin) + Vector2(span) * 0.5) * tile
	deck.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	decor_back_layer.add_child(deck)
	_bridge = {}


func _clear_dynamic_nodes() -> void:
	_friend = null
	_rotating_props.clear()
	_street_lamps.clear()
	_booths.clear()
	_window_views.clear()
	_town_cast.clear()
	_patrols.clear()
	_roamers.clear()
	_convoy = null
	for layer: Node2D in [entities_layer, portals_layer, decor_back_layer, decor_front_layer, collision_bodies, lights_layer]:
		for child: Node in layer.get_children():
			if child == player or child == follower or (child is Follower and child in _extra_followers):
				continue
			layer.remove_child(child)
			child.queue_free()


func _apply_atmosphere_and_lights(cfg: Dictionary, room_w_px: int, room_h_px: int) -> void:
	var amb_raw: Variant = cfg.get("ambient_color", [0.97, 0.95, 0.90])
	if typeof(amb_raw) == TYPE_ARRAY and (amb_raw as Array).size() >= 3:
		var a: Array = amb_raw
		world_modulate.color = Color(float(a[0]), float(a[1]), float(a[2]), 1.0)
	else:
		world_modulate.color = Color(0.97, 0.95, 0.90, 1.0)

	var use_clouds: bool = bool(cfg.get("cloud_shadows", false))
	cloud_shadow_overlay.visible = use_clouds
	cloud_shadow_overlay.position = Vector2.ZERO
	cloud_shadow_overlay.size = Vector2(float(room_w_px), float(room_h_px))

	var light_tex: Texture2D = DataManager.load_texture(LIGHT_RADIAL_TEX_PATH)
	var lights: Variant = cfg.get("lights", [])
	if typeof(lights) != TYPE_ARRAY or light_tex == null:
		return
	for raw: Variant in lights as Array:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var ld: Dictionary = raw
		var pt := PointLight2D.new()
		pt.texture = light_tex
		pt.position = MapGeometry.vector(ld.get("pos"))
		var col_raw: Variant = ld.get("color", [1.0, 0.88, 0.62])
		if typeof(col_raw) == TYPE_ARRAY and (col_raw as Array).size() >= 3:
			var c: Array = col_raw
			pt.color = Color(float(c[0]), float(c[1]), float(c[2]), 1.0)
		pt.energy = float(ld.get("energy", 0.7))
		pt.texture_scale = float(ld.get("scale", 1.2))
		lights_layer.add_child(pt)
		if _outdoor:
			_street_lamps.append({"lamp": pt, "base": pt.energy, "keeper": ld.get("keeper", "")})
		var pulse: float = float(ld.get("pulse", 0.0))
		if pulse > 0.0:
			var glow: Tween = pt.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			glow.tween_property(pt, "energy", pt.energy * (1.0 - pulse), 0.38)
			glow.tween_property(pt, "energy", pt.energy, 0.27)
			glow.tween_property(pt, "energy", pt.energy * (1.0 - pulse * 0.5), 0.15)
			glow.tween_property(pt, "energy", pt.energy, 0.35)


func _spawn_collision_rects(rects: Array) -> void:
	for raw: Variant in rects:
		if typeof(raw) != TYPE_ARRAY or (raw as Array).size() < 4:
			continue
		var arr: Array = raw
		_add_static_rect(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))


func _add_static_rect(rx: float, ry: float, rw: float, rh: float) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = GameConstants.COLLISION_LAYER_WORLD_SOLID
	body.collision_mask = 0
	body.position = Vector2(rx + rw * 0.5, ry + rh * 0.5)
	var shape := CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = Vector2(rw, rh)
	shape.shape = rect_shape
	body.add_child(shape)
	collision_bodies.add_child(body)


func _paint_layer(layer: TileMapLayer, grid: Array, legend: Dictionary) -> void:
	for row_idx in range(grid.size()):
		var row_str: String = String(grid[row_idx])
		for col_idx in range(row_str.length()):
			var symbol: String = row_str.substr(col_idx, 1)
			if not legend.has(symbol):
				continue
			var atlas_val: Variant = legend[symbol]
			if typeof(atlas_val) == TYPE_ARRAY and (atlas_val as Array).size() >= 2:
				var arr: Array = atlas_val
				layer.set_cell(Vector2i(col_idx, row_idx), 0, Vector2i(int(arr[0]), int(arr[1])))


func _spawn_decorations(list: Array) -> void:
	for raw: Variant in list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cfg: Dictionary = raw
		var sprite_path: String = String(cfg.get("sprite_path", ""))
		if sprite_path == "":
			continue
		var tex: Texture2D = DataManager.load_texture(sprite_path)
		var spr := Sprite2D.new()
		spr.texture = tex
		if cfg.has("keeper"):
			var hours_label: Label = preload("res://scenes/world/stall_hours.tscn").instantiate() as Label
			hours_label.text = "休市  " + DataManager.town.hours(cfg.keeper).left(5) + " 开"
			spr.add_child(hours_label)
			_booths[cfg.keeper] = {"sign": hours_label, "stall": spr}
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var pos: Vector2 = MapGeometry.vector(cfg.get("pos"))
		spr.position = pos
		if cfg.get("window_view", false):
			_window_views.append(spr)
		spr.flip_h = bool(cfg.get("flip_h", false))
		spr.z_index = int(cfg.get("z_index", 0))
		var layer_name: String = String(cfg.get("layer", "back"))
		var anchor_bottom: bool = bool(cfg.get("anchor_bottom", layer_name == "ysort"))
		if tex != null and anchor_bottom:
			var pad_b: float = float(cfg.get("anchor_pad", 16.0))
			spr.offset = Vector2(0.0, -float(tex.get_height()) * 0.5 + pad_b)

		if bool(cfg.get("sway", false)):
			var smat := ShaderMaterial.new()
			smat.shader = WIND_SWAY_SHADER
			smat.set_shader_parameter("speed", float(cfg.get("sway_speed", 1.7)))
			smat.set_shader_parameter("strength", float(cfg.get("sway_strength", 1.5)))
			smat.set_shader_parameter("phase_offset", (pos.x + pos.y) * 0.015)
			spr.material = smat

		var rot_speed: float = float(cfg.get("rotate_speed", 0.0))
		if absf(rot_speed) > 0.001:
			_rotating_props.append({ "node": spr, "speed": rot_speed })

		var solid_rect: Variant = cfg.get("solid_rect", null)
		if typeof(solid_rect) == TYPE_ARRAY and (solid_rect as Array).size() >= 4:
			var sr: Array = solid_rect
			_add_static_rect(pos.x + float(sr[0]), pos.y + float(sr[1]), float(sr[2]), float(sr[3]))

		if layer_name == "front":
			decor_front_layer.add_child(spr)
		elif layer_name == "ysort":
			entities_layer.add_child(spr)
		else:
			decor_back_layer.add_child(spr)


func _apply_ambience(cfg: Dictionary) -> void:
	var amb: Variant = cfg.get("ambience", {})
	if typeof(amb) != TYPE_DICTIONARY or (amb as Dictionary).is_empty():
		_ambience_mode = ""
		_ambience_region = ""
		ambience_particles.emitting = false
		return
	var amb_dict: Dictionary = amb
	var mode: String = String(amb_dict.get("particles", ""))
	if mode == "":
		_ambience_mode = ""
		_ambience_region = ""
		ambience_particles.emitting = false
		return
	_ambience_mode = mode
	_ambience_region = String(cfg.get("region", ""))
	var w_px: float = float(int(cfg.get("width_tiles", 18)) * int(cfg.get("tile_size", 32)))
	var h_px: float = float(int(cfg.get("height_tiles", 14)) * int(cfg.get("tile_size", 32)))
	ambience_particles.position = Vector2(w_px * 0.5, h_px * 0.5)
	ambience_particles.emission_rect_extents = Vector2(w_px * 0.48, h_px * 0.48)
	_sync_ambience_palette(DataManager.town.time_of_day(GameState.day_minute()) == "night")
	ambience_particles.emitting = true


func _unshaded_material() -> CanvasItemMaterial:
	if _glow_material == null:
		_glow_material = CanvasItemMaterial.new()
		_glow_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _glow_material


func _sync_ambience_palette(night: bool) -> void:
	_ambience_night = night
	if _ambience_mode.is_empty():
		return
	if _ambience_mode == "snow":
		ambience_particles.material = null
		ambience_particles.direction = Vector2(0.32, 1.0)
		ambience_particles.spread = 28.0
		ambience_particles.amount = 108
		ambience_particles.initial_velocity_min = 16.0
		ambience_particles.initial_velocity_max = 32.0
		ambience_particles.scale_amount_min = 1.5
		ambience_particles.scale_amount_max = 3.0
		ambience_particles.color = Color(0.97, 0.99, 1.0, 0.87)
	elif _ambience_mode == "sea_breeze":
		ambience_particles.material = null
		ambience_particles.direction = Vector2(0.88, -0.18)
		ambience_particles.spread = 24.0
		ambience_particles.amount = 48
		ambience_particles.initial_velocity_min = 14.0
		ambience_particles.initial_velocity_max = 28.0
		ambience_particles.scale_amount_min = 1.5
		ambience_particles.scale_amount_max = 3.1
		ambience_particles.color = Color(0.72, 0.90, 1.0, 0.58) if night else Color(0.86, 0.97, 1.0, 0.66)
	elif _ambience_mode == "fireflies":
		ambience_particles.material = _unshaded_material()
		ambience_particles.direction = Vector2(0.08, -1.0)
		ambience_particles.spread = 110.0
		ambience_particles.amount = 64 if night else 46
		ambience_particles.initial_velocity_min = 4.0
		ambience_particles.initial_velocity_max = 13.0
		ambience_particles.scale_amount_min = 2.0
		ambience_particles.scale_amount_max = 3.8
		ambience_particles.color = Color(0.70, 1.0, 0.54, 0.94) if night else Color(0.86, 1.0, 0.64, 0.78)
	elif _ambience_mode == "sand_drift":
		ambience_particles.material = null
		ambience_particles.direction = Vector2(1.0, 0.14)
		ambience_particles.spread = 16.0
		ambience_particles.amount = 74
		ambience_particles.initial_velocity_min = 24.0
		ambience_particles.initial_velocity_max = 46.0
		ambience_particles.scale_amount_min = 1.4
		ambience_particles.scale_amount_max = 2.8
		ambience_particles.color = Color(0.82, 0.78, 0.68, 0.48) if night else Color(0.98, 0.86, 0.58, 0.64)
	elif _ambience_mode == "star_motes":
		ambience_particles.material = _unshaded_material()
		ambience_particles.direction = Vector2(0.0, -1.0)
		ambience_particles.spread = 68.0
		ambience_particles.amount = 68
		ambience_particles.initial_velocity_min = 6.0
		ambience_particles.initial_velocity_max = 18.0
		ambience_particles.scale_amount_min = 1.8
		ambience_particles.scale_amount_max = 3.6
		ambience_particles.color = Color(0.96, 0.88, 0.68, 0.84) if _room_id in ["room_wind_eye_tower", "room_nightwatch_hall"] else Color(0.76, 0.90, 1.0, 0.92)
	elif _ambience_mode == "wind_petals" and _outdoor and night:
		ambience_particles.material = _unshaded_material()
		ambience_particles.direction = Vector2(0.15, -1.0)
		ambience_particles.spread = 95.0
		ambience_particles.amount = 42
		ambience_particles.initial_velocity_min = 4.0
		ambience_particles.initial_velocity_max = 12.0
		ambience_particles.scale_amount_min = 2.0
		ambience_particles.scale_amount_max = 3.5
		ambience_particles.color = Color(0.95, 1.0, 0.56, 0.92)
	elif _ambience_mode == "wind_petals":
		ambience_particles.material = null
		ambience_particles.direction = Vector2(1.0, 0.35)
		ambience_particles.spread = 28.0
		ambience_particles.amount = 52
		ambience_particles.initial_velocity_min = 10.0
		ambience_particles.initial_velocity_max = 22.0
		ambience_particles.scale_amount_min = 1.5
		ambience_particles.scale_amount_max = 3.0
		ambience_particles.color = Color(1.0, 0.96, 0.80, 0.72)
	elif _ambience_region == "red_canyon" and _room_id in ["room_copper_forge", "room_ember_hall"]:
		ambience_particles.material = _unshaded_material()
		ambience_particles.direction = Vector2(0.18, -1.0)
		ambience_particles.spread = 48.0
		ambience_particles.amount = 44 if _room_id == "room_ember_hall" else 24
		ambience_particles.initial_velocity_min = 8.0
		ambience_particles.initial_velocity_max = 22.0
		ambience_particles.scale_amount_min = 1.5
		ambience_particles.scale_amount_max = 3.0
		ambience_particles.color = Color(1.0, 0.64, 0.24, 0.86)
	else:
		ambience_particles.material = null
		ambience_particles.direction = Vector2(1.0, 0.35)
		ambience_particles.spread = 28.0
		ambience_particles.amount = 24
		ambience_particles.initial_velocity_min = 3.0
		ambience_particles.initial_velocity_max = 8.0
		ambience_particles.scale_amount_min = 1.5
		ambience_particles.scale_amount_max = 3.0
		ambience_particles.color = Color(1.0, 0.94, 0.72, 0.55)


func _spawn_interactables(list: Array) -> void:
	for raw: Variant in list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cfg: Dictionary = raw
		var inst: Interactable = INTERACTABLE_SCENE.instantiate() as Interactable
		inst.name = "Obj_" + String(cfg.get("id", "unknown"))
		inst.position = MapGeometry.vector(cfg.get("pos"))
		inst.setup_from_room_config(cfg)
		entities_layer.add_child(inst)


func _away_on_duty(cfg: Dictionary) -> bool:
	return cfg.has("absent_after") and GameState.has_flag(cfg.absent_after) and not GameState.has_flag(cfg.return_after)


func _spawn_npcs(list: Array) -> void:
	for raw: Variant in list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cfg: Dictionary = raw
		if DataManager.town.speed(cfg.npc_id) > 0.0:
			_town_cast.append(cfg)
		elif _away_on_duty(cfg):
			continue
		elif cfg.has("pace_x"):
			var patrol := TownPatrol.new(_add_npc(cfg))
			patrol.pace(cfg.pace_x)
			_patrols[cfg.npc_id] = patrol
		else:
			_add_npc(cfg)
	_town_cast.append_array(DataManager.town.visitors(_room_id))


func _add_npc(cfg: Dictionary) -> Interactable:
	var inst: Interactable = INTERACTABLE_SCENE.instantiate() as Interactable
	inst.name = "Npc_" + String(cfg.npc_id)
	inst.position = MapGeometry.vector(cfg.pos)
	inst.setup_from_room_config(cfg, DataManager.npcs.get(cfg.npc_id, {}))
	entities_layer.add_child(inst)
	return inst


func _advance_sky(delta: float) -> void:
	var minute: float = fposmod(GameState.world_minutes, GameConstants.DAY_MINUTES)
	if _fade >= 1.0 and is_zero_approx(minute - _last_minute):
		return
	_last_minute = minute
	var sky: Dictionary = DataManager.town.sky(minute)
	_fade = minf(1.0, _fade + delta / 1.5)
	var weight: float = smoothstep(0.0, 1.0, _fade)
	_tint = _from_tint.lerp(sky.color, weight)
	_sun = _from_sun.lerp(sky.sun, weight)
	if not _outdoor:
		world_modulate.color = _ambient * Color.WHITE.lerp(_tint, DataManager.town.indoor_tint)
		for window: Sprite2D in _window_views:
			window.self_modulate = _tint
		return
	world_modulate.color = _ambient * _tint
	(cloud_shadow_overlay.material as ShaderMaterial).set_shader_parameter("sunlight", _sun)
	var gain: float = lerpf(DataManager.town.night_light_gain, 0.25, _sun.x)
	for entry: Dictionary in _street_lamps:
		entry.lamp.energy = entry.base * gain if entry.lit else 0.0


func _update_town(minute: int, arriving: bool = false) -> void:
	if arriving:
		_fade = 1.0
		_last_minute = -1.0
	elif GameState.ui_mode == GameConstants.UIMode.SHOP:
		_from_tint = _tint
		_from_sun = _sun
		_fade = 0.0
	for entry: Dictionary in _street_lamps:
		entry.lit = entry.keeper.is_empty() or GameState.shop_open(entry.keeper)
	var is_night: bool = DataManager.town.time_of_day(minute) == "night"
	if arriving or is_night != _ambience_night:
		_sync_ambience_palette(is_night)
	_advance_sky(0.0)
	if not DataManager.town.applies(_room_id):
		return
	for id: String in _booths:
		var closed: bool = not GameState.shop_open(id)
		_booths[id].sign.visible = closed
		_booths[id].stall.self_modulate = Color("aaa6ae") if closed else Color.WHITE
	var local_time: float = fposmod(GameState.world_minutes, GameConstants.DAY_MINUTES)
	var reserved: Vector2 = player.position
	if arriving:
		reserved = Vector2.INF
		if GameState.ui_mode == GameConstants.UIMode.SAVE_MENU and GameState.current_room_id == _room_id:
			reserved = MapGeometry.vector(GameState.player_position, Vector2.INF)
	for cfg: Dictionary in _town_cast:
		var id: String = cfg.npc_id
		var shift: Dictionary = DataManager.town.period(id, minute)
		var patrol: TownPatrol = _patrols.get(id)
		if shift.get("room") != _room_id or _away_on_duty(cfg):
			if patrol != null:
				patrol.actor.hide()
				patrol.actor.queue_free()
				_patrols.erase(id)
			continue
		if patrol == null:
			patrol = TownPatrol.new(_add_npc(cfg))
			_patrols[id] = patrol
		if patrol.start != int(shift.start) or GameState.ui_mode == GameConstants.UIMode.SHOP:
			patrol.begin(shift, local_time, reserved)


func _physics_process(delta: float) -> void:
	if not GameState.can_player_move():
		return
	for id: String in _patrols:
		var patrol: TownPatrol = _patrols[id]
		patrol.advance(delta, player.position)
	for marker: FieldEnemy in _roamers:
		marker.advance(delta, player.position)


func _spawn_encounters(list: Array) -> void:
	for cfg: Dictionary in list:
		if cfg.has("patrol") and cfg.has("requires_flag") and not GameState.has_flag(cfg.requires_flag):
			continue
		var encounter: Dictionary = DataManager.get_encounter(cfg.id)
		if encounter.is_empty() or (not cfg.has("patrol") and not GameState.encounter_ready(cfg.id)):
			continue
		var marker: FieldEnemy = ENEMY_SCENE.instantiate() as FieldEnemy
		marker.name = "Enemy_" + String(cfg.id)
		entities_layer.add_child(marker)
		marker.setup(cfg, encounter)
		if encounter.get("story", {}).get("roadside", false):
			_park_convoy(marker, encounter.story)
		if cfg.has("patrol"):
			_roamers.append(marker)


func _park_convoy(marker: FieldEnemy, story: Dictionary) -> void:
	var scene: Dictionary = DataManager.get_dialogue(story.intro)
	if not scene.has("staging"):
		return
	_convoy = Node2D.new()
	_convoy.name = "Roadside"
	_convoy.y_sort_enabled = true
	_convoy.position = MapGeometry.vector(DataManager.rooms.get(_room_id, {}).get("encounter_stage_offset"))
	_convoy.position -= marker.position
	marker.add_child(_convoy)
	_populate_stage(_convoy, scene.staging, true)
	if GameState.has_flag(story.intro_flag):
		for line: Dictionary in scene.lines:
			var targets: Dictionary = line.get("motion", {})
			for actor: Node2D in _convoy.get_children():
				if targets.has(String(actor.name)):
					actor.position = MapGeometry.vector(targets[String(actor.name)])


func _spawn_portals(list: Array) -> void:
	for raw: Variant in list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cfg: Dictionary = raw
		var portal: MapPortal = PORTAL_SCENE.instantiate() as MapPortal
		portal.name = "Portal_" + String(cfg.get("id", "door"))
		portal.position = MapGeometry.vector(cfg.get("pos"))
		portals_layer.add_child(portal)
		portal.setup_from_config(cfg)


func landing_error(point: Vector2, check_enemies: bool) -> String:
	if not point.is_finite() or not _bounds.has_point(point):
		return "超出地图范围"
	var pose: Transform2D = player.global_transform
	pose.origin = map_root.to_global(point)
	if player.test_move(pose, Vector2.ZERO, null, 0.001, true):
		return "与实体或墙体重叠"
	var body: CollisionShape2D = player.body_shape
	var feet: Transform2D = pose * body.transform
	for door: MapPortal in portals_layer.get_children():
		if body.shape.collide(feet, door.shape_node.shape, door.shape_node.global_transform):
			return "与传送门重叠"
	if check_enemies:
		for enemy: Node in entities_layer.get_children():
			if enemy is FieldEnemy and body.shape.collide(feet, enemy.hitbox.shape, enemy.hitbox.global_transform):
				return "与怪物重叠"
	return ""


func restore_player(xy: Array, direction: String) -> bool:
	var point: Vector2 = MapGeometry.vector(xy, Vector2.INF)
	var valid: bool = landing_error(point, false).is_empty()
	if valid:
		player.reset_trail(point)
	player.restore_facing(direction)
	_set_follower()
	player.camera.reset_smoothing()
	return valid
