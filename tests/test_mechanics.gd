extends RefCounted
## Unit tests for v3.0 mechanics: Pressure/Vent, Wave Parry math, Wave Dash, Disarm parts,
## Relay Overload zone modifiers and Mag-Line tether movement.


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).current_scene


func test_pressure_accumulate_vent_and_decay() -> Array:
	var p := Player.new()
	_root().add_child(p)
	await (Engine.get_main_loop() as SceneTree).process_frame
	p.set_physics_process(false)
	var events := {"vent": 0}
	p.pressure_vented.connect(func() -> void: events.vent += 1)
	if not is_equal_approx(p.pressure, 0.0) or p.vent_ready():
		p.queue_free()
		return [false, "player should start with 0 pressure"]
	p.add_pressure(60.0)
	if not is_equal_approx(p.pressure, 60.0):
		p.queue_free()
		return [false, "add_pressure failed: %f" % p.pressure]
	if p.vent_pressure():
		p.queue_free()
		return [false, "vent must require 100 pressure"]
	p.add_pressure(50.0)
	if not is_equal_approx(p.pressure, 100.0) or not p.vent_ready():
		p.queue_free()
		return [false, "pressure should clamp at 100"]
	var ok_vent := p.vent_pressure()
	await (Engine.get_main_loop() as SceneTree).process_frame
	if not ok_vent or not is_equal_approx(p.pressure, 0.0) or events.vent != 1:
		p.queue_free()
		return [false, "vent should succeed, reset pressure and emit pressure_vented"]
	if p._iframe_time <= 0.0:
		p.queue_free()
		return [false, "vent should grant i-frames"]
	# decay: 4/s after 5 s without gains
	p.add_pressure(40.0)
	p._pressure_still_t = Player.PRESSURE_DECAY_DELAY
	p._process(0.5)
	var decayed := p.pressure
	p.queue_free()
	if decayed >= 40.0 or decayed < 37.0 or decayed > 38.5:
		return [false, "pressure decay wrong: %.2f after 0.5s (expected ~38)" % decayed]
	return [true, ""]


func test_wave_parry_return_math() -> Array:
	var cfg := Shockwave.parry_return_cfg({"power": 20.0, "radius": 8.0, "damage": 56.0})
	var ok: bool = (
		absf(float(cfg.power) - 28.0) < 0.001
		and absf(float(cfg.radius) - 10.0) < 0.001
		and absf(float(cfg.damage) - 33.6) < 0.001
		and int(cfg.team) == 0
		and is_equal_approx(float(cfg.self_damage_mult), 0.0)
		and is_equal_approx(float(cfg.self_impulse_mult), 1.0)
		and bool(cfg.player_credit)
		and str(cfg.kind) == "wave_parry"
		and not bool(cfg.can_be_wave_parried)
		and bool(cfg.parry_return)
	)
	return [ok, "wave parry counterblast math wrong: %s" % str(cfg)]


func test_wave_dash_refunds_charge_and_speeds() -> Array:
	var p := Player.new()
	_root().add_child(p)
	await (Engine.get_main_loop() as SceneTree).process_frame
	p.set_physics_process(false)
	p.collision_mask = 0  # ignore leftover vent debris from the previous unit test
	p.set_active(true)
	p._wave_window = 0.2
	p._dash_charges = 1.0
	p._dash_latch = true
	var fired := {"n": 0}
	p.wave_dashed.connect(func() -> void: fired.n += 1)
	p._physics_process(1.0 / 60.0)
	if fired.n != 1:
		p.queue_free()
		return [false, "wave_dashed signal not emitted"]
	if p._wave_dash_cd < 0.8:
		p.queue_free()
		return [false, "wave dash cooldown not started"]
	if p._dash_charges < 1.99:
		p.queue_free()
		return [false, "wave dash must restore/refund a charge: %.2f" % p._dash_charges]
	p._physics_process(1.0 / 60.0)
	var spd := Vector2(p.velocity.x, p.velocity.z).length()
	p.queue_free()
	if spd < 30.0 or spd > 36.0:
		return [false, "wave dash speed expected ~34, got %.2f" % spd]
	return [true, ""]


func test_disarm_parts_and_overload_zone() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	# ---- Trooper: two headshots break the weapon part (45 HP) -> sidearm mode
	var tr := BotFactory.create("trooper") as Trooper
	tr.set_physics_process(false)
	_root().add_child(tr)
	tr.global_position = Vector3(20.0, 0.05, 20.0)
	await tree.process_frame
	if int(tr.part_hps.get("weapon", 0.0)) != 45:
		tr.queue_free()
		return [false, "trooper weapon part HP should start at 45"]
	var head := tr.global_position + Vector3(0.0, 1.76, 0.0)
	var hp0 := tr.hp
	tr.on_hitscan(
		{
			"damage": 13.0,
			"kind": "pulse",
			"point": head,
			"origin": tr.global_position + Vector3(0, 0, 5),
			"dir": Vector3(0, 0, -1),
			"source": null
		}
	)
	if is_equal_approx(tr.hp, hp0) or tr.disarmed.has("weapon"):
		tr.queue_free()
		return [false, "first headshot should hurt but not disarm"]
	if absf(float(tr.part_hps["weapon"]) - 19.0) > 0.01:
		tr.queue_free()
		return [
			false, "weakpoint damage should flow into part HP: %f" % float(tr.part_hps["weapon"])
		]
	tr.on_hitscan(
		{
			"damage": 13.0,
			"kind": "pulse",
			"point": head,
			"origin": tr.global_position + Vector3(0, 0, 5),
			"dir": Vector3(0, 0, -1),
			"source": null
		}
	)
	if not tr.disarmed.has("weapon"):
		tr.queue_free()
		return [false, "second headshot should disarm the weapon"]
	var wpn := tr._get_part("Weapon")
	var trooper_ok: bool = (
		tr.burst_size() == 1
		and absf(tr.bolt_damage() - 8.0) < 0.01
		and (wpn == null or not wpn.visible)
	)
	# ---- Bulwark: 120 HP shield blocks front fire, breaks and slows by 25%
	var bw := BotFactory.create("bulwark") as Bulwark
	bw.set_physics_process(false)
	_root().add_child(bw)
	bw.global_position = Vector3(26.0, 0.05, 20.0)
	bw._yaw = 0.0
	bw.rotation.y = 0.0
	bw.forward = Vector3(0, 0, -1)
	await tree.process_frame
	var front_origin := bw.global_position + Vector3(0.0, 1.3, -3.0)
	var front_point := bw.global_position + Vector3(0.0, 1.3, 0.0)
	var mi := bw.modify_incoming({"origin": front_origin, "point": front_point})
	if not bool(mi.get("blocked", false)) or str(mi.get("part", "")) != "shield":
		bw.queue_free()
		tr.queue_free()
		return [false, "Bulwark front should be blocked by shield part: %s" % str(mi)]
	bw.on_hitscan(
		{
			"damage": 30.0,
			"kind": "pulse",
			"point": front_point,
			"origin": front_origin,
			"dir": Vector3(0, 0, -1),
			"source": null
		}
	)
	if absf(float(bw.part_hps["shield"]) - 90.0) > 0.01:
		bw.queue_free()
		tr.queue_free()
		return [false, "shield HP should absorb blocked hits: %f" % float(bw.part_hps["shield"])]
	if not bw.apply_part_damage("shield", 90.0) or bw.shield_up():
		bw.queue_free()
		tr.queue_free()
		return [false, "shield should break at 0 HP"]
	var mi2 := bw.modify_incoming({"origin": front_origin, "point": front_point})
	bw._update_part_modifiers()
	var bulwark_ok: bool = (
		not bool(mi2.get("blocked", true))
		and absf(bw.move_speed - bw.base_move_speed * 0.75) < 0.01
		and bw.base_move_speed > 0.0
		and not bw._get_part("Shield").visible
	)
	# ---- Warden: cannon part 40 HP -> kamikaze mode
	var wd := BotFactory.create("warden") as Warden
	wd.set_physics_process(false)
	_root().add_child(wd)
	await tree.process_frame
	if not wd.apply_part_damage("cannon", 40.0):
		wd.queue_free()
		bw.queue_free()
		tr.queue_free()
		return [false, "warden cannon part should break at 40 dmg"]
	var cp := wd._get_part("Cannon")
	var warden_ok: bool = (
		wd.is_kamikaze() and not wd.can_fire_cannon() and (cp == null or not cp.visible)
	)
	# ---- Relay Overload zone: slower movement (+35% slow) and +25% damage taken
	var zone := RelayOverload.new()
	zone.setup(Vector3(tr.global_position.x + 3.0, 0.0, tr.global_position.z), true, true)
	tr.add_sibling(zone)
	await tree.process_frame
	tr._update_part_modifiers()
	var hp_before := tr.hp
	tr.take_damage(10.0)
	var dmg_taken := hp_before - tr.hp
	var overload_ok: bool = (
		tr._in_overload_zone()
		and absf(dmg_taken - 12.5) < 0.01
		and absf(tr.move_speed - tr.base_move_speed * RelayOverload.BOT_SLOW) < 0.01
		and is_equal_approx(RelayOverload.damage_mult(true), 1.25)
		and is_equal_approx(RelayOverload.slow_mult(true), 0.65)
	)
	zone.queue_free()
	wd.queue_free()
	bw.queue_free()
	tr.queue_free()
	if not trooper_ok:
		return [false, "trooper disarm state wrong"]
	if not bulwark_ok:
		return [
			false,
			(
				"bulwark shield/slow state wrong (speed %.2f / base %.2f)"
				% [bw.move_speed, bw.base_move_speed]
			)
		]
	if not warden_ok:
		return [false, "warden kamikaze state wrong"]
	if not overload_ok:
		return [
			false,
			"overload zone modifiers wrong (dmg %.2f, speed %.2f)" % [dmg_taken, tr.move_speed]
		]
	return [true, ""]


func test_mag_line_tether_math_and_modes() -> Array:
	var from := Vector3(0.0, 1.0, 0.0)
	var anchor := Vector3(0.0, 1.0, 20.0)
	var v := Player.tether_pull_velocity(from, anchor, Player.TETHER_PULL_SPEED)
	if absf(v.length() - 26.0) > 0.001 or v.normalized().z < 0.99:
		return [false, "tether pull velocity wrong: %s" % str(v)]
	var pos := from
	for _i in 10:
		pos += v * (1.0 / 60.0)
	if pos.z - from.z <= 4.0:
		return [false, "tether should travel > 4 m in 10 frames, got %.2f" % (pos.z - from.z)]
	var tr := BotFactory.create("trooper")
	var bw := BotFactory.create("bulwark")
	var mode_trooper := Player.tether_mode_for(tr)
	var mode_bulwark := Player.tether_mode_for(bw)
	var mode_world := Player.tether_mode_for(null)
	if tr is Node:
		(tr as Node).free()
	if bw is Node:
		(bw as Node).free()
	var ok: bool = (
		mode_trooper == "pull_bot" and mode_bulwark == "pull_self" and mode_world == "pull_self"
	)
	return [ok, "tether modes wrong: %s %s %s" % [mode_trooper, mode_bulwark, mode_world]]
