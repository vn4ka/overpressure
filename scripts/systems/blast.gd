class_name Blast
extends RefCounted
## Explosion / shockwave math + spawner.
##
## A detonation creates a Shockwave that expands at a finite speed (default 85 m/s).
## When the front reaches an entity in the "blast_targets" group it receives:
##   * impulse  = radial_falloff(d) * power * dir  +  ground-reflected wave (Mach stem)
##   * damage   = damage * damage_falloff(d) * (self_damage_mult if same team)
##   * occlusion: a ray from the blast centre to the target cuts impulse/damage to 20%
## Ground reflection: when the blast is within `reflect_range` of the floor, an image
## source mirrored below the floor adds an upward-biased wave (this is what makes
## floor rockets launch the player and bots into the air).

const DEFAULTS := {
	"power": 20.0,
	"radius": 8.0,
	"damage": 90.0,
	"speed": 85.0,
	"self_damage_mult": 0.3,
	"kind": "rocket",
	"team": -1,
	"sound": "explosion_rocket",
	"sound_db": 2.0,
	"reflect_factor": 0.35,
	"reflect_range": 1.25,
	"fx_scale": 1.0,
	"player_credit": false,
	"self_impulse_mult": 1.0,
}


## Normalised impulse falloff (0 at radius, ~1 at the centre).
static func radial_falloff(dist: float, radius: float) -> float:
	if dist >= radius or radius <= 0.0:
		return 0.0
	var t := clampf(1.0 - dist / radius, 0.0, 1.0)
	return pow(t, 1.35) / (1.0 + 0.05 * dist)


## Normalised damage falloff (0 at radius, 1 at the centre).
static func damage_falloff(dist: float, radius: float) -> float:
	if dist >= radius or radius <= 0.0:
		return 0.0
	return pow(clampf(1.0 - dist / radius, 0.0, 1.0), 1.1)


## World-space impulse vector (m/s) applied to a mass-1 target at `target`.
## `ground_y` is the floor height under the blast (<= -1e6 disables ground reflection).
static func compute_impulse(
	origin: Vector3,
	target: Vector3,
	radius: float,
	power: float,
	ground_y: float,
	reflect_factor: float = 0.35,
	reflect_range: float = 1.25
) -> Vector3:
	var raw_dist := origin.distance_to(target)
	if raw_dist > radius:
		return Vector3.ZERO
	var d := maxf(raw_dist, 0.25)
	var dir := (target - origin) / maxf(raw_dist, 0.001)
	if raw_dist < 0.001:
		dir = Vector3.UP
	var imp := dir * power * radial_falloff(d, radius)
	if ground_y > -1.0e6 and reflect_factor > 0.0:
		var h := origin.y - ground_y
		if h > -0.05 and h < reflect_range:
			var img := Vector3(origin.x, 2.0 * ground_y - origin.y, origin.z)
			var r2 := img.distance_to(target)
			var rr := radius * 1.08
			if r2 > 0.05 and r2 < rr:
				imp += (target - img) / r2 * power * reflect_factor * radial_falloff(r2, rr)
	return imp


## Spawns a shockwave. cfg keys: see DEFAULTS plus `source` (Node).
static func detonate(tree: SceneTree, origin: Vector3, cfg: Dictionary = {}) -> Shockwave:
	var sw := Shockwave.new()
	sw.setup(origin, cfg)
	var parent: Node = tree.current_scene
	if parent == null:
		parent = tree.root
	parent.add_child(sw)
	sw.global_position = origin
	var swarm := tree.get_first_node_in_group("gpu_swarm")
	if swarm != null and swarm.has_method("push_blast"):
		swarm.call("push_blast", origin, sw.radius, sw.power)
	# Rigid-body debris chunks (real collision physics, also pushed by later shockwaves)
	var dens := clampf(float(Game.settings.get("particle_density", 1.0)), 0.25, 2.0)
	var n_debris := int(round((2.0 + sw.radius * 0.4) * clampf(sw.fx_scale, 0.4, 1.4) * dens))
	for i in n_debris:
		var d := (
			Vector3(randf_range(-1.0, 1.0), randf_range(0.35, 1.0), randf_range(-1.0, 1.0))
			. normalized()
		)
		PhysicsProp.spawn_debris(
			tree,
			origin + d * 0.3,
			d * randf_range(3.0, 6.5) * sqrt(clampf(sw.power / 20.0, 0.5, 1.6)),
			clampf(sw.fx_scale, 0.6, 1.4) * 0.9
		)
	return sw
