shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
instance uniform vec4 col : source_color = vec4(1.0);
void fragment() { float h = 1.0 - UV.y * 2.0; h = clamp(1.0 - UV.y / 0.5, 0.0, 1.0); float f = pow(abs(dot(NORMAL, VIEW)), 1.6); ALBEDO = col.rgb * 1.5; ALPHA = f * pow(1.0 - h, 2.2) * 0.55; }
