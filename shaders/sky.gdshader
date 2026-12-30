shader_type sky;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 zenith : source_color = vec3(0.16, 0.34, 0.66);
uniform vec3 mid : source_color = vec3(0.46, 0.66, 0.85);
uniform vec3 horizon : source_color = vec3(1.0, 0.80, 0.60);
uniform vec3 glow_c : source_color = vec3(1.0, 0.62, 0.34);
uniform vec3 below : source_color = vec3(0.86, 0.72, 0.70);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.93, 0.84);
uniform vec3 cloud_dark : source_color = vec3(0.60, 0.58, 0.76);
uniform float cover = 0.52;
uniform float storm = 0.0;
void sky() {
	vec3 d = EYEDIR; float y = d.y; vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.5, 0.4, 0.3); float sd = max(dot(d, sun), 0.0);
	vec3 c = mix(horizon, mid, smoothstep(0.0, 0.26, y)); c = mix(c, zenith, smoothstep(0.16, 0.85, y)); c = mix(c, below, smoothstep(0.0, -0.18, y));
	float fl = pow(max(dot(normalize(vec3(d.x, 0.0, d.z)), normalize(vec3(sun.x, 0.0, sun.z))), 0.0), 3.0);
	c += glow_c * fl * (1.0 - smoothstep(0.0, 0.42, abs(y))) * 0.42 + glow_c * pow(sd, 24.0) * 0.45;
	if (y > 0.01) {
		vec2 uv = d.xz / (y + 0.16); float t = TIME * 0.0025;
		vec3 a = texture(noise_tex, uv * 0.085 + t).rgb; vec3 b = texture(noise_tex, uv * 0.23 - t * 1.4).rgb; float det = texture(noise_tex, uv * 0.75).b;
		float den = a.r * 0.55 + a.g * 0.30 + b.g * 0.25 - det * 0.10; float th = 1.0 - cover - storm * 0.18; float m = smoothstep(th, th + 0.17, den);
		vec2 so = normalize(sun.xz) * 0.05; float den2 = texture(noise_tex, uv * 0.085 + t + so).r * 0.55 + a.g * 0.30 + b.g * 0.25; float lit = clamp(0.62 + (den - den2) * 5.0, 0.0, 1.0) * (1.0 - smoothstep(th + 0.1, th + 0.45, den) * 0.45);
		vec3 cl = mix(cloud_dark, cloud_lit, lit) + glow_c * pow(sd, 6.0) * 0.5; c = mix(c, cl, m * smoothstep(0.02, 0.22, y) * 0.92);
	}
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(0.55, 0.52, 0.72), storm * 0.65);
	if (LIGHT0_ENABLED) c += LIGHT0_COLOR * smoothstep(0.9994, 0.9998, dot(d, sun)) * 14.0 * (1.0 - storm);
	COLOR = c;
}
