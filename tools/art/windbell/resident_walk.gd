extends RefCounted

const HEM := {
	"uncle_ba": 52, "roland": 48, "postman_joe": 51, "mayor_barton": 51,
	"lina": 49, "tov": 52, "mira": 54, "finn": 48, "brann": 51,
	"nella": 54, "orio": 52, "bess": 54, "iris": 56, "soren": 50,
	"maud": 54, "wade": 51, "piper": 50, "bert": 51, "kip": 50,
	"dolly": 52, "rowan": 51, "violet": 54, "tarek": 53, "lew": 51
}
const INK := Color("28182a")


static func sheet(stills: Image, id: String) -> Image:
	var output := Image.create_empty(64 * 13, 256, false, Image.FORMAT_RGBA8)
	output.blit_rect(stills, Rect2i(0, 0, 64, 256), Vector2i.ZERO)
	for row: int in 3:
		var model: Image = stills.get_region(Rect2i(0, row * 64, 64, 64))
		for i: int in 12:
			var pose: Image = _pose(model, id, row, i)
			output.blit_rect(pose, Rect2i(0, 0, 64, 64), Vector2i(64 + i * 64, row * 64))
			if row == 1:
				pose.flip_x()
				output.blit_rect(pose, Rect2i(0, 0, 64, 64), Vector2i(64 + i * 64, 192))
	return output


static func _pose(model: Image, id: String, row: int, i: int) -> Image:
	var pose := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	var phase: float = i * TAU / 12.0
	var rise: int = roundi(1.6 * absf(sin(phase)))
	var sway: int = 0 if row == 1 else roundi(sin(phase))
	var hem: int = HEM[id]
	var coat: int = 54 if row == 2 and id == "roland" else hem
	var boot: Color = Color("893f29")
	if id == "roland":
		boot = Color("a49ac2")
	elif id in ["lina", "finn", "piper", "dolly", "kip"]:
		boot = Color("ac5739")
	for y: int in range(53, 61):
		for x: int in range(19, 46):
			if Vector2((x - 32) / 13.0, (y - 57) / 3.6).length_squared() <= 1.0:
				pose.set_pixel(x, y, Color("22192360"))
	for leg: int in 2:
		var beat: int = (i + 6 * leg) % 12
		var stride: float = beat - 3.0 if beat <= 6 else 3.0 * cos(beat * PI / 6.0 - PI)
		var lift: int = roundi(maxf(0.0, -sin(beat * PI / 6.0)) * 3.0)
		var side: int = 1 if leg == 0 else -1
		var shoe: Color = boot.darkened(0.32 if row == 1 and leg == 0 else 0.0)
		if row == 1:
			_profile_leg(pose, model, roundi(stride * 2), lift, shoe, rise, coat, leg == 0)
		else:
			var depth: int = roundi(stride * (1.0 if row == 2 else -1.0))
			_front_leg(pose, model, side, depth, lift, shoe, coat)
	for y: int in range(1, 60):
		for x: int in range(2, 62):
			var dx: int = sway
			var dy: int = -rise
			var swing: float = clampf((y - 32) / 11.0, 0.0, 1.0)
			var edge: int = coat
			if row == 1:
				var sleeve: float = clampf((49 - y) / 5.0, 0.0, 1.0)
				dx = roundi(-3.0 * cos(phase) * swing * sleeve * clampf((40 - x) / 6.0, 0.0, 1.0))
			elif absi(x - 32) > 7:
				dy += roundi(signf(x - 32) * cos(phase) * swing * clampf((50 - y) / 4.0, 0.0, 1.0))
			if id == "roland" and (x > 37 or (row == 0 and x < 24)):
				edge = 56
			if y >= 50 and absi(x - 32) > 4:
				dy -= roundi(sin(phase) * signf(x - 32))
			if y - dy >= edge or y - dy < 0 or x - dx < 0:
				continue
			var pixel: Color = model.get_pixel(x - dx, y - dy)
			if pixel.a > 0.45:
				pose.set_pixel(x, y, pixel)
	if id == "mayor_barton":
		var cane: int = 23 if row != 2 else 41
		var grip := Vector2i(cane + sway, 43 - rise)
		if row == 1:
			grip.x = 24 - roundi(cos(phase) * 3.0)
		var tip := Vector2i(cane + roundi(cos(phase) * 2), 58)
		_line(pose, grip, tip, 1, INK)
		_line(pose, grip, tip, 0, Color("8a5227"))
	return pose


static func _line(dst: Image, a: Vector2i, b: Vector2i, radius: int, color: Color) -> void:
	var steps: int = maxi(1, ceili(a.distance_to(b)))
	for j: int in range(steps + 1):
		var center := Vector2i(Vector2(a).lerp(Vector2(b), float(j) / steps).round())
		dst.fill_rect(Rect2i(center - Vector2i.ONE * radius, Vector2i.ONE * (1 + radius * 2)), color)


static func _profile_leg(dst: Image, model: Image, reach: int, lift: int, color: Color, rise: int, hem: int, far: bool) -> void:
	var hip := Vector2i(32, 46 - rise)
	var knee := Vector2i(32 + roundi(reach * 0.55) - lift, 51 - lift)
	var heel := Vector2i(32 + reach, 55 - lift)
	_line(dst, hip, knee, 3, INK)
	_line(dst, knee, heel, 2, INK)
	_line(dst, hip, knee, 2, color.darkened(0.5))
	_line(dst, knee, heel, 1, color.darkened(0.2))
	if hem <= 53:
		_boot(dst, model, Rect2i(23, 53, 14, 6), Vector2i(reach, -lift), far)
	else:
		_slipper(dst, heel, color, true)


static func _boot(dst: Image, model: Image, area: Rect2i, offset: Vector2i, far: bool) -> void:
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var pixel: Color = model.get_pixel(x, y)
			if pixel.a > 0.54:
				dst.set_pixelv(Vector2i(x, y) + offset, pixel.darkened(0.28 if far else 0.0))


static func _slipper(dst: Image, heel: Vector2i, color: Color, profile: bool) -> void:
	var x: int = heel.x - (5 if profile else 3)
	var y: int = heel.y
	var w: int = 8 if profile else 7
	dst.fill_rect(Rect2i(x, y, w, 3), INK)
	dst.fill_rect(Rect2i(x + 1, y - 1, w - 2, 5), INK)
	dst.fill_rect(Rect2i(x + 1, y, w - 2, 2), color)
	dst.fill_rect(Rect2i(x + 2, y, 2, 1), color.lightened(0.28))


static func _front_leg(dst: Image, model: Image, side: int, depth: int, lift: int, color: Color, hem: int) -> void:
	var x: int = 32 + 4 * side
	var travel: int = clampi(depth - lift, -4, 2)
	var toe := Vector2i(x, 55 + travel)
	_line(dst, Vector2i(x, 46), toe, 2, INK)
	_line(dst, Vector2i(x, 46), toe, 1, color.darkened(0.35))
	if hem <= 53:
		_boot(dst, model, Rect2i(x - 4, 52, 8, 7), Vector2i(0, travel), depth < 0)
	else:
		_slipper(dst, toe, color, false)
