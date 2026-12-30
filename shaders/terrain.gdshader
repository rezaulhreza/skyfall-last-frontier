shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Island top. COLOR = soil, rock, sand, paving weights (grass is the rest). UV2 = canyon tint, shard border.
uniform sampler2DArray detail_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 grass_a : source_color = vec3(0.36, 0.52, 0.17);
uniform vec3 grass_b : source_color = vec3(0.70, 0.70, 0.27);
uniform vec3 grass_c : source_color = vec3(0.20, 0.42, 0.22);
uniform vec3 soil : source_color = vec3(0.80, 0.62, 0.42);
uniform vec3 rock : source_color = vec3(0.66, 0.60, 0.60);
uniform vec3 sand : source_color = vec3(0.95, 0.83, 0.62);
uniform vec3 pave : source_color = vec3(0.94, 0.84, 0.70);
uniform vec3 red_a : source_color = vec3(0.88, 0.50, 0.30);
uniform vec3 red_b : source_color = vec3(0.72, 0.33, 0.22);
instance uniform vec3 origin = vec3(0.0);
instance uniform float danger = 0.0;
varying vec3 op; varying vec3 on;
void vertex() { op = VERTEX + origin; on = NORMAL; }
void fragment() {
	vec2 p = op.xz;
	vec4 w4 = COLOR; float g = clamp(1.0 - dot(w4, vec4(1.0)), 0.0, 1.0);
	vec3 n1 = texture(noise_tex, p * 0.0073).rgb; vec3 n2 = texture(noise_tex, p * 0.031).rgb;
	vec3 dg = texture(detail_tex, vec3(p * 0.33, 0.0)).rgb * 2.0; vec3 ds = texture(detail_tex, vec3(p * 0.24, 1.0)).rgb * 2.0;
	vec3 tw = pow(abs(on), vec3(4.0)); tw /= dot(tw, vec3(1.0));
	vec3 dr = (texture(detail_tex, vec3(op.zy * 0.16, 2.0)).rgb * tw.x + texture(detail_tex, vec3(p * 0.16, 2.0)).rgb * tw.y + texture(detail_tex, vec3(op.xy * 0.16, 2.0)).rgb * tw.z) * 2.0;
	vec3 da = texture(detail_tex, vec3(p * 0.28, 3.0)).rgb * 2.0; vec3 dp = texture(detail_tex, vec3(p * 0.22, 4.0)).rgb * 2.0;
	float n3 = texture(noise_tex, p * 0.11).r - 0.5; float n4 = texture(noise_tex, p * 0.37).b - 0.5; w4 = smoothstep(vec4(0.0), vec4(1.0), clamp(w4 + (n3 * 0.9 + n4 * 0.35) * 4.0 * w4 * (1.0 - w4), 0.0, 1.0)); g = clamp(1.0 - dot(w4, vec4(1.0)), 0.0, 1.0);
	// height-aware blend keeps material edges crisp and painterly
	float hs = dot(ds, vec3(0.33)); float hr = dot(dr, vec3(0.33)); float hp = dot(dp, vec3(0.33)); float hg = dot(dg, vec3(0.33));
	float wg = g * (0.6 + hg * 0.6); vec4 w = w4 * vec4(0.5 + hs * 0.6, 0.4 + hr * 0.8, 0.8 + n2.r * 0.3, 0.55 + hp * 0.6);
	float mx = max(wg, max(max(w.x, w.y), max(w.z, w.w))) - 0.18; wg = max(wg - mx, 0.0); w = max(w - mx, 0.0); float s = wg + dot(w, vec4(1.0));
	vec3 grass = mix(mix(grass_a, grass_b, smoothstep(0.42, 0.72, n1.r)), grass_c, smoothstep(0.55, 0.30, n1.g) * 0.8) * mix(0.82, 1.15, n2.r);
	float strata = 0.5 + 0.5 * sin(op.y * 2.2 + n2.r * 3.0);
	vec3 rk = mix(rock, mix(red_b, red_a, strata), UV2.x); vec3 sd = mix(sand, mix(red_a, sand, 0.25), UV2.x);
	vec3 c = (grass * mix(vec3(1.0), dg, 0.8) * wg + soil * ds * w.x + rk * dr * w.y + sd * da * mix(0.92, 1.08, n2.r) * w.z + pave * dp * mix(vec3(0.93, 0.88, 0.90), vec3(1.05), n1.g) * w.w) / s;
	vec3 nt = (texture(normal_tex, vec3(p * 0.28, 0.0)).rgb * (wg + w.x + w.z) + texture(normal_tex, vec3(p * 0.16, 1.0)).rgb * w.y + texture(normal_tex, vec3(p * 0.22, 2.0)).rgb * w.w) / s * 2.0 - 1.0;
	vec3 wn = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(nt.x * 0.55, 0.0, -nt.y * 0.55, 0.0)).xyz); NORMAL = wn;
	ALBEDO = c; ROUGHNESS = mix(0.95, 0.72, w.w / s); SPECULAR = 0.25;
	if (danger > 0.001) {
		float cr = 1.0 - smoothstep(0.0, 0.05 + 0.05 * danger, abs(texture(noise_tex, p * 0.045).r - 0.5));
		float e = pow(UV2.y, 2.5) * 1.6 + cr * smoothstep(0.15, 1.0, danger);
		float pulse = 0.7 + 0.3 * sin(TIME * 7.0 + p.x * 0.2);
		EMISSION = vec3(1.0, 0.26, 0.07) * e * danger * pulse * 3.0; ALBEDO = mix(c, vec3(0.06, 0.02, 0.02), clamp(e * danger, 0.0, 0.85));
	}
}
