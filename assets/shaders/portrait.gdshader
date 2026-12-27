shader_type canvas_item;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float inside_frame(vec2 point) {
	float extent = max(abs(point.x - 0.5), abs(point.y - 0.5));
	return 1.0 - step(0.5, extent);
}

void fragment() {
	vec2 uv = (UV - vec2(0.5, 1.0)) * 1.035 + vec2(0.5, 1.0);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec4 ink = texture(TEXTURE, uv);
	ink.a *= inside_frame(uv);
	float border = 0.0;
	float shadow = 0.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.785398;
		vec2 dir = dx * cos(angle) + dy * sin(angle);
		vec2 edge = uv + dir * 3.4;
		border = max(border, texture(TEXTURE, edge).a * inside_frame(edge));
		vec2 penumbra = uv - dx * 3.5 - dy * 6.0 + dir * 4.2;
		shadow += texture(TEXTURE, penumbra).a * inside_frame(penumbra);
	}
	vec3 paper = mix(vec3(1.0, 0.93, 0.69), vec3(0.87, 0.54, 0.23), smoothstep(0.12, 0.98, uv.y));
	vec2 light = uv - dx * 2.0 - dy * 3.0;
	float rim = (1.0 - texture(TEXTURE, light).a * inside_frame(light)) * (1.0 - uv.y);
	ink.rgb += vec3(0.42, 0.24, 0.09) * rim;
	vec3 base = mix(vec3(0.17, 0.06, 0.04), paper, border);
	COLOR = tint * vec4(mix(base, ink.rgb, ink.a), max(max(ink.a, border), shadow * 0.06));
}
