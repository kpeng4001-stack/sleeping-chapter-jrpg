shader_type canvas_item;

uniform float speed = 1.8;
uniform float strength = 1.6;
uniform float phase_offset = 0.0;

void vertex() {
	float sway_mask = clamp(1.0 - UV.y, 0.0, 1.0);
	sway_mask = sway_mask * sway_mask;
	float wave = sin(TIME * speed + phase_offset + VERTEX.y * 0.03) * strength * sway_mask;
	VERTEX.x += round(wave);
}
