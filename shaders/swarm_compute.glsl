#[compute]
#version 450
// GPU ember/debris field for OVERPRESSURE (runs as a Vulkan compute dispatch on the RTX 50 / sm_120 GPU).
// Each texel stores one particle: img_pos = (x,y,z,life), img_vel = (vx,vy,vz,seed).
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform image2D img_pos;
layout(rgba32f, set = 0, binding = 1) uniform image2D img_vel;

layout(push_constant, std430) uniform Params {
	vec4 emitter;   // xyz = emitter position, w = spawn radius
	vec4 blast;     // xyz = blast origin, w = current front radius (<0 = inactive)
	vec4 timing;    // x = dt, y = time, z = gravity, w = blast push power
	vec4 misc;      // x = respawn chance per step, y = drag, z = unused, w = seed
} P;

float hash(float n) {
	return fract(sin(n) * 43758.5453123);
}

void main() {
	ivec2 c = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = imageSize(img_pos);
	if (c.x >= sz.x || c.y >= sz.y) {
		return;
	}
	vec4 p = imageLoad(img_pos, c);
	vec4 v = imageLoad(img_vel, c);
	float dt = P.timing.x;
	float rnd = hash(float(c.x * 7919 + c.y * 104729) + P.misc.w + P.timing.y * 1.371);
	float rnd2 = fract(rnd * 97.31 + 0.13);

	if (p.w <= 0.0) {
		if (rnd < P.misc.x) {
			float a = rnd2 * 6.2831853;
			float r = sqrt(rnd) * P.emitter.w;
			p = vec4(P.emitter.xyz + vec3(cos(a) * r, rnd2 * 0.5, sin(a) * r), 1.1 + rnd2 * 1.7);
			v = vec4(cos(a) * (0.5 + rnd * 1.4), 1.0 + rnd2 * 2.4, sin(a) * (0.5 + rnd * 1.4), rnd);
		}
		imageStore(img_pos, c, p);
		imageStore(img_vel, c, v);
		return;
	}

	// forces: gravity + quadratic-ish drag
	v.y -= P.timing.z * dt;
	v.xyz *= max(1.0 - P.misc.y * dt, 0.0);

	// shockwave coupling: particles reached by the expanding front get kicked radially
	float bd = distance(p.xyz, P.blast.xyz);
	float front = P.blast.w;
	if (front > 0.0 && bd < front && bd > front - 5.0) {
		vec3 d = (p.xyz - P.blast.xyz) / max(bd, 0.35);
		v.xyz += d * P.timing.w * dt * 10.0;
	}

	p.xyz += v.xyz * dt;

	// floor bounce + arena bounds (matches the 48x48 m arena, 9.2 m walls)
	if (p.y < 0.045) {
		p.y = 0.045;
		if (v.y < 0.0) {
			v.y = -v.y * 0.42;
		}
		v.xz *= 0.7;
	}
	p.x = clamp(p.x, -23.2, 23.2);
	p.z = clamp(p.z, -23.2, 23.2);
	p.y = min(p.y, 11.5);

	p.w -= dt * (0.24 + 0.18 * rnd2);
	if (p.w < 0.0) {
		p.w = 0.0;
	}
	imageStore(img_pos, c, p);
	imageStore(img_vel, c, v);
}
