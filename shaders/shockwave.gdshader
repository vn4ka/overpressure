shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Expanding shockwave shell: bright turbulent rim, white-hot when fresh, fades as it grows.
uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.28, 1.0);
uniform float intensity = 1.0;
uniform float hot = 1.0;
uniform float turbulence = 1.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float ndv = clamp(abs(dot(n, normalize(VIEW))), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.6);
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float nz = vnoise(wp * 1.6 + vec3(0.0, -TIME * 1.2, TIME * 0.6)) * 0.65
		+ vnoise(wp * 4.3 - vec3(TIME * 0.8, 0.0, 0.0)) * 0.35;
	float body = rim * (1.5 + 0.7 * nz * turbulence) + 0.035 + 0.05 * nz * turbulence;
	vec3 hot_col = mix(tint.rgb, vec3(1.0, 0.94, 0.82), clamp(hot * rim * 1.2, 0.0, 1.0));
	vec3 col = mix(tint.rgb * 0.55, hot_col, 0.4 + 0.6 * hot) * body;
	ALBEDO = col * intensity * 1.6;
	ALPHA = clamp(body * intensity, 0.0, 1.0);
}
