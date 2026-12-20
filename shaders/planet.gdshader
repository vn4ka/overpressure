shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, depth_draw_opaque;
// Procedural planet seen during interplanetary transit: oceans, continents, polar ice,
// drifting clouds, night-side city lights and a soft atmosphere rim.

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
	for (int i = 0; i < 6; i++) {
		s += a * vnoise(p);
		p = p * 2.07 + vec3(5.2, 1.3, 8.8);
		a *= 0.5;
	}
	return s;
}

float ridged(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		float n = 1.0 - abs(vnoise(p) * 2.0 - 1.0);
		s += a * n * n;
		p = p * 2.11 + vec3(3.1, 7.7, 1.9);
		a *= 0.5;
	}
	return s;
}

varying vec3 v_local;
varying vec3 v_world_n;

void vertex() {
	v_local = normalize(VERTEX);
	v_world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = normalize(v_local) + vec3(seed * 3.17, seed * 1.31, seed * 2.03);
	// continents: large fbm + ridged detail
	float h = fbm(p * 2.1) * 0.72 + ridged(p * 5.5) * 0.28;
	float land = smoothstep(sea_level + 0.50, sea_level + 0.545, h);
	float elev = smoothstep(sea_level + 0.54, sea_level + 0.70, h);
	vec3 ocean = mix(ocean_color, ocean_shallow, smoothstep(sea_level + 0.40, sea_level + 0.52, h));
	vec3 land_c = mix(land_color, land_color_b, elev * 0.85 + 0.15 * vnoise(p * 14.0));
	vec3 surf = mix(ocean, land_c, land);
	// polar ice caps
	float lat = abs(normalize(v_local).y);
	float ice = smoothstep(ice_line - 0.06, ice_line + 0.05, lat + (fbm(p * 9.0) - 0.5) * 0.12);
	surf = mix(surf, vec3(0.88, 0.93, 0.98), ice);
	// clouds (two layers, slowly drifting)
	vec3 cp = p * 3.1 + vec3(TIME * cloud_speed, 0.0, TIME * cloud_speed * 0.4);
	float c1 = fbm(cp);
	float c2 = fbm(cp * 2.3 + vec3(4.0, 2.0, 9.0));
	float cm = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.22, c1 * 0.75 + c2 * 0.25);
	// lighting
	vec3 n = normalize(v_world_n);
	vec3 l = normalize(sun_dir);
	float ndl = dot(n, l);
	float day = smoothstep(-0.12, 0.35, ndl);
	float diff = max(ndl, 0.0);
	vec3 lit = surf * (0.03 + 0.95 * diff * day);
	// ocean glint
	float glint = pow(max(dot(reflect(-l, n), normalize(CAMERA_POSITION_WORLD - (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)), 0.0), 24.0) * (1.0 - land) * (1.0 - cm) * day;
	lit += vec3(0.7, 0.85, 1.0) * glint * 0.55;
	// clouds lit
	vec3 cloud_lit = cloud_color * (0.03 + 0.82 * diff * day + 0.04 * day);
	vec3 col = mix(lit, cloud_lit, cm * (1.0 - ice * 0.5));
	// night-side city lights on land
	float night = smoothstep(0.05, -0.25, ndl);
	float spark = smoothstep(0.80, 0.96, vnoise(p * 70.0)) * smoothstep(0.45, 0.65, h) * (1.0 - ice);
	col += vec3(1.0, 0.62, 0.28) * spark * night * city_lights * (1.0 - cm * 0.85);
	// atmosphere rim
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), atmo_power);
	float sun_side = smoothstep(-0.35, 0.45, ndl);
	col += atmo_color * rim * (0.08 + 0.7 * sun_side);
	// subtle terminator scattering
	col += atmo_color * pow(1.0 - abs(ndl), 6.0) * 0.1 * (1.0 - land * 0.4);
	ALBEDO = col;
}
