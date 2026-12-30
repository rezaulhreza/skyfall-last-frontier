shader_type spatial;
// Authored character textures + dyeable cloth (mask in albedo alpha), rim light and hit flash.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D orm_tex : filter_linear_mipmap;
uniform bool dye = false;
uniform bool hair = false;
uniform bool use_orm = false;
uniform float rough = 0.6;
instance uniform vec3 tint_a : source_color = vec3(1.0);
instance uniform vec3 tint_b : source_color = vec3(1.0);
instance uniform vec3 tint_c : source_color = vec3(1.0);
instance uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
void fragment() {
	vec4 t = texture(albedo_tex, UV); vec3 c = t.rgb;
	if (dye) { float l = dot(c, vec3(0.25, 0.65, 0.1)); vec3 d = tint_a * (0.10 + 1.15 * smoothstep(0.0, 0.20, l)); c = mix(sqrt(c) * c * 0.5 + c * tint_b * 1.25, d, t.a); }
	else if (hair) { float l = dot(c, vec3(0.33)); c = tint_c * (0.35 + 1.1 * l); }
	vec3 orm = use_orm ? texture(orm_tex, UV).rgb : vec3(1.0, rough, 0.0);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	ALBEDO = mix(c, flash.rgb, flash.a); AO = mix(1.0, orm.r, 0.6); ROUGHNESS = orm.g; METALLIC = orm.b; SPECULAR = 0.4;
	EMISSION = c * rim * 0.35 + flash.rgb * flash.a * 1.4;
}
