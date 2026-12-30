shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, depth_prepass_alpha;
// Leaf cards. Normals are spherical (baked in Blender) so crowns shade as soft volumes.
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
global uniform float wind;
instance uniform vec3 tint_a : source_color = vec3(1.0);
varying vec3 vc; varying float hue;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 0.9;
	float gust = textureLod(noise_tex, w.xz * 0.006 + vec2(t * 0.05, t * 0.02), 0.0).r;
	float h = clamp(VERTEX.y * 0.12, 0.0, 1.2);
	VERTEX.xz += (vec2(sin(t * 1.3 + w.x * 0.3), cos(t * 1.1 + w.z * 0.3)) * 0.05 + (gust - 0.4) * 0.45) * h * wind;
	VERTEX.y += sin(t * 5.0 + dot(w, vec3(1.7))) * 0.025 * wind;
	vc = pow(COLOR.rgb, vec3(2.2)); hue = fract(sin(dot(floor(MODEL_MATRIX[3].xz), vec2(12.98, 78.23))) * 43758.5);
}
void fragment() {
	vec4 l = texture(leaf_tex, UV);
	ALBEDO = l.rgb * vc * tint_a * mix(vec3(0.86, 0.95, 0.85), vec3(1.12, 1.04, 0.95), hue);
	float near = smoothstep(0.7, 2.4, -VERTEX.z); // leaves thin out right in front of the camera
	ALPHA = l.a * step(fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))), near + 0.001); ALPHA_SCISSOR_THRESHOLD = 0.38;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.15));
	BACKLIGHT = ALBEDO * 0.55; ROUGHNESS = 1.0;
}
