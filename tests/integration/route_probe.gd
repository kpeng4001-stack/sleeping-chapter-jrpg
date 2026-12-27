extends RefCounted

const STEP := 10.0
const MOVES := [Vector2.RIGHT, Vector2.UP, Vector2.DOWN, Vector2.LEFT]

var doors: Array[Rect2] = []
var _world: WorldMap
var _origin: Vector2
var _previous: Dictionary[Vector2, Vector2] = {}


func _init(world: WorldMap) -> void:
	_world = world
	_origin = world.player.position
	for portal: MapPortal in world.portals_layer.get_children():
		doors.append(contact(portal.shape_node))


func contact(target: CollisionShape2D) -> Rect2:
	var body: CollisionShape2D = _world.player.body_shape
	var size: Vector2 = target.shape.size + body.shape.size
	var center: Vector2 = _world.map_root.to_local(target.global_position) - body.position
	return Rect2(center - size * 0.5, size).grow(-0.01)


func _exit(point: Vector2, destination: Vector2) -> bool:
	for rect: Rect2 in doors:
		if rect.has_point(point) and not rect.has_point(destination):
			return true
	return false


func trace(destination: Vector2 = Vector2.INF) -> Array[Vector2]:
	var room: Dictionary = DataManager.rooms[_world._room_id]
	var bounds := Rect2(0.0, 0.0, room.width_tiles * room.tile_size, room.height_tiles * room.tile_size)
	var frontier: Array[Vector2] = [_origin]
	var pose: Transform2D = _world.player.global_transform
	var path: Array[Vector2] = []
	_previous = {_origin: _origin}
	var cursor: int = 0
	while cursor < frontier.size():
		var point: Vector2 = frontier[cursor]
		cursor += 1
		if point.distance_to(destination) <= STEP * 0.71:
			while point != _origin:
				path.push_front(point)
				point = _previous[point]
			break
		pose.origin = _world.map_root.to_global(point)
		for direction: Vector2 in MOVES:
			var offset: Vector2 = direction * STEP
			var next: Vector2 = point + offset
			if _previous.has(next) or not bounds.has_point(next) or _world.player.test_move(pose, offset, null, 0.001, true):
				continue
			_previous[next] = point
			if not _exit(next, destination):
				frontier.append(next)
	return path


func within(box: Rect2) -> Array[Vector2]:
	var matches: Array[Vector2] = []
	var first: Vector2 = ((box.position - _origin) / STEP).ceil() * STEP + _origin
	for x: int in ceili(box.size.x / STEP) + 1:
		for y: int in ceili(box.size.y / STEP) + 1:
			var point: Vector2 = first + Vector2(x, y) * STEP
			if box.has_point(point) and _previous.has(point):
				matches.append(point)
	return matches


func connected(spot: Vector2) -> bool:
	var pose: Transform2D = _world.player.global_transform
	pose.origin = _world.map_root.to_global(spot)
	for point: Vector2 in within(Rect2(spot - 2.0 * STEP * Vector2.ONE, 4.0 * STEP * Vector2.ONE)):
		if not _exit(point, Vector2.INF) and not _world.player.test_move(pose, point - spot, null, 0.001, true):
			return true
	return false


func select(actor: Interactable) -> bool:
	var focus: Vector2 = _world.map_root.to_local(actor.interact_shape.global_position)
	var options: Array[Dictionary] = []
	var player: Player = _world.player
	var sensor := player.interact_sensor.get_node("CollisionShape2D") as CollisionShape2D
	var span: Vector2 = actor.interact_shape.shape.size + Vector2.ONE * sensor.shape.radius * 2.0
	for facing: String in GameConstants.FACING_VECTORS:
		var offset: Vector2 = GameConstants.FACING_VECTORS[facing] * GameConstants.PLAYER_SENSOR_DISTANCE
		offset.y += GameConstants.PLAYER_SENSOR_OFFSET_Y
		var aim: Vector2 = focus - offset
		for point: Vector2 in within(Rect2(aim - span * 0.5, span)):
			if not _exit(point, Vector2.INF):
				options.append({"point": point, "facing": facing, "distance": aim.distance_squared_to(point)})
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	for option: Dictionary in options:
		player.position = option.point
		player.restore_facing(option.facing)
		await _world.get_tree().physics_frame
		await _world.get_tree().physics_frame
		player._refresh_interact_target()
		if player.get_current_target_summary().get("id") == actor.interactable_id:
			return true
	return false
