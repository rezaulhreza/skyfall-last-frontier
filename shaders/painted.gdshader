shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Shared material for every modelled asset. Vertex data layout is documented in art/src/kit.py.
uniform sampler2DArray detail_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float glow_power = 2.6;
global uniform float power_level;
instance uniform vec3 tint_a : source_color = vec3(1.0);
instance uniform vec3 tint_b : source_color = vec3(1.0);
instance uniform vec3 tint_c : source_color = vec3(1.0);
instance uniform vec3 tint_d : source_color = vec3(1.0);
instance uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform float damage = 0.0;
varying vec3 mp; varying vec3 mn; varying flat vec4 mat;
void vertex() {
	mp = VERTEX; mn = NORMAL; mat = vec4(UV, UV2 * 8.0);
}
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	int slot = int(mat.z + 0.5); int layer = int(mat.w + 0.5);
	if (slot == 1) c *= tint_a; else if (slot == 2) c *= tint_b; else if (slot == 3) c *= tint_c; else if (slot == 4) c *= tint_d;
	if (layer > 0) {
		vec3 w = pow(abs(mn), vec3(5.0)); w /= dot(w, vec3(1.0)); float s = layer == 5 ? 0.45 : 0.6; float l = float(layer);
		vec3 d = texture(detail_tex, vec3(mp.zy * s, l)).rgb * w.x + texture(detail_tex, vec3(mp.xz * s, l)).rgb * w.y + texture(detail_tex, vec3(mp.xy * s * vec2(1.0, -1.0), l)).rgb * w.z;
		c *= mix(vec3(1.0), d * 2.0, 0.85);
	}
	if (damage > 0.01) {
		float n = texture(noise_tex, mp.xy * 0.21 + mp.z * 0.17).g;
		float k = smoothstep(damage * 0.75, damage * 0.75 - 0.07, 1.0 - n);
		c = mix(c, vec3(0.05, 0.035, 0.05), k * 0.85);
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(c, flash.rgb, flash.a);
	ROUGHNESS = mat.x; METALLIC = mat.y * 0.75; SPECULAR = 0.35;
	EMISSION = c * COLOR.a * glow_power * mix(0.25, 1.0, power_level) + flash.rgb * flash.a * 1.5 + c * rim * 0.18;
}
