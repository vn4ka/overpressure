shader_type sky;
// Procedural deep-space sky for interplanetary transit: nebula clouds, three star layers, sun.

uniform vec3 nebula_a : source_color = vec3(0.03, 0.06, 0.16);
uniform vec3 nebula_b : source_color = vec3(0.24, 0.08, 0.30);
uniform vec3 sun_dir = vec3(0.35, 0.25, -0.85);
uniform vec3 sun_color : source_color = vec3(1.0, 0.88, 0.75);
uniform float star_density = 1.0;
uniform float drift = 0.0;
uniform float warp = 0.0;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y), mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec3(11.7, 3.1, 7.9);
		a *= 0.5;
	}
	return s;
}

float stars(vec3 d, float scale, float thresh, float twinkle) {
	vec3 q = d * scale;
	vec3 ip = floor(q);
	vec3 fp = fract(q) - 0.5;
	float h = hash31(ip + vec3(7.0));
	if (h < thresh) {
		return 0.0;
	}
	float dist = length(fp);
	float bright = smoothstep(0.32, 0.0, dist);
	float tw = 0.7 + 0.3 * sin(TIME * (2.0 + h * 6.0) + h * 50.0) * twinkle;
	return bright * bright * tw * (0.4 + 0.6 * fract(h * 37.0));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	// deep-space nebula
	float n1 = fbm(d * 2.3 + vec3(drift, 0.0, 0.0));
	float n2 = fbm(d * 5.1 + vec3(3.7, 1.2, drift * 0.5));
	vec3 col = mix(nebula_a, nebula_b, smoothstep(0.42, 0.8, n1)) * (0.06 + 0.55 * n1 * n2);
	// faint galactic band
	float band = exp(-pow(abs(d.y * 1.2 + d.x * 0.45 - 0.1) * 2.4, 2.0));
	col += mix(nebula_a, vec3(0.2, 0.26, 0.4), 0.45) * band * 0.16 * (0.4 + n2);
	// stars
	float st = stars(d, 85.0, 0.9955, 1.0) * 1.0;
	st += stars(d, 150.0, 0.9955, 0.8) * 0.65;
	st += stars(d, 260.0, 0.9965, 0.6) * 0.4;
	// warp: stretch stars into streaks radiating from the flight direction
	if (warp > 0.01) {
		vec3 fwd = vec3(0.0, 0.0, -1.0);
		vec3 right = normalize(cross(fwd, vec3(0.0, 1.0, 0.0)));
		vec3 up = cross(right, fwd);
		vec2 uv = vec2(dot(d, right), dot(d, up)) / max(0.08, -dot(d, fwd));
		float h = hash31(vec3(floor(uv * 160.0), floor(TIME * 24.0)));
		float streak = smoothstep(0.35, 0.0, abs(fract(uv.x * 34.0 + uv.y * 21.0 + h) - 0.5)) * step(0.90, h);
		st += streak * warp * 1.8 * smoothstep(0.1, 0.8, length(uv));
	}
	st *= star_density;
	vec3 scol = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.88, 0.72), fract(sin(dot(floor(d * 170.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453));
	col += scol * st;
	// sun
	vec3 sd = normalize(sun_dir);
	float sdot = max(dot(d, sd), 0.0);
	col += sun_color * pow(sdot, 1800.0) * 6.0;
	col += sun_color * pow(sdot, 96.0) * 0.35;
	col += sun_color * pow(sdot, 10.0) * 0.05;
	COLOR = col;
}
