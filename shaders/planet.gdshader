shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, depth_draw_opaque;
// Procedural planet seen during interplanetary transit: oceans, continents, polar ice,
// drifting clouds, night-side city lights and a soft atmosphere rim.
// Noise is built from smooth analytic sine-warped waves (no floor/hash cells), so the
// sphere shading is C-infinity continuous with no seams or tiling artifacts.

uniform vec3 ocean_color : source_color = vec3(0.05, 0.22, 0.45);
uniform vec3 ocean_shallow : source_color = vec3(0.10, 0.42, 0.55);
uniform vec3 land_color : source_color = vec3(0.28, 0.40, 0.22);
uniform vec3 land_color_b : source_color = vec3(0.55, 0.42, 0.30);
uniform vec3 atmo_color : source_color = vec3(0.35, 0.65, 1.0);
uniform vec3 cloud_color : source_color = vec3(0.95, 0.97, 1.0);
uniform vec3 sun_dir = vec3(0.45, 0.35, 0.82);
uniform float seed = 0.0;
uniform float cloud_cover = 0.52;
uniform float cloud_speed = 0.012;
uniform float city_lights = 0.7;
uniform float sea_level = 0.0;
uniform float atmo_power = 2.4;
uniform float ice_line = 0.80;

vec3 rot1(vec3 p) {
	return vec3(
		0.80 * p.x - 0.36 * p.y + 0.48 * p.z,
		0.36 * p.x + 0.88 * p.y - 0.30 * p.z,
		-0.48 * p.x + 0.30 * p.y + 0.82 * p.z
	);
}

vec3 rot2(vec3 p) {
	return vec3(
		0.54 * p.x + 0.72 * p.y - 0.44 * p.z,
		-0.68 * p.x + 0.66 * p.y + 0.32 * p.z,
		0.50 * p.x - 0.22 * p.y + 0.84 * p.z
	);
}

float wave(vec3 p) {
	// smooth scalar field in [0,1]
	float a = sin(p.x + 1.3 * sin(p.y * 0.9 + 0.4) + 0.7 * sin(p.z * 1.1 + 1.7));
	float b = cos(p.y * 1.15 + 1.1 * sin(p.z * 0.85 + 2.1) + 0.6 * sin(p.x * 1.3 + 0.3));
	float c = sin(p.z * 0.95 + 0.8 * cos(p.x * 1.05 + 1.0) + 0.5 * sin(p.y * 1.4));
	return clamp(0.5 + 0.28 * a + 0.22 * b + 0.12 * c, 0.0, 1.0);
}

float fbm(vec3 p) {
	float s = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	for (int i = 0; i < 5; i++) {
		s += amp * wave(p);
		norm += amp;
		p = (i == 0 ? rot1(p) : rot2(p)) * 2.03 + vec3(1.7, 9.2, 3.4);
		amp *= 0.5;
	}
	return s / norm;
}

float ridged(vec3 p) {
	float s = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	for (int i = 0; i < 4; i++) {
		float n = 1.0 - abs(wave(p) * 2.0 - 1.0);
		s += amp * n * n;
		norm += amp;
		p = rot2(p) * 2.07 + vec3(3.1, 7.7, 1.9);
		amp *= 0.5;
	}
	return s / norm;
}

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 n = normalize(v_world_pos - center);
	vec3 view_vec = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 p = n + vec3(seed * 3.17, seed * 1.31, seed * 2.03);
	// continents: large fbm + ridged detail
	float h = fbm(p * 2.1) * 0.72 + ridged(p * 5.5) * 0.28;
	float land = smoothstep(sea_level + 0.50, sea_level + 0.545, h);
	float elev = smoothstep(sea_level + 0.54, sea_level + 0.70, h);
	vec3 ocean = mix(ocean_color, ocean_shallow, smoothstep(sea_level + 0.40, sea_level + 0.52, h));
	vec3 land_c = mix(land_color, land_color_b, elev * 0.85 + 0.15 * wave(p * 14.0));
	vec3 surf = mix(ocean, land_c, land);
	// polar ice caps
	float lat = abs(n.y);
	float ice = smoothstep(ice_line - 0.06, ice_line + 0.05, lat + (fbm(p * 9.0) - 0.5) * 0.12);
	surf = mix(surf, vec3(0.88, 0.93, 0.98), ice);
	// clouds (two layers, slowly drifting)
	vec3 cp = p * 3.1 + vec3(TIME * cloud_speed, 0.0, TIME * cloud_speed * 0.4);
	float c1 = fbm(cp);
	float c2 = fbm(cp * 2.3 + vec3(4.0, 2.0, 9.0));
	float cm = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.22, c1 * 0.75 + c2 * 0.25);
	// lighting (sun_dir is in planet-local space -> rotate into world)
	vec3 l = normalize((MODEL_MATRIX * vec4(normalize(sun_dir), 0.0)).xyz);
	float ndl = dot(n, l);
	float day = smoothstep(-0.12, 0.35, ndl);
	float diff = max(ndl, 0.0);
	vec3 lit = surf * (0.03 + 0.95 * diff * day);
	// ocean glint
	float glint = pow(max(dot(reflect(-l, n), view_vec), 0.0), 24.0) * (1.0 - land) * (1.0 - cm) * day;
	lit += vec3(0.7, 0.85, 1.0) * glint * 0.55;
	// clouds lit
	vec3 cloud_lit = cloud_color * (0.03 + 0.82 * diff * day + 0.04 * day);
	vec3 col = mix(lit, cloud_lit, cm * (1.0 - ice * 0.5));
	// night-side city lights on land (clustered sparkles from high-frequency waves)
	float night = smoothstep(0.05, -0.25, ndl);
	float sparkle = wave(p * 37.0 + vec3(5.0, 2.0, 7.0)) * wave(p * 53.0 + vec3(9.0, 1.0, 3.0));
	float spark = smoothstep(0.52, 0.7, sparkle) * smoothstep(0.45, 0.65, h) * (1.0 - ice);
	col += vec3(1.0, 0.62, 0.28) * spark * night * city_lights * (1.0 - cm * 0.85);
	// atmosphere rim
	float rim = pow(1.0 - clamp(dot(n, view_vec), 0.0, 1.0), atmo_power);
	float sun_side = smoothstep(-0.35, 0.45, ndl);
	col += atmo_color * rim * (0.08 + 0.7 * sun_side);
	// subtle terminator scattering
	col += atmo_color * pow(1.0 - abs(ndl), 6.0) * 0.1 * (1.0 - land * 0.4);
	ALBEDO = col;
}
