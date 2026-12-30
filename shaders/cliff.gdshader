shader_type spatial;
render_mode cull_disabled;
// Rocky sides, underside and fracture faces.
uniform sampler2DArray detail_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 top_c : source_color = vec3(0.74, 0.60, 0.50);
uniform vec3 mid_c : source_color = vec3(0.60, 0.46, 0.50);
uniform vec3 low_c : source_color = vec3(0.34, 0.31, 0.48);
uniform vec3 moss : source_color = vec3(0.36, 0.50, 0.20);
uniform float inner = 0.0;
instance uniform vec3 origin = vec3(0.0);
varying vec3 op; varying vec3 on;
void vertex() { op = VERTEX + origin; on = NORMAL; }
void fragment() {
	vec3 tw = pow(abs(on), vec3(4.0)); tw /= dot(tw, vec3(1.0));
	vec3 d = (texture(detail_tex, vec3(op.zy * 0.09, 2.0)).rgb * tw.x + texture(detail_tex, vec3(op.xz * 0.09, 2.0)).rgb * tw.y + texture(detail_tex, vec3(op.xy * 0.09, 2.0)).rgb * tw.z) * 2.0;
	float n = texture(noise_tex, op.xz * 0.012 + op.y * 0.01).r; float st = 0.5 + 0.5 * sin(op.y * 0.95 + n * 6.0);
	vec3 c = mix(mix(top_c, mid_c, smoothstep(2.0, -14.0, op.y + n * 6.0)), low_c, smoothstep(-14.0, -52.0, op.y)); c *= mix(0.78, 1.12, st);
	c = mix(c, moss, smoothstep(0.0, 1.0, on.y * 1.2 + min(op.y - origin.y + 2.0, 1.0) * 0.16 + n - 0.5) * 0.8 * (1.0 - inner));
	ALBEDO = c * mix(vec3(1.0), d, 0.95); ROUGHNESS = 0.95; SPECULAR = 0.2;
	float vein = 1.0 - smoothstep(0.0, 0.025, abs(texture(noise_tex, op.xy * 0.017 + op.z * 0.013).g - 0.5));
	EMISSION = vec3(0.25, 0.85, 0.85) * vein * smoothstep(-12.0, -40.0, op.y) * 1.2 + vec3(1.0, 0.4, 0.15) * inner * vein * 1.2;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
