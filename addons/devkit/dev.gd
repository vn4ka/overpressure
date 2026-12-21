extends Node
## Dev autoload: scripted playtests, in-game debug overlay, screenshots, structured event log.
##
## User args (everything after `--` on the Godot command line):
##   --playtest <scenario.json>   run a scripted playtest, write report.json + metrics.json +
##                                screenshots to the out dir, then quit (exit code 0/1)
##   --playtest-out <dir>         artifact directory (default: res://dev/playtests/<timestamp>)
##   --overlay / --no-overlay     force the debug overlay on/off (default: off)
##   --mute                       mute the Master bus for this run
## Both `--flag value` and `--flag=value` forms are accepted.
##
## Scenario file (JSON):
## {
##   "name": "smoke",
##   "steps": [
##     {"type": "wait", "seconds": 0.5},
##     {"type": "shot", "name": "start"},
##     {"type": "press", "action": "move_forward", "seconds": 0.6},   // hold an input action
##     {"type": "tap", "action": "jump"},
##     {"type": "release", "action": "move_forward"},                  // release manually
##     {"type": "mouse_move", "relative": [120, 0]},
##     {"type": "mouse_button", "button": 1, "pressed": true},
##     {"type": "check", "node": "/root/Main/Player", "property": "position:x",
##      "op": ">", "value": 1.0},                                      // ops: == != > >= < <= approx truthy
##     {"type": "call", "node": "/root/Main", "method": "get_state"},
##     {"type": "log", "message": "checkpoint reached"}
##   ]
## }
##
## In-game hotkeys: F3 toggles the overlay, F12 saves a screenshot.

const OVERLAY_REFRESH_SEC := 0.2
const MAX_METRIC_SAMPLES := 200000

var no_mouselook := false
## When true (--skip-transit, set by scripted playtests) start_game jumps straight into the chapter.
var skip_transit := false
var _args: Dictionary = {}
var _collect_metrics := false
var _running_playtest := false
var _frame_ms: Array[float] = []
var _draw_calls: Array[int] = []
var _primitives: Array[int] = []
var _objects_in_frame: Array[int] = []
var _events: Array[Dictionary] = []

var _overlay_layer: CanvasLayer
var _overlay_label: Label
var _overlay_info := ""
var _overlay_visible := false
var _overlay_accum := 0.0
var _ema_ms := 16.6


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_args = _parse_args(OS.get_cmdline_user_args())
	no_mouselook = bool(_args.get("no_mouselook", false))
	skip_transit = bool(_args.get("skip_transit", false))
	if _args.has("fresh_save"):
		Game.clear_save(0)
		Game.clear_bests()
	if _args.has("mute"):
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	_overlay_visible = (
		bool(_args.get("overlay", false)) and not bool(_args.get("no_overlay", false))
	)
	_build_overlay()
	_collect_metrics = _args.has("playtest")
	if _args.has("playtest"):
		_run_playtest_from_args.call_deferred(_args)


# --- CLI args -------------------------------------------------------------------------------


static func _parse_args(argv: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	var i := 0
	while i < argv.size():
		var a := argv[i]
		if a.begins_with("--"):
			var key := a.substr(2)
			var value: Variant = true
			var eq := key.find("=")
			if eq != -1:
				value = key.substr(eq + 1)
				key = key.substr(0, eq)
			elif key in ["playtest", "playtest-out"] and i + 1 < argv.size():
				value = argv[i + 1]
				i += 1
			key = key.replace("-", "_")
			out[key] = value
		i += 1
	return out


# --- Per-frame metrics + overlay ------------------------------------------------------------


func _process(delta: float) -> void:
	if _collect_metrics and _frame_ms.size() < MAX_METRIC_SAMPLES:
		_frame_ms.append(delta * 1000.0)
		_draw_calls.append(
			int(
				RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
				)
			)
		)
		_primitives.append(
			int(
				RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
				)
			)
		)
		_objects_in_frame.append(
			int(
				RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME
				)
			)
		)
	if not _overlay_visible:
		return
	_ema_ms = lerpf(_ema_ms, delta * 1000.0, 0.06)
	_overlay_accum += delta
	if _overlay_accum >= OVERLAY_REFRESH_SEC:
		_overlay_accum = 0.0
		_refresh_overlay()


func _build_overlay() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "DevOverlay"
	_overlay_layer.layer = 128
	add_child(_overlay_layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.04, 0.06, 0.72)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	_overlay_layer.add_child(panel)
	_overlay_label = Label.new()
	_overlay_label.add_theme_font_size_override("font_size", 15)
	_overlay_label.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	_overlay_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_overlay_label)
	_overlay_layer.visible = _overlay_visible
	_refresh_overlay()


func _refresh_overlay() -> void:
	if _overlay_label == null:
		return
	var fps := Engine.get_frames_per_second()
	var dc := int(
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	)
	var prims := int(
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	)
	var objs := int(
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	)
	var mem_static := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var vram := (
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		/ 1048576.0
	)
	var lines: Array[String] = [
		"FPS %d   frame %.2f ms   avg %.2f ms" % [fps, _ema_ms, _ema_ms],
		"draw calls %d   primitives %s   objects %d" % [dc, _fmt_int(prims), objs],
		"static mem %.1f MB   video mem %.1f MB" % [mem_static, vram],
		(
			"tick %d   nodes %d"
			% [
				Engine.get_process_frames(),
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			]
		),
	]
	if _overlay_info != "":
		lines.append(_overlay_info)
	_overlay_label.text = "\n".join(lines)


static func _fmt_int(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func toggle_overlay() -> void:
	_overlay_visible = not _overlay_visible
	_overlay_layer.visible = _overlay_visible
	_refresh_overlay()


## Game code can put one extra line (player position, state, level name...) on the overlay.
func set_overlay_info(text: String) -> void:
	_overlay_info = text


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_overlay"):
		toggle_overlay()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("screenshot"):
		take_screenshot("manual")
		get_viewport().set_input_as_handled()


# --- Screenshots + event log ----------------------------------------------------------------


## Captures the current frame as PNG. Returns the saved path ("" on failure).
## With out_dir == "" saves to res://dev/screenshots (editor binary) or user://screenshots (export).
func take_screenshot(shot_name: String, out_dir: String = "") -> String:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		push_warning("Dev: viewport image unavailable")
		return ""
	var dir := out_dir
	if dir == "":
		dir = (
			ProjectSettings.globalize_path("user://screenshots")
			if OS.has_feature("template")
			else ProjectSettings.globalize_path("res://dev/screenshots")
		)
	DirAccess.make_dir_recursive_absolute(dir)
	var safe := shot_name.validate_filename().replace(" ", "_")
	if safe == "":
		safe = "shot"
	var path := dir.path_join(safe + ".png")
	var err := img.save_png(path)
	if err != OK:
		push_warning("Dev: could not save screenshot to " + path)
		return ""
	print("[shot] ", path)
	return path


## Records a structured event; ends up in playtest report.json and the run log.
func log_event(event_name: String, data: Dictionary = {}) -> void:
	var entry := {"event": event_name, "t": Time.get_ticks_msec()}
	if not data.is_empty():
		entry["data"] = data
	_events.append(entry)
	print(
		(
			"[event] %s %s" % [event_name, JSON.stringify(data)]
			if not data.is_empty()
			else "[event] %s" % event_name
		)
	)


# --- Scripted playtest ----------------------------------------------------------------------


func _run_playtest_from_args(args: Dictionary) -> void:
	var scenario_path := str(args.get("playtest", ""))
	var out_dir := str(args.get("playtest_out", ""))
	if out_dir == "":
		out_dir = (
			ProjectSettings.globalize_path("res://dev/playtests")
			if not OS.has_feature("template")
			else ProjectSettings.globalize_path("user://playtests")
		)
		out_dir = out_dir.path_join(Time.get_datetime_string_from_system().replace(":", "-"))
	await _run_playtest(scenario_path, out_dir)


func _run_playtest(scenario_path: String, out_dir: String) -> void:
	_running_playtest = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	var report := {
		"scenario": scenario_path,
		"ok": false,
		"error": "",
		"steps": [],
		"checks": [],
		"calls": [],
		"shots": [],
		"events": [],
		"metrics": {},
	}
	var code := 1
	# Give the first frames a moment to render so screenshots are not blank.
	await get_tree().process_frame
	await get_tree().process_frame
	var started := Time.get_ticks_msec()
	var text := ""
	if FileAccess.file_exists(scenario_path):
		text = FileAccess.get_file_as_string(scenario_path)
	else:
		report.error = "scenario file not found: " + scenario_path
	var parsed: Variant = JSON.parse_string(text) if text != "" else null
	if report.error == "" and not (parsed is Dictionary):
		report.error = "scenario is not valid JSON: " + scenario_path
	if report.error == "":
		var scenario: Dictionary = parsed
		report["name"] = str(scenario.get("name", scenario_path.get_file().get_basename()))
		var steps: Array = scenario.get("steps", [])
		var failed := 0
		for step_v: Variant in steps:
			if not (step_v is Dictionary):
				failed += 1
				report.steps.append({"step": step_v, "ok": false, "error": "step is not an object"})
				continue
			var result: Dictionary = await _run_step(step_v, out_dir, report)
			result["step"] = step_v
			report.steps.append(result)
			if not bool(result.get("ok", true)):
				failed += 1
		report.ok = failed == 0
		report["failed_steps"] = failed
		report["step_count"] = steps.size()
		code = 0 if report.ok else 1
	else:
		report.ok = false
		report["failed_steps"] = 1
		report["step_count"] = 0
		code = 1
	await get_tree().process_frame
	report["duration_sec"] = snappedf((Time.get_ticks_msec() - started) / 1000.0, 0.001)
	report["events"] = _events.duplicate(true)
	report["metrics"] = _metrics_summary()
	_write_json(out_dir.path_join("report.json"), report)
	_write_json(out_dir.path_join("metrics.json"), report.metrics)
	print(
		(
			"[playtest] %s -> %s (ok=%s, failed_steps=%d) exit=%d"
			% [report.get("name", "?"), out_dir, str(report.ok), int(report.failed_steps), code]
		)
	)
	_running_playtest = false
	get_tree().quit(code)


func _write_json(path: String, data: Variant) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Dev: cannot write " + path)
		return
	f.store_string(JSON.stringify(data, "  ") + "\n")


func _run_step(step: Dictionary, out_dir: String, report: Dictionary) -> Dictionary:
	var type := str(step.get("type", ""))
	match type:
		"wait":
			await get_tree().create_timer(maxf(float(step.get("seconds", 0.1)), 0.0)).timeout
			return {"ok": true}
		"wait_frames":
			for i in maxi(int(step.get("frames", 1)), 1):
				await get_tree().process_frame
			return {"ok": true}
		"press":
			var action := str(step.get("action", ""))
			if not InputMap.has_action(action):
				return {"ok": false, "error": "unknown input action: " + action}
			await get_tree().process_frame
			Input.action_press(action, float(step.get("strength", 1.0)))
			if step.has("seconds"):
				await get_tree().create_timer(maxf(float(step.seconds), 0.0)).timeout
				Input.action_release(action)
			return {"ok": true}
		"release":
			var action := str(step.get("action", ""))
			if InputMap.has_action(action):
				Input.action_release(action)
			return {"ok": true}
		"tap":
			var action := str(step.get("action", ""))
			if not InputMap.has_action(action):
				return {"ok": false, "error": "unknown input action: " + action}
			await get_tree().process_frame
			Input.action_press(action)
			await get_tree().process_frame
			await get_tree().process_frame
			Input.action_release(action)
			return {"ok": true}
		"mouse_move":
			var rel: Array = step.get("relative", [0, 0])
			var ev := InputEventMouseMotion.new()
			ev.relative = Vector2(float(rel[0]), float(rel[1]))
			ev.position = get_viewport().get_mouse_position()
			Input.parse_input_event(ev)
			return {"ok": true}
		"mouse_button":
			var ev := InputEventMouseButton.new()
			ev.button_index = int(step.get("button", MOUSE_BUTTON_LEFT))
			ev.pressed = bool(step.get("pressed", true))
			ev.position = get_viewport().get_mouse_position()
			Input.parse_input_event(ev)
			return {"ok": true}
		"shot":
			var shot_name := str(step.get("name", "shot_%d" % report.shots.size()))
			var path: String = await take_screenshot(shot_name, out_dir)
			if path == "":
				return {"ok": false, "error": "screenshot failed"}
			report.shots.append(path.get_file())
			return {"ok": true, "file": path.get_file()}
		"check":
			var res := _do_check(step)
			report.checks.append(res)
			print(
				(
					"[check] %s %s %s %s -> actual=%s (%s)"
					% [
						str(step.get("node", "")),
						str(step.get("property", "")),
						str(step.get("op", "==")),
						str(step.get("value", true)),
						str(res.actual),
						"PASS" if res.passed else "FAIL"
					]
				)
			)
			return {"ok": res.passed}
		"call":
			var node := get_node_or_null(NodePath(str(step.get("node", ""))))
			if node == null:
				report.calls.append(
					{
						"node": str(step.get("node", "")),
						"method": str(step.get("method", "")),
						"ok": false,
						"error": "node not found"
					}
				)
				return {"ok": false, "error": "node not found"}
			var method := str(step.get("method", ""))
			if not node.has_method(method):
				report.calls.append(
					{
						"node": str(step.get("node", "")),
						"method": method,
						"ok": false,
						"error": "method not found"
					}
				)
				return {"ok": false, "error": "method not found: " + method}
			var args: Array = step.get("args", [])
			var value: Variant = await node.callv(method, args)
			report.calls.append(
				{
					"node": str(step.get("node", "")),
					"method": method,
					"ok": true,
					"value": str(value)
				}
			)
			print("[call] %s.%s -> %s" % [str(step.get("node", "")), method, str(value)])
			if step.has("expect"):
				var ok: bool = _compare(value, step.expect, str(step.get("op", "==")), 0.001)
				if not ok:
					return {
						"ok": false,
						"error": "call result %s did not match %s" % [str(value), str(step.expect)]
					}
			return {"ok": true, "value": str(value)}
		"log":
			var msg := str(step.get("message", ""))
			log_event("log", {"message": msg})
			return {"ok": true}
		"quit":
			return {"ok": true}
		_:
			return {"ok": false, "error": "unknown step type: " + type}


func _do_check(step: Dictionary) -> Dictionary:
	var out := {
		"node": str(step.get("node", "")),
		"property": str(step.get("property", "")),
		"op": str(step.get("op", "==")),
		"expected": step.get("value", true),
		"actual": null,
		"passed": false,
	}
	var node := get_node_or_null(NodePath(out.node))
	if node == null:
		out["error"] = "node not found"
		return out
	var actual: Variant = node.get_indexed(NodePath(out.property))
	if actual == null:
		out["error"] = "property not found"
		return out
	out.actual = actual
	out.passed = _compare(actual, out.expected, out.op, float(step.get("tolerance", 0.001)))
	return out


static func _compare(
	actual: Variant, expected: Variant, op: String, tolerance: float = 0.001
) -> bool:
	if op == "truthy":
		return bool(actual) == bool(expected)
	if op == "approx":
		if actual is Vector3 and expected is Vector3:
			return (actual as Vector3).distance_to(expected as Vector3) <= tolerance
		if actual is Vector2 and expected is Vector2:
			return (actual as Vector2).distance_to(expected as Vector2) <= tolerance
		if (actual is float or actual is int) and (expected is float or expected is int):
			return absf(float(actual) - float(expected)) <= tolerance
		return str(actual) == str(expected)
	if (actual is float or actual is int) and (expected is float or expected is int):
		var a := float(actual)
		var e := float(expected)
		match op:
			"==":
				return is_equal_approx(a, e)
			"!=":
				return not is_equal_approx(a, e)
			">":
				return a > e
			">=":
				return a >= e
			"<":
				return a < e
			"<=":
				return a <= e
		return false
	match op:
		"==":
			return str(actual) == str(expected)
		"!=":
			return str(actual) != str(expected)
	return false


func _metrics_summary() -> Dictionary:
	var n := _frame_ms.size()
	if n == 0:
		return {"frames": 0}
	var sorted_ms := _frame_ms.duplicate()
	sorted_ms.sort()
	var sum_ms := 0.0
	for v in _frame_ms:
		sum_ms += v
	var avg_ms := sum_ms / float(n)
	var over_16 := 0
	var over_33 := 0
	for v in _frame_ms:
		if v > 16.7:
			over_16 += 1
		if v > 33.4:
			over_33 += 1
	return {
		"frames": n,
		"avg_fps": snappedf(1000.0 / maxf(avg_ms, 0.0001), 0.1),
		"avg_frame_ms": snappedf(avg_ms, 0.001),
		"p50_frame_ms": snappedf(_percentile(sorted_ms, 0.50), 0.001),
		"p95_frame_ms": snappedf(_percentile(sorted_ms, 0.95), 0.001),
		"p99_frame_ms": snappedf(_percentile(sorted_ms, 0.99), 0.001),
		"max_frame_ms": snappedf(sorted_ms[n - 1], 0.001),
		"frames_over_16_7ms": over_16,
		"frames_over_33_3ms": over_33,
		"draw_calls": _series_stats(_draw_calls),
		"primitives": _series_stats(_primitives),
		"objects_in_frame": _series_stats(_objects_in_frame),
		"static_mem_mb":
		snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.01),
		"video_mem_mb":
		snappedf(
			(
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
				/ 1048576.0
			),
			0.01
		),
		"engine_version": Engine.get_version_info().get("string", ""),
		"renderer": str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")),
		"adapter": RenderingServer.get_video_adapter_name(),
	}


static func _percentile(sorted_values: Array[float], p: float) -> float:
	var n := sorted_values.size()
	if n == 0:
		return 0.0
	var idx := clampi(int(round(p * float(n - 1))), 0, n - 1)
	return sorted_values[idx]


static func _series_stats(values: Array[int]) -> Dictionary:
	var n := values.size()
	if n == 0:
		return {"avg": 0, "max": 0}
	var total := 0
	var mx := 0
	for v in values:
		total += v
		if v > mx:
			mx = v
	return {"avg": snappedf(float(total) / float(n), 0.1), "max": mx}
