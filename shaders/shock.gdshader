shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.7, 0.4); uniform float fade = 1.0;
void fragment() { float r = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0); ALBEDO = col * r * 2.2; ALPHA = r * fade; }
