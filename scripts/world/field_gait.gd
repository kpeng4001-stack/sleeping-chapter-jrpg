class_name FieldGait
extends Sprite2D

var ground: Vector2
var _faces_left: bool
var _anchor: Vector2
var _gait: String
var _period: float = 1.0
var _stride: float
var _phase: float
var _clock: float


func setup(foe: Dictionary, field_scale: float, feet: Vector2, stagger: float) -> void:
	ground = feet
	_faces_left = foe.get("faces_left", false)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	material = preload("res://assets/shaders/field_sprite.tres")
	texture = DataManager.load_texture(foe.sprite_path)
	if texture == null:
		return
	var height: float = texture.get_height() * field_scale
	_anchor = feet - Vector2(0, height * 0.49)
	position = _anchor
	scale = Vector2.ONE * field_scale
	_phase = stagger
	_clock = stagger
	if not foe.has("field_walk"):
		return
	var motion: Dictionary = foe.field_walk
	var sheet: Texture2D = DataManager.load_texture(motion.sheet)
	if sheet == null:
		return
	_gait = motion.gait
	_period = motion.period_ms * 0.001
	_stride = motion.stride * field_scale
	texture = sheet
	hframes = 16
	vframes = 2 if _gait == "step" else 1
	scale = Vector2.ONE * height * 1.5 * hframes / texture.get_width()
	advance(0.0, Vector2.ZERO)


func advance(delta: float, travel: Vector2) -> void:
	var moving: bool = not travel.is_zero_approx()
	if absf(travel.x) > 0.001:
		flip_h = (travel.x < 0) != _faces_left
	_clock = fposmod(_clock + delta, 4.0)
	position = _anchor
	if _gait.is_empty():
		position.y -= roundf(4.0 * absf(sin(_clock * PI * 1.5)))
		return
	if moving and _stride > 0.0:
		_phase += travel.length() / _stride
	else:
		_phase += delta / _period
	_phase = fposmod(_phase, 1.0)
	var index: int = roundi(_phase * hframes) % hframes
	frame = index + (hframes if not moving and vframes == 2 else 0)
	if _gait == "fly":
		position.y -= 5.0 + roundf(sin(_clock * TAU) * 3.0)
	elif moving and _gait == "hop":
		var airborne: float = clampf((_phase - 0.08) / 0.84, 0.0, 1.0)
		position += travel.normalized() * ((airborne - _phase) * _stride)
