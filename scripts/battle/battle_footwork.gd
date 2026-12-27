class_name BattleFootwork
extends RefCounted

const LAST: float = 0.415

var first: float = 0.13
var gap: float = 0.145
var reach: Vector2 = Vector2.ZERO
var weight: float = 1.0
var _actor: Node2D
var _shadow: Sprite2D
var _home: Vector2
var _feet: Vector2
var _style: String
var _count: int
var _plant: float = 0.04
var _hold: float = 0.065
var _lift: float = 0.0
var _pull: Vector2 = Vector2.ZERO
var _reload: float = 10.0
var _boost: int
var _size: Vector2
var _shade: Vector2


func _init(actor: Node2D, shadow: Sprite2D, style: String, distance: Vector2, count: int, boost: int) -> void:
	_actor = actor
	_shadow = shadow
	_home = actor.position
	_feet = shadow.position
	_size = actor.scale
	_shade = shadow.scale
	_style = style
	_count = count
	_boost = boost
	if distance.is_zero_approx():
		return
	if actor is Sprite2D:
		_enemy(distance)
	else:
		_hero(distance)
		(actor as AnimatedSprite2D).pause()
	gap = minf(gap, (LAST - first) / maxi(1, count - 1))


func _hero(distance: Vector2) -> void:
	match _style:
		"bow":
			_plant = 0.012
			_pull = Vector2(-7 - _boost * 2, 1)
			reach = Vector2(18, 0)
			weight = 0.8
		"shield":
			first = 0.22
			_plant = 0.102
			_pull = Vector2(-24 - _boost * 2, 9)
			_hold = 0.114
			_reload = 35
			reach = distance.limit_length(maxf(0, distance.length() - 126))
			weight = 1.65
		"dagger":
			first = 0.10
			gap = 0.106
			_plant = 0.018
			_pull = Vector2(-11, 6)
			_hold = 0.039
			_reload = 48
			reach = distance.limit_length(maxf(0, distance.length() - 108))
			weight = 0.7
		"axe":
			first = 0.18
			_plant = 0.069
			_pull = Vector2(-26, -13)
			_lift = 48
			_hold = 0.092
			_reload = 34
			reach = distance.limit_length(maxf(0, distance.length() - 128))
			weight = 1.52
		"sword":
			first = 0.17
			_plant = 0.058
			_pull = Vector2(-19, 3)
			_lift = 36
			_reload = 28
			reach = distance.limit_length(maxf(0, distance.length() - 143))
			weight = 1.28
		"leaf":
			first = 0.2
			_plant = 0.046
			_lift = 22
			_pull = Vector2(-8, 4)
			reach = Vector2(45, 0)
		_:
			first = 0.18
			_plant = 0.08
			_pull = Vector2(-5, -11)
			reach = Vector2(8, 0)


func _enemy(distance: Vector2) -> void:
	first = 0.30
	_plant = 0.17
	_pull = Vector2(22, 6)
	reach = distance.limit_length(maxf(0, distance.length() - 134))
	match _style:
		"heavy_sweep", "straw_fork", "crust_quake", "horn_lift":
			first = 0.36
			_plant = 0.216
			_pull = Vector2(31, -14)
			reach = distance.normalized() * 104
			weight = 1.6
		"wind_gust", "pollen_shower", "bell_echo", "gear_roar", "moon_dust", "petal_fan", "kiln_breath", "gauge_ray", "coal_puff":
			first = 0.33
			_pull = Vector2(14, -26)
			reach = distance.normalized() * 31
		"bell_dive", "honey_sting", "dew_arc":
			first = 0.275
			_plant = 0.14
			_pull = Vector2(20, -43)
			_lift = 34
			_reload = 58
		"valve_snap":
			_pull = Vector2(16, -8)
			_reload = 38
		"rail_rush", "crown_charge":
			_pull = Vector2(52, 0)
			_reload = 25
			weight = 1.25
		"crystal_roll":
			_lift = 19
			weight = 1.7
		"slag_splash":
			_lift = 92
			reach = distance.normalized() * 54
		"clock_peck", "star_skip":
			first = 0.28
			_pull = Vector2(22, -34)
			_lift = 46
			_reload = 48
		"grain_sweep":
			_pull = Vector2(25, 12)
			_lift = 28
			reach = distance.normalized() * 138
		"ram_dash", "tusk_rush":
			_pull = Vector2(37, 9)
			weight = 1.4
		"slime_bump":
			_lift = 78
		"mail_claw":
			_pull = Vector2(13, 26)


func beat(index: int) -> float:
	return first + gap * index


func flight(index: int) -> float:
	return 0.068 if index == 0 else gap * 0.41


func _gesture(time: float) -> void:
	var block: bool = _actor is AnimatedSprite2D and _actor.animation == &"guard"
	var ready: float = smoothstep(0, first, time)
	var settle: float = 1.0 - smoothstep(first + 0.12, first + 0.39, time)
	var pose: float = ready * settle
	_actor.position = _home + (Vector2(6, 7) if block else Vector2(5, -6)) * pose
	_actor.rotation = (0.058 if block else -0.041) * pose
	_actor.scale = _size * Vector2(1.0 + 0.014 * pose, 1.0 - 0.028 * pose if block else 1.0 + 0.021 * pose)


func sample(time: float) -> void:
	if reach.is_zero_approx():
		_gesture(time)
		return
	var last: float = beat(_count - 1)
	var land: float = first if _style != "bow" else first - flight(0)
	var stride: float = smoothstep(_plant, land, time)
	var windup: float = smoothstep(0, _plant, time) * (1 - stride)
	var back: float = smoothstep(last + _hold, last + _hold + 0.245, time)
	var step: Vector2 = reach * (stride - back) + Vector2(_pull.x * windup, 0)
	var height: float = _pull.y * windup - _lift * (4 * stride * (1 - stride) + back * (1 - back))
	var index: int = clampi(floori((time - first) / gap), 0, _count - 1)
	var age: float = time - beat(index)
	var again: bool = index + 1 < _count
	var phase: float = clampf(age / gap, 0, 1)
	var drawn: bool = false
	if _style == "bow":
		var shot: int = index + 1 if again and phase >= 0.18 else index
		var draw: float = time - (beat(shot) - flight(shot))
		drawn = draw < 0
		var kick: float = smoothstep(0, 0.028, draw) - smoothstep(0.03, 0.088, draw)
		step.x -= kick * (9 + 2 * _boost)
	elif again:
		var reload: float = sin(PI * smoothstep(0.09, 1, phase))
		step -= reach.normalized() * _reload * reload
		height -= _lift * reload * 0.61
	elif age > 0:
		var push: float = sin(PI * clampf(age / _hold, 0, 1))
		step += reach.normalized() * push * (7 if _style == "shield" else -5)
	var direction: float = signf(reach.x)
	var drive: float = stride * (1.0 - smoothstep(0.0, _hold + 0.09, age))
	var recoil: float = sin(PI * back)
	var contact: float = smoothstep(-0.024, 0.018, age) * (1.0 - smoothstep(0.018, _hold + 0.055, age))
	var tilt: float = 0.068 * (drive - windup) + 0.03 * contact - 0.042 * recoil
	if again:
		tilt -= 0.10 * sin(PI * phase)
	_actor.rotation = direction * weight * tilt
	_actor.scale = _size * Vector2(1.0 + contact * 0.034, 1.0 - contact * 0.041)
	_actor.position = _home + step + Vector2(0, height + contact * 2.6)
	_shadow.position = _feet + step
	_shadow.scale = _shade * (1.0 - clampf(-height * 0.004, 0.0, 0.38))
	if _actor is AnimatedSprite2D:
		BattlePoses.strike(_actor, _style, age, again, phase, drawn)
	elif _actor is Sprite2D and _actor.hframes == 3:
		_actor.frame = 0 if time < _plant or (again and phase > 0.32 and phase < 0.76) else 1
