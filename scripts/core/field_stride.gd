class_name FieldStride
extends RefCounted


static func cycle(previous: float, distance: float, stride: float) -> float:
	if distance <= 0.001 or stride <= 0.0:
		return 0.0
	return fposmod(previous + distance / stride, 1.0)


static func landed(previous: float, current: float) -> bool:
	return (previous >= 0.25 and previous < 0.75) != (current >= 0.25 and current < 0.75)


static func frame(phase: float, count: int) -> int:
	return roundi(phase * count) % count if count > 0 else 0
