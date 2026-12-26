class_name MapGeometry
extends RefCounted


static func vector(raw: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	if raw is Array and (raw as Array).size() >= 2:
		var values: Array = raw
		return Vector2(float(values[0]), float(values[1]))
	return fallback
