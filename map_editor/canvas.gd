extends Control

signal changed
signal selected(index: int)
signal sampled(symbol: String)
signal pointer(text: String)

const LAYERS := ["ground_grid", "wall_grid", "overhead_grid"]
const GROUPS := {
	"ground_grid": "地面", "wall_grid": "墙体", "overhead_grid": "遮挡",
	"interactables": "物件与宝箱", "npcs": "居民", "encounters": "怪物",
	"portals": "传送门", "spawn_points": "出生点", "collision_rects": "碰撞框", "decorations": "装饰"
}
const HISTORY := 60
const GOLD := Color("ffcf67")
const MINT := Color("5bffdc")
const BLOCK := Color("ff46677a")

var world: WorldMap
var room: Dictionary
var base: Dictionary
var group: String = LAYERS[0]
var brush: String
var index: int = -1
var grid: bool
var collisions: bool
var zoom: float = 1.0
var offset: Vector2
var undo: Array[Dictionary] = []
var redo: Array[Dictionary] = []
var _start: Dictionary
var _cursor := Vector2(-1, -1)
var _last_cell := Vector2i(-1, -1)
var _pan: bool
var _grab: Vector2
var _stamp: String
var _drag: bool
var _box: bool
var _first: Vector2


func open(cfg: Dictionary) -> void:
	room = cfg
	base = room.duplicate(true)
	undo.clear()
	redo.clear()
	index = -1
	group = LAYERS[0]
	brush = room.legend.find_key([0, 0]) if room.legend.values().has([0, 0]) else room.ground_grid[0][0]
	refresh()


func refresh() -> void:
	world.build_layout(room, GameConstants.DEFAULT_SPAWN_KEY)
	world.player.camera.enabled = false
	world.player.hide()
	world.follower.hide()
	queue_redraw()


func bounds() -> Vector2:
	return Vector2(room.width_tiles, room.height_tiles) * float(room.tile_size)


func fit() -> void:
	var ratio: Vector2 = (size - Vector2(32, 32)) / bounds()
	zoom = minf(ratio.x, ratio.y)
	offset = ((size - bounds() * zoom) / 2.0).round()
	update_view()


func magnify(factor: float, pivot: Vector2) -> void:
	var next: float = clampf(zoom * factor, 0.12, 5.0)
	offset = (pivot - (pivot - offset) * (next / zoom)).round()
	zoom = next
	update_view()


func update_view() -> void:
	world.get_viewport().canvas_transform = Transform2D(0.0, Vector2.ONE * zoom, 0.0, offset - world.map_root.position * zoom)
	queue_redraw()
	pointer.emit("%d%%   ·   %d × %d 格" % [roundi(zoom * 100), room.width_tiles, room.height_tiles])


func begin() -> void:
	_start = room.duplicate(true)


func finish(rebuild: bool = true) -> void:
	if room == _start:
		_start = {}
		return
	undo.append(_start)
	_start = {}
	if undo.size() > HISTORY:
		undo.pop_front()
	redo.clear()
	if rebuild:
		refresh()
	changed.emit()


func step(back: bool) -> void:
	var stack: Array[Dictionary] = undo if back else redo
	if stack.is_empty() or _drag:
		return
	var opposite: Array[Dictionary] = redo if back else undo
	opposite.append(room)
	room = stack.pop_back()
	index = mini(index, entries().size() - 1)
	refresh()
	changed.emit()


func entries() -> Array:
	if group == "spawn_points":
		return room.spawn_points.values()
	if group in LAYERS:
		return []
	return room.get(group, [])


func point(i: int) -> Vector2:
	if group == "spawn_points":
		return MapGeometry.vector(entries()[i])
	if group == "collision_rects":
		var rect: Array = room.collision_rects[i]
		return Vector2(rect[0], rect[1]) + Vector2(rect[2], rect[3]) * 0.5
	return MapGeometry.vector(room[group][i].pos)


func move_entry(pos: Vector2) -> void:
	var p: Vector2 = pos.round().clamp(Vector2.ZERO, bounds() - Vector2.ONE)
	var pair: Array = [int(p.x), int(p.y)]
	if group == "spawn_points":
		var key: String = room.spawn_points.keys()[index]
		room.spawn_points[key] = pair
		if key == GameConstants.DEFAULT_SPAWN_KEY:
			room.player_spawn = pair.duplicate()
	elif group == "collision_rects":
		var rect: Array = room.collision_rects[index]
		var span := Vector2(rect[2], rect[3])
		p = (p - span * 0.5).floor().clamp(Vector2.ZERO, bounds() - span)
		rect[0] = int(p.x)
		rect[1] = int(p.y)
	else:
		room[group][index].pos = pair
	queue_redraw()


func paint(cell: Vector2i, symbol: String) -> void:
	var rows: Array = room[group]
	if rows.is_empty():
		if room.legend[symbol] == null:
			return
		rows.resize(int(room.height_tiles))
		rows.fill(String(room.legend.find_key(null)).repeat(int(room.width_tiles)))
	var row: String = rows[cell.y]
	if row[cell.x] == symbol:
		return
	rows[cell.y] = row.left(cell.x) + symbol + row.substr(cell.x + 1)
	var layer: TileMapLayer = [world.ground_layer, world.wall_layer, world.overhead_layer][LAYERS.find(group)]
	var tile: Variant = room.legend[symbol]
	if tile == null:
		layer.erase_cell(cell)
	else:
		layer.set_cell(cell, 0, Vector2i(tile[0], tile[1]))


func _stroke(cell: Vector2i) -> void:
	var span: Vector2i = (cell - _last_cell).abs()
	var count: int = maxi(span.x, span.y)
	for i: int in range(count + 1):
		paint(Vector2i(Vector2(_last_cell).lerp(Vector2(cell), float(i) / maxi(count, 1)).round()), _stamp)
	_last_cell = cell


func _hit() -> int:
	var best: int = -1
	var distance: float = 13.0 / zoom
	for i: int in range(entries().size()):
		var d: float = _cursor.distance_to(point(i))
		if d < distance:
			distance = d
			best = i
	return best


func _press(button: InputEventMouseButton, cell: Vector2i) -> void:
	if group in LAYERS:
		if button.alt_pressed:
			sampled.emit(room[group][cell.y][cell.x] if not room[group].is_empty() else room.legend.find_key(null))
			return
		_stamp = brush if button.button_index == MOUSE_BUTTON_LEFT else room.legend.find_key(null)
		_last_cell = cell
		begin()
		_stroke(cell)
	else:
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		var hit: int = _hit()
		_box = group == "collision_rects" and (hit == -1 or button.shift_pressed)
		if _box:
			_first = _cursor.floor()
		elif hit >= 0:
			index = hit
			selected.emit(index)
			_grab = point(index) - _cursor
		elif index >= 0:
			_grab = Vector2.ZERO
		else:
			return
		begin()
		if not _box and hit == -1:
			move_entry(_cursor)
	_drag = true


func _release() -> void:
	_drag = false
	if _box:
		var end: Vector2 = _cursor.round().clamp(Vector2.ZERO, bounds())
		var rect: Rect2 = Rect2(_first, end - _first).abs()
		if rect.has_area():
			var boxes: Array = room.get_or_add(group, [])
			boxes.append([int(rect.position.x), int(rect.position.y), int(rect.size.x), int(rect.size.y)])
			index = boxes.size() - 1
	_box = false
	finish(group not in LAYERS)


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse or room.is_empty():
		return
	var mouse: InputEventMouse = event
	_cursor = (mouse.position - offset) / zoom
	var cell := Vector2i((_cursor / float(room.tile_size)).floor())
	var inside: bool = Rect2(Vector2.ZERO, bounds()).has_point(_cursor)
	queue_redraw()
	if mouse is InputEventMouseMotion:
		if _pan:
			offset += (mouse as InputEventMouseMotion).relative
			update_view()
		elif _drag and inside:
			if group in LAYERS:
				_stroke(cell)
			elif not _box:
				move_entry(_cursor + _grab)
		if inside:
			pointer.emit("%d%%    格 %d, %d    像素 %d, %d" % [roundi(zoom * 100), cell.x, cell.y, _cursor.x, _cursor.y])
		return
	var button := mouse as InputEventMouseButton
	if button.button_index == MOUSE_BUTTON_MIDDLE:
		_pan = button.pressed
	elif button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if button.pressed:
			magnify(1.25 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8, mouse.position)
	elif button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if button.pressed and inside and not _drag:
			_press(button, cell)
		elif not button.pressed and _drag:
			_release()


func _draw() -> void:
	if room.is_empty():
		return
	draw_set_transform(offset, 0.0, Vector2.ONE * zoom)
	var span: Vector2 = bounds()
	var unit: float = room.tile_size
	if grid:
		for i: int in range(int(room.width_tiles)):
			draw_line(Vector2(i * unit, 0), Vector2(i * unit, span.y), Color("14233960"))
		for i: int in range(int(room.height_tiles)):
			draw_line(Vector2(0, i * unit), Vector2(span.x, i * unit), Color("14233960"))
	draw_rect(Rect2(Vector2.ZERO, span), Color("a3d4ce"), false, 1.0 / zoom)
	if collisions or group == "collision_rects":
		_draw_solids()
	if group in LAYERS and Rect2(Vector2.ZERO, span).has_point(_cursor):
		draw_rect(Rect2((_cursor / unit).floor() * unit, Vector2.ONE * unit), GOLD, false, 2.0 / zoom)
	for i: int in range(entries().size()):
		var p: Vector2 = point(i)
		var color: Color = GOLD if i == index else MINT
		if group in ["encounters", "portals"]:
			var extent: Vector2 = MapGeometry.vector(room[group][i].size)
			draw_rect(Rect2(p - extent * 0.5, extent), color, false, 2.0 / zoom)
		var radius: float = (7.0 if i == index else 4.0) / zoom
		draw_circle(p, radius + 1.5 / zoom, Color("142339"))
		draw_circle(p, radius, color)
	if _box:
		draw_rect(Rect2(_first, _cursor - _first).abs(), GOLD, false, 2.0 / zoom)


func _draw_solids() -> void:
	var wall: TileMapLayer = world.wall_layer
	for cell: Vector2i in wall.get_used_cells():
		var tile: TileData = wall.get_cell_tile_data(cell)
		if tile == null or wall.tile_set.get_physics_layers_count() == 0:
			continue
		for i: int in range(tile.get_collision_polygons_count(0)):
			var polygon: PackedVector2Array = tile.get_collision_polygon_points(0, i)
			for j: int in range(polygon.size()):
				polygon[j] += wall.map_to_local(cell)
			draw_colored_polygon(polygon, BLOCK)
	for body: StaticBody2D in world.collision_bodies.get_children():
		if not body.is_queued_for_deletion():
			_draw_shape(body.get_child(0) as CollisionShape2D)
	for entity: Node in world.entities_layer.get_children():
		if entity is Interactable and not entity.solid_shape.disabled:
			_draw_shape(entity.solid_shape)


func _draw_shape(shape: CollisionShape2D) -> void:
	var box := shape.shape as RectangleShape2D
	if box != null:
		draw_rect(Rect2(world.map_root.to_local(shape.global_position) - box.size * 0.5, box.size), BLOCK)
