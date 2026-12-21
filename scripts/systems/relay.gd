class_name Relay
extends StaticBody3D
## OVERPRESSURE broadcast relay in the open-world district (chapter objective).
## Shoot / slash / blast it down: the pylon explodes (EMP burst) and GameFlow rewards the
## player (heal, style, staggered bots, results counter).

var hp := 90.0
var alive := true
var _t := 0.0
var _orb_mat: StandardMaterial3D
var _orb: MeshInstance3D
var _ring: MeshInstance3D
var _light: OmniLight3D
var _beam: MeshInstance3D


func _ready() -> void:
	add_to_group("blast_targets")
	add_to_group("shootable")
	add_to_group("relays")
	# keep relays out of the "bot" shootable handling: they are StaticBody colliders
	collision_layer = 8
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.55
	shape.height = 3.2
	cs.shape = shape
	cs.position = Vector3(0.0, 1.6, 0.0)
	add_child(cs)

	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.07, 0.075, 0.085)
	dark.metallic = 0.8
	dark.roughness = 0.4
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.55
	bm.bottom_radius = 0.78
	bm.height = 0.4
	bm.radial_segments = 12
	base.mesh = bm
	base.material_override = dark
	base.position = Vector3(0.0, 0.2, 0.0)
	add_child(base)
	var mast := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = 0.1
	mm.bottom_radius = 0.2
	mm.height = 2.6
	mm.radial_segments = 10
	mast.mesh = mm
	mast.material_override = dark
	mast.position = Vector3(0.0, 1.7, 0.0)
	add_child(mast)
	for i in 3:
		var fin := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.5, 0.06, 0.12)
		fin.mesh = fm
		fin.material_override = dark
		fin.position = Vector3(0.0, 0.9 + float(i) * 0.42, 0.0)
		fin.rotation.y = float(i) * TAU / 3.0
		add_child(fin)
	_orb_mat = StandardMaterial3D.new()
	_orb_mat.albedo_color = Color(1.0, 0.32, 0.12)
	_orb_mat.emission_enabled = true
	_orb_mat.emission = Color(1.0, 0.3, 0.1)
	_orb_mat.emission_energy_multiplier = 3.2
	_orb = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.34
	sm.height = 0.68
	sm.radial_segments = 18
	sm.rings = 10
	_orb.mesh = sm
	_orb.material_override = _orb_mat
	_orb.position = Vector3(0.0, 3.3, 0.0)
	add_child(_orb)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.45, 0.15)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.42, 0.12)
	ring_mat.emission_energy_multiplier = 2.4
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.52
	tm.outer_radius = 0.6
	tm.rings = 24
	tm.ring_segments = 6
	_ring.mesh = tm
	_ring.material_override = ring_mat
	_ring.position = Vector3(0.0, 3.3, 0.0)
	_ring.rotation_degrees = Vector3(24.0, 0.0, 18.0)
	add_child(_ring)
	# tall light pillar so the relay reads from across the district
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.albedo_color = Color(1.0, 0.38, 0.14, 0.3)
	_beam = MeshInstance3D.new()
	var bm2 := CylinderMesh.new()
	bm2.top_radius = 0.06
	bm2.bottom_radius = 0.26
	bm2.height = 42.0
	bm2.radial_segments = 10
	bm2.cap_top = false
	bm2.cap_bottom = false
	_beam.mesh = bm2
	_beam.material_override = beam_mat
	_beam.position = Vector3(0.0, 24.3, 0.0)
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	# relays are small cosmetic props: keep them out of every shadow pass (omni cube + sun splits)
	for ch in get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.42, 0.16)
	_light.light_energy = 2.2
	_light.omni_range = 15.0
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 3.2, 0.0)
	add_child(_light)


func _process(delta: float) -> void:
	_t += delta
	if _orb != null:
		_orb.position.y = 3.3 + sin(_t * 1.7) * 0.12
		_orb.rotation.y += delta * 1.4
	if _ring != null:
		_ring.rotation.y -= delta * 1.1
		_ring.rotation.z = sin(_t * 0.9) * 0.35
	if _orb_mat != null:
		_orb_mat.emission_energy_multiplier = 2.8 + 0.7 * sin(_t * 5.0)
	if _light != null:
		_light.light_energy = 2.0 + 0.4 * sin(_t * 5.0)


func blast_center() -> Vector3:
	return global_position + Vector3(0.0, 1.6, 0.0)


func blast_exclude_rids() -> Array[RID]:
	return [get_rid()]


func blast_team() -> int:
	return -1


func blast_enabled() -> bool:
	return alive


func apply_blast(b: Dictionary) -> void:
	var dmg := float(b.get("damage", 0.0))
	if dmg > 4.0:
		var auto_ov := str(b.get("kind", "")) == "wave_parry"
		_take_hit(dmg, b.get("source"), bool(b.get("player_credit", false)), auto_ov)


func shootable_alive() -> bool:
	return alive


func hitscan_radius() -> float:
	return 0.55


func on_hitscan(info: Dictionary) -> Dictionary:
	var dmg := float(info.get("damage", 0.0))
	var src: Variant = info.get("source")
	var credit: bool = src != null and is_instance_valid(src) and src is Player
	_take_hit(dmg, src, credit)
	return {
		"handled": true,
		"hit": true,
		"kill": not alive,
		"weakpoint": true,
		"blocked": false,
		"detonated": false
	}


func _take_hit(dmg: float, _source: Variant, credit: bool, auto_overload: bool = false) -> void:
	if not alive or dmg <= 0.0:
		return
	hp -= dmg
	Fx.sparks(get_tree(), blast_center(), Vector3.UP, 6, Color(1.0, 0.55, 0.25))
	if hp <= 0.0:
		_destroy(credit, auto_overload)


func _destroy(credit: bool, auto_overload: bool = false) -> void:
	if not alive:
		return
	alive = false
	# overload ring pickup: auto-activates if destroyed by a Wave-Parry counterblast
	var ro := RelayOverload.new()
	ro.name = "RelayOverload"
	ro.setup(global_position, auto_overload, credit)
	var parent := get_parent()
	if parent != null:
		parent.add_child(ro)
	else:
		get_tree().current_scene.add_child(ro)
	var gf := get_tree().get_first_node_in_group("game_flow")
	(
		Blast
		. detonate(
			get_tree(),
			blast_center(),
			{
				"power": 18.0,
				"radius": 6.2,
				"damage": 46.0,
				"kind": "relay",
				"team": 0,
				"self_damage_mult": 0.0,
				"self_impulse_mult": 0.35,
				"reflect_factor": 0.25,
				"sound": "explosion_small",
				"sound_db": 0.0,
				"fx_scale": 0.9,
				"source": null,
				"player_credit": credit,
			}
		)
	)
	if gf != null and gf.has_method("on_relay_destroyed"):
		gf.call("on_relay_destroyed", self, credit)
	queue_free()
