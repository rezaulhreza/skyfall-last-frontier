shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;
// Placement preview: a clear tint with a drawn grid and a bright silhouette edge.
uniform vec4 tint : source_color = vec4(0.25, 0.9, 0.75, 1.0);
varying vec3 mp; varying vec3 mn;
void vertex() { mp = VERTEX; mn = abs(NORMAL); VERTEX += NORMAL * 0.012; }
void fragment() {
	vec2 q = mn.x > mn.y && mn.x > mn.z ? mp.zy : mn.y > mn.z ? mp.xz : mp.xy;
	vec2 g = abs(fract(q * 1.0 + 0.5) - 0.5); vec2 w = fwidth(q) + 0.012;
	float line = 1.0 - min(smoothstep(0.0, w.x, g.x), smoothstep(0.0, w.y, g.y));
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	float sweep = smoothstep(0.92, 1.0, fract(mp.y * 0.33 - TIME * 0.6));
	ALBEDO = tint.rgb * (0.9 + 0.5 * line + 0.4 * sweep);
	ALPHA = clamp(0.24 + 0.42 * line + 0.45 * rim + 0.18 * sweep, 0.0, 0.85);
}
