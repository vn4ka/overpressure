class_name PhysicsProp
extends RigidBody3D
## Dynamic rigid-body prop (scrap crate / canister) simulated by Godot Physics 3D: rests on the
## floor, collides with the arena, bots and other props, and is thrown around by shockwaves.
## Also spawns the short-lived physical debris chunks created by explosions.

const DEBRIS_CAP := 44

var size := Vector3(0.42, 0.5, 0.42)
var mass_kg := 7.0
var color := Color(0.42, 0.36, 0.22)
var is_debris := false
var _life := -1.0


func _ready() -> void:
	add_to_group("blast_targets")
	add_to_group("physics_props")
	if is_debris:
		add_to_group("physics_debris")
	collision_layer = 8
	collision_mask = 1 | 4 | 8
	mass = mass_kg
	gravity_scale = 1.0
	continuous_cd = true
	angular_damp = 0.7
	linear_damp = 0.05
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.6
	mat.roughness = 0.45
	mi.material_override = mat
	mi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if is_debris
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	)
	add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	add_child(cs)


func _physics_process(delta: float) -> void:
	if _life > 0.0:
		_life -= delta
		if _life <= 0.0:
			queue_free()


func blast_center() -> Vector3:
	return global_position


func blast_exclude_rids() -> Array[RID]:
	return [get_rid()]


func blast_team() -> int:
	return -1


func blast_enabled() -> bool:
	return true


func apply_blast(b: Dictionary) -> void:
	if freeze:
		return
	var imp: Vector3 = b.get("impulse", Vector3.ZERO)
	if imp.length() < 0.5:
		return
	apply_central_impulse(imp * mass * 0.9)
	apply_torque_impulse(
		(
			Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
			* mass
			* imp.length()
			* 0.04
		)
	)


## Spawns a short-lived physical debris chunk thrown by an explosion (capped population).
static func spawn_debris(
	tree: SceneTree,
	pos: Vector3,
	impulse: Vector3,
	size_mult: float = 1.0,
	color: Color = Color(0.5, 0.48, 0.44)
) -> void:
	var root: Node = tree.get_first_node_in_group("fx_root")
	if root == null:
		root = tree.current_scene
	if root == null:
		return
	var existing := tree.get_nodes_in_group("physics_debris")
	if existing.size() >= DEBRIS_CAP:
		(existing[0] as Node).queue_free()
	var p := PhysicsProp.new()
	p.is_debris = true
	var s := randf_range(0.09, 0.2) * size_mult
	p.size = Vector3(
		s * randf_range(0.7, 1.4), s * randf_range(0.5, 1.2), s * randf_range(0.7, 1.4)
	)
	p.mass_kg = clampf(s * 14.0, 0.4, 3.0)
	p.color = color.lerp(Color(0.25, 0.24, 0.23), randf() * 0.5)
	p._life = randf_range(5.0, 8.0)
	root.add_child(p)
	p.global_position = (
		pos + Vector3(randf_range(-0.3, 0.3), randf_range(0.1, 0.4), randf_range(-0.3, 0.3))
	)
	p.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	p.linear_velocity = (
		impulse + Vector3(randf_range(-2.0, 2.0), randf_range(1.0, 4.0), randf_range(-2.0, 2.0))
	)
	p.angular_velocity = Vector3(
		randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)
	)
