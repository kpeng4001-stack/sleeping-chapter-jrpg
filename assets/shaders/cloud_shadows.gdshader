shader_type canvas_item;

uniform vec2 drift_speed = vec2(0.012, 0.005);
uniform vec4 shadow_color : source_color = vec4(0.11, 0.14, 0.24, 0.20);
uniform float scale = 3.2;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	vec2 uv = UV * scale + TIME * drift_speed;
	float n = value_noise(uv) * 0.65 + value_noise(uv * 2.1 + 3.7) * 0.35;
	float cloud = smoothstep(0.50, 0.72, n);
	COLOR = vec4(shadow_color.rgb, shadow_color.a * cloud);
}
