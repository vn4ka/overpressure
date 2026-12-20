extends RefCounted
## Shockwave physics maths: falloff curves, radial impulse, ground-reflected (Mach stem) wave.


func test_radial_falloff_monotonic_and_bounded() -> Array:
	var prev := 2.0
	for i in 20:
		var d := float(i) * 0.4
		var f := Blast.radial_falloff(d, 8.0)
		if f < 0.0 or f > 1.0 or f > prev + 0.0001:
			return [false, "falloff not monotonic at d=%f: %f (prev %f)" % [d, f, prev]]
		prev = f
	var zero := Blast.radial_falloff(8.0, 8.0) == 0.0 and Blast.radial_falloff(12.0, 8.0) == 0.0
	return [zero, "falloff must be 0 at and beyond the radius"]


func test_damage_falloff() -> Array:
	var near := Blast.damage_falloff(0.5, 8.0)
	var far := Blast.damage_falloff(6.0, 8.0)
	var edge := Blast.damage_falloff(8.0, 8.0)
	return [
		near > far and far > edge and edge == 0.0 and near < 1.0,
		"unexpected damage falloff %f %f %f" % [near, far, edge]
	]


func test_impulse_is_radial_and_zero_outside_radius() -> Array:
	var origin := Vector3(0, 1.0, 0)
	var target := Vector3(0, 1.0, 3.0)
	var imp := Blast.compute_impulse(origin, target, 8.0, 20.0, -1.0e9)
	var along := imp.normalized().dot(Vector3(0, 0, 1)) > 0.999
	var outside := (
		Blast.compute_impulse(origin, Vector3(0, 1.0, 9.0), 8.0, 20.0, -1.0e9) == Vector3.ZERO
	)
	return [
		along and outside and imp.length() > 1.0,
		"impulse should point radially away and vanish outside radius"
	]


func test_closer_target_gets_stronger_impulse() -> Array:
	var origin := Vector3(0, 0.5, 0)
	var near := Blast.compute_impulse(origin, Vector3(0, 0.5, -1.5), 8.0, 20.0, -1.0e9).length()
	var far := Blast.compute_impulse(origin, Vector3(0, 0.5, -5.0), 8.0, 20.0, -1.0e9).length()
	return [near > far * 2.0, "near impulse %f should be much larger than far %f" % [near, far]]


func test_ground_reflection_adds_upward_launch() -> Array:
	# Blast at the floor right under a standing player: the floor-reflected wave must add
	# a significant upward component (this is what makes rocket jumps feel right).
	var origin := Vector3(0, 0.05, 0)
	var chest := Vector3(0, 1.1, -0.4)
	var with_ground := Blast.compute_impulse(origin, chest, 8.5, 19.5, 0.0)
	var no_ground := Blast.compute_impulse(origin, chest, 8.5, 19.5, -1.0e9)
	return [
		with_ground.y > no_ground.y * 1.15 and with_ground.y > 12.0,
		"ground reflection too weak: %f vs %f" % [with_ground.y, no_ground.y]
	]


func test_air_blast_has_no_ground_reflection() -> Array:
	var origin := Vector3(0, 5.0, 0)
	var target := Vector3(0, 5.0, -2.0)
	var a := Blast.compute_impulse(origin, target, 8.0, 20.0, 0.0)
	var b := Blast.compute_impulse(origin, target, 8.0, 20.0, -1.0e9)
	return [a.is_equal_approx(b), "high air burst should not reflect off the floor"]


func test_rocket_jump_apex_is_useful_but_not_absurd() -> Array:
	# Simulate a player standing on a rocket exploding at their feet: expected apex 4..9 m.
	var origin := Vector3(0, 0.05, 0)
	var chest := Vector3(0, 0.95, 0)
	var imp := Blast.compute_impulse(origin, chest, 8.5, 19.5, 0.0)
	var vy := imp.y
	var apex := vy * vy / (2.0 * 26.0)
	return [
		apex > 4.0 and apex < 10.0,
		"rocket jump apex %f m out of the 4..10 m window (vy=%f)" % [apex, vy]
	]
