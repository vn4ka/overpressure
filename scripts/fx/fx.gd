class_name Fx
extends RefCounted
## Lightweight transient visual effects (one-shot particles, tracers, beams, decals).
## All nodes are parented to the node in group "fx_root" and free themselves.

const FX_DIR := "res://assets/textures/fx/"
const DECAL_DIR := "res://assets/textures/decals/"
const MAX_BULLET_DECALS := 40


static func _root(tree: SceneTree) -> Node:
	var r := tree.get_first_node_in_group("fx_root")
	if r != null:
		return r
	if tree.current_scene != null:
		return tree.current_scene
	return tree.root


static func _particle_mesh(tex: String, color: Color, additive: bool) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(FX_DIR + tex)
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = mat
	return quad


## One-shot particle burst. cfg keys: amount, lifetime, explosiveness, direction, spread,
## vel_min, vel_max, gravity (Vector3), scale_min, scale_max, tex, color, additive, damping.
static func burst(tree: SceneTree, pos: Vector3, cfg: Dictionary = {}) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var dens := clampf(float(Game.settings.get("particle_density", 1.0)), 0.25, 2.0)
	p.amount = maxi(int(round(float(cfg.get("amount", 10)) * dens)), 1)
	p.lifetime = float(cfg.get("lifetime", 0.5))
	p.one_shot = true
	p.explosiveness = float(cfg.get("explosiveness", 1.0))
	p.randomness = 0.3
	p.direction = cfg.get("direction", Vector3.UP)
	p.spread = float(cfg.get("spread", 180.0))
	p.initial_velocity_min = float(cfg.get("vel_min", 2.0))
	p.initial_velocity_max = float(cfg.get("vel_max", 8.0))
	p.gravity = cfg.get("gravity", Vector3(0.0, -18.0, 0.0))
	p.damping_min = float(cfg.get("damping", 1.5))
	p.damping_max = float(cfg.get("damping", 1.5)) * 2.0
	p.scale_amount_min = float(cfg.get("scale_min", 0.05))
	p.scale_amount_max = float(cfg.get("scale_max", 0.15))
	p.color = cfg.get("color", Color(1.0, 0.8, 0.45, 1.0))
	p.local_coords = false
	p.mesh = _particle_mesh(
		str(cfg.get("tex", "spark.png")), p.color, bool(cfg.get("additive", true))
	)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root(tree).add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


static func sparks(
	tree: SceneTree,
	pos: Vector3,
	normal: Vector3,
	count: int = 10,
	color: Color = Color(1.0, 0.8, 0.45)
) -> void:
	burst(
		tree,
		pos,
		{
			"amount": count,
			"lifetime": 0.4,
			"explosiveness": 1.0,
			"direction": normal,
			"spread": 55.0,
			"vel_min": 3.0,
			"vel_max": 10.0,
			"gravity": Vector3(0, -22, 0),
			"scale_min": 0.04,
			"scale_max": 0.12,
			"tex": "spark.png",
			"color": color,
			"additive": true,
			"damping": 2.0,
		}
	)


static func puff(
	tree: SceneTree,
	pos: Vector3,
	normal: Vector3,
	color: Color = Color(0.6, 0.58, 0.55, 0.45),
	count: int = 5,
	scale_mult: float = 1.0
) -> void:
	burst(
		tree,
		pos,
		{
			"amount": count,
			"lifetime": 0.9,
			"explosiveness": 0.85,
			"direction": normal,
			"spread": 50.0,
			"vel_min": 0.6,
			"vel_max": 2.8,
			"gravity": Vector3(0, 0.8, 0),
			"scale_min": 0.35 * scale_mult,
			"scale_max": 0.9 * scale_mult,
			"tex": "smoke.png",
			"color": color,
			"additive": false,
			"damping": 1.2,
		}
	)


static func impact(
	tree: SceneTree, pos: Vector3, normal: Vector3, color: Color = Color(1.0, 0.8, 0.45)
) -> void:
	sparks(tree, pos + normal * 0.03, normal, 8, color)
	puff(tree, pos + normal * 0.05, normal, Color(0.6, 0.58, 0.55, 0.35), 2, 0.5)


static func muzzle_smoke(tree: SceneTree, pos: Vector3, dir: Vector3) -> void:
	burst(
		tree,
		pos,
		{
			"amount": 4,
			"lifetime": 0.7,
			"explosiveness": 0.9,
			"direction": dir,
			"spread": 22.0,
			"vel_min": 1.0,
			"vel_max": 3.5,
			"gravity": Vector3(0, 1.2, 0),
			"scale_min": 0.18,
			"scale_max": 0.5,
			"tex": "smoke.png",
			"color": Color(0.72, 0.7, 0.68, 0.32),
			"additive": false,
			"damping": 1.8,
		}
	)


static func shell(tree: SceneTree, pos: Vector3, dir: Vector3) -> void:
	burst(
		tree,
		pos,
		{
			"amount": 1,
			"lifetime": 0.7,
			"explosiveness": 1.0,
			"direction": dir,
			"spread": 18.0,
			"vel_min": 2.2,
			"vel_max": 3.2,
			"gravity": Vector3(0, -20, 0),
			"scale_min": 0.045,
			"scale_max": 0.055,
			"tex": "glow.png",
			"color": Color(1.0, 0.72, 0.25, 0.95),
			"additive": false,
			"damping": 0.2,
		}
	)


static func _flash_box(
	tree: SceneTree,
	from: Vector3,
	to: Vector3,
	color: Color,
	width: float,
	life: float,
	additive: bool = true
) -> void:
	var delta := to - from
	var length := delta.length()
	if length < 0.05:
		return
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, width, length)
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.disable_fog = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root(tree).add_child(mi)
	var mid := (from + to) * 0.5
	var dir := delta / length
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	mi.look_at_from_position(mid, to, up)
	var tw := mi.create_tween()
	tw.tween_property(mi, "transparency", 1.0, life)
	tw.tween_callback(mi.queue_free)


static func tracer(
	tree: SceneTree,
	from: Vector3,
	to: Vector3,
	color: Color = Color(1.0, 0.85, 0.5, 0.55),
	width: float = 0.022,
	life: float = 0.06
) -> void:
	_flash_box(tree, from, to, color, width, life, true)


static func beam(
	tree: SceneTree,
	from: Vector3,
	to: Vector3,
	color: Color = Color(0.55, 0.9, 1.0, 0.95),
	width: float = 0.09,
	life: float = 0.28
) -> void:
	_flash_box(tree, from, to, color, width, life, true)
	_flash_box(tree, from, to, Color(1, 1, 1, 0.9), width * 0.4, life * 0.8, true)


static func bullet_decal(tree: SceneTree, pos: Vector3, normal: Vector3) -> void:
	var decal := Decal.new()
	decal.texture_albedo = load(DECAL_DIR + "scorch.png")
	decal.size = Vector3(0.16, 0.35, 0.16)
	decal.albedo_mix = 0.9
	decal.modulate = Color(1, 1, 1, 0.8)
	decal.upper_fade = 0.2
	decal.lower_fade = 0.2
	decal.add_to_group("bullet_decals")
	_root(tree).add_child(decal)
	decal.global_position = pos + normal * 0.02
	decal.quaternion = Quaternion(Vector3.UP, normal)
	var all := tree.get_nodes_in_group("bullet_decals")
	if all.size() > MAX_BULLET_DECALS:
		var oldest: Node = all[0]
		oldest.queue_free()


static func spawn_flash(
	tree: SceneTree, pos: Vector3, color: Color = Color(1.0, 0.45, 0.12)
) -> void:
	burst(
		tree,
		pos + Vector3(0, 1.0, 0),
		{
			"amount": 14,
			"lifetime": 0.55,
			"explosiveness": 0.95,
			"direction": Vector3.UP,
			"spread": 70.0,
			"vel_min": 1.5,
			"vel_max": 6.5,
			"gravity": Vector3(0, 3.0, 0),
			"scale_min": 0.12,
			"scale_max": 0.42,
			"tex": "spark.png",
			"color": color,
			"additive": true,
			"damping": 2.0,
		}
	)
	burst(
		tree,
		pos + Vector3(0, 0.5, 0),
		{
			"amount": 8,
			"lifetime": 1.1,
			"explosiveness": 0.8,
			"direction": Vector3.UP,
			"spread": 80.0,
			"vel_min": 0.5,
			"vel_max": 2.2,
			"gravity": Vector3(0, 1.0, 0),
			"scale_min": 0.6,
			"scale_max": 1.4,
			"tex": "smoke.png",
			"color": Color(0.55, 0.5, 0.48, 0.4),
			"additive": false,
			"damping": 1.0,
		}
	)


## Big plasma-arc flash in front of the player (Reaver slashes).
static func slash(
	tree: SceneTree, origin: Vector3, fwd: Vector3, radius: float, color: Color, life: float = 0.12
) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 1.35)
	mi.mesh = q
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(FX_DIR + "flash.png")
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	mat.disable_fog = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root(tree).add_child(mi)
	var up := Vector3.UP if absf(fwd.y) < 0.95 else Vector3.RIGHT
	mi.look_at_from_position(origin + fwd * radius * 0.85, origin + fwd * radius * 1.7, up)
	mi.rotate_object_local(Vector3.FORWARD, randf_range(-0.5, 0.5))
	var tw := mi.create_tween()
	tw.tween_property(mi, "transparency", 1.0, life)
	tw.tween_callback(mi.queue_free)
