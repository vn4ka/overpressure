shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, blend_mix;
// Procedural planetary ring on a single quad (radius = distance from UV centre, 0..1).
// Soft translucent ice/dust bands with gaps; depth test lets the planet occlude the far arc.

uniform vec3 ring_color_a : source_color = vec3(0.72, 0.84, 0.95);
uniform vec3 ring_color_b : source_color = vec3(0.98, 0.94, 0.86);
uniform float inner = 0.58;
uniform float outer = 0.99;
uniform float opacity = 0.62;

float hash11(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

float band_noise(float r) {
	float v = 0.0;
	v += 0.55 * hash11(floor(r * 26.0));
	v += 0.3 * hash11(floor(r * 61.0) + 7.0);
	v += 0.15 * hash11(floor(r * 130.0) + 19.0);
	return v;
}

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float mask = smoothstep(inner, inner + 0.035, r) * (1.0 - smoothstep(outer - 0.06, outer, r));
	// Cassini-like gaps
	float gap = smoothstep(0.70, 0.715, r) * (1.0 - smoothstep(0.735, 0.75, r));
	gap += smoothstep(0.84, 0.85, r) * (1.0 - smoothstep(0.865, 0.875, r));
	float density = clamp(band_noise(r * 2.2) * 1.25, 0.0, 1.0);
	float alpha = mask * (1.0 - gap * 0.85) * (0.35 + 0.65 * density) * opacity;
	// fade near the outer edge & add a faint bright inner edge
	alpha *= 0.75 + 0.25 * smoothstep(outer, inner, r);
	vec3 col = mix(ring_color_a, ring_color_b, band_noise(r * 3.1 + 3.0));
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
