shader_type sky;
// Per-chapter city sky: gradient, stars, moon with halo and drifting cloud noise.

uniform vec3 top_color : source_color = vec3(0.03, 0.05, 0.11);
uniform vec3 horizon_color : source_color = vec3(0.15, 0.21, 0.32);
uniform vec3 ground_color : source_color = vec3(0.02, 0.02, 0.03);
uniform vec3 cloud_color : source_color = vec3(0.5, 0.55, 0.68);
uniform vec3 moon_color : source_color = vec3(0.85, 0.9, 1.0);
uniform vec3 moon_dir = vec3(-0.35, 0.42, -0.84);
uniform float star_intensity = 0.8;
uniform float cloud_amount = 0.5;
uniform float moon_size = 0.05;
uniform float moon_energy = 1.0;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(i);
	float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z
	);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(horizon_color, top_color, pow(h, 0.42));
	col = mix(col, ground_color, clamp(-d.y * 3.5, 0.0, 1.0));

	// stars (higher density near the zenith)
	vec3 sp = d * 210.0;
	vec3 cell = floor(sp);
	float st = hash13(cell);
	float twinkle = 0.7 + 0.3 * sin(TIME * 1.7 + st * 80.0);
	float star = smoothstep(0.9962, 0.9995, st) * smoothstep(0.02, 0.3, d.y);
	star += smoothstep(0.9988, 1.0, hash13(cell * 0.37 + 11.0)) * 0.6 * smoothstep(0.1, 0.5, d.y);
	col += vec3(0.86, 0.92, 1.0) * star * star_intensity * 2.4 * twinkle;

	// moon disc + halo
	vec3 md = normalize(moon_dir);
	float mdot = dot(d, md);
	float disc = smoothstep(cos(moon_size * 1.35), cos(moon_size * 0.8), mdot);
	col += moon_color * disc * 1.5 * moon_energy;
	col += moon_color * pow(max(mdot, 0.0), 42.0) * 0.28 * moon_energy;

	// drifting clouds
	if (cloud_amount > 0.001 && d.y > 0.01) {
		vec2 uv = d.xz / (d.y + 0.16) * 0.85;
		vec3 cp = vec3(uv * 1.25 + vec2(TIME * 0.008, 0.0), 1.0);
		float n = noise3(cp) * 0.62 + noise3(cp * 2.6 + vec3(4.0, 2.0, 0.0)) * 0.38;
		float cl = smoothstep(0.58 - cloud_amount * 0.28, 0.86, n);
		cl *= smoothstep(0.01, 0.2, d.y);
		col = mix(col, cloud_color, cl * 0.62);
	}
	COLOR = col;
}
