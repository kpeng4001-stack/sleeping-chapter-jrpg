class_name WorldMap
extends Node2D

const INTERACTABLE_SCENE: PackedScene = preload("res://scenes/entities/interactable.tscn")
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

var _window_views: Array[Sprite2D] = []
var _street_lamps: Array[Dictionary] = []
var _booths: Dictionary = {}
var _town_cast: Array[Dictionary] = []
var _patrols: Dictionary = {}
var _roamers: Array[FieldEnemy] = []
var _room_id: String
var _ambient: Color
var _bridge: Dictionary = {}
var _convoy: Node2D
var _stage: Node2D
var _camera_home: Vector2
var _rotating_props: Array[Dictionary] = []


func _ready() -> void:
	EventBus.town_minute_changed.connect(_update_town)
	EventBus.state_changed.connect(_update_bridge)
	EventBus.stage_motion.connect(_move_stage)
	EventBus.dialogue_requested.connect(_stage_dialogue)
	EventBus.dialogue_finished.connect(_clear_stage)
	map_root.scale = Vector2.ONE
	load_room(GameState.current_room_id, GameConstants.DEFAULT_SPAWN_KEY)


func _stage_dialogue(payload: Dictionary) -> void:
	var config: Dictionary = payload.get("staging", {})
	if config.is_empty():
		return
	var offset: Vector2 = MapGeometry.vector(payload.get("stage_offset"))
	if is_instance_valid(_convoy):
		_convoy.hide()
	_stage = Node2D.new()
	_stage.position = offset
	_stage.y_sort_enabled = true
	_stage.z_index = 1
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_root.add_child(_stage)
	_populate_stage(_stage, config)
	player.anim_sprite.hide()
	follower.anim_sprite.hide()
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
		var figure := AnimatedSprite2D.new()
		figure.name = actor.id
		figure.sprite_frames = DataManager.load_sprite_frames(source.sprite_frames)
		figure.position = MapGeometry.vector(actor.pos)
		figure.offset = player.anim_sprite.position
		figure.play("idle_" + String(actor.facing))
		group.add_child(figure)


func _move_stage(targets: Dictionary) -> void:
	if _stage == null:
		return
	for key: String in targets:
		var point: Vector2 = MapGeometry.vector(targets[key])
		if key == "camera":
			player.camera.position = point + _stage.position - player.position
			player.camera.reset_smoothing()
			continue
		var actor: Node2D = _stage.get_node_or_null(key) as Node2D
		if actor == null:
			continue
		var move: Tween = actor.create_tween()
		if actor is AnimatedSprite2D and DataManager.npcs.has(key):
			var origin: Vector2 = actor.position
			move.tween_method(_step_resident.bind(actor, origin, point), 0.0, 1.0, 0.65).set_trans(Tween.TRANS_SINE)
			continue
		if actor is AnimatedSprite2D:
			var direction: String = "left" if actor.position.x > point.x else "right"
			var walk: String = "walk_" + direction
			if actor.sprite_frames.has_animation(walk):
				actor.play(walk)
				move.finished.connect(actor.play.bind("idle_" + direction))
		move.tween_property(actor, "position", point, 0.65).set_trans(Tween.TRANS_SINE)


func _step_resident(t: float, actor: AnimatedSprite2D, origin: Vector2, point: Vector2) -> void:
	actor.position = origin.lerp(point, t)
	TownPatrol.step(actor, point - origin, actor.position.distance_to(origin))
	if is_equal_approx(t, 1.0):
		actor.play(actor.animation.replace("walk_", "idle_"))


func _clear_stage(_meta: Dictionary) -> void:
	if _stage == null:
		return
	if is_instance_valid(_convoy):
		_convoy.show()
	_stage.hide()
	_stage.queue_free()
	_stage = null
	player.anim_sprite.show()
	follower.anim_sprite.show()
	player.camera.position = _camera_home
	player.camera.reset_smoothing()


func _process(delta: float) -> void:
	for entry in _rotating_props:
		var node: Node2D = entry["node"] as Node2D
		if is_instance_valid(node):
			node.rotation += float(entry["speed"]) * delta


func load_room(room_id: String, spawn_key: String = GameConstants.DEFAULT_SPAWN_KEY) -> void:
	var cfg: Dictionary = DataManager.get_room(room_id)
	if cfg.is_empty():
		push_error("[WorldMap] Room config not found: %s" % room_id)
		return

	build_layout(cfg, spawn_key)
	GameState.set_current_room(room_id)
	EventBus.room_loaded.emit(room_id)


func build_layout(cfg: Dictionary, spawn_key: String) -> void:
	_clear_dynamic_nodes()
	_room_id = cfg.id
	_bridge = cfg.get("wind_puzzle", {}).get("bridge", {})
	map_root.position = MapGeometry.vector(cfg.get("origin"))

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
		var tileset: TileSet = load(tileset_path) as TileSet if ResourceLoader.exists(tileset_path) else null
		for layer: TileMapLayer in [ground_layer, wall_layer, overhead_layer]:
			layer.tile_set = tileset
		var legend: Dictionary = cfg.get("legend", {})
		_paint_layer(ground_layer, cfg.get("ground_grid", []), legend)
		_paint_layer(wall_layer, cfg.get("wall_grid", []), legend)
		_paint_layer(overhead_layer, cfg.get("overhead_grid", []), legend)

	var tile_size: int = int(cfg.get("tile_size", 32))
	var room_w_px: int = int(cfg.get("width_tiles", 18)) * tile_size
	var room_h_px: int = int(cfg.get("height_tiles", 14)) * tile_size

	_spawn_collision_rects(cfg.get("collision_rects", []))
	_spawn_decorations(cfg.get("decorations", []))
	_spawn_interactables(cfg.get("interactables", []))
	_spawn_npcs(cfg.get("npcs", []))
	_spawn_encounters(cfg.get("encounters", []))
	_spawn_portals(cfg.get("portals", []))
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
	follower.configure_character(GameState.get_follower_id(), player, GameConstants.FOLLOWER_TRAIL_SPACING)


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
	var deck := Sprite2D.new()
	deck.texture = DataManager.load_texture(_bridge.sprite_path)
	deck.position = (Vector2(origin) + Vector2(span) * 0.5) * tile
	deck.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	decor_back_layer.add_child(deck)
	_bridge = {}


func _clear_dynamic_nodes() -> void:
	_rotating_props.clear()
	_street_lamps.clear()
	_booths.clear()
	_window_views.clear()
	_town_cast.clear()
	_patrols.clear()
	_roamers.clear()
	_convoy = null
	for child in entities_layer.get_children():
		if child != player and child != follower:
			if child is Interactable:
				entities_layer.remove_child(child)
			child.queue_free()
	for child in portals_layer.get_children():
		child.queue_free()
	for child in decor_back_layer.get_children():
		child.queue_free()
	for child in decor_front_layer.get_children():
		child.queue_free()
	for child in collision_bodies.get_children():
		child.queue_free()
	for child in lights_layer.get_children():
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
		if _room_id == GameConstants.TOWN_ROOM_ID:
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
		ambience_particles.emitting = false
		return
	var amb_dict: Dictionary = amb
	var mode: String = String(amb_dict.get("particles", ""))
	if mode == "":
		ambience_particles.emitting = false
		return
	var w_px: float = float(int(cfg.get("width_tiles", 18)) * int(cfg.get("tile_size", 32)))
	var h_px: float = float(int(cfg.get("height_tiles", 14)) * int(cfg.get("tile_size", 32)))
	ambience_particles.position = Vector2(w_px * 0.5, h_px * 0.5)
	ambience_particles.emission_rect_extents = Vector2(w_px * 0.48, h_px * 0.48)
	if mode == "wind_petals":
		ambience_particles.amount = 52
		ambience_particles.initial_velocity_min = 10.0
		ambience_particles.initial_velocity_max = 22.0
		ambience_particles.color = Color(1.0, 0.96, 0.80, 0.72)
	else:
		ambience_particles.amount = 24
		ambience_particles.initial_velocity_min = 3.0
		ambience_particles.initial_velocity_max = 8.0
		ambience_particles.color = Color(1.0, 0.94, 0.72, 0.55)
	ambience_particles.emitting = true


func _spawn_interactables(list: Array) -> void:
	for raw: Variant in list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cfg: Dictionary = raw
		var inst: Interactable = INTERACTABLE_SCENE.instantiate() as Interactable
		inst.name = "Obj_" + String(cfg.get("id", "unknown"))
		inst.position = MapGeometry.vector(cfg.get("pos"))
		entities_layer.add_child(inst)
		inst.setup_from_room_config(cfg)


func _spawn_npcs(list: Array) -> void:
	for raw: Variant in list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cfg: Dictionary = raw
		if cfg.has("absent_after") and GameState.has_flag(cfg.absent_after) and not GameState.has_flag(cfg.return_after):
			continue
		if DataManager.town.speed(cfg.npc_id) > 0.0:
			_town_cast.append(cfg)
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
	entities_layer.add_child(inst)
	inst.setup_from_room_config(cfg, DataManager.get_npc(cfg.npc_id))
	return inst


func _update_town(minute: int, arriving: bool = false) -> void:
	if not DataManager.town.applies(_room_id):
		return
	var tint: Color = DataManager.town.sky(minute).color
	if _room_id != GameConstants.TOWN_ROOM_ID:
		for window: Sprite2D in _window_views:
			window.self_modulate = tint * tint
		tint = Color.WHITE.lerp(tint, DataManager.town.indoor_tint)
	else:
		var gain: float = 1.0 + DataManager.town.night_light_gain * (1.0 - tint.g)
		for entry: Dictionary in _street_lamps:
			var lit: bool = entry.keeper.is_empty() or GameState.shop_open(entry.keeper)
			entry.lamp.energy = entry.base * gain if lit else 0.0
		for id: String in _booths:
			var closed: bool = not GameState.shop_open(id)
			_booths[id].sign.visible = closed
			_booths[id].stall.self_modulate = Color("aaa6ae") if closed else Color.WHITE
	world_modulate.color = _ambient * tint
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
		if shift.get("room") != _room_id:
			if patrol != null:
				patrol.actor.hide()
				patrol.actor.queue_free()
				_patrols.erase(id)
			continue
		if patrol == null:
			patrol = TownPatrol.new(_add_npc(cfg))
			_patrols[id] = patrol
		if patrol.start != int(shift.start):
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
	_convoy.position = MapGeometry.vector(DataManager.get_room(_room_id).get("encounter_stage_offset"))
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


func get_player() -> Player:
	return player


func restore_player(xy: Array, direction: String) -> bool:
	var room: Dictionary = DataManager.get_room(GameState.current_room_id)
	var point: Vector2 = MapGeometry.vector(xy, Vector2(-1, -1))
	var bounds: Rect2 = Rect2(0, 0, room.width_tiles * room.tile_size, room.height_tiles * room.tile_size)
	var valid: bool = point.is_finite() and bounds.has_point(point)
	if valid:
		var pose: Transform2D = player.global_transform
		pose.origin = map_root.to_global(point)
		valid = not player.test_move(pose, Vector2.ZERO, null, 0.001, true)
	if valid:
		player.reset_trail(point)
	player.restore_facing(direction)
	follower.configure_character(GameState.get_follower_id(), player, GameConstants.FOLLOWER_TRAIL_SPACING)
	player.camera.reset_smoothing()
	return valid
