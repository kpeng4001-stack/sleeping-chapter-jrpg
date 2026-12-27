extends RefCounted

const HEM := {
	"viola": 69, "saen": 69, "moss": 69,
	"uncle_ba": 65, "roland": 60, "postman_joe": 64, "mayor_barton": 64,
	"lina": 61, "tov": 65, "mira": 68, "finn": 60, "brann": 64,
	"nella": 68, "orio": 65, "bess": 68, "iris": 70, "soren": 63,
	"maud": 68, "wade": 64, "piper": 63, "bert": 64, "kip": 63,
	"dolly": 65, "rowan": 64, "violet": 68, "tarek": 66, "lew": 64
}
const INK := Color("28182a")


static func sheet(stills: Image, id: String) -> Image:
	var output := Image.create_empty(80 * 13, 320, false, Image.FORMAT_RGBA8)
	output.blit_rect(stills, Rect2i(0, 0, 80, 320), Vector2i.ZERO)
	for row: int in 3:
		var model: Image = stills.get_region(Rect2i(0, row * 80, 80, 80))
		for i: int in 12:
			var pose: Image = _pose(model, id, row, i)
			output.blit_rect(pose, Rect2i(0, 0, 80, 80), Vector2i(80 + i * 80, row * 80))
			if row == 1:
				pose.flip_x()
				output.blit_rect(pose, Rect2i(0, 0, 80, 80), Vector2i(80 + i * 80, 240))
	return output


static func _pose(model: Image, id: String, row: int, i: int) -> Image:
	var pose := Image.create_empty(80, 80, false, Image.FORMAT_RGBA8)
	var phase: float = i * TAU / 12.0
	var rise: int = roundi(2.0 * absf(sin(phase)))
	var sway: int = 0 if row == 1 else roundi(sin(phase))
	var hem: int = HEM[id]
	var coat: int = 68 if row == 2 and id == "roland" else hem
	var boot: Color = Color("893f29")
	if id == "roland":
		boot = Color("a49ac2")
	elif id in ["lina", "finn", "piper", "dolly", "kip"]:
		boot = Color("ac5739")
	for y: int in range(66, 77):
		for x: int in range(24, 57):
			if Vector2((x - 40) / 16.0, (y - 71) / 5.0).length_squared() <= 1.0:
				pose.set_pixel(x, y, Color("22192360"))
	for leg: int in 2:
		var beat: int = (i + 6 * leg) % 12
		var stride: float = beat - 3.0 if beat <= 6 else 3.0 * cos(beat * PI / 6.0 - PI)
		var lift: int = roundi(maxf(0.0, -sin(beat * PI / 6.0)) * 4.0)
		var side: int = 1 if leg == 0 else -1
		var shoe: Color = boot.darkened(0.32 if row == 1 and leg == 0 else 0.0)
		if row == 1:
			_profile_leg(pose, model, roundi(stride * 2.5), lift, shoe, rise, coat, leg == 0)
		else:
			var depth: int = roundi(stride * (1.0 if row == 2 else -1.0))
			_front_leg(pose, model, side, depth, lift, shoe, coat)
	for y: int in range(1, 75):
		for x: int in range(2, 78):
			var dx: int = sway
			var dy: int = -rise
			var swing: float = clampf((y - 40) / 14.0, 0.0, 1.0)
			var edge: int = coat
			if row == 1:
				var sleeve: float = clampf((61 - y) / 6.0, 0.0, 1.0)
				dx = roundi(-4.0 * cos(phase) * swing * sleeve * clampf((50 - x) / 8.0, 0.0, 1.0))
			elif absi(x - 40) > 9:
				dy += roundi(signf(x - 40) * cos(phase) * swing * clampf((63 - y) / 5.0, 0.0, 1.0))
			if id == "roland" and (x > 46 or (row == 0 and x < 30)):
				edge = 70
			if y >= 63 and absi(x - 40) > 5:
				dy -= roundi(sin(phase) * signf(x - 40))
			if y - dy >= edge or y - dy < 0 or x - dx < 0:
				continue
			var pixel: Color = model.get_pixel(x - dx, y - dy)
			if pixel.a > 0.45:
				pose.set_pixel(x, y, pixel)
	if id == "mayor_barton":
		var cane: int = 29 if row != 2 else 51
		var grip := Vector2i(cane + sway, 54 - rise)
		if row == 1:
			grip.x = 30 - roundi(cos(phase) * 3.0)
		var tip := Vector2i(cane + roundi(cos(phase) * 2), 73)
		_line(pose, grip, tip, 1, INK)
		_line(pose, grip, tip, 0, Color("8a5227"))
	return pose


static func _line(dst: Image, a: Vector2i, b: Vector2i, radius: int, color: Color) -> void:
	var steps: int = maxi(1, ceili(a.distance_to(b)))
	for j: int in range(steps + 1):
		var center := Vector2i(Vector2(a).lerp(Vector2(b), float(j) / steps).round())
		dst.fill_rect(Rect2i(center - Vector2i.ONE * radius, Vector2i.ONE * (1 + radius * 2)), color)


static func _profile_leg(dst: Image, model: Image, reach: int, lift: int, color: Color, rise: int, hem: int, far: bool) -> void:
	var hip := Vector2i(40, 58 - rise)
	var knee := Vector2i(40 + roundi(reach * 0.55) - lift, 64 - lift)
	var heel := Vector2i(40 + reach, 69 - lift)
	_line(dst, hip, knee, 3, INK)
	_line(dst, knee, heel, 2, INK)
	_line(dst, hip, knee, 2, color.darkened(0.5))
	_line(dst, knee, heel, 1, color.darkened(0.2))
	if hem <= 66:
		_boot(dst, model, Rect2i(29, 66, 18, 8), Vector2i(reach, -lift), far)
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
	var x: int = 40 + 5 * side
	var travel: int = clampi(depth - lift, -4, 2)
	var toe := Vector2i(x, 69 + travel)
	_line(dst, Vector2i(x, 58), toe, 2, INK)
	_line(dst, Vector2i(x, 58), toe, 1, color.darkened(0.35))
	if hem <= 66:
		_boot(dst, model, Rect2i(x - 5, 65, 10, 9), Vector2i(0, travel), depth < 0)
	else:
		_slipper(dst, toe, color, false)
