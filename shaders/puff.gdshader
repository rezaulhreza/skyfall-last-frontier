shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix, fog_disabled;
// Billboard cumulus lobes with a fake spherical light.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 lit : source_color = vec3(1.0, 0.95, 0.88); uniform vec3 shade : source_color = vec3(0.68, 0.64, 0.82); uniform vec3 sun_dir = vec3(0.5, 0.4, 0.3);
varying float seed; varying vec3 sv; varying float dist;
void vertex() {
	seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5); vec3 c = MODEL_MATRIX[3].xyz; float s = length(MODEL_MATRIX[0].xyz);
	vec3 r = INV_VIEW_MATRIX[0].xyz; vec3 u = INV_VIEW_MATRIX[1].xyz; vec3 w = c + (r * VERTEX.x + u * VERTEX.y) * s; dist = length(c - CAMERA_POSITION_WORLD);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0); VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz; sv = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; p.y = -p.y; vec3 n = texture(noise_tex, UV * 0.55 + seed * 7.0 + TIME * 0.003).rgb; float r = length(p) + (n.g - 0.5) * 0.75 + (n.b - 0.5) * 0.18;
	float a = smoothstep(0.92, 0.38, r); vec3 nn = normalize(vec3(p + (n.rg - 0.5) * 0.9, 0.75)); float l = clamp(dot(nn, normalize(sv)) * 0.55 + 0.55 + (n.g - 0.5) * 0.5, 0.0, 1.0);
	ALBEDO = mix(shade, lit, l) + vec3(1.0, 0.6, 0.3) * pow(1.0 - a, 2.0) * max(-sv.z, 0.0) * 0.4;
	float z = texture(depth_tex, SCREEN_UV).r; vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); float sd = -q.z / q.w + VERTEX.z;
	ALPHA = a * 0.85 * clamp(sd / 14.0, 0.0, 1.0) * smoothstep(6.0, 60.0, dist);
}
