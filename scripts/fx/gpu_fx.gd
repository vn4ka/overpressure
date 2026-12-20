class_name GpuFx
extends RefCounted
## GPU-simulated particle physics for bursts: metallic debris chunks and embers rendered with
## GPUParticles3D (Vulkan compute particles on Forward+) that collide with the arena floor via a
## GPUParticlesCollisionHeightField3D. Density follows Game.settings.particle_density.

const COLLIDER_GROUP := "gpu_floor_collider"


static func _density() -> float:
	return clampf(float(Game.settings.get("particle_density", 1.0)), 0.25, 2.0)


static func _root(tree: SceneTree) -> Node:
	var r := tree.get_first_node_in_group("fx_root")
	if r != null:
		return r
	if tree.current_scene != null:
		return tree.current_scene
	return tree.root


## Height-field collider covering the arena floor (height = 0). Created once; GPU particles bounce.
static func ensure_collider(tree: SceneTree) -> void:
	var existing: Array = tree.get_nodes_in_group(COLLIDER_GROUP)
	for e: Node in existing:
		if is_instance_valid(e):
			return
	var hf := GPUParticlesCollisionHeightField3D.new()
	hf.name = "GpuFloorCollider"
	hf.size = Vector3(56.0, 8.0, 56.0)
	hf.resolution = 3  # enum index: 512 cells
	hf.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	hf.position = Vector3(0.0, 0.0, 0.0)
	hf.add_to_group(COLLIDER_GROUP)
	_root(tree).add_child(hf)


## One-shot GPU debris burst: little metal/tile chunks with gravity + angular spin that bounce
## on the arena floor (height-field collision on the GPU). Used for explosions, slams, blades.
static func debris(
	tree: SceneTree,
	pos: Vector3,
	direction: Vector3 = Vector3.UP,
	energy: float = 1.0,
	color: Color = Color(0.66, 0.63, 0.58),
	amount: int = 22,
	speed: float = 8.0,
	size: float = 0.06,
	life: float = 1.6
) -> void:
	ensure_collider(tree)
	var n := maxi(int(round(float(amount) * _density())), 2)
	var gp := GPUParticles3D.new()
	gp.amount = n
	gp.lifetime = life
	gp.one_shot = true
	gp.explosiveness = 0.92
	gp.randomness = 0.3
	gp.collision_base_size = 0.05
	gp.visibility_aabb = AABB(Vector3(-12.0, -4.0, -12.0), Vector3(24.0, 16.0, 24.0))
	gp.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = direction.normalized() if direction.length() > 0.01 else Vector3.UP
	pm.spread = 78.0
	pm.initial_velocity_min = speed * 0.35 * energy
	pm.initial_velocity_max = speed * energy
	pm.gravity = Vector3(0.0, -24.0, 0.0)
	pm.damping_min = 0.4
	pm.damping_max = 1.8
	pm.scale_min = size * 0.5
	pm.scale_max = size * 1.7
	pm.angular_velocity_min = -600.0
	pm.angular_velocity_max = 600.0
	pm.color = color
	gp.process_material = pm
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = true
	mat.metallic = 0.55
	mat.roughness = 0.5
	mesh.material = mat
	gp.draw_pass_1 = mesh
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root(tree).add_child(gp)
	gp.global_position = pos
	gp.emitting = true
	gp.finished.connect(gp.queue_free)


## One-shot GPU ember burst (additive glowing sparks that collide with the floor).
static func embers(tree: SceneTree, pos: Vector3, radius: float = 5.0, scale: float = 1.0) -> void:
	ensure_collider(tree)
	var n := maxi(int(round(34.0 * _density() * scale)), 4)
	var gp := GPUParticles3D.new()
	gp.amount = n
	gp.lifetime = 1.3
	gp.one_shot = true
	gp.explosiveness = 0.95
	gp.randomness = 0.4
	gp.collision_base_size = 0.04
	gp.visibility_aabb = AABB(Vector3(-14.0, -4.0, -14.0), Vector3(28.0, 18.0, 28.0))
	gp.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 7.0 + radius * 1.1
	pm.gravity = Vector3(0.0, -7.0, 0.0)
	pm.damping_min = 1.2
	pm.damping_max = 2.8
	pm.scale_min = 0.06
	pm.scale_max = 0.2
	pm.color = Color(1.0, 0.55, 0.2, 0.9)
	gp.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/textures/fx/glow.png")
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	quad.material = mat
	gp.draw_pass_1 = quad
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root(tree).add_child(gp)
	gp.global_position = pos + Vector3(0.0, 0.4, 0.0)
	gp.emitting = true
	gp.finished.connect(gp.queue_free)
