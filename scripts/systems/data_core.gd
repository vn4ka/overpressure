class_name DataCore
extends Node3D
## Collectible data core at a procedural world POI (M3). A spinning cyan core in a ring frame;
## collected by touching it (2.2 m) or shooting it. Routes through GameFlow.on_data_core_collected
## (style `data_core` 180 + pressure + nav target completed).

var poi_index := -1
var taken := false
var _t := 0.0
var _base_y := 1.2
var _spin: Node3D
var _light: OmniLight3D


func _ready() -> void:
	add_to_group("data_cores")
	add_to_group("shootable")
	_base_y = position.y
	_build()


func _build() -> void:
	var mat_core := StandardMaterial3D.new()
	mat_core.albedo_color = Color(0.25, 0.9, 1.0)
	mat_core.emission_enabled = true
	mat_core.emission = Color(0.2, 0.82, 1.0)
	mat_core.emission_energy_multiplier = 1.7
	mat_core.roughness = 0.25
	mat_core.metallic = 0.3
	var mat_frame := StandardMaterial3D.new()
	mat_frame.albedo_color = Color(0.9, 0.95, 1.0)
	mat_frame.emission_enabled = true
	mat_frame.emission = Color(0.35, 0.88, 1.0)
	mat_frame.emission_energy_multiplier = 1.0
	mat_frame.metallic = 0.6
	mat_frame.roughness = 0.3
	_spin = Node3D.new()
	_spin.name = "Spin"
	add_child(_spin)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.34
	sm.height = 0.68
	sm.radial_segments = 14
	sm.rings = 8
	core.mesh = sm
	core.material_override = mat_core
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spin.add_child(core)
	var r1 := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.62
	tm.outer_radius = 0.72
	tm.rings = 24
	tm.ring_segments = 8
	r1.mesh = tm
	r1.material_override = mat_frame
	r1.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	r1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spin.add_child(r1)
	var r2 := MeshInstance3D.new()
	r2.mesh = tm
	r2.material_override = mat_frame
	r2.rotation_degrees = Vector3(0.0, 0.0, 24.0)
	r2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spin.add_child(r2)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.3, 0.85, 1.0)
	_light.light_energy = 1.4
	_light.omni_range = 7.0
	_light.omni_attenuation = 1.3
	_light.shadow_enabled = false
	add_child(_light)


func _physics_process(delta: float) -> void:
	if taken:
		return
	_t += delta
	if _spin != null:
		_spin.rotation.y = _t * 1.9
		_spin.rotation.x = sin(_t * 1.3) * 0.25
		_spin.position.y = sin(_t * 2.1) * 0.16
	var p := get_tree().get_first_node_in_group("player") as Player
	if p != null and p.alive:
		var d := Vector3(p.global_position.x, _base_y, p.global_position.z).distance_to(
			Vector3(global_position.x, _base_y, global_position.z)
		)
		if d < 2.2 and absf(p.global_position.y - (_base_y - 1.0)) < 2.6:
			collect()


func shootable_alive() -> bool:
	return not taken


func hitscan_radius() -> float:
	return 0.6


func on_hitscan(_info: Dictionary) -> Dictionary:
	var ok := collect()
	return {
		"handled": true,
		"hit": true,
		"kill": ok,
		"weakpoint": true,
		"blocked": false,
		"detonated": false
	}


func collect() -> bool:
	if taken:
		return false
	taken = true
	remove_from_group("shootable")
	if poi_index >= 0 and poi_index < ArenaLayout.pois.size():
		var poi: Dictionary = ArenaLayout.pois[poi_index]
		poi["taken"] = true
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null and gf.has_method("on_data_core_collected"):
		gf.call("on_data_core_collected", global_position, poi_index)
	Audio.play_sfx("res://assets/audio/sfx/ui_start.wav", -6.0, 1.35)
	Fx.sparks(get_tree(), global_position, Vector3.UP, 14, Color(0.3, 0.9, 1.0))
	queue_free()
	return true
