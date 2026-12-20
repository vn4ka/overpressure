class_name Hud
extends CanvasLayer
## All in-game UI built in code: HUD, style rank, popups, banners, title/pause/result screens.

const COL_TEXT := Color(0.92, 0.94, 0.97)
const COL_DIM := Color(0.58, 0.64, 0.72)
const COL_ACCENT := Color(1.0, 0.56, 0.16)
const COL_CYAN := Color(0.36, 0.84, 1.0)
const COL_RED := Color(1.0, 0.24, 0.15)
const COL_HP := Color(0.96, 0.36, 0.24)
const COL_BAR_BG := Color(0.04, 0.05, 0.07, 0.72)
const COL_PANEL := Color(0.03, 0.04, 0.06, 0.5)

var _f_bebas: Font
var _f_mono: Font
var _f_body: Font
var _vignette_mat: ShaderMaterial
var _damage_flash := 0.0
var _low_hp := 0.0
var _t := 0.0

# HUD root (hidden on title / results)
var _play_root: Control
var _crosshair: Crosshair
var _hp_num: Label
var _hp_fill: ColorRect
var _hp_bar: ColorRect
var _dash_pips: Array[ColorRect] = []
var _parry_label: Label
var _wave_label: Label
var _enemy_label: Label
var _score_label: Label
var _inter_label: Label
var _rank_label: Label
var _style_fill: ColorRect
var _style_score: Label
var _weapon_name: Label
var _ammo_label: Label
var _ammo_pips_box: HBoxContainer
var _ammo_pips: Array[ColorRect] = []
var _charge_fill: ColorRect
var _charge_bar: ColorRect
var _charge_label: Label
var _weapon_list: Label
var _hints_label: Label
var _banner_label: Label
var _banner_sub: Label
var _banner_t := 0.0
var _popups: VBoxContainer
var _popup_items: Array[Control] = []

# Overlays
var _title_root: Control
var _deploy_label: Label
var _title_hint: Label
var _pause_root: Control
var _results_root: Control
var _results_title: Label
var _results_sub: Label
var _results_stats: Label
var _results_hint: Label


func _ready() -> void:
	layer = 10
	_f_bebas = load("res://assets/fonts/BebasNeue-Regular.ttf") as Font
	_f_mono = load("res://assets/fonts/JetBrainsMono-Variable.ttf") as Font
	_f_body = load("res://assets/fonts/Inter-Variable.ttf") as Font
	_build_vignette()
	_build_play_hud()
	_build_overlays()
	show_title()


# ------------------------------------------------------------------ helpers
func _label(
	text: String, font: Font, size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT
) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _outline(l: Label, size: int = 6, color: Color = Color(0, 0, 0, 0.75)) -> void:
	l.add_theme_constant_override("outline_size", size)
	l.add_theme_color_override("font_outline_color", color)


func _place(c: Control, preset: int, x: float, y: float, w: float, h: float) -> void:
	match preset:
		0:  # top-left
			c.anchor_left = 0.0
			c.anchor_top = 0.0
			c.anchor_right = 0.0
			c.anchor_bottom = 0.0
			c.offset_left = x
			c.offset_top = y
			c.offset_right = x + w
			c.offset_bottom = y + h
		1:  # top-right
			c.anchor_left = 1.0
			c.anchor_top = 0.0
			c.anchor_right = 1.0
			c.anchor_bottom = 0.0
			c.offset_left = -x - w
			c.offset_top = y
			c.offset_right = -x
			c.offset_bottom = y + h
		2:  # bottom-left
			c.anchor_left = 0.0
			c.anchor_top = 1.0
			c.anchor_right = 0.0
			c.anchor_bottom = 1.0
			c.offset_left = x
			c.offset_top = -y - h
			c.offset_right = x + w
			c.offset_bottom = -y
		3:  # bottom-right
			c.anchor_left = 1.0
			c.anchor_top = 1.0
			c.anchor_right = 1.0
			c.anchor_bottom = 1.0
			c.offset_left = -x - w
			c.offset_top = -y - h
			c.offset_right = -x
			c.offset_bottom = -y
		_:  # center
			c.anchor_left = 0.5
			c.anchor_top = 0.5
			c.anchor_right = 0.5
			c.anchor_bottom = 0.5
			c.offset_left = x
			c.offset_top = y
			c.offset_right = x + w
			c.offset_bottom = y + h


func _full(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0


func _rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# ------------------------------------------------------------------ build
func _build_vignette() -> void:
	var v := ColorRect.new()
	v.name = "Vignette"
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full(v)
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = load("res://shaders/vignette.gdshader")
	_vignette_mat.set_shader_parameter("damage", 0.0)
	_vignette_mat.set_shader_parameter("low_hp", 0.0)
	v.material = _vignette_mat
	add_child(v)


func _build_play_hud() -> void:
	_play_root = Control.new()
	_play_root.name = "PlayHud"
	_play_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full(_play_root)
	add_child(_play_root)

	_crosshair = Crosshair.new()
	_play_root.add_child(_crosshair)

	# --- top-left: wave / enemies / score
	_wave_label = _label("WAVE 01 / 10", _f_bebas, 46, COL_TEXT)
	_outline(_wave_label, 8)
	_place(_wave_label, 0, 40.0, 26.0, 420.0, 52.0)
	_play_root.add_child(_wave_label)
	_enemy_label = _label("HOSTILES 0", _f_mono, 20, COL_ACCENT)
	_outline(_enemy_label, 5)
	_place(_enemy_label, 0, 42.0, 78.0, 420.0, 28.0)
	_play_root.add_child(_enemy_label)
	_score_label = _label("SCORE 0", _f_mono, 20, COL_DIM)
	_outline(_score_label, 5)
	_place(_score_label, 0, 42.0, 106.0, 420.0, 28.0)
	_play_root.add_child(_score_label)
	_inter_label = _label("", _f_bebas, 34, COL_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_inter_label, 8)
	_place(_inter_label, 0, 460.0, 34.0, 1000.0, 42.0)
	_play_root.add_child(_inter_label)

	# --- top-right: style rank
	_rank_label = _label("D", _f_bebas, 128, COL_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	_outline(_rank_label, 12)
	_place(_rank_label, 1, 40.0, 8.0, 320.0, 120.0)
	_play_root.add_child(_rank_label)
	_style_score = _label("STYLE 0", _f_mono, 18, COL_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	_outline(_style_score, 5)
	_place(_style_score, 1, 40.0, 126.0, 320.0, 26.0)
	_play_root.add_child(_style_score)
	var sbar_bg := _rect(COL_BAR_BG)
	_place(sbar_bg, 1, 100.0, 158.0, 260.0, 8.0)
	_play_root.add_child(sbar_bg)
	_style_fill = _rect(COL_ACCENT)
	_place(_style_fill, 1, 100.0, 158.0, 0.0, 8.0)
	_play_root.add_child(_style_fill)

	# --- popup feed (right side, below rank)
	_popups = VBoxContainer.new()
	_popups.alignment = BoxContainer.ALIGNMENT_BEGIN
	_popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popups.add_theme_constant_override("separation", 2)
	_place(_popups, 1, 40.0, 190.0, 380.0, 320.0)
	_play_root.add_child(_popups)

	# --- bottom-left: health / dash / parry
	var hp_title := _label("INTEGRITY", _f_mono, 16, COL_DIM)
	_outline(hp_title, 4)
	_place(hp_title, 2, 40.0, 146.0, 300.0, 22.0)
	_play_root.add_child(hp_title)
	_hp_num = _label("100", _f_bebas, 72, COL_TEXT)
	_outline(_hp_num, 10)
	_place(_hp_num, 2, 38.0, 76.0, 150.0, 72.0)
	_play_root.add_child(_hp_num)
	_hp_bar = _rect(COL_BAR_BG)
	_place(_hp_bar, 2, 160.0, 118.0, 300.0, 16.0)
	_play_root.add_child(_hp_bar)
	_hp_fill = _rect(COL_HP)
	_place(_hp_fill, 2, 160.0, 118.0, 300.0, 16.0)
	_play_root.add_child(_hp_fill)
	for i in 2:
		var pip := _rect(COL_CYAN)
		_place(pip, 2, 160.0 + float(i) * 74.0, 142.0, 66.0, 8.0)
		_play_root.add_child(pip)
		_dash_pips.append(pip)
	_parry_label = _label("PARRY READY", _f_mono, 16, COL_CYAN)
	_outline(_parry_label, 4)
	_place(_parry_label, 2, 316.0, 134.0, 200.0, 22.0)
	_play_root.add_child(_parry_label)

	# --- bottom-right: weapon
	_weapon_list = _label(
		"[1] BREACHER   [2] LANCE   [3] TREMOR", _f_mono, 16, COL_DIM, HORIZONTAL_ALIGNMENT_RIGHT
	)
	_outline(_weapon_list, 4)
	_place(_weapon_list, 3, 40.0, 190.0, 470.0, 22.0)
	_play_root.add_child(_weapon_list)
	_weapon_name = _label("BREACHER", _f_bebas, 46, COL_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_outline(_weapon_name, 8)
	_place(_weapon_name, 3, 40.0, 140.0, 420.0, 46.0)
	_play_root.add_child(_weapon_name)
	_ammo_label = _label("8 / 8", _f_bebas, 58, COL_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_outline(_ammo_label, 10)
	_place(_ammo_label, 3, 40.0, 86.0, 420.0, 56.0)
	_play_root.add_child(_ammo_label)
	_ammo_pips_box = HBoxContainer.new()
	_ammo_pips_box.alignment = BoxContainer.ALIGNMENT_END
	_ammo_pips_box.add_theme_constant_override("separation", 5)
	_ammo_pips_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_ammo_pips_box, 3, 40.0, 72.0, 420.0, 12.0)
	_play_root.add_child(_ammo_pips_box)
	for i in 8:
		var p := _rect(COL_ACCENT)
		p.custom_minimum_size = Vector2(26.0, 9.0)
		_ammo_pips_box.add_child(p)
		_ammo_pips.append(p)
	_charge_bar = _rect(COL_BAR_BG)
	_place(_charge_bar, 3, 180.0, 72.0, 280.0, 10.0)
	_play_root.add_child(_charge_bar)
	_charge_fill = _rect(COL_CYAN)
	_place(_charge_fill, 3, 180.0, 72.0, 0.0, 10.0)
	_play_root.add_child(_charge_fill)
	_charge_label = _label("", _f_mono, 15, COL_CYAN, HORIZONTAL_ALIGNMENT_RIGHT)
	_outline(_charge_label, 4)
	_place(_charge_label, 3, 40.0, 46.0, 420.0, 22.0)
	_play_root.add_child(_charge_label)

	_hints_label = _label(
		"WASD MOVE   ·   SPACE JUMP   ·   SHIFT DASH   ·   CTRL SLIDE   ·   F PARRY   ·   R RELOAD   ·   LMB FIRE   ·   RMB ALT",
		_f_mono,
		14,
		Color(0.62, 0.68, 0.76, 0.8),
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_outline(_hints_label, 4)
	_place(_hints_label, 4, -520.0, 420.0, 1040.0, 22.0)
	_play_root.add_child(_hints_label)

	# --- banner (big center-top announcements)
	_banner_label = _label("", _f_bebas, 84, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_banner_label, 12)
	_place(_banner_label, 4, -600.0, -300.0, 1200.0, 90.0)
	_banner_label.modulate.a = 0.0
	_play_root.add_child(_banner_label)
	_banner_sub = _label("", _f_bebas, 34, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_banner_sub, 8)
	_place(_banner_sub, 4, -600.0, -212.0, 1200.0, 40.0)
	_banner_sub.modulate.a = 0.0
	_play_root.add_child(_banner_sub)


func _build_overlays() -> void:
	# --- TITLE ---
	_title_root = Control.new()
	_title_root.name = "Title"
	_title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full(_title_root)
	add_child(_title_root)
	var shade := _rect(Color(0.01, 0.015, 0.03, 0.52))
	_full(shade)
	_title_root.add_child(shade)
	var title := _label("OVERPRESSURE", _f_bebas, 190, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(title, 16, Color(0.02, 0.02, 0.03, 0.9))
	_place(title, 4, -900.0, -330.0, 1800.0, 190.0)
	_title_root.add_child(title)
	var accent_line := _rect(COL_ACCENT)
	_place(accent_line, 4, -420.0, -138.0, 840.0, 5.0)
	_title_root.add_child(accent_line)
	var sub := _label(
		"S H O C K W A V E   C O M B A T   P R O T O C O L",
		_f_mono,
		26,
		COL_ACCENT,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_place(sub, 4, -600.0, -122.0, 1200.0, 36.0)
	_title_root.add_child(sub)
	_deploy_label = _label("CLICK TO DEPLOY", _f_bebas, 58, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_deploy_label, 10)
	_place(_deploy_label, 4, -400.0, 70.0, 800.0, 64.0)
	_title_root.add_child(_deploy_label)
	var controls_text := (
		"WASD  move      MOUSE  aim      LMB  fire      RMB  alt-fire (core eject / zoom / detonate rockets)\n"
		+ "SPACE  jump (jump again as a shockwave hits you = WAVE JUMP)      SHIFT  dash (i-frames)      CTRL  slide\n"
		+ "F  parry (reflect bolts, stagger rushers, cancel sappers)      R  reload      1 2 3 / Q  weapons      ESC  pause\n\n"
		+ "Survive 10 waves. Rocket-jump, parry, dodge and keep the style rank high."
	)
	var ctrl := _label(
		controls_text, _f_mono, 19, Color(0.78, 0.83, 0.9), HORIZONTAL_ALIGNMENT_CENTER
	)
	_outline(ctrl, 5)
	_place(ctrl, 4, -800.0, 150.0, 1600.0, 170.0)
	_title_root.add_child(ctrl)
	_title_hint = _label(
		"v1.0  ·  Godot 4.8 Forward+  ·  all models, textures, sounds & code original",
		_f_mono,
		15,
		COL_DIM,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_place(_title_hint, 4, -700.0, 380.0, 1400.0, 22.0)
	_title_root.add_child(_title_hint)

	# --- PAUSE ---
	_pause_root = Control.new()
	_pause_root.name = "Pause"
	_pause_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full(_pause_root)
	_pause_root.visible = false
	add_child(_pause_root)
	var pshade := _rect(Color(0.01, 0.015, 0.03, 0.66))
	_full(pshade)
	_pause_root.add_child(pshade)
	var ptitle := _label("PAUSED", _f_bebas, 140, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(ptitle, 14)
	_place(ptitle, 4, -500.0, -150.0, 1000.0, 140.0)
	_pause_root.add_child(ptitle)
	var ptxt := _label(
		"ESC  resume        R  restart run        Q  quit to title",
		_f_mono,
		24,
		COL_DIM,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_place(ptxt, 4, -600.0, 10.0, 1200.0, 34.0)
	_pause_root.add_child(ptxt)

	# --- RESULTS (defeat / victory) ---
	_results_root = Control.new()
	_results_root.name = "Results"
	_results_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full(_results_root)
	_results_root.visible = false
	add_child(_results_root)
	var rshade := _rect(Color(0.01, 0.015, 0.03, 0.72))
	_full(rshade)
	_results_root.add_child(rshade)
	_results_title = _label("SIGNAL LOST", _f_bebas, 150, COL_RED, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_results_title, 14)
	_place(_results_title, 4, -800.0, -330.0, 1600.0, 150.0)
	_results_root.add_child(_results_title)
	_results_sub = _label("", _f_mono, 24, COL_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_place(_results_sub, 4, -700.0, -176.0, 1400.0, 34.0)
	_results_root.add_child(_results_sub)
	_results_stats = _label("", _f_mono, 24, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_place(_results_stats, 4, -600.0, -100.0, 1200.0, 260.0)
	_results_root.add_child(_results_stats)
	_results_hint = _label(
		"R  —  REDEPLOY          Q  —  TITLE", _f_bebas, 52, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER
	)
	_outline(_results_hint, 8)
	_place(_results_hint, 4, -600.0, 230.0, 1200.0, 56.0)
	_results_root.add_child(_results_hint)


# ------------------------------------------------------------------ public API
func show_title() -> void:
	_title_root.visible = true
	_play_root.visible = false
	_pause_root.visible = false
	_results_root.visible = false


func hide_title() -> void:
	_title_root.visible = false


func show_play() -> void:
	_title_root.visible = false
	_pause_root.visible = false
	_results_root.visible = false
	_play_root.visible = true


func show_pause(on: bool) -> void:
	_pause_root.visible = on


func show_results(victory: bool, stats: Dictionary) -> void:
	_play_root.visible = false
	_results_root.visible = true
	_results_title.text = "ARENA CLEARED" if victory else "SIGNAL LOST"
	_results_title.add_theme_color_override("font_color", COL_ACCENT if victory else COL_RED)
	_results_sub.text = "ALL 10 WAVES NEUTRALISED" if victory else "REDEPLOY TO TRY AGAIN"
	_results_stats.text = (
		"WAVES CLEARED   %d / 10\nKILLS   %d          SCORE   %d          PEAK RANK   %s\nPARRIES   %d          WAVE JUMPS   %d          AIRBURSTS   %d\nTIME   %s"
		% [
			int(stats.get("waves_cleared", 0)),
			int(stats.get("kills", 0)),
			int(stats.get("score", 0)),
			str(stats.get("peak_rank", "D")),
			int(stats.get("parries", 0)),
			int(stats.get("wave_jumps", 0)),
			int(stats.get("airbursts", 0)),
			str(stats.get("time", "0:00")),
		]
	)


func banner(text: String, sub: String = "", hold: float = 1.8, color: Color = COL_TEXT) -> void:
	_banner_label.text = text
	_banner_sub.text = sub
	_banner_label.add_theme_color_override("font_color", color)
	_banner_t = hold
	_banner_label.modulate.a = 1.0
	_banner_sub.modulate.a = 1.0
	_banner_label.scale = Vector2(1.12, 1.12)
	_banner_label.pivot_offset = _banner_label.size * 0.5


func popup(text: String, points: float, color: Color = COL_ACCENT) -> void:
	var l := _label(
		("%s  +%d" % [text, int(points)]) if points > 0.0 else text,
		_f_bebas,
		36,
		color,
		HORIZONTAL_ALIGNMENT_RIGHT
	)
	_outline(l, 7)
	l.modulate.a = 0.0
	_popups.add_child(l)
	var kept: Array[Control] = []
	for c: Variant in _popup_items:
		if is_instance_valid(c) and c is Control:
			kept.append(c as Control)
	_popup_items = kept
	_popup_items.append(l)
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.08)
	tw.tween_interval(1.1)
	tw.tween_property(l, "modulate:a", 0.0, 0.45)
	tw.tween_callback(l.queue_free)
	while _popup_items.size() > 6:
		var old: Variant = _popup_items.pop_front()
		if is_instance_valid(old):
			(old as Control).queue_free()


func hitmarker(kill: bool, weak: bool, blocked: bool) -> void:
	if _crosshair != null:
		_crosshair.hit(kill, weak, blocked)


func damage_flash(amount: float) -> void:
	_damage_flash = clampf(_damage_flash + clampf(amount / 45.0, 0.2, 1.0), 0.0, 1.0)


func update_play(info: Dictionary) -> void:
	var hp := float(info.hp)
	var max_hp := float(info.max_hp)
	_hp_num.text = str(int(ceil(hp)))
	var frac := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	_hp_fill.offset_right = _hp_fill.offset_left + 300.0 * frac
	_hp_fill.color = (
		COL_HP.lerp(Color(1.0, 0.75, 0.2), clampf((frac - 0.3) / 0.4, 0.0, 1.0))
		if frac > 0.3
		else COL_HP
	)
	_hp_num.add_theme_color_override("font_color", COL_TEXT if frac > 0.3 else COL_RED)
	_low_hp = clampf((0.35 - frac) / 0.35, 0.0, 1.0)
	# dash pips
	var dash := float(info.dash)
	for i in _dash_pips.size():
		var fill := clampf(dash - float(i), 0.0, 1.0)
		_dash_pips[i].color = COL_CYAN if fill >= 1.0 else Color(0.2, 0.32, 0.42, 0.7)
		_dash_pips[i].modulate.a = 1.0 if fill <= 0.0 else (0.55 + 0.45 * fill)
	_parry_label.text = "PARRY READY" if bool(info.parry_ready) else "PARRY ..."
	_parry_label.add_theme_color_override(
		"font_color", COL_CYAN if bool(info.parry_ready) else COL_DIM
	)
	# wave info
	_wave_label.text = "WAVE %02d / %02d" % [int(info.wave), int(info.total_waves)]
	_enemy_label.text = "HOSTILES %d" % int(info.alive)
	_score_label.text = "SCORE %06d" % int(info.score)
	_inter_label.text = str(info.intermission_text)
	# style
	var ri := int(info.rank_idx)
	_rank_label.text = Style.RANKS[clampi(ri, 0, Style.RANKS.size() - 1)]
	_rank_label.add_theme_color_override(
		"font_color", Style.COLORS[clampi(ri, 0, Style.COLORS.size() - 1)]
	)
	_style_fill.offset_right = _style_fill.offset_left + 260.0 * float(info.tier_frac)
	_style_fill.color = Style.COLORS[clampi(ri, 0, Style.COLORS.size() - 1)]
	_style_score.text = "STYLE %d" % int(info.style_points)
	# weapon
	var ws: Dictionary = info.weapon
	_weapon_name.text = str(ws.name)
	var idx := int(ws.index)
	var mag := int(ws.mag)
	if idx == 1:
		_ammo_label.text = "CHARGE"
		_ammo_label.add_theme_color_override(
			"font_color", COL_CYAN if float(ws.charge) >= 0.999 else COL_TEXT
		)
		_ammo_pips_box.visible = false
		_charge_bar.visible = true
		_charge_fill.visible = true
		_charge_label.visible = true
		var ch := clampf(float(ws.charge), 0.0, 1.0)
		_charge_fill.offset_right = _charge_fill.offset_left + 280.0 * ch
		_charge_fill.color = COL_CYAN.lerp(Color(1, 1, 1), 0.5 if ch >= 0.999 else 0.0)
		_charge_label.text = (
			"COIL READY — RELEASE TO FIRE"
			if ch >= 0.999
			else (
				"CHARGING %d%%" % int(ch * 100.0)
				if bool(ws.charging)
				else "HOLD LMB TO CHARGE · RMB SCOPE"
			)
		)
	else:
		_ammo_pips_box.visible = true
		_charge_bar.visible = false
		_charge_fill.visible = false
		_charge_label.visible = false
		var ammo := int(ws.ammo)
		_ammo_label.text = (
			"RELOADING" if float(ws.reload_frac) >= 0.0 else ("%d / %d" % [ammo, mag])
		)
		_ammo_label.add_theme_color_override(
			"font_color",
			COL_ACCENT if float(ws.reload_frac) >= 0.0 else (COL_RED if ammo == 0 else COL_TEXT)
		)
		for i in _ammo_pips.size():
			_ammo_pips[i].visible = i < mag
			_ammo_pips[i].color = COL_ACCENT if i < ammo else Color(0.18, 0.2, 0.24, 0.75)
	# crosshair spread
	if _crosshair != null:
		_crosshair.spread = float(info.crosshair_spread)
	# control hint fades out during combat
	_hints_label.modulate.a = lerpf(
		_hints_label.modulate.a,
		0.75 if int(info.wave) <= 1 and float(info.alive) <= 0 else 0.0,
		0.05
	)


func _process(delta: float) -> void:
	_t += delta
	_damage_flash = maxf(0.0, _damage_flash - delta * 2.4)
	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("damage", _damage_flash)
		_vignette_mat.set_shader_parameter("low_hp", _low_hp)
	# pulsing prompts
	if _title_root.visible and _deploy_label != null:
		_deploy_label.modulate.a = 0.72 + 0.28 * sin(_t * 4.2)
	if _results_root.visible and _results_hint != null:
		_results_hint.modulate.a = 0.72 + 0.28 * sin(_t * 4.2)
	# banner fade
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t <= 0.0:
			var tw := create_tween().set_parallel(true)
			tw.tween_property(_banner_label, "modulate:a", 0.0, 0.35)
			tw.tween_property(_banner_sub, "modulate:a", 0.0, 0.35)
	if _banner_label.modulate.a > 0.01:
		_banner_label.scale = _banner_label.scale.lerp(Vector2.ONE, 1.0 - exp(-10.0 * delta))
