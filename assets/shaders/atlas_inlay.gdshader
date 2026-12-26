shader_type canvas_item;

uniform sampler2D paper : source_color, filter_linear;
uniform sampler2D leather : source_color, filter_linear;

void fragment() {
	vec2 pos = SCREEN_UV;
	vec3 vellum = texture(paper, vec2(0.12, 0.27) + pos * vec2(0.76, 0.64)).rgb;
	vec3 hide = texture(leather, vec2(0.12, 0.13) + pos * vec2(0.76, 0.77)).rgb;
	float fiber = dot(vellum - vec3(0.97, 0.86, 0.70), vec3(0.2, 0.5, 0.3));
	float grain = dot(hide - vec3(0.22, 0.076, 0.043), vec3(0.38, 0.4, 0.22));
	float light = smoothstep(0.48, 0.81, COLOR.g);
	float gilt = smoothstep(0.57, 0.80, COLOR.r) * (1.0 - light);
	vec3 board = COLOR.rgb * vec3(0.74, 0.68, 0.65) + hide * 0.26 + grain * 0.68;
	vec3 page = COLOR.rgb * vec3(0.99, 0.977, 0.97) + fiber * 1.35;
	COLOR.rgb = mix(mix(board, COLOR.rgb + grain * 0.32, gilt), page, light);
}
