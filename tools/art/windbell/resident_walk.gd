extends RefCounted

const IDLE := 4
const STEPS := 16
const PARTY_COLUMNS := IDLE + STEPS * 2
const HEM := {
	"raine": 60, "young_raine": 61, "father": 60, "father_bare": 60, "hilda": 61,
	"amu": 62, "fina": 59, "noah": 63, "kasim": 63, "miye": 61, "mia": 61, "eve": 62,
	"viola": 70, "saen": 69, "moss": 70, "uncle_ba": 65, "roland": 60,
	"postman_joe": 64, "mayor_barton": 64, "lina": 63, "tov": 65, "mira": 70, "finn": 61,
	"brann": 66, "nella": 70, "orio": 67, "bess": 70, "iris": 71, "soren": 63,
	"maud": 70, "wade": 65, "piper": 63, "bert": 64, "kip": 63, "dolly": 65,
	"rowan": 65, "violet": 70, "tarek": 66, "lew": 66
}
const INK := Color("29192a")
const CLOTH := {
	"raine": "343053", "young_raine": "443356", "hilda": "45354b", "fina": "6d3a56",
	"miye": "503051", "mia": "6e3429", "kasim": "392e45", "finn": "46405a", "roland": "9587a2",
	"father": "483556", "father_bare": "483556", "eve": "50362f", "amu": "623844"
}
const BOOT := {
	"raine": "e2b584", "young_raine": "844330", "roland": "a79dc4", "hilda": "a85830",
	"father_bare": "ffba83", "mira": "8e492b", "miye": "8a5940", "finn": "a66038",
	"lina": "a94d2a", "kip": "aa5832", "dolly": "aa5832", "piper": "9c4a32"
}
const SHOULDER := {
	"raine": [37, 45, 5], "hilda": [36, 44, 5], "young_raine": [39, 51, 4],
	"father": [41, 45, 6], "father_bare": [41, 45, 6], "fina": [39, 45, 4],
	"miye": [38, 44, 5], "eve": [40, 44, 5], "tov": [46, 44, 7], "brann": [40, 45, 6],
	"roland": [38, 44, 4], "postman_joe": [39, 45, 5], "mia": [40, 45, 5],
	"noah": [39, 45, 5], "amu": [38, 45, 5], "finn": [39, 45, 5], "saen": [36, 44, 5]
}
const WALK_X := [-13, -10, -7, -3, 0, 3, 7, 10, 13, 13, 10, 6, 1, -5, -10, -13]
const WALK_Y := [0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 4, 6, 6, 5, 3, 1]
const RUN_X := [-11, -7, -2, 2, 7, 11, 15, 17, 16, 13, 8, 2, -5, -12, -16, -15]
const RUN_Y := [0, 0, 0, 0, 0, 0, 4, 9, 12, 13, 12, 10, 8, 6, 4, 2]
const WALK_RISE := [0, -1, -1, 0, 1, 2, 2, 1]
const RUN_RISE := [1, -1, -2, -1, 0, 2, 4, 3]


static func sheet(stills: Image, id: String, party: bool) -> Image:
	var columns: int = PARTY_COLUMNS if party else IDLE + STEPS
	var output := Image.create_empty(80 * columns, 320, false, Image.FORMAT_RGBA8)
	output.blit_rect(stills, Rect2i(0, 0, 80, 320), Vector2i.ZERO)
	var foot: Image = _shadow(id)
	for row: int in 3:
		var model: Image = stills.get_region(Rect2i(0, row * 80, 80, 80))
		for y: int in range(66, 77):
			for x: int in range(24, 57):
				if model.get_pixel(x, y).a8 == 96:
					model.set_pixel(x, y, Color.TRANSPARENT)
		for col: int in range(1, columns):
			var pose := Image.create_empty(80, 80, false, Image.FORMAT_RGBA8)
			var beat: int = posmod(col - IDLE - 4, STEPS)
			var run: bool = col >= IDLE + STEPS
			if col < IDLE:
				_breathe(pose, model, col)
			elif id in ["xiaobai", "xuetuan"]:
				_pet(pose, model, id, row, beat, run)
			else:
				_walk(pose, model, id, row, beat, run, party)
			output.blit_rect(foot, Rect2i(0, 0, 80, 80), Vector2i(col, row) * 80)
			output.blend_rect(pose, Rect2i(0, 0, 80, 80), Vector2i(col, row) * 80)
			if row == 1:
				pose.flip_x()
				output.blit_rect(foot, Rect2i(0, 0, 80, 80), Vector2i(col, 3) * 80)
				output.blend_rect(pose, Rect2i(0, 0, 80, 80), Vector2i(col, 3) * 80)
	return output


static func _breathe(pose: Image, model: Image, col: int) -> void:
	var lift: int = 2 if col == 2 else 1
	var seam: int = 56 if col == 3 else 48
	for y: int in 80:
		var height: int = roundi(lift * (1.0 - smoothstep(seam, 70, y)))
		pose.blit_rect(model, Rect2i(0, y + height, 80, 1), Vector2i(0, y))


static func _shadow(id: String) -> Image:
	var width: int = 11 if id == "xuetuan" else (9 if id == "xiaobai" else 16)
	var height: int = 4 if id == "xiaobai" else 5
	var pose := Image.create_empty(80, 80, false, Image.FORMAT_RGBA8)
	for y: int in range(71 - height, 72 + height):
		for x: int in range(40 - width, 41 + width):
			if Vector2(float(x - 40) / width, float(y - 71) / height).length_squared() <= 1.0:
				pose.set_pixel(x, y, Color("22192360"))
	return pose


static func _walk(pose: Image, model: Image, id: String, row: int, beat: int, run: bool, party: bool) -> void:
	var phase: float = beat * TAU / STEPS
	var rise: int = RUN_RISE[beat % 8] if run else WALK_RISE[beat % 8]
	var side: bool = row == 1
	var stride: float = 1.0 if party else 0.58
	if id == "young_raine":
		stride *= 0.82
	var sway: int = 0 if side else roundi(1.5 * sin(phase + 0.25))
	var arm: float = cos(phase - 0.36)
	var hem: int = HEM[id]
	for leg: int in 2:
		var t: int = (beat + 8 * leg) % STEPS
		var reach: float = (RUN_X[t] if run else WALK_X[t]) * stride
		var lift: float = (RUN_Y[t] if run else WALK_Y[t]) * (1.0 if party else 0.72)
		_leg(pose, id, row, leg, reach, lift, rise, hem, run)
	var socket: Array = SHOULDER.get(id, [40, 46, 5])
	var shoulder := Vector2i(socket[0] - (3 if run else 1), socket[1] - rise)
	if side:
		_sleeve(pose, model, socket, shoulder, -arm, run, true)
	_torso(pose, model, id, row, hem, phase, rise, sway, run, socket)
	if side:
		_sleeve(pose, model, socket, shoulder, arm, run, false)
	if id == "mayor_barton":
		var cane: int = 28 if row != 2 else 51
		var grip := Vector2i(cane + sway, 54 - rise)
		if side:
			grip.x = 28 - roundi(arm * 3.0)
		var tip := Vector2i(cane + roundi(arm * 3), 73 - roundi(maxf(0.0, sin(phase)) * 3))
		_line(pose, grip, tip, 1, INK)
		_line(pose, grip, tip, 0, Color("8a5227"))


static func _leg(pose: Image, id: String, row: int, leg: int, reach: float, lift: float, rise: int, hem: int, run: bool) -> void:
	var side: bool = row == 1
	var far: bool = leg == 0 if side else (reach > 0 if row == 0 else reach < 0)
	var dx: int = 0 if side else (5 if leg == 0 else -5)
	var dy: int = 0 if side else roundi(-reach * (0.31 if run else 0.28)) * (1 if row == 0 else -1)
	var hip := Vector2i(40 + dx, 57 - rise)
	if not side:
		dy = clampi(dy - 1, -4, 2)
	var heel := Vector2i(40 + dx + (roundi(reach) if side else 0), 70 + dy - roundi(lift))
	var knee := Vector2i(hip.x, 64 - rise)
	if side:
		knee.x += roundi(reach * 0.52 - lift * 0.79)
		knee.y -= roundi(lift * (0.30 if reach > 0 else 0.65))
	else:
		knee.y += roundi((dy - lift) * 0.35)
		knee.x += signi(dx) * int(lift > 3)
	var cloth := Color(CLOTH.get(id, "522f38"))
	var leather := Color(BOOT.get(id, "88452c"))
	if far:
		cloth = cloth.darkened(0.32)
		leather = leather.darkened(0.36)
	var width: int = 2 if hem >= 67 or id == "young_raine" else 3
	_line(pose, hip, knee, width + 1, INK)
	_line(pose, knee, heel, width, INK)
	_line(pose, hip, knee, width, cloth)
	_line(pose, hip + Vector2i.LEFT, knee + Vector2i(-1, -2), 1, cloth.lightened(0.16))
	_line(pose, knee, heel, width - 1, leather.darkened(0.5))
	var cuff: Vector2i = Vector2i(Vector2(knee).lerp(Vector2(heel), 0.4).round())
	_line(pose, cuff - Vector2i(2, 0), cuff + Vector2i(2, 0), 0, cloth.lightened(0.23))
	_boot(pose, heel, leather, row, reach, lift, id == "father_bare")


const PROFILE := [
	"    1111111 ", "    1544431 ", "    1322221 ", "   14334431 ",
	"  145543231 ", " 1444322221 ", " 1222221111 ", "  11111     "
]
const FRONT := [
	"  1111111 ", "  1544431 ", "  1222221 ", "  1344431 ",
	" 145554431", " 143333321", " 122222221", "  1111111 "
]
const BACK := [
	"  1111111 ", "  1444331 ", "  1322221 ", "  1433321 ",
	"  1433321 ", "  1332221 ", "  1222221 ", "   11111  "
]


static func _boot(pose: Image, heel: Vector2i, leather: Color, row: int, reach: float, lift: float, bare: bool) -> void:
	var tilt: float = 0.0
	if row == 1 and lift > 0:
		tilt = clampf(reach / 14.0, -0.45, 1.15) * minf(1.0, lift * 0.28)
	var outline: Color = Color("723e36") if bare else INK
	var dark: Color = leather.darkened(0.22 if bare else 0.63)
	var colors: Array[Color] = [Color.TRANSPARENT, outline, dark, leather.darkened(0.25), leather, leather.lightened(0.5)]
	var shape: Array = [FRONT, PROFILE, BACK][row]
	var center: int = 7 if row == 1 else 5
	for y: int in range(-7, 7):
		for x: int in range(-8, 8):
			var point := Vector2i(Vector2(x, y).rotated(tilt).round()) + Vector2i(center, 4)
			if point.y < 0 or point.y >= shape.size() or point.x < 0 or point.x >= shape[point.y].length():
				continue
			var token: String = shape[point.y][point.x]
			if token != " " and (not bare or point.y > 1):
				pose.set_pixelv(heel + Vector2i(x, y), colors[int(token)])


static func _line(dst: Image, a: Vector2i, b: Vector2i, radius: int, color: Color) -> void:
	var steps: int = maxi(1, ceili(a.distance_to(b)))
	for j: int in range(steps + 1):
		var center := Vector2i(Vector2(a).lerp(Vector2(b), float(j) / steps).round())
		for y: int in range(-radius, radius + 1):
			var w: int = radius - int(radius > 1 and absi(y) == radius)
			dst.fill_rect(Rect2i(center.x - w, center.y + y, w * 2 + 1, 1), color)


static func _torso(pose: Image, model: Image, id: String, row: int, hem: int, phase: float, rise: int, sway: int, run: bool, socket: Array) -> void:
	var side: bool = row == 1
	var swing: float = cos(phase - 0.36)
	var trail: float = sin(phase * 2.0 - 1.4)
	var lean: int = 5 if run else 1
	var cloak: int = 69 if id == "roland" else hem
	for y: int in range(4, 75):
		var height: int = y + rise
		var shift: int = -roundi(lean * smoothstep(0, 21, 58 - height)) if side else sway
		for x: int in range(3, 76):
			var u: int = x - shift
			var v: int = height
			var edge: int = hem
			if side:
				if u >= 45 and v >= 32:
					var weight: float = smoothstep(44, 54, u) * smoothstep(32, 40, v)
					u -= roundi(weight * (3 if run else 1))
					v += roundi(weight * (trail * 2 + (2 if run else 0)))
					edge = cloak
				if id == "hilda" and u >= 42 and v < 48:
					v -= roundi(smoothstep(42, 53, u) * 2.7 * trail)
				if id == "father_bare" and u <= 35:
					edge = 70
			else:
				var sleeve: float = smoothstep(6, 11, absf(u - 40)) * smoothstep(43, 54, v)
				var twist: float = signf(u - 40) * swing * (1 if row == 0 else -1)
				if id == "roland" and (row == 2 or absi(u - 40) >= 10):
					edge = cloak
				if id == "father_bare" and (u < 33 if row == 0 else u > 47):
					edge = 69
				if v < 63:
					v += roundi(sleeve * smoothstep(0, 6, 63 - v) * (twist * 3.0 + (2 if run else 0)))
					u -= roundi(sleeve * signf(u - 40) * (1 if twist < 0 else -1))
				elif absi(u - 40) > 5:
					v += roundi(sleeve * twist * 1.4)
			if u < 0 or u >= 80 or v < 0 or v >= edge:
				continue
			var pixel: Color = model.get_pixel(u, v)
			if pixel.a <= 0.46:
				continue
			if side and v >= socket[1] + 2 and v < socket[1] + 14 and absi(u - socket[0]) <= socket[2]:
				var cloth := Color(CLOTH.get(id, "4d2d3b"))
				pixel = cloth.darkened(0.35 if u < socket[0] else 0.1)
				if v == socket[1] + 7:
					pixel = Color("8a4a2d")
			pose.set_pixel(x, y, pixel)


static func _sleeve(dst: Image, model: Image, socket: Array, shoulder: Vector2i, swing: float, run: bool, far: bool) -> void:
	var radius: int = socket[2]
	var drop: int = 13 if socket[1] < 50 else 10
	var angle: float = swing * (1.17 if run else 0.82)
	var elbow: Vector2 = Vector2(shoulder) + Vector2.DOWN.rotated(angle) * 7
	var bend: float = (0.92 if run else 0.29) + angle * 0.80
	for y: int in range(-2, drop + 1):
		var pivot: Vector2 = Vector2(shoulder) if y < 6 else elbow
		var rotation: float = angle if y < 6 else bend
		var radius_x: int = radius - int(y >= drop - 2)
		for x: int in range(-radius_x, radius_x + 1):
			var texel: Color = model.get_pixel(socket[0] + x, socket[1] + y)
			if texel.a <= 0.5:
				continue
			var local := Vector2(x, y if y < 6 else y - 7)
			var at := Vector2i((pivot + local.rotated(rotation)).round())
			if absi(x) == radius_x or y == drop:
				texel = INK
			dst.fill_rect(Rect2i(at, Vector2i(2, 2)), texel.darkened(0.34 if far else 0.0))


static func _pet(pose: Image, model: Image, id: String, row: int, beat: int, run: bool) -> void:
	var dog: bool = id == "xuetuan"
	var side: bool = row == 1
	var rise: int = RUN_RISE[beat % 8] if run else WALK_RISE[beat % 8]
	var coat := Color("fff3e2" if dog else "4b3349")
	var base: int = 65 if dog else 67
	for leg: int in (4 if side else 2):
		var t: int = (beat + [0, 8, 10, 2][leg]) % STEPS
		var lift: int = (RUN_Y[t] if run else WALK_Y[t]) / 2
		var reach: int = (RUN_X[t] if run else WALK_X[t]) / 2
		var root: int = (32 if leg < 2 else 46) if side else (37 if leg == 0 else 42)
		if side and not dog and leg < 2:
			root = 35
		var ankle := Vector2i(root + (reach if side else 0), 71 - lift - (0 if side else reach / 2))
		var haunch := Vector2i(root, base - 2 - rise)
		_line(pose, haunch, ankle, 2, Color("705674") if dog else INK)
		_line(pose, haunch, ankle, 1, coat.darkened(0.24 if leg % 2 == 0 else 0.0))
		_line(pose, ankle - Vector2i(1, 0), ankle, 1, coat)
	for y: int in range(32, base + 4):
		for x: int in range(10, 70):
			var tail: float = smoothstep(40, 54, x) if side else 0.3 * (1.0 - smoothstep(48, 61, y))
			var u: int = x + roundi(tail * sin(beat * TAU / STEPS) * 3)
			var v: int = y + rise + roundi(tail * sin(beat * TAU / STEPS + 1.4) * 2)
			var pixel: Color = model.get_pixel(u, v)
			if v < base and pixel.a > 0.5:
				pose.set_pixel(x, y, pixel)
