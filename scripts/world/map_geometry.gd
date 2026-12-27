class_name MapGeometry
extends RefCounted

const PERSON_SCALE := 1.25


static func fit_person(sprite: AnimatedSprite2D) -> void:
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.offset = GameConstants.FIELD_PERSON_OFFSET
	sprite.scale = Vector2.ONE


static func pose(sprite: AnimatedSprite2D, direction: String, distance: float = 0.0, running: bool = false, phase: float = 0.0) -> float:
	if sprite.sprite_frames == null:
		return 0.0
	var moving: bool = distance > 0.001
	var prefix: String = ("run" if running else "walk") if moving else "idle"
	var animation := StringName(prefix + "_" + direction)
	if not sprite.sprite_frames.has_animation(animation):
		animation = StringName("walk_" + direction)
		if not sprite.sprite_frames.has_animation(animation):
			return 0.0
	sprite.animation = animation
	sprite.pause()
	sprite.position.y = 0.0
	if not moving:
		sprite.frame = 0
		return 0.0
	var cycle: float = fposmod(phase + distance / (44.0 if running else 36.0), 1.0)
	var frames: int = sprite.sprite_frames.get_frame_count(animation)
	sprite.frame = roundi(cycle * frames) % frames
	if running:
		sprite.position.y = -roundf(3.0 * pow(cos(cycle * TAU), 2))
	return cycle


static func vector(raw: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	if not raw is Array or raw.size() != 2:
		return fallback
	for value: Variant in raw:
		if not (value is int or value is float) or not is_finite(value):
			return fallback
	var pair := Vector2(raw[0], raw[1])
	return pair if pair.is_finite() else fallback
