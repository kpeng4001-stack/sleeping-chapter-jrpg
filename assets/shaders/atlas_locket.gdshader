shader_type canvas_item;

uniform vec2 sample_center = vec2(0.50, 0.38);
uniform float sample_radius = 0.40;

void fragment() {
	vec2 local = UV * 2.0 - 1.0;
	float r = length(local);
	float aa = max(fwidth(r), 0.001);
	float lamp = dot(local, vec2(-0.58, -0.81));
	float sheen = abs(sin(atan(local.y, local.x) * 2.0 - 0.21));
	vec3 gold = mix(vec3(0.53, 0.28, 0.09), vec3(1.0, 0.85, 0.52), sheen);
	vec3 ring = vec3(0.14, 0.06, 0.02);
	ring = mix(ring, gold * (0.87 + lamp * 0.6), smoothstep(0.82, 0.84, r));
	ring = mix(ring, gold * 0.4, smoothstep(0.858, 0.896, r));
	ring = mix(ring, gold * (1.12 - lamp * 0.5), smoothstep(0.893, 0.913, r));
	ring = mix(ring, vec3(0.21, 0.10, 0.03), smoothstep(0.91, 0.934, r));
	float edge = 1.0 - smoothstep(0.936 - aa, 0.936 + aa, r);
	float shadow = 0.44 * (1.0 - smoothstep(0.88, 0.994, length(local - vec2(0.023, 0.048))));
	vec4 portrait = texture(TEXTURE, sample_center + local * sample_radius);
	vec3 face = mix(vec3(0.08, 0.23, 0.25), portrait.rgb, portrait.a) * (1.0 - 0.28 * smoothstep(0.69, 0.82, r));
	COLOR = vec4(mix(face, ring, smoothstep(0.81-aa, 0.81+aa, r)), max(edge, shadow));
}
