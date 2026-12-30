shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 lit : source_color = vec3(1.0, 0.90, 0.80);
uniform vec3 shade : source_color = vec3(0.60, 0.56, 0.76);
uniform vec3 deep : source_color = vec3(0.42, 0.44, 0.68);
uniform vec3 haze : source_color = vec3(0.99, 0.80, 0.64);
uniform vec3 sun_dir = vec3(0.5, 0.4, 0.3);
varying vec3 wp; varying float hh;
float H(vec2 p, float l) { float t = TIME * 0.0012; vec3 a = textureLod(noise_tex, p * 0.00055 + t, l).rgb; vec3 b = textureLod(noise_tex, p * 0.0021 - t * 1.7, l).rgb; return a.g * 0.62 + b.g * 0.30 + a.r * 0.18; }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; hh = H(wp.xz, 0.0); VERTEX.y += (hh - 0.5) * 95.0 * smoothstep(3800.0, 700.0, length(wp.xz)); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = length(wp.xz - CAMERA_POSITION_WORLD.xz); float l = clamp(log2(d / 420.0), 0.0, 5.0);
	float h = H(wp.xz, l); vec2 s = normalize(sun_dir.xz) * 24.0; float h2 = H(wp.xz + s, l); float det = textureLod(noise_tex, wp.xz * 0.011 + TIME * 0.002, l).g;
	float li = clamp(0.5 + (h - h2) * 9.0 + (det - 0.5) * 0.35, 0.0, 1.0); vec3 c = mix(shade, lit, li); c = mix(deep, c, smoothstep(0.30, 0.62, h));
	vec3 v = normalize(wp - CAMERA_POSITION_WORLD); float f = pow(max(dot(v, normalize(vec3(sun_dir.x, 0.05, sun_dir.z))), 0.0), 6.0); c += vec3(1.0, 0.55, 0.28) * f * 0.35;
	ALBEDO = mix(c, haze + vec3(0.25, 0.10, 0.0) * f, smoothstep(500.0, 3300.0, d));
}
