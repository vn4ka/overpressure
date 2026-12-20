class_name ExplosiveBarrel
extends StaticBody3D
## Red barrel: explodes when shot, hit hard or caught in a blast. Chain reactions welcome.
## The blast pushes the player too (wave-jump fuel).

var hp := 35.0
var alive := true
var attributed := false
var _ignite_t := -1.0
var _model: Node3D


func _ready() -> void:
	collision_layer = 8
	collision_mask = 0
	add_to_group("blast_targets")
	add_to_group("shootable")
	add_to_group("barrels")
	_model = (load("res://assets/models/props/barrel.glb") as PackedScene).instantiate()
	add_child(_model)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.34
	shape.height = 1.05
	cs.shape = shape
	cs.position = Vector3(0.0, 0.52, 0.0)
	add_child(cs)


func blast_center() -> Vector3:
	return global_position + Vector3(0.0, 0.55, 0.0)


func blast_exclude_rids() -> Array[RID]:
	return [get_rid()]


func blast_team() -> int:
	return -1


func blast_enabled() -> bool:
	return alive


func apply_blast(b: Dictionary) -> void:
	if not alive:
		return
	var imp: Vector3 = b.get("impulse", Vector3.ZERO)
	var dmg := float(b.get("damage", 0.0))
	if imp.length() > 4.0 or dmg > 8.0:
		ignite(-1.0, bool(b.get("player_credit", false)))


func on_hitscan(info: Dictionary) -> Dictionary:
	if not alive:
		return {"handled": true, "hit": false, "kill": false, "weakpoint": false, "blocked": false}
	var dmg := float(info.get("damage", 0.0))
	hp -= dmg
	var point: Vector3 = info.get("point", global_position)
	var normal: Vector3 = info.get("normal", Vector3.UP)
	Fx.sparks(get_tree(), point, normal, 5, Color(1.0, 0.6, 0.3))
	ignite(-1.0, info.get("source") is Player)
	var killed := hp <= 0.0
	return {"handled": true, "hit": true, "kill": killed, "weakpoint": false, "blocked": false}


func ignite(delay: float = -1.0, by_player: bool = false) -> void:
	if by_player:
		attributed = true
	if not alive or _ignite_t >= 0.0:
		return
	_ignite_t = delay if delay >= 0.0 else randf_range(0.08, 0.22)
	Audio.play_sfx_3d("res://assets/audio/sfx/core_bounce.wav", blast_center(), -2.0, 0.62, 30.0)


func _physics_process(delta: float) -> void:
	if not alive or _ignite_t < 0.0:
		return
	_ignite_t -= delta
	var s := 1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.055)
	if _model != null:
		_model.scale = Vector3.ONE * s
	if _ignite_t <= 0.0:
		alive = false
		var credit := attributed
		(
			Blast
			. detonate(
				get_tree(),
				blast_center(),
				{
					"power": 21.0,
					"radius": 8.0,
					"damage": 95.0,
					"kind": "barrel",
					"team": -1,
					"self_damage_mult": 0.0,
					"sound": "explosion_big",
					"sound_db": 3.0,
					"source": self,
					"fx_scale": 1.25,
					"player_credit": credit,
				}
			)
		)
		queue_free()
