class_name OverpressureCore
extends BotBase
## Final boss of the campaign (chapter 6, wave 3): the rogue AI's physical reactor core.
## Three phases driven by HP:
##   1 (100-66%): regenerating energy shield (absorbs 75% damage, breaks after burst damage
##                and staggers the core), aimed 5-bolt fan volleys, light trooper summons.
##   2 (66-33%):  rotating triple laser sweep on the arena floor (telegraph -> burn, jump it),
##                wider volleys, elite adds, faster shield regen.
##   3 (<33%):    meltdown - radial shockwave rings (wave-jump them), rapid spiral volleys,
##                constant elite add waves.

const SHIELD_MAX := 300.0
const HOVER_H := 4.15
const BOLT_DMG := 12.0
const BOLT_SPEED := 24.0

var phase := 1
var shield_max := SHIELD_MAX
var shield_hp := SHIELD_MAX
var _shield_regen_t := 0.0
var _volley_t := 1.6
var _summon_t := 7.0
var _laser_cd := 4.0
var _laser_warn := 0.0
var _laser_active := 0.0
var _laser_angle := 0.0
var _laser_hit := false
var _wave_cd := 2.6
var _t_fight := 0.0
var _home := Vector2.ZERO
var _core_mat: StandardMaterial3D
var _shield_mat: StandardMaterial3D
var _shield_mesh: MeshInstance3D
var _rings: Array[Node3D] = []
var _ring_mats: Array[StandardMaterial3D] = []
var _pylons: Array[Node3D] = []
var _laser_root: Node3D
var _laser_meshes: Array[MeshInstance3D] = []
var _laser_mats: Array[StandardMaterial3D] = []
var _light: OmniLight3D
var _telegraph_ring: MeshInstance3D
var _telegraph_mat: StandardMaterial3D
var _intro_done := false


func _init() -> void:
	kind = "overpressure_core"
	display_name = "OVERPRESSURE CORE"
	max_hp = 1500.0
	move_speed = 3.0
	model_path = ""
	collider_radius = 1.65
	collider_height = 3.3
	collider_y = 0.0
	eye_height = 0.0
	turn_rate = 2.6
	is_heavy = true
	score_value = 2500.0
	death_sound = "trooper_death"
	blast_resist = 0.0


func blast_center() -> Vector3:
	return global_position


func _setup() -> void:
	var ci := 0
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null:
		var ci_v: Variant = gf.get("chapter_idx")
		if ci_v != null:
			ci = int(ci_v)
	var zi := 1
	if ci >= 0 and ci < Campaign.CHAPTERS.size():
		zi = int(Campaign.CHAPTERS[ci].zone)
	var z: Dictionary = ArenaLayout.zone(zi)
	_home = Vector2(float(z.cx), float(z.cz))
	_build_visuals()
	# drop to hover height immediately after first frame in combat
	velocity = Vector3.ZERO


func _build_visuals() -> void:
	# --- reactor core sphere
	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = Color(0.25, 0.06, 0.04)
	_core_mat.emission_enabled = true
	_core_mat.emission = Color(1.0, 0.42, 0.16)
	_core_mat.emission_energy_multiplier = 3.4
	_core_mat.roughness = 0.35
	_core_mat.metallic = 0.4
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.95
	sm.height = 1.9
	sm.radial_segments = 32
	sm.rings = 16
	core.mesh = sm
	core.material_override = _core_mat
	add_child(core)
	# --- dark armor cage around the core (8 plates)
	var armor_mat := StandardMaterial3D.new()
	armor_mat.albedo_color = Color(0.09, 0.095, 0.11)
	armor_mat.metallic = 0.85
	armor_mat.roughness = 0.35
	for i in 8:
		var a := TAU * float(i) / 8.0
		var plate := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.55, 0.9, 0.22)
		plate.mesh = bm
		plate.material_override = armor_mat
		plate.position = Vector3(sin(a) * 1.05, cos(a * 2.0) * 0.35, cos(a) * 1.05)
		plate.rotation = Vector3(0.0, a, 0.35)
		add_child(plate)
		_pylons.append(plate)
	# --- 3 rotating rings
	var ring_mats := [Color(1.0, 0.5, 0.15), Color(1.0, 0.3, 0.12), Color(1.0, 0.72, 0.35)]
	for i in 3:
		var rm := StandardMaterial3D.new()
		rm.albedo_color = ring_mats[i]
		rm.emission_enabled = true
		rm.emission = ring_mats[i]
		rm.emission_energy_multiplier = 2.6
		rm.metallic = 0.6
		rm.roughness = 0.3
		_ring_mats.append(rm)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.45 + float(i) * 0.38
		tm.outer_radius = 1.62 + float(i) * 0.38
		tm.rings = 40
		tm.ring_segments = 10
		ring.mesh = tm
		ring.material_override = rm
		ring.rotation = Vector3(float(i) * 0.9 + 0.3, float(i) * 0.7, float(i) * 0.5)
		add_child(ring)
		_rings.append(ring)
	# --- shield bubble
	_shield_mat = StandardMaterial3D.new()
	_shield_mat.albedo_color = Color(0.35, 0.72, 1.0, 0.2)
	_shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shield_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_shield_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shield_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shield_mat.emission_enabled = true
	_shield_mat.emission = Color(0.3, 0.65, 1.0)
	_shield_mat.emission_energy_multiplier = 1.4
	_shield_mat.vertex_color_use_as_albedo = false
	_shield_mesh = MeshInstance3D.new()
	var shs := SphereMesh.new()
	shs.radius = 2.35
	shs.height = 4.7
	shs.radial_segments = 28
	shs.rings = 14
	_shield_mesh.mesh = shs
	_shield_mesh.material_override = _shield_mat
	_shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shield_mesh)
	# --- light
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.45, 0.2)
	_light.light_energy = 3.2
	_light.omni_range = 18.0
	_light.shadow_enabled = false
	add_child(_light)
	# --- floor telegraph ring (shockwave warning)
	_telegraph_mat = StandardMaterial3D.new()
	_telegraph_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_telegraph_mat.albedo_color = Color(1.0, 0.35, 0.15, 0.5)
	_telegraph_mat.albedo_texture = load("res://assets/textures/fx/ring.png")
	_telegraph_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_telegraph_ring = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	_telegraph_ring.mesh = qm
	_telegraph_ring.material_override = _telegraph_mat
	_telegraph_ring.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_telegraph_ring.visible = false
	_telegraph_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_telegraph_ring)
	# --- laser sweep (3 beams radiating from arena centre)
	_laser_root = Node3D.new()
	_laser_root.position = Vector3(
		_home.x - global_position.x, 1.1 - global_position.y, _home.y - global_position.z
	)
	add_child(_laser_root)
	for i in 3:
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		lm.albedo_color = Color(1.0, 0.3, 0.15, 0.0)
		lm.emission_enabled = true
		lm.emission = Color(1.0, 0.32, 0.15)
		lm.emission_energy_multiplier = 0.5
		_laser_mats.append(lm)
		var beam := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(0.2, 0.2, 22.0)
		beam.mesh = bmesh
		beam.material_override = lm
		beam.position = Vector3(0.0, 0.0, -11.0)
		beam.rotation.y = TAU * float(i) / 6.0
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visible = false
		_laser_root.add_child(beam)
		_laser_meshes.append(beam)


func _combat_active() -> bool:
	return alive and squad != null and squad.combat_active and player != null and player.alive


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if not _combat_active():
		_hover_toward(Vector3(_home.x, HOVER_H, _home.y), delta, 2.0)
		_animate_visuals(delta)
		return
	_t_fight += delta
	_tick_timers(delta)
	_laser_root.global_position = Vector3(_home.x, 1.15, _home.y)
	_telegraph_ring.global_position = Vector3(_home.x, 0.09, _home.y)
	# hover orbit around the arena centre
	var ang := _t_fight * 0.24
	var target := Vector3(
		_home.x + sin(ang) * 5.4, HOVER_H + sin(_t_fight * 0.9) * 0.28, _home.y + cos(ang) * 5.4
	)
	_hover_toward(target, delta, 2.4)
	if player != null:
		_face_point(player.global_position + Vector3(0.0, 1.2, 0.0), delta, 1.0)
	_animate_visuals(delta)
	# phase transitions
	var frac := hp / maxf(max_hp, 1.0)
	var new_phase := 1
	if frac <= 0.33:
		new_phase = 3
	elif frac <= 0.66:
		new_phase = 2
	if new_phase > phase:
		_enter_phase(new_phase)
	# shield regeneration
	if shield_hp < shield_max:
		_shield_regen_t -= delta
		if _shield_regen_t <= 0.0:
			shield_hp = shield_max
			Fx.spawn_flash(get_tree(), global_position, Color(0.35, 0.7, 1.0))
			Audio.play_sfx_3d(
				"res://assets/audio/sfx/bulwark_shield_hit.wav", global_position, -2.0, 0.7, 50.0
			)
	if stagger_timer > 0.0:
		_update_lasers(delta, false)
		return
	# --- volleys
	_volley_t -= delta
	if _volley_t <= 0.0:
		var interval := 2.05 if phase == 1 else (1.55 if phase == 2 else 1.05)
		_volley_t = interval
		_fire_volley(5 if phase == 1 else (7 if phase == 2 else 9), 0.2 if phase < 3 else 0.32)
	# --- summons
	_summon_t -= delta
	if _summon_t <= 0.0:
		_summon_t = 11.0 if phase == 1 else (8.5 if phase == 2 else 6.0)
		_summon_adds(2 if phase == 1 else (3 if phase == 2 else 4))
	# --- laser sweep (phase 2+)
	if phase >= 2:
		_update_lasers(delta, true)
	# --- meltdown shockwaves (phase 3)
	if phase == 3:
		_wave_cd -= delta
		if _wave_cd <= 0.0:
			_wave_cd = 3.7
			_fire_shockwave()
		elif _wave_cd < 0.9:
			_telegraph_ring.visible = true
			var k := 1.0 - _wave_cd / 0.9
			_telegraph_mat.albedo_color = Color(1.0, 0.35, 0.15, 0.45 + 0.35 * sin(_t_fight * 26.0))
			_telegraph_ring.scale = Vector3.ONE * (1.0 + k * 7.5)
		else:
			_telegraph_ring.visible = false


func _hover_toward(target: Vector3, delta: float, speed: float) -> void:
	global_position = global_position.move_toward(target, speed * delta)
	velocity = Vector3.ZERO
	forward = Vector3(-sin(_yaw), 0.0, -cos(_yaw))


func _animate_visuals(delta: float) -> void:
	for i in _rings.size():
		var r := _rings[i]
		r.rotate_x(delta * (0.55 + 0.25 * float(i)))
		r.rotate_y(delta * (0.85 - 0.2 * float(i)))
		if r == _rings[0]:
			r.rotate_z(delta * 0.4)
	if _core_mat != null:
		_core_mat.emission_energy_multiplier = 2.8 + 0.9 * sin(_t_fight * 5.0)
	if _light != null:
		_light.light_energy = 2.6 + 0.8 * sin(_t_fight * 5.0)
		_light.light_color = (Color(1.0, 0.45, 0.2) if phase < 3 else Color(1.0, 0.28, 0.12))
	if _shield_mesh != null:
		_shield_mesh.visible = shield_hp > 0.0
		var k := shield_hp / maxf(shield_max, 1.0)
		_shield_mat.albedo_color = Color(0.35, 0.72, 1.0, 0.12 + 0.16 * k)
		_shield_mat.emission_energy_multiplier = 0.8 + 0.8 * k + 0.2 * sin(_t_fight * 7.0)
		_shield_mesh.rotation.y += delta * 0.4
		_shield_mesh.rotation.x += delta * 0.17


func _enter_phase(p: int) -> void:
	phase = p
	stagger_timer = maxf(stagger_timer, 1.3)
	cancel_windup()
	_laser_warn = 0.0
	_laser_active = 0.0
	_laser_meshes_visible(false)
	_volley_t = 1.4
	_laser_cd = 2.6
	_wave_cd = 2.2
	_summon_t = 3.0
	Fx.spawn_flash(get_tree(), global_position, Color(1.0, 0.45, 0.15))
	(
		Fx
		. burst(
			get_tree(),
			global_position,
			{
				"amount": 30,
				"lifetime": 0.9,
				"explosiveness": 1.0,
				"direction": Vector3.UP,
				"spread": 180.0,
				"vel_min": 5.0,
				"vel_max": 16.0,
				"gravity": Vector3(0, -6, 0),
				"scale_min": 0.1,
				"scale_max": 0.3,
				"tex": "spark.png",
				"color": Color(1.0, 0.55, 0.2, 0.95),
				"additive": true,
			}
		)
	)
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null and gf.has_method("on_boss_phase"):
		gf.call("on_boss_phase", p)
	if p == 3:
		_ring_mats[0].emission = Color(1.0, 0.2, 0.1)
		_ring_mats[1].emission = Color(1.0, 0.12, 0.08)
		_ring_mats[2].emission = Color(1.0, 0.45, 0.2)


func _laser_meshes_visible(on: bool) -> void:
	for m in _laser_meshes:
		m.visible = on


func _update_lasers(delta: float, can_start: bool) -> void:
	if _laser_warn > 0.0:
		_laser_warn -= delta
		_laser_meshes_visible(true)
		var k := 1.0 - clampf(_laser_warn / 0.95, 0.0, 1.0)
		for i in _laser_meshes.size():
			_laser_mats[i].albedo_color = Color(1.0, 0.45, 0.2, 0.12 + 0.3 * k)
			_laser_mats[i].emission_energy_multiplier = (
				0.5 + 1.8 * k * (0.6 + 0.4 * sin(_t_fight * 28.0))
			)
			_laser_meshes[i].scale = Vector3(0.35 + 0.4 * k, 0.35 + 0.45 * k, 1.0)
		if _laser_warn <= 0.0:
			_laser_active = 0.42
			_laser_hit = false
		return
	if _laser_active > 0.0:
		_laser_active -= delta
		_laser_angle += delta * 1.15
		_laser_root.rotation.y = _laser_angle
		for i in _laser_meshes.size():
			_laser_mats[i].albedo_color = Color(1.0, 0.82, 0.65, 0.9)
			_laser_mats[i].emission_energy_multiplier = 5.5
			_laser_meshes[i].scale = Vector3(1.0, 1.5, 1.0)
		if player != null and player.alive and not _laser_hit:
			var rel := Vector3(
				player.global_position.x - _home.x, 0.0, player.global_position.z - _home.y
			)
			if rel.length() < 21.0 and player.global_position.y < 1.2:
				var ang := _laser_angle
				for i in 3:
					var beam_ang := ang + TAU * float(i) / 6.0
					var dir := Vector3(-sin(beam_ang), 0.0, -cos(beam_ang))
					var perp := absf(rel.x * dir.z - rel.z * dir.x)
					var along := rel.x * dir.x + rel.z * dir.z
					if perp < 0.72 and along > 1.5:
						_laser_hit = true
						player.take_damage(24.0, {"kind": "laser", "source": self})
						player.add_trauma(0.3)
						break
		if _laser_active <= 0.0:
			_laser_meshes_visible(false)
		return
	if not can_start:
		return
	_laser_cd -= delta
	if _laser_cd <= 0.0:
		_laser_cd = 5.8 if phase == 2 else 4.6
		_laser_warn = 0.95
		_laser_active = 0.0
		_laser_hit = false


func _fire_volley(count: int, spread: float) -> void:
	if player == null:
		return
	var target := player.global_position + Vector3(0.0, 1.05, 0.0)
	var muzzle := global_position + Vector3(0.0, 0.2, 0.0)
	var base_dir := (target - muzzle).normalized()
	var ent := get_tree().get_first_node_in_group("entities")
	if ent == null:
		ent = get_parent()
	for i in count:
		var t := 0.0 if count <= 1 else (float(i) / float(count - 1)) * 2.0 - 1.0
		var dir := base_dir.rotated(Vector3.UP, t * spread)
		if phase == 3:
			dir = dir.rotated(Vector3.RIGHT, sin(t * PI) * 0.06)
		var proj := EnemyProjectile.new()
		proj.shooter = self
		proj.damage = BOLT_DMG
		proj.team = 1
		proj.size = 1.25
		proj.velocity = dir * BOLT_SPEED
		ent.add_child(proj)
		proj.global_position = muzzle + dir * 1.4
	Audio.play_sfx_3d(
		(
			"res://assets/audio/sfx/bolt_fire_1.wav"
			if phase < 3
			else "res://assets/audio/sfx/bolt_fire_2.wav"
		),
		muzzle,
		-2.0,
		0.72,
		70.0
	)


func _summon_adds(count: int) -> void:
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf == null or not gf.has_method("_spawn_spawned"):
		return
	var alive_adds := 0
	if squad != null:
		for b in squad.alive_bots():
			if b != self and b.kind != "overpressure_core":
				alive_adds += 1
	if alive_adds >= 6:
		return
	var pool := ["trooper", "stinger"]
	if phase >= 2:
		pool = ["trooper_elite", "stinger_elite"]
	if phase >= 3:
		pool = ["stinger_elite", "trooper_elite", "bulwark_elite"]
	for i in count:
		var a := _t_fight * 0.9 + TAU * float(i) / float(maxi(count, 1))
		var pos := Vector3(_home.x + sin(a) * 8.5, 0.05, _home.y + cos(a) * 8.5)
		if nav != null:
			pos = nav.clamp_free_point(pos)
		var kind: String = str(pool[i % pool.size()])
		gf.call("_spawn_spawned", kind, pos)
		Audio.play_sfx_3d("res://assets/audio/sfx/spawn_warn.wav", pos, -6.0, 1.0, 40.0)


func _fire_shockwave() -> void:
	_telegraph_ring.visible = false
	(
		Blast
		. detonate(
			get_tree(),
			Vector3(_home.x, 0.3, _home.y),
			{
				"power": 26.0,
				"radius": 9.5,
				"damage": 12.0,
				"team": 1,
				"kind": "boss_wave",
				"source": self,
				"reflect_factor": 0.0,
				"self_damage_mult": 0.0,
				"self_impulse_mult": 0.0,
				"sound": "explosion_large",
				"sound_db": -3.0,
				"fx_scale": 1.5,
			}
		)
	)


func _damage_shield(raw: float) -> void:
	if shield_hp <= 0.0 or raw <= 0.0:
		return
	shield_hp = maxf(0.0, shield_hp - raw)
	_shield_regen_t = 10.0 if phase == 1 else (8.0 if phase == 2 else 6.5)
	if shield_hp <= 0.0:
		# shield shattered: stagger the core and leave it exposed
		stagger_timer = maxf(stagger_timer, 2.2)
		_laser_warn = 0.0
		_laser_active = 0.0
		_laser_meshes_visible(false)
		Fx.spawn_flash(get_tree(), global_position, Color(0.4, 0.75, 1.0))
		Audio.play_sfx_3d(
			"res://assets/audio/sfx/bulwark_shield_break.wav", global_position, 0.0, 0.85, 60.0
		)
		var gf := get_tree().get_first_node_in_group("game_flow")
		if gf != null and gf.has_method("on_boss_shield_broken"):
			gf.call("on_boss_shield_broken")


func modify_incoming(_info: Dictionary) -> Dictionary:
	if shield_hp > 0.0:
		return {"damage": 0.25, "blocked": false, "weakpoint": false}
	return {"damage": 1.0, "blocked": false, "weakpoint": false}


func _on_damaged(amount: float, _info: Dictionary) -> void:
	if shield_hp > 0.0:
		_damage_shield(amount / 0.25)
	Fx.sparks(get_tree(), blast_center(), Vector3.UP, 6, Color(1.0, 0.55, 0.2))


func on_hitscan(info: Dictionary) -> Dictionary:
	if not alive:
		return {"handled": true, "hit": false, "kill": false, "weakpoint": false, "blocked": false}
	var mod := modify_incoming(info)
	var dmg := float(info.get("damage", 0.0)) * float(mod.get("damage", 1.0))
	var died := take_damage(
		dmg,
		{
			"weapon_kind": str(info.get("kind", "pulse")),
			"weapon": str(info.get("weapon", "")),
			"kind": "weapon",
			"source": info.get("source"),
			"point": info.get("point", global_position),
			"dir": info.get("dir", Vector3.ZERO),
			"weakpoint": false,
			"origin": info.get("origin", Vector3.ZERO),
			"player_credit": info.get("source") is Player,
		}
	)
	return {"handled": true, "hit": true, "kill": died, "weakpoint": false, "blocked": false}


func apply_blast(b: Dictionary) -> void:
	if not alive:
		return
	var raw := float(b.get("damage", 0.0))
	var b2 := b.duplicate()
	b2["impulse"] = Vector3.ZERO
	if shield_hp > 0.0:
		_damage_shield(raw * 0.5)
		b2["damage"] = raw * 0.25
	super.apply_blast(b2)


func _blow_up(_info: Dictionary) -> void:
	_on_death(_info)
	var c := global_position
	# chained detonations across the arena + one huge blast
	(
		Blast
		. detonate(
			get_tree(),
			c,
			{
				"power": 34.0,
				"radius": 16.0,
				"damage": 0.0,
				"team": -1,
				"kind": "boss_death",
				"source": self,
				"reflect_factor": 0.0,
				"sound": "explosion_large",
				"sound_db": 2.0,
				"fx_scale": 3.2,
			}
		)
	)
	for i in 5:
		var a := TAU * float(i) / 5.0
		var off := Vector3(sin(a) * 6.0, 0.6, cos(a) * 6.0)
		(
			Fx
			. burst(
				get_tree(),
				c + off,
				{
					"amount": 26,
					"lifetime": 1.0,
					"explosiveness": 1.0,
					"direction": Vector3.UP,
					"spread": 180.0,
					"vel_min": 5.0,
					"vel_max": 18.0,
					"gravity": Vector3(0, -8, 0),
					"scale_min": 0.8,
					"scale_max": 2.2,
					"tex": "flash.png",
					"color": Color(1.0, 0.55, 0.2, 0.85),
					"additive": true,
				}
			)
		)
	var gf := get_tree().get_first_node_in_group("game_flow")
	if gf != null:
		if gf.has_method("on_boss_defeated"):
			gf.call("on_boss_defeated")
		if gf.has_method("on_bot_killed"):
			gf.call("on_bot_killed", self, _info)
	queue_free()
