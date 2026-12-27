shader_type canvas_item;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 texel = UV / TEXTURE_PIXEL_SIZE - 0.5;
	vec2 blend = smoothstep(vec2(0.2), vec2(0.8), fract(texel));
	COLOR = tint * texture(TEXTURE, (floor(texel) + blend + 0.5) * TEXTURE_PIXEL_SIZE);
}
