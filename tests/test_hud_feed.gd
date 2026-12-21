extends RefCounted
## Unit tests for the kinetic HUD event feed (HudFeed pure logic).


func test_pool_merge_window_and_text() -> Array:
	var f := HudFeed.new()
	if f.slots.size() != HudFeed.POOL_SIZE or HudFeed.POOL_SIZE != 8:
		return [false, "expected 8-slot pool"]
	var i0 := f.push("PARRY", "reflect · heal +12", Color(0.4, 0.8, 1), 180, "parry")
	f.step(0.0)
	if str(f.slots[i0].text) != "+180  PARRY" or str(f.slots[i0].sub) != "reflect · heal +12":
		return [false, "format wrong: %s / %s" % [str(f.slots[i0].text), str(f.slots[i0].sub)]]
	if f.active_count() != 1:
		return [false, "expected 1 active row"]
	var i1 := f.push("PARRY", "", Color(0.4, 0.8, 1), 180, "parry")
	if i1 != i0 or int(f.slots[i0].count) != 2:
		return [false, "same-key events within 1.2s must merge into the same slot"]
	if str(f.slots[i0].text) != "×2  PARRY":
		return [false, "merged text wrong: %s" % str(f.slots[i0].text)]
	if absf(float(f.slots[i0].pulse) - 1.12) > 0.001:
		return [false, "merge pulse must start at 1.12"]
	f.push("PARRY", "", Color(0.4, 0.8, 1), 180, "parry")
	if str(f.slots[i0].text) != "×3  PARRY" or int(f.slots[i0].points) != 540:
		return [
			false, "×3 merge wrong: %s pts=%d" % [str(f.slots[i0].text), int(f.slots[i0].points)]
		]
	# merge window expires after 1.2 s without a new merge
	f.step(1.25)
	var i2 := f.push("PARRY", "", Color(0.4, 0.8, 1), 180, "parry")
	if i2 == i0 or f.active_count() != 2:
		return [false, "same key outside 1.2s window must open a new row"]
	f.step(0.01)
	return [true, ""]


func test_enter_hold_exit_timings_and_motion_modes() -> Array:
	var f := HudFeed.new()
	var i := f.push("WAVE RIDER", "", Color(1, 0.6, 0.2), 70, "wave_rider", "full")
	f.step(0.0)
	var off0 := f.row_offset(i, "full").x
	if off0 < 100.0:
		return [false, "full motion should enter from the right (~140 px), got %.1f" % off0]
	f.step(0.16)
	if str(f.slots[i].state) != "hold":
		return [false, "row should be in hold after enter time"]
	if absf(f.row_offset(i, "full").x) > 0.5 and absf(f.row_offset(i, "full").x) > 8.0:
		return [false, "row should settle near 0, got %.2f" % f.row_offset(i, "full").x]
	f.step(HudFeed.HOLD_TIME + 0.01)
	if str(f.slots[i].state) != "exit":
		return [false, "row should exit after hold time"]
	f.step(0.08)
	var exit_off := f.row_offset(i, "full")
	if exit_off.x >= -1.0 or exit_off.y >= -1.0:
		return [false, "exit should slide up-left: %s" % str(exit_off)]
	f.step(HudFeed.EXIT_TIME + 0.02)
	if f.active_count() != 0:
		return [false, "row not freed after exit"]
	# subtle: smaller slide, no full 140 px
	var j := f.push("TICK", "", Color.WHITE, 0, "t", "subtle")
	f.step(0.0)
	var so := f.row_offset(j, "subtle").x
	if so <= 10.0 or so >= 60.0:
		return [false, "subtle enter offset out of range: %.1f" % so]
	# off: fade in place, no scale pulse offset
	var f2 := HudFeed.new()
	var k := f2.push("OFF ROW", "", Color.WHITE, 0, "o", "off")
	f2.push("OFF ROW", "", Color.WHITE, 0, "o", "off")
	f2.step(0.01, "off")
	if f2.row_offset(k, "off") != Vector2.ZERO:
		return [false, "motion off must not slide"]
	if absf(f2.row_scale(k, "off") - 1.0) > 0.001:
		return [false, "motion off must not scale/pulse"]
	return [true, ""]


func test_max_visible_six_and_cascade() -> Array:
	var f := HudFeed.new()
	var first := f.push("A", "", Color.WHITE, 0, "a")
	f.step(0.0)
	var prev_y := float(f.slots[first].y)
	var second := f.push("B", "", Color.WHITE, 0, "b")
	f.step(0.0)
	if float(f.slots[second].y_target) >= float(f.slots[first].y_target):
		return [false, "newest row must sit on top of older rows"]
	f.step(0.02)
	var y_now := float(f.slots[first].y)
	if y_now <= prev_y or y_now >= float(f.slots[first].y_target) + 0.01:
		return [
			false,
			(
				"older row must flow smoothly (not teleport): %.2f -> %.2f target %.2f"
				% [prev_y, y_now, float(f.slots[first].y_target)]
			)
		]
	for n in 12:
		f.push("EV%d" % n, "", Color.WHITE, 0, "k%d" % n)
		f.step(0.01)
		if f.visible_count() > HudFeed.MAX_VISIBLE:
			return [false, "visible rows exceeded 6: %d" % f.visible_count()]
		if f.active_count() > HudFeed.POOL_SIZE:
			return [false, "pool exceeded 8"]
	if f.active_count() == 0 or f.active_count() > 8:
		return [false, "pool bounds broken: %d" % f.active_count()]
	# newest row is on top with target y = 0
	var newest := -1
	var newest_id := -1
	for i in HudFeed.POOL_SIZE:
		if not f.slots[i].is_empty() and int(f.slots[i].id) > newest_id:
			newest_id = int(f.slots[i].id)
			newest = i
	if newest < 0 or absf(float(f.slots[newest].y_target)) > 0.01:
		return [false, "newest row target y should be 0"]
	return [true, ""]


func test_merge_window_edge_and_clear() -> Array:
	var f := HudFeed.new()
	var i := f.push("KILL", "target down", Color(1, 0.6, 0.2), 100, "kill")
	f.step(0.0)
	f.step(1.0)
	if f.push("KILL", "", Color(1, 0.6, 0.2), 100, "kill") != i:
		return [false, "merge at 1.0s should still merge"]
	if str(f.slots[i].text) != "×2  DBL" and str(f.slots[i].text) != "×2  KILL":
		return [false, "merged text after 1.0s wrong: %s" % str(f.slots[i].text)]
	f.step(1.25)
	if f.push("KILL", "", Color(1, 0.6, 0.2), 100, "kill") == i:
		return [false, "merge after window reset + 1.25s must open new row"]
	f.clear()
	if f.active_count() != 0 or f.visible_count() != 0:
		return [false, "clear must empty the pool"]
	return [true, ""]
