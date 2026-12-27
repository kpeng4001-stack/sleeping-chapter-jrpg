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
	if not moving:
		if sprite.animation != animation or not sprite.is_playing():
			sprite.play(animation)
		return 0.0
	sprite.animation = animation
	sprite.pause()
	var stride: float = GameConstants.RUN_STRIDE if running else GameConstants.WALK_STRIDE
	var cycle: float = FieldStride.cycle(phase, distance, stride)
	var frames: int = sprite.sprite_frames.get_frame_count(animation)
	sprite.frame = FieldStride.frame(cycle, frames)
	return cycle


static func vector(raw: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	if not raw is Array or raw.size() != 2:
		return fallback
	for value: Variant in raw:
		if not (value is int or value is float) or not is_finite(value):
			return fallback
	var pair := Vector2(raw[0], raw[1])
	return pair if pair.is_finite() else fallback
