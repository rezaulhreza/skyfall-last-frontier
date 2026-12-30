shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 grass_a : source_color = vec3(0.36, 0.52, 0.17);
uniform vec3 grass_b : source_color = vec3(0.70, 0.70, 0.27);
uniform vec3 grass_c : source_color = vec3(0.20, 0.42, 0.22);
uniform float fade_far = 75.0;
global uniform float wind; global uniform vec3 hero_pos;
varying vec3 col; varying float tip;
void vertex() {
	vec3 b = MODEL_MATRIX[3].xyz; vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float h = UV.y;
	vec3 n1 = textureLod(noise_tex, b.xz * 0.0073, 0.0).rgb; float n2 = textureLod(noise_tex, b.xz * 0.031, 0.0).r;
	col = mix(mix(grass_a, grass_b, smoothstep(0.42, 0.72, n1.r)), grass_c, smoothstep(0.55, 0.30, n1.g) * 0.8) * mix(0.82, 1.15, n2);
	if (COLOR.g < 0.5) col = mix(col, COLOR.b > 0.5 ? vec3(1.0, 0.42, 0.45) : vec3(1.0, 0.85, 0.35), step(0.86, h)); 
	float gust = textureLod(noise_tex, b.xz * 0.012 - vec2(TIME * 0.055, TIME * 0.03), 0.0).r;
	vec2 bend = vec2(0.75, 0.4) * (gust - 0.32) * 1.1 * wind + vec2(sin(TIME * 2.3 + b.x), cos(TIME * 1.9 + b.z)) * 0.05;
	vec2 away = w.xz - hero_pos.xz; float push = smoothstep(1.1, 0.1, length(away)) * step(abs(w.y - hero_pos.y), 1.5);
	bend += normalize(away + 0.001) * push * 0.8;
	float dist = length((VIEW_MATRIX * vec4(b, 1.0)).xyz); float k = 1.0 - smoothstep(fade_far * 0.65, fade_far, dist);
	vec3 off = vec3(bend.x, -dot(bend, bend) * 0.35, bend.y) * h * h * 0.6;
	VERTEX = VERTEX * k + (inverse(mat3(MODEL_MATRIX)) * off) * k;
	tip = h; NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(bend.x * 0.4, 1.0, bend.y * 0.4));
}
void fragment() { ALBEDO = col * mix(0.62, 1.28, tip); BACKLIGHT = col * 0.45; ROUGHNESS = 1.0; if (!FRONT_FACING) NORMAL = -NORMAL; NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.7)); }
