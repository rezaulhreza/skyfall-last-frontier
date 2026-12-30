shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
void fragment() {
	float a = texture(noise_tex, vec2(UV.x * 0.9, UV.y * 0.22 - TIME * 0.32)).r; float b = texture(noise_tex, vec2(UV.x * 2.6 + 0.3, UV.y * 0.55 - TIME * 0.62)).b; float s = a * 0.6 + b * 0.55;
	float e = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x); float f = smoothstep(1.0, 0.55, UV.y);
	ALBEDO = mix(vec3(0.42, 0.80, 0.86), vec3(1.0), smoothstep(0.45, 0.68, s + UV.y * 0.12)); ALPHA = e * f * smoothstep(0.28, 0.5, s + 0.12); ROUGHNESS = 0.4; EMISSION = ALBEDO * 0.18;
}
