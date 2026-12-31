shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable; uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable; uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 shallow : source_color = vec3(0.36, 0.85, 0.80); uniform vec3 deep_c : source_color = vec3(0.05, 0.33, 0.48);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 a = texture(noise_tex, wp.xz * 0.06 + TIME * 0.012).rgb; vec3 b = texture(noise_tex, wp.xz * 0.11 - TIME * 0.016).rgb; vec2 r = (a.rg + b.rg - 1.0);
	float z = texture(depth_tex, SCREEN_UV).r; vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); float dep = max(-q.z / q.w + VERTEX.z, 0.0);
	vec3 bg = textureLod(screen_tex, SCREEN_UV + r * 0.02 * clamp(dep, 0.0, 1.0), 0.0).rgb; float k = 1.0 - exp(-dep * 0.34); vec3 c = mix(shallow, deep_c, clamp(dep / 5.0, 0.0, 1.0));
	float foam = smoothstep(0.16, 0.0, dep - (a.g - 0.40) * 0.7) + smoothstep(0.80, 0.90, a.g * 0.6 + b.g * 0.55) * 0.35;
	c *= mix(1.0, mix(0.10, 1.0, smoothstep(0.02, 0.30, dot(bg, vec3(0.3, 0.6, 0.1)))), exp(-dep * 0.35)); // dark things under the surface stay dark
	ALBEDO = mix(c, vec3(1.0), clamp(foam, 0.0, 1.0) * 0.6) * clamp(k + foam, 0.0, 1.0); EMISSION = bg * (1.0 - clamp(k + foam, 0.0, 1.0));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(r.x * 0.32, 0.0, r.y * 0.32, 0.0)).xyz); ROUGHNESS = 0.06; SPECULAR = 0.6; METALLIC = 0.0;
}
