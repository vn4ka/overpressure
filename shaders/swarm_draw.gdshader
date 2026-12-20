shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Renders the GPU-simulated ember/debris field (compute shader output in two RGBA32F textures).
// One MultiMesh of quads: every instance fetches its particle position/velocity with texelFetch
// and stretches into a velocity-aligned streak. All motion is computed on the GPU.
uniform sampler2D pos_tex : filter_nearest, repeat_disable;
uniform sampler2D vel_tex : filter_nearest, repeat_disable;
uniform int tex_w = 64;
uniform float size = 0.09;
uniform float intensity = 1.0;

varying float v_life;

void vertex() {
	int id = INSTANCE_ID;
	ivec2 c = ivec2(id % tex_w, id / tex_w);
	vec4 p = texelFetch(pos_tex, c, 0);
	vec4 v = texelFetch(vel_tex, c, 0);
	v_life = p.w;
	vec3 wp = p.xyz;
	vec4 vp = VIEW_MATRIX * vec4(wp, 1.0);
	vec4 vv = VIEW_MATRIX * vec4(wp + v.xyz * 0.03, 1.0);
	vec2 dir = vv.xy - vp.xy;
	float dl = length(dir);
	vec2 d2 = dl > 1e-5 ? dir / dl : vec2(0.0, 1.0);
	vec2 perp = vec2(-d2.y, d2.x);
	float stretch = clamp(dl * 20.0, 0.0, 4.0);
	float s = size * (0.5 + 0.5 * clamp(v_life, 0.0, 1.6));
	float vis = step(0.001, p.w);
	vp.xy += (d2 * VERTEX.y * (1.0 + stretch) + perp * VERTEX.x) * s * vis * 2.0;
	vp.z += 0.02 * vis;
	VERTEX = (inverse(VIEW_MATRIX) * vp).xyz;
}

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float core = pow(clamp(1.0 - r, 0.0, 1.0), 2.4);
	float k = clamp(v_life / 2.2, 0.0, 1.0);
	vec3 hot = vec3(1.0, 0.86, 0.62);
	vec3 cool = vec3(1.0, 0.32, 0.07);
	ALBEDO = mix(cool, hot, k) * core * intensity * (0.3 + 0.7 * k) * 2.4;
	ALPHA = clamp(core * (0.3 + 0.7 * k), 0.0, 1.0);
}
