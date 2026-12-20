class_name Crosshair
extends Control
## Dynamic crosshair drawn in the center of the screen: gap grows with spread/movement,
## red hit marker on hit, bigger on kill, cyan on weak point, grey on blocked (shield).

var spread := 10.0
var _hit_t := 0.0
var _hit_kill := false
var _hit_weak := false
var _hit_block := false
var _color := Color(0.92, 0.95, 0.98, 0.9)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0


func hit(kill: bool, weak: bool, blocked: bool) -> void:
	_hit_t = 0.22
	_hit_kill = kill
	_hit_weak = weak
	_hit_block = blocked


func _process(delta: float) -> void:
	if _hit_t > 0.0:
		_hit_t = maxf(0.0, _hit_t - delta)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var gap := spread
	var length := 9.0
	var col := _color
	# drop shadow + main strokes
	for pass_i in 2:
		var color := Color(0, 0, 0, 0.55) if pass_i == 0 else col
		var thick := 3.4 if pass_i == 0 else 2.0
		draw_line(c + Vector2(gap, 0), c + Vector2(gap + length, 0), color, thick, true)
		draw_line(c + Vector2(-gap, 0), c + Vector2(-gap - length, 0), color, thick, true)
		draw_line(c + Vector2(0, gap), c + Vector2(0, gap + length), color, thick, true)
		draw_line(c + Vector2(0, -gap), c + Vector2(0, -gap - length), color, thick, true)
	draw_circle(c, 1.7, Color(0, 0, 0, 0.6))
	draw_circle(c, 1.1, col)
	if _hit_t > 0.0:
		var k := clampf(_hit_t / 0.22, 0.0, 1.0)
		var hc := Color(1.0, 1.0, 1.0, k)
		if _hit_block:
			hc = Color(0.6, 0.65, 0.72, k * 0.9)
		elif _hit_weak:
			hc = Color(0.45, 0.9, 1.0, k)
		if _hit_kill:
			hc = Color(1.0, 0.3, 0.15, k)
		var r1 := 9.0 + (7.0 if _hit_kill else 0.0) + (1.0 - k) * 6.0
		var r2 := r1 + (11.0 if _hit_kill else 8.0)
		var w := 3.4 if _hit_kill else 2.4
		for i in 4:
			var ang := PI * 0.25 + float(i) * PI * 0.5
			var d := Vector2(cos(ang), sin(ang))
			draw_line(c + d * r1, c + d * r2, Color(0, 0, 0, 0.5 * k), w + 2.0, true)
			draw_line(c + d * r1, c + d * r2, hc, w, true)
