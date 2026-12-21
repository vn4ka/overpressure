class_name EnemyProjectile
extends Node3D
## Slow glowing bot bolt. Can be parried by the player: it then turns friendly, speeds up and
## homes on the nearest bot with boosted damage. Bulwark volleys fire bigger bolts (size > 1).

var velocity := Vector3.ZERO
var damage := 11.0
var team := 1
var shooter: Node = null
var radius := 0.17
var life := 5.0
var size := 1.0
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _light: OmniLight3D
var _trail_t := 0.0


func _ready() -> void:
	add_to_group("enemy_projectiles")
	_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	sm.radial_segments = 12
	sm.rings = 6
	_mesh.mesh = sm
	_mat = StandardMaterial3D.new()
	_mat.roughness = 0.3
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_light = OmniLight3D.new()
	_light.omni_range = 4.5 * size
	_light.light_energy = 1.3
	_light.shadow_enabled = false
	add_child(_light)
	_mesh.scale = Vector3.ONE * size
	radius *= size
	_apply_colors()


func _apply_colors() -> void:
	if team == 1:
		var c := Color(1.0, 0.32, 0.08)
		_mat.albedo_color = c
		_mat.emission_enabled = true
		_mat.emission = c
		_mat.emission_energy_multiplier = 4.5
		_light.light_color = c
	else:
		var c2 := Color(0.35, 0.85, 1.0)
		_mat.albedo_color = c2
		_mat.emission_enabled = true
		_mat.emission = c2
		_mat.emission_energy_multiplier = 5.5
		_light.light_color = c2


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var ds := get_world_3d().direct_space_state
	if team == 1:
		var player := _player()
		if player != null and player.alive:
			var target := player.global_position + Vector3(0.0, 0.95, 0.0)
			var dist := global_position.distance_to(target)
			if dist < 2.8 and player.parry_check(global_position, self):
				_reflect()
			elif dist < 0.6 + radius:
				var dealt := damage
				if shooter != null and is_instance_valid(shooter) and bool(shooter.get("elite")):
					dealt *= 1.25
				player.take_damage(
					dealt,
					{
						"source": shooter,
						"kind": "bolt",
						"point": global_position,
						"dir": velocity.normalized()
					}
				)
				Fx.sparks(
					get_tree(), global_position, -velocity.normalized(), 6, Color(1.0, 0.5, 0.2)
				)
				Audio.play_sfx_3d(
					"res://assets/audio/sfx/bolt_hit.wav", global_position, -4.0, 1.0, 40.0
				)
				queue_free()
				return
		var q := PhysicsRayQueryParameters3D.create(
			global_position, global_position + velocity * delta, 1 | 8
		)
		var hit := ds.intersect_ray(q)
		if not hit.is_empty():
			var col: Object = hit.collider
			if col != null and col.has_method("on_hitscan"):
				col.call(
					"on_hitscan",
					{
						"damage": damage,
						"origin": global_position,
						"dir": velocity.normalized(),
						"point": hit.position,
						"normal": hit.normal,
						"kind": "bolt",
						"source": shooter,
						"charge": 0.0
					}
				)
			Fx.sparks(get_tree(), hit.position, hit.normal, 5, Color(1.0, 0.55, 0.25))
			queue_free()
			return
		global_position += velocity * delta
	else:
		var q2 := PhysicsRayQueryParameters3D.create(
			global_position, global_position + velocity * delta, 1 | 4 | 8
		)
		var hit2 := ds.intersect_ray(q2)
		if not hit2.is_empty():
			var col2: Object = hit2.collider
			if col2 != null and col2.has_method("on_hitscan"):
				col2.call(
					"on_hitscan",
					{
						"damage": damage,
						"origin": global_position,
						"dir": velocity.normalized(),
						"point": hit2.position,
						"normal": hit2.normal,
						"kind": "parry_bolt",
						"source": _player(),
						"charge": 0.0
					}
				)
			Fx.sparks(get_tree(), hit2.position, hit2.normal, 8, Color(0.5, 0.9, 1.0))
			queue_free()
			return
		global_position += velocity * delta
	_trail_t -= delta
	if _trail_t <= 0.0:
		_trail_t = 0.03
		var colr := Color(1.0, 0.45, 0.15, 0.8) if team == 1 else Color(0.4, 0.85, 1.0, 0.85)
		(
			Fx
			. burst(
				get_tree(),
				global_position,
				{
					"amount": 1,
					"lifetime": 0.25,
					"explosiveness": 0.1,
					"direction": Vector3.UP,
					"spread": 40.0,
					"vel_min": 0.1,
					"vel_max": 0.5,
					"gravity": Vector3.ZERO,
					"scale_min": 0.22 * size,
					"scale_max": 0.34 * size,
					"tex": "glow.png",
					"color": colr,
					"additive": true,
				}
			)
		)


func _reflect() -> void:
	team = 0
	damage *= 2.6
	var speed := maxf(velocity.length() * 1.8, 42.0)
	velocity = -velocity.normalized() * speed
	life = 3.0
	# aim at the nearest living bot (assist), if any
	var squad := get_tree().get_first_node_in_group("squad_director")
	if squad != null and squad.has_method("nearest_bot"):
		var bot: Node = squad.call("nearest_bot", global_position, 45.0, self)
		if bot != null and is_instance_valid(bot):
			var dir: Vector3 = (bot.call("blast_center") as Vector3) - global_position
			if dir.length_squared() > 0.01:
				velocity = dir.normalized() * speed
	_apply_colors()
	Audio.play_sfx_3d(
		"res://assets/audio/sfx/projectile_parried.wav",
		global_position,
		-2.0,
		randf_range(0.95, 1.1),
		50.0
	)
	Fx.sparks(get_tree(), global_position, Vector3.UP, 8, Color(0.5, 0.9, 1.0))
