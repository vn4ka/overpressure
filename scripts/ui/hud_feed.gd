class_name HudFeed
extends RefCounted
## Kinetic HUD event feed logic (pool of 8 row slots, max 6 visible rows).
## Pure data/state machine so it can be unit-tested without rendering:
##   * new rows enter from the right (offset +140 -> 0, ease-out-back overshoot ~6 px)
##   * rows hold 2.0-2.4 s, then slide up-left and fade in 0.3 s
##   * repeated events with the same key inside 1.2 s merge into "×N  text" and pulse
##   * rows below smoothly re-flow to their new slot (lerped y, never teleported)
##   * HUD_MOTION "subtle" shortens/shrinks motion, "off" fades in place (no slide/scale)

const POOL_SIZE := 8
const MAX_VISIBLE := 6
const MERGE_WINDOW := 1.2
const ENTER_TIME := 0.16
const HOLD_TIME := 2.2
const EXIT_TIME := 0.3

var pitch := 62.0
var slots: Array[Dictionary] = []
var _next_id := 1


func _init() -> void:
	for _i in POOL_SIZE:
		slots.append({})


static func _ease_out_back(t: float, s: float = 1.70158) -> float:
	var u := clampf(t, 0.0, 1.0) - 1.0
	return u * u * ((s + 1.0) * u + s) + 1.0


static func _ease_out_cubic(t: float) -> float:
	var u := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - u * u * u


func clear() -> void:
	for i in POOL_SIZE:
		slots[i] = {}


func _text_for(points: int, text: String, count: int) -> String:
	if count > 1:
		return "×%d  %s" % [count, text]
	if points > 0 and text != "":
		return "+%d  %s" % [points, text]
	if points > 0:
		return "+%d" % points
	return text


func _active_indices_newest_first() -> Array:
	var ids: Array = []
	for i in POOL_SIZE:
		if not slots[i].is_empty():
			ids.append(i)
	ids.sort_custom(func(a: int, b: int) -> bool: return int(slots[a].id) > int(slots[b].id))
	return ids


## Pushes an event row; merges into an existing row with the same key when within 1.2 s.
## Returns the pool index of the affected row.
func push(
	text: String,
	sub: String = "",
	color: Color = Color(1, 1, 1),
	points: int = 0,
	key: String = "",
	motion: String = "full"
) -> int:
	# 1) merge with a live row of the same key
	if key != "":
		for i in POOL_SIZE:
			var s: Dictionary = slots[i]
			if s.is_empty() or str(s.state) == "exit" or str(s.key) != key:
				continue
			if float(s.merge_t) <= MERGE_WINDOW:
				s.count = int(s.count) + 1
				s.points = int(s.points) + points
				s.text = _text_for(int(s.points), text, int(s.count))
				s.sub = sub if sub != "" else str(s.sub)
				if color != Color(1, 1, 1):
					s.color = color
				s.merge_t = 0.0
				s.pulse = 1.12
				s.pulse_t = 0.0
				return i
	var count_live := 0
	for i in POOL_SIZE:
		if not slots[i].is_empty() and str(slots[i].state) != "exit":
			count_live += 1
	# 2) overflow: retire the oldest live row early so at most MAX_VISIBLE remain
	if count_live >= MAX_VISIBLE:
		var oldest := -1
		var oldest_id := 0x7FFFFFFF
		for i in POOL_SIZE:
			var s2: Dictionary = slots[i]
			if not s2.is_empty() and str(s2.state) != "exit" and int(s2.id) < oldest_id:
				oldest_id = int(s2.id)
				oldest = i
		if oldest >= 0:
			_begin_exit(oldest, true)
	# 3) pick a free slot (empty first, otherwise the oldest retiring/oldest row)
	var pick := -1
	for i in POOL_SIZE:
		if slots[i].is_empty():
			pick = i
			break
	if pick < 0:
		var oldest_id2 := 0x7FFFFFFF
		for i in POOL_SIZE:
			var s3: Dictionary = slots[i]
			var bonus := -1000000 if str(s3.state) == "exit" else 0
			if int(s3.id) + bonus < oldest_id2:
				oldest_id2 = int(s3.id) + bonus
				pick = i
	if pick < 0:
		pick = 0
	var enter_dur := ENTER_TIME
	var hold := HOLD_TIME
	var exit_dur := EXIT_TIME
	if motion == "subtle":
		enter_dur = 0.1
		hold = 2.0
		exit_dur = 0.2
	elif motion == "off":
		enter_dur = 0.12
		hold = 1.9
		exit_dur = 0.2
	slots[pick] = {
		"id": _next_id,
		"text": _text_for(points, text, 1),
		"sub": sub,
		"color": color,
		"points": points,
		"key": key,
		"count": 1,
		"state": "enter",
		"t": 0.0,
		"age": 0.0,
		"enter": enter_dur,
		"hold": hold,
		"exit": exit_dur,
		"fast": false,
		"merge_t": 0.0,
		"pulse": 1.0,
		"pulse_t": 1.0,
		"y": 0.0,
		"y_target": 0.0,
		"y_init": false,
	}
	_next_id += 1
	_layout_targets()
	# new row snaps to its entrance slot; older rows flow into place
	slots[pick].y = float(slots[pick].y_target)
	slots[pick].y_init = true
	return pick


func _begin_exit(idx: int, fast: bool) -> void:
	var s: Dictionary = slots[idx]
	if s.is_empty() or str(s.state) == "exit":
		return
	s.state = "exit"
	s.t = 0.0
	s.fast = fast


func _layout_targets() -> void:
	var ids := _active_indices_newest_first()
	var rank := 0
	for i: int in ids:
		var s: Dictionary = slots[i]
		if str(s.state) == "exit":
			s.y_target = float(rank) * pitch
		else:
			s.y_target = float(rank) * pitch
			rank += 1
	# enforce MAX_VISIBLE on live rows (newest keep their slots, older ones exit fast)
	var live_seen := 0
	for i: int in ids:
		var s2: Dictionary = slots[i]
		if str(s2.state) == "exit":
			continue
		live_seen += 1
		if live_seen > MAX_VISIBLE:
			_begin_exit(i, true)


func step(dt: float, motion: String = "full") -> void:
	dt = maxf(dt, 0.0)
	for i in POOL_SIZE:
		var s: Dictionary = slots[i]
		if s.is_empty():
			continue
		s.age = float(s.age) + dt
		s.merge_t = float(s.merge_t) + dt
		# merge pulse decays 1.12 -> 1.0
		if float(s.pulse) > 1.0:
			s.pulse = maxf(1.0, float(s.pulse) - dt * 0.75)
		match str(s.state):
			"enter":
				s.t = float(s.t) + dt
				if float(s.t) >= float(s.enter):
					s.state = "hold"
					s.t = 0.0
			"hold":
				s.t = float(s.t) + dt
				if float(s.t) >= float(s.hold):
					s.state = "exit"
					s.t = 0.0
			"exit":
				var speed := 2.6 if bool(s.get("fast", false)) else 1.0
				s.t = float(s.t) + dt * speed
				if float(s.t) >= float(s.exit):
					slots[i] = {}
					continue
	if dt > 0.0:
		_layout_targets()
		var k := clampf(dt * 18.0, 0.0, 1.0)
		for i in POOL_SIZE:
			var s: Dictionary = slots[i]
			if s.is_empty():
				continue
			if not bool(s.get("y_init", false)):
				s.y = float(s.y_target)
				s.y_init = true
			elif motion != "off":
				s.y = lerpf(float(s.y), float(s.y_target), k)
			else:
				s.y = float(s.y_target)


func active_count() -> int:
	var n := 0
	for i in POOL_SIZE:
		if not slots[i].is_empty():
			n += 1
	return n


func visible_count() -> int:
	var n := 0
	for i in POOL_SIZE:
		if not slots[i].is_empty() and str(slots[i].state) != "exit":
			n += 1
	return n


func find_key(key: String) -> int:
	for i in POOL_SIZE:
		if not slots[i].is_empty() and str(slots[i].key) == key:
			return i
	return -1


## Horizontal/vertical slide offset in px for a row, by motion mode & life state.
func row_offset(idx: int, motion: String = "full") -> Vector2:
	var s: Dictionary = slots[idx]
	if s.is_empty() or motion == "off":
		return Vector2.ZERO
	var st := str(s.state)
	if st == "enter":
		var k := clampf(float(s.t) / maxf(float(s.enter), 0.001), 0.0, 1.0)
		if motion == "subtle":
			return Vector2(40.0 * (1.0 - _ease_out_cubic(k)), 0.0)
		return Vector2(140.0 * (1.0 - _ease_out_back(k)), 0.0)
	if st == "exit":
		var k2 := clampf(float(s.t) / maxf(float(s.exit), 0.001), 0.0, 1.0)
		if motion == "subtle":
			return Vector2(0.0, -8.0 * k2)
		return Vector2(-46.0 * k2, -16.0 * k2)
	return Vector2.ZERO


func row_alpha(idx: int, motion: String = "full") -> float:
	var s: Dictionary = slots[idx]
	if s.is_empty():
		return 0.0
	var st := str(s.state)
	var fade_in := 0.12 if motion == "off" else 0.06
	if st == "enter":
		return clampf(float(s.t) / maxf(fade_in, 0.001), 0.0, 1.0)
	if st == "exit":
		var k := clampf(float(s.t) / maxf(float(s.exit), 0.001), 0.0, 1.0)
		return maxf(0.0, 1.0 - k)
	return 1.0


func row_scale(idx: int, motion: String = "full") -> float:
	var s: Dictionary = slots[idx]
	if s.is_empty():
		return 1.0
	if motion == "off":
		return 1.0
	return float(s.pulse)


func row_color(idx: int) -> Color:
	var s: Dictionary = slots[idx]
	return s.color if not s.is_empty() else Color(1, 1, 1)
