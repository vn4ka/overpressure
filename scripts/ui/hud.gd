class_name Hud
extends CanvasLayer
## All UI built in code: HUD, style rank, popups, banners, title / pause / result screens and the
## SETTINGS menu (GRAPHICS / CONTROLS with key rebinding / AUDIO).

signal menu_action(action: String)

const COL_TEXT := Color(0.92, 0.94, 0.97)
const COL_DIM := Color(0.7, 0.75, 0.83)
const COL_ACCENT := Color(1.0, 0.56, 0.16)
const COL_CYAN := Color(0.36, 0.84, 1.0)
const COL_RED := Color(1.0, 0.24, 0.15)
const COL_HP := Color(0.96, 0.36, 0.24)
const COL_BAR_BG := Color(0.04, 0.05, 0.07, 0.72)
const COL_BTN := Color(0.07, 0.085, 0.12, 0.92)
const COL_BTN_HOVER := Color(0.16, 0.19, 0.27, 0.96)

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
var _pause_seed_label: Label
var _nature_label: Label
var _nature_bar_bg: ColorRect
var _nature_fill: ColorRect
var _seed_shown := 0
var _results_root: Control
var _results_title: Label
var _results_sub: Label
var _results_stats: Label
var _results_hint: Label

# Settings overlay
var _settings_root: Control
var _settings_tab := "graphics"
var _settings_prev: Dictionary = {}
var _settings_content: VBoxContainer
var _settings_tabs: Array[Button] = []
var _tab_buttons_by_name: Dictionary = {}
var _capture_action := ""
var _capture_slot := -1
var _capture_button: Button = null
var _gpu_info_label: Label
var _dbg_buttons: Dictionary = {}
var _subtitle_label: Label
var _subtitle_t := 0.0
var _results_lock_t := 0.0
var _btn_deploy: Button
var _btn_new: Button
var _transit_root: Control
var _transit_kind: Label
var _transit_title: Label
var _transit_sub: Label
var _transit_place: Label
var _transit_prompt: Label
var _transit_fill: ColorRect
var _transit_can_skip := false
var _relay_label: Label
var _relay_row: Control
var _relay_icons: Array[Dictionary] = []
var _relay_done_shown := 0
var _relay_total_shown := 0
var _hint_bg: ColorRect
var _subtitle_bg: ColorRect
var _tip_label: Label
var _tip_bg: ColorRect
var _tip_t := 0.0
var _boss_root: Control
var _boss_name: Label
var _boss_phase: Label
var _boss_fill: ColorRect
var _boss_ghost: ColorRect
var _boss_shield_segs: Array[ColorRect] = []
var _boss_ghost_frac := 1.0
var _boss_ghost_t := 0.0
var _boss_shield_frac := 1.0
var _boss_shield_burst := 0.0
var _boss_frac := 1.0
var _boss_in := 1.0
# kinetic HUD (v3.0)
const FEED_ROWS := 8
var _feed := HudFeed.new()
var _feed_root: Control
var _feed_rows: Array[Dictionary] = []
var _hud_scale := 1.0
var _scaled: Array = []
var _rank_segs: Array[ColorRect] = []
var _rank_ticks: Array[ColorRect] = []
var _rank_streaks: Array[ColorRect] = []
var _decay_label: Label
var _rank_shown := 0
var _rank_anim_scale := 1.0
var _rank_flash := 0.0
var _rank_shake := 0.0
var _rank_streak_t := 0.0
var _rank_bar_red := 0.0
var _pressure_target := 0.0
var _dash_flash_t := 0.0
var _score_target := 0.0
var _hp_frac_now := 1.0
var _rank_prev_idx := 0
var _rank_idx_shown := 0
var _nav_boss := false
var _rank_ticks_t := 0.0
var _score_shown := 0.0
var _score_shown_init := false
var _hp_ghost: ColorRect
var _hp_ghost_frac := 1.0
var _hp_ghost_t := 0.0
var _hp_segs: Array[ColorRect] = []
var _low_edge: ColorRect
var _pressure_bar: ColorRect
var _pressure_fill: ColorRect
var _pressure_label: Label
var _pressure_hint: Label
var _pressure_ticks: Array[ColorRect] = []
var _pressure_shown := 0.0
var _weapon_panel: Control
var _weapon_slide: Control
var _charge_run: ColorRect
var _weapon_present_idx := -1
var _weapon_swap_t := 0.0
var _ammo_pop_t := 0.0
var _ammo_prev := -1
var _ammo_prev_idx := -1
var _nav_root: Control
var _nav_ticks: Array[Dictionary] = []
var _nav_y := 28.0
var _nav_followers: Array[Dictionary] = []
var _banner_bg: ColorRect


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_f_bebas = load("res://assets/fonts/BebasNeue-Regular.ttf") as Font
	_f_mono = load("res://assets/fonts/JetBrainsMono-Variable.ttf") as Font
	_f_body = load("res://assets/fonts/Inter-Variable.ttf") as Font
	_build_vignette()
	_build_play_hud()
	_build_overlays()
	_build_transit()
	_build_settings()
	_apply_theme_fonts()
	_apply_hud_scale(float(Game.settings.get("hud_scale", 1.0)))
	Game.settings_changed.connect(_on_settings_changed)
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


## Registers a label whose font size follows the HUD_SCALE setting.
func _reg(l: Label, base_size: int) -> Label:
	_scaled.append([l, base_size])
	return l


func _apply_hud_scale(s: float) -> void:
	_hud_scale = clampf(s, 0.8, 1.3)
	for pair: Array in _scaled:
		var l := pair[0] as Label
		if l != null and is_instance_valid(l):
			l.add_theme_font_size_override("font_size", int(round(float(pair[1]) * _hud_scale)))
	_feed.pitch = 62.0 * _hud_scale
	if _feed_root != null:
		_feed_root.scale = Vector2(_hud_scale, _hud_scale)


func _on_settings_changed() -> void:
	if _play_root != null:
		_apply_hud_scale(float(Game.settings.get("hud_scale", 1.0)))


func _hud_motion() -> String:
	var m := str(Game.settings.get("hud_motion", "full"))
	return m if m in ["full", "subtle", "off"] else "full"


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


## Dark backing plate used behind text blocks for readability over bright scenes.
func _plate(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _button(text: String, font_size: int = 34, min_w: float = 260.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 54.0)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", _f_bebas)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", COL_TEXT)
	b.add_theme_color_override("font_hover_color", COL_ACCENT)
	b.add_theme_color_override("font_pressed_color", COL_ACCENT)
	return b


func _style_button(b: Button, font: Font, size: int) -> void:
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BTN
	sb.border_color = Color(0.3, 0.36, 0.46, 0.8)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(8)
	var sbh := sb.duplicate() as StyleBoxFlat
	sbh.bg_color = COL_BTN_HOVER
	sbh.border_color = COL_ACCENT
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_stylebox_override("focus", sb)
	b.add_theme_color_override("font_color", COL_TEXT)
	b.add_theme_color_override("font_hover_color", COL_ACCENT)
	b.add_theme_color_override("font_pressed_color", COL_ACCENT)
	b.focus_mode = Control.FOCUS_NONE


func _apply_theme_fonts() -> void:
	var theme := Theme.new()
	theme.default_font = _f_body
	theme.default_font_size = 22
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_BTN
	sb.border_color = Color(0.3, 0.36, 0.46, 0.8)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(8)
	var sbh := sb.duplicate() as StyleBoxFlat
	sbh.bg_color = COL_BTN_HOVER
	sbh.border_color = COL_ACCENT
	for ctrl: Control in [_settings_root]:
		if ctrl != null:
			ctrl.theme = theme
	for b: Button in _settings_tabs:
		_style_button(b, _f_mono, 20)


# ------------------------------------------------------------------ build: vignette + HUD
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

	# ---- top-left: wave / hostiles / score / relays
	_wave_label = _reg(_label("WAVE 01 / 10", _f_bebas, 46, COL_TEXT), 46)
	_outline(_wave_label, 8)
	_place(_wave_label, 0, 40.0, 26.0, 480.0, 52.0)
	_play_root.add_child(_wave_label)
	_enemy_label = _reg(_label("HOSTILES 0", _f_mono, 20, COL_ACCENT), 20)
	_outline(_enemy_label, 5)
	_place(_enemy_label, 0, 42.0, 78.0, 420.0, 28.0)
	_play_root.add_child(_enemy_label)
	_score_label = _reg(_label("SCORE 0", _f_mono, 20, COL_DIM), 20)
	_outline(_score_label, 5)
	_place(_score_label, 0, 42.0, 106.0, 420.0, 28.0)
	_play_root.add_child(_score_label)
	_relay_row = Control.new()
	_relay_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_relay_row, 0, 42.0, 134.0, 360.0, 26.0)
	_play_root.add_child(_relay_row)
	for i in 3:
		var ic := Control.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.position = Vector2(float(i) * 24.0, 2.0)
		ic.size = Vector2(20.0, 22.0)
		_relay_row.add_child(ic)
		var stem := _rect(COL_ACCENT)
		stem.position = Vector2(8.0, 6.0)
		stem.size = Vector2(4.0, 14.0)
		ic.add_child(stem)
		var orb := _rect(COL_ACCENT)
		orb.position = Vector2(5.0, 0.0)
		orb.size = Vector2(10.0, 10.0)
		ic.add_child(orb)
		var dead := _rect(Color(0.18, 0.2, 0.24, 0.85))
		dead.position = Vector2(8.0, 6.0)
		dead.size = Vector2(4.0, 14.0)
		ic.add_child(dead)
		dead.modulate.a = 0.0
		_relay_icons.append(
			{"root": ic, "stem": stem, "orb": orb, "dead": dead, "out_t": 0.0, "done": false}
		)
	_relay_label = _reg(_label("RELAYS 0 / 3", _f_mono, 17, COL_ACCENT), 17)
	_outline(_relay_label, 4)
	_place(_relay_label, 0, 86.0, 1.0, 240.0, 24.0)
	_relay_row.add_child(_relay_label)

	# ---- planet nature indicator (tide / squall / whiteout; hidden when no nature)
	_nature_label = _reg(_label("", _f_mono, 15, COL_CYAN), 15)
	_outline(_nature_label, 4)
	_place(_nature_label, 0, 42.0, 168.0, 460.0, 22.0)
	_nature_label.visible = false
	_play_root.add_child(_nature_label)
	_nature_bar_bg = _rect(COL_BAR_BG)
	_place(_nature_bar_bg, 0, 42.0, 192.0, 240.0, 5.0)
	_nature_bar_bg.visible = false
	_play_root.add_child(_nature_bar_bg)
	_nature_fill = _rect(COL_CYAN)
	_place(_nature_fill, 0, 42.0, 192.0, 0.0, 5.0)
	_nature_fill.visible = false
	_play_root.add_child(_nature_fill)

	_inter_label = _label("", _f_bebas, 34, COL_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_inter_label, 8)
	_place(_inter_label, 0, 460.0, 34.0, 1000.0, 42.0)
	_play_root.add_child(_inter_label)

	# ---- top-right: kinetic style rank panel
	_rank_label = _reg(_label("D", _f_bebas, 128, COL_DIM, HORIZONTAL_ALIGNMENT_RIGHT), 128)
	_outline(_rank_label, 12)
	_place(_rank_label, 1, 40.0, 6.0, 320.0, 116.0)
	_rank_label.pivot_offset = Vector2(160.0, 58.0)
	_play_root.add_child(_rank_label)
	_style_score = _reg(_label("STYLE 0", _f_mono, 18, COL_DIM, HORIZONTAL_ALIGNMENT_RIGHT), 18)
	_outline(_style_score, 5)
	_place(_style_score, 1, 40.0, 126.0, 320.0, 26.0)
	_play_root.add_child(_style_score)
	_decay_label = _reg(_label("DECAY", _f_mono, 14, COL_RED, HORIZONTAL_ALIGNMENT_RIGHT), 14)
	_outline(_decay_label, 4)
	_place(_decay_label, 1, 360.0, 128.0, 120.0, 22.0)
	_decay_label.modulate.a = 0.0
	_play_root.add_child(_decay_label)
	# segmented rank bar (12 segments + 4 threshold ticks)
	var rank_bar := Control.new()
	rank_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(rank_bar, 1, 40.0, 156.0, 260.0, 16.0)
	_play_root.add_child(rank_bar)
	for i in 12:
		var sg := _rect(Color(0.14, 0.17, 0.22, 0.9))
		sg.position = Vector2(float(i) * 21.7, 3.0)
		sg.size = Vector2(17.5, 10.0)
		rank_bar.add_child(sg)
		_rank_segs.append(sg)
	for i in 4:
		var tk := _rect(Color(0.9, 0.93, 0.97, 0.55))
		tk.position = Vector2(float(i) * 86.0 - (1.0 if i > 0 else 0.0), 0.0)
		tk.size = Vector2(2.0, 16.0)
		rank_bar.add_child(tk)
		_rank_ticks.append(tk)
	for i in 3:
		var st := _rect(COL_ACCENT)
		_place(st, 1, 374.0, 24.0 + float(i) * 28.0, 56.0, 3.0)
		st.modulate.a = 0.0
		_play_root.add_child(st)
		_rank_streaks.append(st)

	# ---- kinetic event feed (right column, below rank panel). 8 pre-built rows, zero runtime allocs.
	_feed_root = Control.new()
	_feed_root.name = "Feed"
	_feed_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_feed_root, 1, 16.0, 180.0, 380.0, 520.0)
	_feed_root.pivot_offset = Vector2(380.0, 0.0)
	_play_root.add_child(_feed_root)
	for i in FEED_ROWS:
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.position = Vector2.ZERO
		row.size = Vector2(380.0, 56.0)
		row.visible = false
		_feed_root.add_child(row)
		var bg := _rect(Color(0.02, 0.03, 0.05, 0.68))
		bg.position = Vector2(0.0, 2.0)
		bg.size = Vector2(380.0, 52.0)
		row.add_child(bg)
		var bar := _rect(COL_ACCENT)
		bar.position = Vector2(374.0, 2.0)
		bar.size = Vector2(4.0, 52.0)
		row.add_child(bar)
		var big := _reg(_label("", _f_bebas, 34, COL_TEXT, HORIZONTAL_ALIGNMENT_RIGHT), 34)
		_outline(big, 6)
		big.position = Vector2(4.0, 0.0)
		big.size = Vector2(366.0, 34.0)
		big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(big)
		var sub := _reg(_label("", _f_mono, 15, COL_DIM, HORIZONTAL_ALIGNMENT_RIGHT), 15)
		_outline(sub, 4)
		sub.position = Vector2(4.0, 33.0)
		sub.size = Vector2(366.0, 20.0)
		sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(sub)
		_feed_rows.append({"root": row, "bg": bg, "bar": bar, "big": big, "sub": sub})

	# ---- bottom-left: segmented health + ghost bar + dash + parry + pressure
	var hp_title := _reg(_label("INTEGRITY", _f_mono, 16, COL_DIM), 16)
	_outline(hp_title, 4)
	_place(hp_title, 2, 40.0, 146.0, 300.0, 22.0)
	_play_root.add_child(hp_title)
	_hp_num = _reg(_label("100", _f_bebas, 72, COL_TEXT), 72)
	_outline(_hp_num, 10)
	_place(_hp_num, 2, 38.0, 76.0, 150.0, 72.0)
	_play_root.add_child(_hp_num)
	_hp_bar = _rect(COL_BAR_BG)
	_place(_hp_bar, 2, 160.0, 118.0, 300.0, 16.0)
	_play_root.add_child(_hp_bar)
	_hp_ghost = _rect(Color(1.0, 0.84, 0.6, 0.85))
	_place(_hp_ghost, 2, 160.0, 118.0, 300.0, 16.0)
	_play_root.add_child(_hp_ghost)
	_hp_fill = _rect(COL_HP)
	_place(_hp_fill, 2, 160.0, 118.0, 300.0, 16.0)
	_play_root.add_child(_hp_fill)
	for i in 9:
		var sep := _rect(Color(0.02, 0.025, 0.035, 0.92))
		_place(sep, 2, 160.0 + 30.0 * float(i + 1) - 1.0, 118.0, 2.0, 16.0)
		_play_root.add_child(sep)
	for i in 2:
		var pip := _rect(COL_CYAN)
		_place(pip, 2, 160.0 + float(i) * 74.0, 142.0, 66.0, 8.0)
		_play_root.add_child(pip)
		_dash_pips.append(pip)
	_parry_label = _reg(_label("PARRY READY", _f_mono, 16, COL_CYAN), 16)
	_outline(_parry_label, 4)
	_place(_parry_label, 2, 316.0, 134.0, 200.0, 22.0)
	_play_root.add_child(_parry_label)
	# pressure bar (M2 mechanic; hidden-ish at 0)
	_pressure_bar = _rect(COL_BAR_BG)
	_place(_pressure_bar, 2, 42.0, 62.0, 300.0, 10.0)
	_play_root.add_child(_pressure_bar)
	_pressure_fill = _rect(COL_ACCENT)
	_place(_pressure_fill, 2, 42.0, 62.0, 0.0, 10.0)
	_play_root.add_child(_pressure_fill)
	for i in 4:
		var pt := _rect(Color(0.02, 0.025, 0.035, 0.8))
		_place(pt, 2, 42.0 + 75.0 * float(i + 1) - 1.0, 62.0, 2.0, 10.0)
		_play_root.add_child(pt)
		_pressure_ticks.append(pt)
	_pressure_label = _reg(_label("PRESSURE 0", _f_mono, 15, COL_CYAN), 15)
	_outline(_pressure_label, 4)
	_place(_pressure_label, 2, 42.0, 32.0, 300.0, 24.0)
	_play_root.add_child(_pressure_label)
	_pressure_hint = _reg(_label("", _f_mono, 13, COL_ACCENT), 13)
	_outline(_pressure_hint, 4)
	_place(_pressure_hint, 2, 42.0, 78.0, 300.0, 18.0)
	_play_root.add_child(_pressure_hint)
	_low_edge = _rect(Color(1.0, 0.2, 0.12, 0.0))
	_low_edge.anchor_left = 0.0
	_low_edge.anchor_right = 1.0
	_low_edge.anchor_top = 1.0
	_low_edge.anchor_bottom = 1.0
	_low_edge.offset_top = -5.0
	_low_edge.offset_bottom = 0.0
	_play_root.add_child(_low_edge)

	# ---- bottom-right: weapon panel (single slide container for swap animation)
	_weapon_panel = Control.new()
	_weapon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_weapon_panel, 3, 40.0, 46.0, 560.0, 250.0)
	_play_root.add_child(_weapon_panel)
	_weapon_slide = Control.new()
	_weapon_slide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full(_weapon_slide)
	_weapon_panel.add_child(_weapon_slide)
	_weapon_list = _reg(
		_label(
			"[1] VULCAN  [2] HAVOC  [3] REAVER  [4] THUMPER",
			_f_mono,
			15,
			COL_DIM,
			HORIZONTAL_ALIGNMENT_RIGHT
		),
		15
	)
	_outline(_weapon_list, 4)
	_place(_weapon_list, 0, 20.0, 84.0, 540.0, 22.0)
	_weapon_slide.add_child(_weapon_list)
	_weapon_name = _reg(_label("VULCAN", _f_bebas, 46, COL_TEXT, HORIZONTAL_ALIGNMENT_RIGHT), 46)
	_outline(_weapon_name, 8)
	_place(_weapon_name, 0, 0.0, 110.0, 560.0, 46.0)
	_weapon_slide.add_child(_weapon_name)
	_ammo_label = _reg(_label("8 / 8", _f_bebas, 58, COL_TEXT, HORIZONTAL_ALIGNMENT_RIGHT), 58)
	_outline(_ammo_label, 10)
	_place(_ammo_label, 0, 0.0, 154.0, 560.0, 56.0)
	_ammo_label.pivot_offset = Vector2(540.0, 28.0)
	_weapon_slide.add_child(_ammo_label)
	_ammo_pips_box = HBoxContainer.new()
	_ammo_pips_box.alignment = BoxContainer.ALIGNMENT_END
	_ammo_pips_box.add_theme_constant_override("separation", 5)
	_ammo_pips_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_ammo_pips_box, 0, 0.0, 212.0, 560.0, 12.0)
	_weapon_slide.add_child(_ammo_pips_box)
	for i in 8:
		var p := _rect(COL_ACCENT)
		p.custom_minimum_size = Vector2(26.0, 9.0)
		_ammo_pips_box.add_child(p)
		_ammo_pips.append(p)
	_charge_bar = _rect(COL_BAR_BG)
	_place(_charge_bar, 0, 100.0, 214.0, 280.0, 10.0)
	_weapon_slide.add_child(_charge_bar)
	_charge_fill = _rect(COL_CYAN)
	_place(_charge_fill, 0, 100.0, 214.0, 0.0, 10.0)
	_weapon_slide.add_child(_charge_fill)
	_charge_run = _rect(Color(1.0, 1.0, 1.0, 0.55))
	_place(_charge_run, 0, 100.0, 214.0, 44.0, 10.0)
	_charge_run.visible = false
	_weapon_slide.add_child(_charge_run)
	_charge_label = _reg(_label("", _f_mono, 15, COL_CYAN, HORIZONTAL_ALIGNMENT_RIGHT), 15)
	_outline(_charge_label, 4)
	_place(_charge_label, 0, 0.0, 228.0, 560.0, 22.0)
	_weapon_slide.add_child(_charge_label)

	# ---- bottom hints / tip / subtitle plates (kept clear of the right feed column)
	var hint_bg := _plate(Color(0.01, 0.015, 0.03, 0.62))
	_place(hint_bg, 4, -550.0, 452.0, 1100.0, 34.0)
	_play_root.add_child(hint_bg)
	_hint_bg = hint_bg
	_hints_label = _reg(
		_label(
			"WASD MOVE · SPACE JUMP (HOLD = BHOP) · SHIFT DASH · CTRL SLIDE / AIR SLAM · F PARRY · X VENT · T TETHER · R RELOAD · LMB FIRE · RMB ALT · 1-4",
			_f_mono,
			15,
			Color(0.9, 0.93, 0.97, 0.95),
			HORIZONTAL_ALIGNMENT_CENTER
		),
		15
	)
	_outline(_hints_label, 5)
	_hints_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_hints_label, 4, -550.0, 452.0, 1100.0, 34.0)
	_play_root.add_child(_hints_label)

	var tip_bg := _plate(Color(0.03, 0.05, 0.08, 0.82))
	_place(tip_bg, 4, -420.0, 404.0, 840.0, 40.0)
	tip_bg.name = "TipBg"
	_play_root.add_child(tip_bg)
	_tip_label = _reg(_label("", _f_mono, 21, COL_CYAN, HORIZONTAL_ALIGNMENT_CENTER), 21)
	_outline(_tip_label, 6)
	_tip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_tip_label, 4, -420.0, 404.0, 840.0, 40.0)
	_tip_label.modulate.a = 0.0
	_tip_label.name = "TipLabel"
	_play_root.add_child(_tip_label)
	_tip_bg = tip_bg

	var sub_bg := _plate(Color(0.01, 0.015, 0.03, 0.7))
	_place(sub_bg, 4, -540.0, 286.0, 1080.0, 92.0)
	sub_bg.name = "SubtitleBg"
	sub_bg.modulate.a = 0.0
	_play_root.add_child(sub_bg)
	_subtitle_bg = sub_bg
	_subtitle_label = _reg(_label("", _f_mono, 24, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER), 24)
	_outline(_subtitle_label, 8, Color(0.01, 0.015, 0.03, 0.92))
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_subtitle_label, 4, -520.0, 290.0, 1040.0, 84.0)
	_subtitle_label.modulate.a = 0.0
	_play_root.add_child(_subtitle_label)

	# ---- boss bar (top centre, kinetic: ghost bar, phase marks, segmented shield bar)
	_boss_root = Control.new()
	_boss_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_boss_root, 0, 460.0, 92.0, 1000.0, 110.0)
	_boss_root.visible = false
	_play_root.add_child(_boss_root)
	_boss_name = _reg(
		_label("OVERPRESSURE CORE", _f_bebas, 46, COL_RED, HORIZONTAL_ALIGNMENT_CENTER), 46
	)
	_outline(_boss_name, 8)
	_place(_boss_name, 0, 0.0, 0.0, 1000.0, 44.0)
	_boss_root.add_child(_boss_name)
	var boss_bg := _plate(Color(0.02, 0.03, 0.05, 0.85))
	_place(boss_bg, 0, 60.0, 46.0, 880.0, 20.0)
	_boss_root.add_child(boss_bg)
	_boss_ghost = _rect(Color(1.0, 0.88, 0.7, 0.8))
	_place(_boss_ghost, 0, 60.0, 46.0, 880.0, 20.0)
	_boss_root.add_child(_boss_ghost)
	_boss_fill = _rect(COL_RED)
	_place(_boss_fill, 0, 60.0, 46.0, 880.0, 20.0)
	_boss_root.add_child(_boss_fill)
	for frac: float in [0.33, 0.66]:
		var ph := _rect(Color(0.95, 0.97, 1.0, 0.75))
		_place(ph, 0, 60.0 + 880.0 * frac - 1.5, 41.0, 3.0, 30.0)
		_boss_root.add_child(ph)
	var sh_bg := _plate(Color(0.02, 0.03, 0.05, 0.8))
	_place(sh_bg, 0, 60.0, 72.0, 880.0, 10.0)
	_boss_root.add_child(sh_bg)
	for i in 5:
		var shs := _rect(COL_CYAN)
		_place(shs, 0, 60.0 + float(i) * 177.0, 72.0, 172.0, 10.0)
		_boss_root.add_child(shs)
		_boss_shield_segs.append(shs)
	_boss_phase = _reg(_label("", _f_mono, 17, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER), 17)
	_outline(_boss_phase, 5)
	_place(_boss_phase, 0, 0.0, 86.0, 1000.0, 22.0)
	_boss_root.add_child(_boss_phase)

	# ---- navigation strip (top-centre pointer ticks to relays / zones; slides below boss bar)
	_nav_root = Control.new()
	_nav_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nav_root.anchor_left = 0.5
	_nav_root.anchor_right = 0.5
	_nav_root.anchor_top = 0.0
	_nav_root.anchor_bottom = 0.0
	_nav_root.offset_left = -500.0
	_nav_root.offset_right = 500.0
	_nav_root.offset_top = 28.0
	_nav_root.offset_bottom = 68.0
	_play_root.add_child(_nav_root)
	var nav_line := _rect(Color(0.8, 0.86, 0.95, 0.28))
	nav_line.position = Vector2(80.0, 24.0)
	nav_line.size = Vector2(840.0, 2.0)
	_nav_root.add_child(nav_line)
	var nav_c := _rect(Color(0.8, 0.86, 0.95, 0.45))
	nav_c.position = Vector2(498.0, 20.0)
	nav_c.size = Vector2(4.0, 10.0)
	_nav_root.add_child(nav_c)
	for i in 6:
		var slot := Control.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.visible = false
		slot.position = Vector2(0.0, 0.0)
		slot.size = Vector2(120.0, 40.0)
		_nav_root.add_child(slot)
		var tick := _rect(COL_ACCENT)
		tick.position = Vector2(58.0, 12.0)
		tick.size = Vector2(4.0, 18.0)
		slot.add_child(tick)
		var lbl := _label("", _f_mono, 11, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		_outline(lbl, 3)
		lbl.position = Vector2(0.0, 24.0)
		lbl.size = Vector2(120.0, 16.0)
		slot.add_child(lbl)
		_nav_ticks.append({"root": slot, "tick": tick, "label": lbl, "x": 500.0, "has": false})

	# ---- banner (chapter / wave announcements on a dark plate)
	_banner_bg = _plate(Color(0.01, 0.015, 0.03, 0.58))
	_place(_banner_bg, 4, -560.0, -306.0, 1120.0, 150.0)
	_banner_bg.modulate.a = 0.0
	_play_root.add_child(_banner_bg)
	_banner_label = _reg(_label("", _f_bebas, 84, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER), 84)
	_outline(_banner_label, 12)
	_place(_banner_label, 4, -540.0, -300.0, 1080.0, 90.0)
	_banner_label.modulate.a = 0.0
	_play_root.add_child(_banner_label)
	_banner_sub = _reg(_label("", _f_bebas, 34, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER), 34)
	_outline(_banner_sub, 8)
	_place(_banner_sub, 4, -540.0, -212.0, 1080.0, 40.0)
	_banner_sub.modulate.a = 0.0
	_play_root.add_child(_banner_sub)


# ------------------------------------------------------------------ build: overlays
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
	_place(title, 4, -900.0, -350.0, 1800.0, 190.0)
	_title_root.add_child(title)
	var accent_line := _rect(COL_ACCENT)
	_place(accent_line, 4, -420.0, -158.0, 840.0, 5.0)
	_title_root.add_child(accent_line)
	var sub := _label(
		"S H O C K W A V E   C O M B A T   P R O T O C O L   / /   T H R E E   W O R L D S",
		_f_mono,
		24,
		COL_ACCENT,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_place(sub, 4, -640.0, -142.0, 1280.0, 36.0)
	_title_root.add_child(sub)
	_deploy_label = _label("CLICK TO DEPLOY", _f_bebas, 46, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_deploy_label, 8)
	_place(_deploy_label, 4, -400.0, 52.0, 800.0, 52.0)
	_title_root.add_child(_deploy_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_place(row, 4, -720.0, 112.0, 1440.0, 60.0)
	_title_root.add_child(row)
	var b_deploy := _button("DEPLOY", 38, 280.0)
	b_deploy.pressed.connect(func() -> void: menu_action.emit("deploy"))
	row.add_child(b_deploy)
	_btn_deploy = b_deploy
	var b_new := _button("NEW CAMPAIGN", 34, 240.0)
	b_new.pressed.connect(func() -> void: menu_action.emit("new_run"))
	b_new.visible = false
	row.add_child(b_new)
	_btn_new = b_new
	var b_endless := _button("ENDLESS", 34, 190.0)
	b_endless.pressed.connect(func() -> void: menu_action.emit("endless"))
	row.add_child(b_endless)
	var b_training := _button("TRAINING", 34, 200.0)
	b_training.pressed.connect(func() -> void: menu_action.emit("training"))
	row.add_child(b_training)
	var b_guide := _button("HOW TO PLAY", 34, 250.0)
	b_guide.pressed.connect(func() -> void: open_settings("guide"))
	row.add_child(b_guide)
	var b_settings := _button("SETTINGS", 34, 200.0)
	b_settings.pressed.connect(func() -> void: open_settings("graphics"))
	row.add_child(b_settings)
	var b_quit := _button("QUIT", 34, 140.0)
	b_quit.pressed.connect(func() -> void: menu_action.emit("quit"))
	row.add_child(b_quit)
	_dbg_buttons["new_run"] = b_new
	_dbg_buttons["deploy"] = b_deploy
	_dbg_buttons["endless"] = b_endless
	_dbg_buttons["training"] = b_training
	_dbg_buttons["how_to_play"] = b_guide
	_dbg_buttons["settings"] = b_settings
	_dbg_buttons["quit"] = b_quit
	var controls_text := (
		"SIX CHAPTERS  ·  THREE WORLDS  ·  ONE ROGUE AI\n"
		+ "Hold LMB fire  ·  RMB alt-fire  ·  SPACE jump (hold = bhop)  ·  SHIFT dash  ·  CTRL slide / slam  ·  F parry\n"
		+ "Full controls, weapons and tactics are in HOW TO PLAY."
	)
	var ctrl_bg := _rect(Color(0.01, 0.015, 0.03, 0.55))
	_place(ctrl_bg, 4, -640.0, 196.0, 1280.0, 108.0)
	_title_root.add_child(ctrl_bg)
	var ctrl := _label(
		controls_text, _f_mono, 20, Color(0.88, 0.92, 0.97), HORIZONTAL_ALIGNMENT_CENTER
	)
	_outline(ctrl, 5)
	_place(ctrl, 4, -640.0, 202.0, 1280.0, 96.0)
	_title_root.add_child(ctrl)
	_title_hint = _label(
		"v3.0 · Godot 4.8 Forward+ / Vulkan · seeded procedural worlds ×3 planets · kinetic HUD · original assets",
		_f_mono,
		16,
		COL_DIM,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_place(_title_hint, 4, -700.0, 446.0, 1400.0, 22.0)
	_title_root.add_child(_title_hint)

	# --- PAUSE ---
	_pause_root = Control.new()
	_pause_root.name = "Pause"
	_pause_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full(_pause_root)
	_pause_root.visible = false
	add_child(_pause_root)
	_pause_root.process_mode = Node.PROCESS_MODE_ALWAYS
	var pshade := _rect(Color(0.01, 0.015, 0.03, 0.72))
	_full(pshade)
	_pause_root.add_child(pshade)
	var ptitle := _label("PAUSED", _f_bebas, 140, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(ptitle, 14)
	_place(ptitle, 4, -500.0, -230.0, 1000.0, 140.0)
	_pause_root.add_child(ptitle)
	var prow := HBoxContainer.new()
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	prow.add_theme_constant_override("separation", 18)
	_place(prow, 4, -720.0, -60.0, 1440.0, 62.0)
	_pause_root.add_child(prow)
	var p_resume := _button("RESUME", 36, 230.0)
	p_resume.pressed.connect(func() -> void: menu_action.emit("resume"))
	prow.add_child(p_resume)
	var p_settings := _button("SETTINGS", 36, 230.0)
	p_settings.pressed.connect(func() -> void: open_settings("graphics"))
	prow.add_child(p_settings)
	var p_restart := _button("RESTART", 36, 230.0)
	p_restart.pressed.connect(func() -> void: menu_action.emit("restart"))
	prow.add_child(p_restart)
	var p_training := _button("TRAINING", 36, 230.0)
	p_training.pressed.connect(func() -> void: menu_action.emit("training"))
	prow.add_child(p_training)
	_dbg_buttons["pause_training"] = p_training
	var p_title := _button("QUIT TO TITLE", 36, 260.0)
	p_title.pressed.connect(func() -> void: menu_action.emit("title"))
	prow.add_child(p_title)
	var ptxt := _label(
		"ESC  resume        R  restart run        Q  quit to title",
		_f_mono,
		22,
		COL_DIM,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_place(ptxt, 4, -600.0, 20.0, 1200.0, 34.0)
	_pause_root.add_child(ptxt)
	_pause_seed_label = _label("RUN SEED —", _f_mono, 20, COL_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_pause_seed_label, 4)
	_place(_pause_seed_label, 4, -600.0, 66.0, 1200.0, 30.0)
	_pause_root.add_child(_pause_seed_label)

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
	_place(_results_title, 4, -800.0, -358.0, 1600.0, 150.0)
	_results_root.add_child(_results_title)
	_results_sub = _label("", _f_mono, 24, COL_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_place(_results_sub, 4, -700.0, -200.0, 1400.0, 34.0)
	_results_root.add_child(_results_sub)
	var stats_bg := _rect(Color(0.01, 0.015, 0.035, 0.78))
	_place(stats_bg, 4, -640.0, -152.0, 1280.0, 420.0)
	_results_root.add_child(stats_bg)
	_results_stats = _label("", _f_mono, 24, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_results_stats.add_theme_constant_override("line_spacing", 6)
	_results_stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_results_stats, 4, -600.0, -140.0, 1200.0, 396.0)
	_results_root.add_child(_results_stats)
	_results_hint = _label(
		"R  —  REDEPLOY          Q  —  TITLE", _f_bebas, 52, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER
	)
	_outline(_results_hint, 8)
	_place(_results_hint, 4, -600.0, 288.0, 1200.0, 56.0)
	_results_root.add_child(_results_hint)


# ------------------------------------------------------------------ build: settings menu
func _build_transit() -> void:
	_transit_root = Control.new()
	_transit_root.name = "Transit"
	_transit_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full(_transit_root)
	_transit_root.visible = false
	add_child(_transit_root)
	var top := _rect(Color(0.0, 0.0, 0.0, 0.82))
	top.anchor_right = 1.0
	top.offset_bottom = 64.0
	_transit_root.add_child(top)
	var bot := _rect(Color(0.0, 0.0, 0.0, 0.82))
	bot.anchor_top = 1.0
	bot.anchor_right = 1.0
	bot.anchor_bottom = 1.0
	bot.offset_top = -64.0
	_transit_root.add_child(bot)
	var panel := _rect(Color(0.01, 0.015, 0.03, 0.74))
	_place(panel, 2, 64.0, 104.0, 1180.0, 300.0)
	_transit_root.add_child(panel)
	_transit_kind = _label(
		"INTERPLANETARY TRANSIT", _f_mono, 26, COL_ACCENT, HORIZONTAL_ALIGNMENT_LEFT
	)
	_outline(_transit_kind, 6)
	_place(_transit_kind, 2, 96.0, 352.0, 1400.0, 32.0)
	_transit_root.add_child(_transit_kind)
	_transit_title = _label(
		"ARC-9  →  KEPLER-442b", _f_bebas, 104, COL_TEXT, HORIZONTAL_ALIGNMENT_LEFT
	)
	_outline(_transit_title, 12)
	_place(_transit_title, 2, 90.0, 244.0, 1720.0, 108.0)
	_transit_root.add_child(_transit_title)
	var line := _rect(COL_ACCENT)
	_place(line, 2, 96.0, 232.0, 360.0, 4.0)
	_transit_root.add_child(line)
	_transit_sub = _label(
		"CHAPTER 01 // DOCKLANDS", _f_mono, 26, COL_CYAN, HORIZONTAL_ALIGNMENT_LEFT
	)
	_outline(_transit_sub, 6)
	_place(_transit_sub, 2, 96.0, 190.0, 1500.0, 36.0)
	_transit_root.add_child(_transit_sub)
	_transit_place = _label("", _f_mono, 21, Color(0.82, 0.86, 0.92), HORIZONTAL_ALIGNMENT_LEFT)
	_outline(_transit_place, 4)
	_place(_transit_place, 2, 96.0, 160.0, 1500.0, 28.0)
	_transit_root.add_child(_transit_place)
	var bar_bg := _rect(Color(0.1, 0.12, 0.16, 0.85))
	_place(bar_bg, 2, 96.0, 134.0, 720.0, 6.0)
	_transit_root.add_child(bar_bg)
	_transit_fill = _rect(COL_ACCENT)
	_place(_transit_fill, 2, 96.0, 134.0, 0.0, 6.0)
	_transit_root.add_child(_transit_fill)
	_transit_prompt = _label(
		"TRANSIT IN PROGRESS...", _f_mono, 22, COL_TEXT, HORIZONTAL_ALIGNMENT_RIGHT
	)
	_outline(_transit_prompt, 6)
	_place(_transit_prompt, 3, 96.0, 88.0, 700.0, 32.0)
	_transit_root.add_child(_transit_prompt)


func show_transit(info: Dictionary) -> void:
	_title_root.visible = false
	_play_root.visible = false
	_pause_root.visible = false
	_results_root.visible = false
	_settings_root.visible = false
	_transit_root.visible = true
	var to_p: Dictionary = info.get("to", {})
	var from_p: Dictionary = info.get("from", {})
	_transit_kind.text = str(info.get("kind", "INTERPLANETARY TRANSIT"))
	_transit_title.text = (
		"%s  →  %s" % [str(from_p.get("name", "ORBIT")), str(to_p.get("name", "TARGET"))]
	)
	_transit_sub.text = (
		"CHAPTER %02d // %s" % [int(info.get("chapter", 1)), str(info.get("title", ""))]
	)
	_transit_place.text = "%s  —  %s" % [str(to_p.get("tag", "")), str(info.get("place", ""))]
	if to_p.has("transit_color"):
		_transit_kind.add_theme_color_override("font_color", to_p.transit_color)
	else:
		_transit_kind.add_theme_color_override("font_color", COL_ACCENT)
	set_transit_progress(0.0, false)


func set_transit_progress(p: float, can_skip: bool) -> void:
	_transit_can_skip = can_skip
	_transit_fill.offset_right = _transit_fill.offset_left + 720.0 * clampf(p, 0.0, 1.0)
	if can_skip:
		_transit_prompt.text = "SPACE / LMB  —  DEPLOY NOW"
	else:
		_transit_prompt.text = "TRANSIT IN PROGRESS..."


func hide_transit() -> void:
	_transit_root.visible = false


func debug_transit_visible() -> bool:
	return _transit_root.visible


func debug_play_visible() -> bool:
	return _play_root.visible


func debug_results_visible() -> bool:
	return _results_root.visible


func debug_title_visible() -> bool:
	return _title_root.visible


func debug_pause_visible() -> bool:
	return _pause_root.visible


func debug_boss_visible() -> bool:
	return _boss_root != null and _boss_root.visible


func debug_transit_title() -> String:
	return _transit_title.text


func debug_results_text() -> String:
	return _results_title.text + " | " + _results_sub.text + " | " + _results_stats.text


func _build_settings() -> void:
	_settings_root = Control.new()
	_settings_root.name = "Settings"
	_settings_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_full(_settings_root)
	_settings_root.visible = false
	_settings_root.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_settings_root)
	var shade := _rect(Color(0.01, 0.015, 0.03, 0.9))
	_full(shade)
	_settings_root.add_child(shade)
	var title := _label("SETTINGS", _f_bebas, 84, COL_TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	_outline(title, 10)
	_place(title, 0, 120.0, 46.0, 500.0, 84.0)
	_settings_root.add_child(title)
	var tab_names := {
		"graphics": "GRAPHICS", "controls": "CONTROLS", "audio": "AUDIO", "guide": "HOW TO PLAY"
	}
	var x := 120.0
	for key: String in ["graphics", "controls", "audio", "guide"]:
		var tb := _button(tab_names[key], 28, 250.0)
		_place(tb, 0, x, 140.0, 250.0, 50.0)
		tb.pressed.connect(open_settings.bind(key))
		_settings_root.add_child(tb)
		_settings_tabs.append(tb)
		_tab_buttons_by_name[key] = tb
		x += 266.0
	var close_b := _button("CLOSE  (ESC)", 28, 240.0)
	_place(close_b, 0, 1600.0, 140.0, 240.0, 50.0)
	close_b.pressed.connect(close_settings)
	_settings_root.add_child(close_b)
	_style_button(close_b, _f_mono, 20)
	_settings_content = VBoxContainer.new()
	_settings_content.add_theme_constant_override("separation", 2)
	_place(_settings_content, 0, 120.0, 196.0, 1720.0, 810.0)
	_settings_root.add_child(_settings_content)
	_gpu_info_label = _label("", _f_mono, 14, COL_DIM)
	_place(_gpu_info_label, 0, 120.0, 1016.0, 1720.0, 22.0)
	_settings_root.add_child(_gpu_info_label)


## Test helper: real LMB press+release on a title button through Input.parse_input_event
## (goes through Godot's Input action system AND the GUI, like a physical click).
func debug_cursor_click(which: String) -> void:
	if not _dbg_buttons.has(which):
		return
	var b: Button = _dbg_buttons[which]
	var c := b.get_global_rect().get_center()
	# Canvas coordinates -> window pixels (stretch mode canvas_items scales the 1920-wide canvas).
	var canon := get_viewport().get_visible_rect().size
	var win := Vector2(get_window().size)
	var scale := Vector2(win.x / maxf(canon.x, 1.0), win.y / maxf(canon.y, 1.0))
	var wp := (c * scale).round()
	Input.warp_mouse(wp)
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = wp
		ev.global_position = wp
		Input.parse_input_event(ev)
		await get_tree().process_frame


func is_settings_open() -> bool:
	return _settings_root != null and _settings_root.visible


func open_settings(tab: String = "graphics") -> void:
	if _settings_root == null:
		return
	if not _settings_root.visible:
		# remember which screen opened the settings so close restores it exactly
		_settings_prev = {
			"title": _title_root.visible,
			"pause": _pause_root.visible,
			"play": _play_root.visible,
			"results": _results_root.visible,
			"transit": _transit_root.visible,
		}
	_capture_action = ""
	_settings_tab = tab if tab in ["graphics", "controls", "audio", "guide"] else "graphics"
	_settings_root.visible = true
	# never let HUD / results / transit / title bleed through the settings overlay
	_title_root.visible = false
	_pause_root.visible = false
	_play_root.visible = false
	_results_root.visible = false
	_transit_root.visible = false
	_rebuild_settings()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Audio.play_sfx("res://assets/audio/sfx/ui_click.wav", -6.0, 1.0, "UI")


func close_settings() -> void:
	if _settings_root == null:
		return
	_capture_action = ""
	_settings_root.visible = false
	Game.save_settings()
	# restore the screen that opened the settings
	_title_root.visible = bool(_settings_prev.get("title", _was_paused() == false))
	_pause_root.visible = bool(_settings_prev.get("pause", _was_paused()))
	_play_root.visible = bool(_settings_prev.get("play", false))
	_results_root.visible = bool(_settings_prev.get("results", false))
	_transit_root.visible = bool(_settings_prev.get("transit", false))
	_settings_prev = {}
	if _title_root.visible:
		_refresh_title_buttons()


func _noop_signal(_a: String) -> void:
	pass


func _was_paused() -> bool:
	return get_tree().paused


func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


func _rebuild_settings() -> void:
	_clear(_settings_content)
	_gpu_info_label.visible = _settings_tab == "graphics"
	_gpu_info_label.text = (
		"GPU: %s  ·  renderer: Forward+ / Vulkan  ·  GPU compute particles: %d embers (swarm compute shader) + GPU height-field debris"
		% [Game.gpu_label(), _swarm_count()]
	)
	for key: String in _tab_buttons_by_name:
		var tb: Button = _tab_buttons_by_name[key]
		tb.add_theme_color_override("font_color", COL_ACCENT if key == _settings_tab else COL_TEXT)
	match _settings_tab:
		"graphics":
			_build_graphics_tab()
		"controls":
			_build_controls_tab()
		"audio":
			_build_audio_tab()
		"guide":
			_build_guide_tab()


func _swarm_count() -> int:
	var sw := get_tree().get_first_node_in_group("gpu_swarm")
	if sw != null and sw is GpuSwarm:
		return (sw as GpuSwarm).particle_count()
	return 0


func _row() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 24)
	r.custom_minimum_size = Vector2(1720.0, 38.0)
	return r


func _row_label(text: String) -> Label:
	var l := _label(text, _f_mono, 20, COL_TEXT)
	l.custom_minimum_size = Vector2(620.0, 36.0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _add_option(text: String, options: Array, selected: int, cb: Callable) -> void:
	var r := _row()
	r.add_child(_row_label(text))
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(520.0, 36.0)
	ob.focus_mode = Control.FOCUS_NONE
	_style_button(ob, _f_mono, 20)
	for o: Variant in options:
		ob.add_item(str(o))
	ob.select(clampi(selected, 0, maxi(options.size() - 1, 0)))
	ob.item_selected.connect(cb)
	r.add_child(ob)
	_settings_content.add_child(r)


func _add_check(text: String, value: bool, cb: Callable) -> void:
	var r := _row()
	r.add_child(_row_label(text))
	var cb_btn := CheckButton.new()
	cb_btn.button_pressed = value
	cb_btn.focus_mode = Control.FOCUS_NONE
	cb_btn.custom_minimum_size = Vector2(120.0, 36.0)
	cb_btn.toggled.connect(cb)
	r.add_child(cb_btn)
	_settings_content.add_child(r)


func _add_slider(
	text: String,
	min_v: float,
	max_v: float,
	step: float,
	value: float,
	cb: Callable,
	fmt: String = "%.2f"
) -> void:
	var r := _row()
	r.add_child(_row_label(text))
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step
	sl.value = value
	sl.custom_minimum_size = Vector2(560.0, 28.0)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.focus_mode = Control.FOCUS_NONE
	var val_l := _label(fmt % value, _f_mono, 20, COL_ACCENT)
	val_l.custom_minimum_size = Vector2(110.0, 36.0)
	val_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sl.value_changed.connect(
		func(v: float) -> void:
			val_l.text = fmt % v
			cb.call(v)
	)
	r.add_child(sl)
	r.add_child(val_l)
	_settings_content.add_child(r)


func _build_graphics_tab() -> void:
	var motion_names: Array = ["FULL", "SUBTLE", "OFF"]
	var cur_motion := str(Game.settings.get("hud_motion", "full"))
	_add_option(
		"HUD KINETIC MOTION",
		motion_names,
		Game.HUD_MOTION_NAMES.find(cur_motion),
		func(idx: int) -> void:
			Game.set_setting("hud_motion", Game.HUD_MOTION_NAMES[clampi(idx, 0, 2)])
	)
	_add_slider(
		"HUD SCALE",
		0.8,
		1.3,
		0.05,
		float(Game.settings.get("hud_scale", 1.0)),
		func(v: float) -> void:
			Game.set_setting("hud_scale", v, false)
			_apply_hud_scale(v),
		"%.2fx"
	)
	_add_slider(
		"FIELD OF VIEW (vertical, FOV)",
		80.0,
		120.0,
		1.0,
		float(Game.settings.get("fov", 92.0)),
		func(v: float) -> void:
			Game.set_setting("fov", v, false)
			Game.apply_graphics(),
		"%.0f°"
	)
	_add_check(
		"SCREEN SHAKE",
		bool(Game.settings.get("screen_shake", true)),
		func(on: bool) -> void: Game.set_setting("screen_shake", on)
	)
	_add_check(
		"FOV KICK (speed / dash)",
		bool(Game.settings.get("fov_kick", true)),
		func(on: bool) -> void: Game.set_setting("fov_kick", on)
	)
	_add_check(
		"SLOW-MOTION & HITSTOP",
		bool(Game.settings.get("slowmo", true)),
		func(on: bool) -> void:
			Game.set_setting("slowmo", on)
			if not on:
				Engine.time_scale = 1.0
	)
	var preset_names: Array = []
	for p: String in Game.PRESET_NAMES:
		preset_names.append(p.to_upper())
	_add_option(
		"QUALITY PRESET",
		preset_names,
		Game.PRESET_NAMES.find(str(Game.settings.quality_preset)),
		func(idx: int) -> void:
			Game.apply_preset(Game.PRESET_NAMES[idx])
			_rebuild_settings()
	)
	_add_option(
		"UPSCALER (render scale mode)",
		Game.UPSCALER_NAMES,
		int(Game.settings.upscaler),
		func(idx: int) -> void:
			Game.set_setting("upscaler", idx)
			_rebuild_settings()
	)
	_add_slider(
		"RENDER SCALE (FSR input resolution)",
		0.5,
		1.0,
		0.05,
		float(Game.settings.render_scale),
		func(v: float) -> void:
			Game.set_setting("render_scale", v, false)
			Game.apply_graphics()
	)
	_add_option(
		"MSAA",
		["OFF", "2x", "4x", "8x"],
		int(Game.settings.msaa),
		func(idx: int) -> void:
			Game.set_setting("msaa", idx)
			_rebuild_settings()
	)
	_add_check(
		"FXAA", bool(Game.settings.fxaa), func(on: bool) -> void: Game.set_setting("fxaa", on)
	)
	_add_check(
		"SSAO", bool(Game.settings.ssao), func(on: bool) -> void: Game.set_setting("ssao", on)
	)
	_add_check(
		"GLOW / BLOOM",
		bool(Game.settings.glow),
		func(on: bool) -> void: Game.set_setting("glow", on)
	)
	_add_check(
		"VOLUMETRIC FOG",
		bool(Game.settings.volumetric_fog),
		func(on: bool) -> void: Game.set_setting("volumetric_fog", on)
	)
	_add_check(
		"SHADOWS",
		bool(Game.settings.shadows),
		func(on: bool) -> void: Game.set_setting("shadows", on)
	)
	_add_slider(
		"PARTICLE DENSITY",
		0.25,
		2.0,
		0.05,
		float(Game.settings.particle_density),
		func(v: float) -> void: Game.set_setting("particle_density", v, false)
	)
	_add_check(
		"VSYNC", bool(Game.settings.vsync), func(on: bool) -> void: Game.set_setting("vsync", on)
	)
	var fps_names: Array = []
	for f: int in Game.FPS_LIMITS:
		fps_names.append("UNLIMITED" if f == 0 else str(f))
	_add_option(
		"FPS LIMIT",
		fps_names,
		Game.FPS_LIMITS.find(int(Game.settings.fps_limit)),
		func(idx: int) -> void:
			Game.set_setting("fps_limit", Game.FPS_LIMITS[idx])
			_rebuild_settings()
	)
	_add_check(
		"FULLSCREEN",
		bool(Game.settings.fullscreen),
		func(on: bool) -> void: Game.set_setting("fullscreen", on)
	)


func _build_audio_tab() -> void:
	var rows := [
		["MASTER VOLUME", "master_volume"],
		["MUSIC VOLUME", "music_volume"],
		["SFX VOLUME", "sfx_volume"],
		["UI VOLUME", "ui_volume"],
		["VOICE / ANNOUNCER VOLUME", "voice_volume"],
	]
	for r: Array in rows:
		var key: String = r[1]
		_add_slider(
			r[0],
			0.0,
			1.0,
			0.05,
			float(Game.settings[key]),
			func(v: float) -> void: Game.set_setting(key, v, false)
		)


func _build_controls_tab() -> void:
	var diff_names: Array = []
	for d: String in Game.DIFFICULTY_NAMES:
		diff_names.append(d.to_upper())
	_add_option(
		"DIFFICULTY",
		diff_names,
		Game.DIFFICULTY_NAMES.find(Game.difficulty()),
		func(idx: int) -> void:
			Game.set_setting("difficulty", Game.DIFFICULTY_NAMES[clampi(idx, 0, 2)])
			_rebuild_settings()
	)
	_add_slider(
		"MOUSE SENSITIVITY",
		0.2,
		3.0,
		0.05,
		float(Game.settings.get("mouse_sens", 1.0)),
		func(v: float) -> void: Game.set_setting("mouse_sens", v, false),
		"%.2fx"
	)
	_add_check(
		"INVERT Y AXIS",
		bool(Game.settings.get("invert_y", false)),
		func(on: bool) -> void: Game.set_setting("invert_y", on)
	)
	_add_check(
		"MELEE STRIKE ON PARRY (REAVER BLADE)",
		bool(Game.settings.get("parry_melee", true)),
		func(on: bool) -> void: Game.set_setting("parry_melee", on)
	)
	var hint := _label(
		(
			"Click a binding, then press a key or mouse button (ESC cancels). Bindings are saved to user://settings.cfg.\n"
			+ "GAMEPAD (Xbox layout): RT fire · LT alt-fire · A jump/bhop · B slide/slam · X reload · Y parry · "
			+ "RB dash · LB / D-pad weapons · START pause · right stick aims."
		),
		_f_mono,
		18,
		COL_DIM
	)
	_settings_content.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1720.0, 590.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_content.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)
	for action: String in Game.BIND_ORDER:
		var label_text := str(Game.ACTION_LABELS.get(action, action.to_upper()))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.custom_minimum_size = Vector2(840.0, 40.0)
		var l := _label(label_text, _f_mono, 19, COL_TEXT)
		l.custom_minimum_size = Vector2(330.0, 38.0)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
		var list: Array = Game.get_action_bindings(action)
		for slot in list.size():
			var b := _button(Game.binding_label(list[slot]), 21, 170.0)
			b.custom_minimum_size = Vector2(170.0, 36.0)
			_style_button(b, _f_mono, 19)
			b.pressed.connect(_start_capture.bind(action, slot, b))
			row.add_child(b)
		grid.add_child(row)
	# reset button row
	var reset_b := _button("RESET BINDINGS TO DEFAULTS", 30, 460.0)
	reset_b.pressed.connect(
		func() -> void:
			Game.reset_bindings()
			_rebuild_settings()
	)
	_style_button(reset_b, _f_mono, 20)
	_settings_content.add_child(reset_b)


func _build_guide_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1720.0, 800.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_content.add_child(scroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(1700.0, 0.0)
	box.add_theme_constant_override("separation", 5)
	scroll.add_child(box)
	var sections := [
		[
			"CONTROLS",
			(
				"WASD move · MOUSE aim · LMB fire · RMB alt-fire · SPACE jump (HOLD = bunny-hop) · SHIFT dash (brief invulnerability)\n"
				+ "CTRL slide on the ground / GROUND SLAM in the air · F parry (timed: reflects bolts, staggers rushers, defuses sappers) · R reload\n"
				+ "1-4 weapons · Q / wheel cycle · E interact · ESC pause · gamepad supported (RT fire, LT alt-fire, A jump, B slide/slam, X reload, Y parry, RB dash)."
			)
		],
		[
			"WEAPONS",
			(
				"[1] VULCAN — plasma rifle, hold LMB to auto-fire. RMB OVERCHARGE BURST spends 8 rounds "
				+ "for a piercing volley. Best all-round DPS.\n"
				+ "[2] HAVOC — rapid rocket launcher. RMB remote-detonates rockets in flight for AIRBURST splash. "
				+ "Rockets also damage you up close.\n"
				+ "[3] REAVER — plasma cleaver 3-hit combo. Reflects bolts on a well-timed swing; "
				+ "F parry can follow with a blade strike.\n"
				+ "[4] THUMPER — LMB shock blast with heavy STAGGER (breaks Bulwark shields). "
				+ "RMB self-launch with zero self-damage: jump, launch, then SLAM or ride a shockwave."
			)
		],
		[
			"ENEMIES",
			(
				"TROOPER — ranged plasma bolts. Parry them back for a one-shot kill.\n"
				+ "STINGER — fast melee rusher. Dash through, parry to stagger, or slam.\n"
				+ "SAPPER — plants an exploding beacon. Shoot it, parry the blast wave, or ride the wave with SPACE.\n"
				+ "BULWARK — heavy shield + cannon. Flank its shield, stagger it with THUMPER, or break it with rockets.\n"
				+ "WARDEN — hovering sentinel. Parry its bolts or track it with VULCAN. Elite units (gold trim) hit harder and move faster.\n"
				+ "OVERPRESSURE CORE — final boss in three phases: break its shield with burst damage, dodge the laser sweeps, survive the meltdown adds."
			)
		],
		[
			"DISTRICTS & OBJECTIVES",
			(
				"Each chapter drops you in one of four district layouts: container stacks, a walled street corridor, an open arena, or a vertical catwalk chain.\n"
				+ "Shoot the three glowing ORANGE RELAY PYLONS scattered around the district: each one EMP-staggers nearby bots, heals you 25 and adds score.\n"
				+ "Every world has a modifier: Foundry flame vents erupt on a timer, the Data Spire sweeps laser rows, and Cryo Vault ice is slippery.\n"
				+ "Score & rank: chain kills, parries, wave rides, airbursts and slams. Your best score / rank / time per chapter is saved."
			)
		],
	]
	for sec: Array in sections:
		var head := _label(str(sec[0]), _f_bebas, 33, COL_ACCENT)
		box.add_child(head)
		var body := _label(str(sec[1]), _f_mono, 18, COL_TEXT)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(1660.0, 0.0)
		body.add_theme_constant_override("line_spacing", 3)
		box.add_child(body)


func _start_capture(action: String, slot: int, button: Button) -> void:
	_capture_action = action
	_capture_slot = slot
	_capture_button = button
	button.text = "PRESS KEY..."


func _input(event: InputEvent) -> void:
	if _capture_action == "":
		return
	if (
		event is InputEventKey
		and (event as InputEventKey).pressed
		and not (event as InputEventKey).echo
	):
		var k := event as InputEventKey
		get_viewport().set_input_as_handled()
		if k.physical_keycode == KEY_ESCAPE or k.keycode == KEY_ESCAPE:
			_capture_action = ""
			_rebuild_settings()
			return
		var ev := InputEventKey.new()
		ev.physical_keycode = k.physical_keycode if k.physical_keycode != 0 else k.keycode
		_finish_capture(ev)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		get_viewport().set_input_as_handled()
		var ev2 := InputEventMouseButton.new()
		ev2.button_index = mb.button_index
		_finish_capture(ev2)


func _finish_capture(ev: InputEvent) -> void:
	Game.rebind_action(_capture_action, _capture_slot, ev)
	Audio.play_sfx("res://assets/audio/sfx/ui_click.wav", -8.0, 1.0, "UI")
	_capture_action = ""
	_capture_button = null
	_rebuild_settings()


# ------------------------------------------------------------------ public API
func _refresh_title_buttons() -> void:
	if _btn_deploy == null:
		return
	var saved := int(Game.load_game(0).get("chapter", 1))
	if saved > 1:
		_btn_deploy.text = "CONTINUE · CH.%02d" % saved
		_btn_new.visible = true
	elif Game.has_ng_plus():
		_btn_deploy.text = "NEW GAME+"
		_btn_new.visible = true
	else:
		_btn_deploy.text = "DEPLOY"
		_btn_new.visible = false
	if _title_hint != null:
		var eb := Game.get_best(0, "endless")
		var extra := ""
		if not eb.is_empty():
			extra = (
				"  ·  ENDLESS BEST: WAVE %d / SCORE %d"
				% [int(eb.get("waves", 0)), int(eb.get("score", 0))]
			)
		var seed_extra := ("  ·  RUN SEED %d" % _seed_shown) if _seed_shown > 0 else ""
		_title_hint.text = (
			"v3.0 · Godot 4.8 Forward+ / Vulkan · seeded procedural worlds ×3 planets · kinetic HUD · GPU particles · original assets"
			+ seed_extra
			+ extra
		)


## Sets the run seed shown on the title hint, pause menu and results screens.
func set_seed(seed_value: int) -> void:
	_seed_shown = seed_value
	_refresh_title_buttons()
	if _pause_seed_label != null:
		_pause_seed_label.text = (
			("RUN SEED  %d" % _seed_shown) if _seed_shown > 0 else "RUN SEED  —"
		)


func debug_title_hint_text() -> String:
	return _title_hint.text if _title_hint != null else ""


func debug_pause_seed_text() -> String:
	return _pause_seed_label.text if _pause_seed_label != null else ""


func debug_nature_text() -> String:
	return _nature_label.text if _nature_label != null and _nature_label.visible else ""


func debug_title_deploy_text() -> String:
	return _btn_deploy.text if _btn_deploy != null else ""


func show_title() -> void:
	_refresh_title_buttons()
	_title_root.visible = true
	_play_root.visible = false
	_pause_root.visible = false
	_results_root.visible = false
	_settings_root.visible = false
	_transit_root.visible = false


func hide_title() -> void:
	_title_root.visible = false


func show_play() -> void:
	_title_root.visible = false
	_pause_root.visible = false
	_results_root.visible = false
	_settings_root.visible = false
	_transit_root.visible = false
	_play_root.visible = true
	hide_boss()
	if _tip_label != null:
		_tip_label.modulate.a = 0.0
		_tip_t = 0.0
	if _tip_bg != null:
		_tip_bg.modulate.a = 0.0
	if _subtitle_bg != null:
		_subtitle_bg.modulate.a = 0.0


func show_pause(on: bool) -> void:
	_pause_root.visible = on
	if on and _pause_seed_label != null:
		_pause_seed_label.text = (
			("RUN SEED  %d" % _seed_shown) if _seed_shown > 0 else "RUN SEED  —"
		)
	if not on:
		_settings_root.visible = false


func show_results(
	victory: bool,
	stats: Dictionary,
	heading: String = "",
	subheading: String = "",
	body: String = "",
	hint: String = ""
) -> void:
	_play_root.visible = false
	_settings_root.visible = false
	_transit_root.visible = false
	_results_root.visible = true
	if heading == "":
		heading = "ARENA CLEARED" if victory else "SIGNAL LOST"
	_results_title.text = heading
	_results_title.add_theme_color_override("font_color", COL_ACCENT if victory else COL_RED)
	_results_sub.text = subheading
	var stats_txt := (
		"KILLS   %d          SCORE   %d          PEAK RANK   %s\n"
		% [
			int(stats.get("kills", 0)),
			int(stats.get("score", 0)),
			str(stats.get("peak_rank", "D")),
		]
	)
	stats_txt += (
		"PARRIES   %d          WAVE JUMPS   %d          AIRBURSTS   %d          SLAMS   %d\n"
		% [
			int(stats.get("parries", 0)),
			int(stats.get("wave_jumps", 0)),
			int(stats.get("airbursts", 0)),
			int(stats.get("slams", 0)),
		]
	)
	stats_txt += (
		"WAVES CLEARED   %d          TIME   %s"
		% [int(stats.get("waves_cleared", 0)), str(stats.get("time", "0:00"))]
	)
	if int(stats.get("relays", 0)) > 0:
		stats_txt += "          RELAYS   %d" % int(stats.get("relays", 0))
	if int(stats.get("seed", 0)) > 0:
		stats_txt += "          SEED   %d" % int(stats.get("seed", 0))
	if str(stats.get("best", "")) != "":
		stats_txt += "\n" + str(stats.get("best", ""))
	if body != "":
		stats_txt += "\n\n" + body
	_results_stats.text = stats_txt
	_results_hint.text = hint if hint != "" else ("R  —  REDEPLOY          Q  —  TITLE")
	_results_lock_t = 0.6


func tip(text: String, duration: float = 4.5) -> void:
	if _tip_label == null:
		return
	_tip_label.text = text
	_tip_t = duration
	_tip_label.modulate.a = 1.0
	if _tip_bg != null:
		_tip_bg.modulate.a = 1.0


## Unified kinetic HUD event bus: style events, kills, objectives and quips all flow here.
func push_feed(
	text: String, sub: String = "", color: Color = COL_ACCENT, points: int = 0, key: String = ""
) -> void:
	if _feed == null:
		return
	_feed.push(text, sub, color, points, key, _hud_motion())


func push_ticker(text: String, color: Color = COL_ACCENT) -> void:
	if _feed == null:
		return
	_feed.push(text, "OBJECTIVE", color, 0, "ticker:" + text, _hud_motion())


func update_relays(done: int, total: int) -> void:
	if _relay_label == null:
		return
	if total <= 0 or _relay_row == null:
		if _relay_row != null:
			_relay_row.visible = false
		return
	_relay_row.visible = true
	_relay_label.text = "RELAYS %d / %d" % [done, total]
	_relay_label.add_theme_color_override("font_color", COL_CYAN if done >= total else COL_ACCENT)
	var n := mini(_relay_icons.size(), total)
	for i in _relay_icons.size():
		var ic: Dictionary = _relay_icons[i]
		var root := ic.root as Control
		root.visible = i < n
		if i >= n:
			continue
		if done > _relay_done_shown and i >= _relay_done_shown and i < done and not bool(ic.done):
			ic.done = true
			ic.anim = 0.0
			ic.base_x = float(i) * 24.0
		elif i >= done:
			ic.done = false
			ic.anim = -1.0
			root.position = Vector2(float(i) * 24.0, 2.0)
			root.modulate.a = 1.0
			(ic.stem as ColorRect).modulate.a = 1.0
			(ic.orb as ColorRect).modulate.a = 1.0
			(ic.dead as ColorRect).modulate.a = 0.0
		elif bool(ic.done) and float(ic.get("anim", -1.0)) < 0.0:
			root.position = Vector2(float(i) * 24.0, 2.0)
			root.modulate.a = 1.0
			(ic.stem as ColorRect).modulate.a = 0.0
			(ic.orb as ColorRect).modulate.a = 0.0
			(ic.dead as ColorRect).modulate.a = 1.0
	_relay_done_shown = done
	_relay_total_shown = total


func update_boss(
	title: String, frac: float, phase_text: String = "", shield_frac: float = 1.0
) -> void:
	if _boss_root == null:
		return
	frac = clampf(frac, 0.0, 1.0)
	shield_frac = clampf(shield_frac, 0.0, 1.0)
	if not _boss_root.visible:
		_boss_root.visible = true
		_boss_in = 0.0
		_boss_ghost_frac = frac
		_boss_frac = frac
		_boss_shield_frac = shield_frac
		_boss_ghost_t = 0.0
	_boss_name.text = title
	_boss_phase.text = phase_text
	if frac < _boss_frac - 0.0001:
		_boss_ghost_t = 0.4
	_boss_frac = frac
	if shield_frac <= 0.001 and _boss_shield_frac > 0.001:
		_boss_shield_burst = 0.42
	_boss_shield_frac = shield_frac


func hide_boss() -> void:
	if _boss_root != null:
		_boss_root.visible = false
	_boss_shield_burst = 0.0
	_boss_in = 1.0


func clear_subtitle() -> void:
	_subtitle_t = 0.0
	if _subtitle_label != null:
		_subtitle_label.modulate.a = 0.0
	if _subtitle_bg != null:
		_subtitle_bg.modulate.a = 0.0


func show_subtitle(speaker: String, text: String, duration: float = 3.0) -> void:
	if _subtitle_label == null:
		return
	if speaker == "":
		_subtitle_label.text = text
	else:
		_subtitle_label.text = "%s  //  %s" % [speaker, text]
	_subtitle_label.modulate.a = 1.0
	if _subtitle_bg != null:
		_subtitle_bg.modulate.a = 1.0
	_subtitle_t = duration


## Centre announcement on a dark plate; also pushes a ticker line into the feed.
func banner(text: String, sub: String = "", hold: float = 1.8, color: Color = COL_TEXT) -> void:
	_banner_label.text = text
	_banner_sub.text = sub
	_banner_label.add_theme_color_override("font_color", color)
	_banner_t = hold
	_banner_label.modulate.a = 1.0
	_banner_sub.modulate.a = 1.0
	if _banner_bg != null:
		_banner_bg.modulate.a = 0.58
	_banner_label.scale = Vector2(1.12, 1.12)
	_banner_label.pivot_offset = _banner_label.size * 0.5
	if _feed != null and text != "":
		_feed.push(text, sub, color, 0, "banner", _hud_motion())


## Navigation strip (M3): directional ticks to relays / zones / objectives near the top edge.
func update_nav(targets: Array, yaw: float, px: float, pz: float, boss: bool) -> void:
	if _nav_root == null:
		return
	var fy := -sin(yaw)
	var fz := -cos(yaw)
	var ry := cos(yaw)
	var rz := -sin(yaw)
	var items: Array = []
	for t: Dictionary in targets:
		if bool(t.get("done", false)):
			continue
		var dx := float(t.get("x", 0.0)) - px
		var dz := float(t.get("z", 0.0)) - pz
		var d2 := dx * dx + dz * dz
		if d2 < 9.0:
			continue
		var rel := atan2(dx * ry + dz * rz, dx * fy + dz * fz)
		if absf(rel) > 2.35:
			continue
		var nx := 500.0 + clampf(rel / (PI * 0.75), -1.0, 1.0) * 430.0
		items.append({"x": nx, "kind": str(t.get("kind", "zone")), "dist": sqrt(d2)})
	items.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool: return float(a.dist) < float(b.dist)
	)
	for i in _nav_ticks.size():
		var slot: Dictionary = _nav_ticks[i]
		if i < items.size():
			var it: Dictionary = items[i]
			var kind := str(it.kind)
			var col := COL_ACCENT
			var label := "ZONE"
			if kind == "relay":
				col = Color(1.0, 0.56, 0.16)
				label = "RELAY %dm" % int(round(float(it.dist)))
			elif kind == "core":
				col = Color(1.0, 0.86, 0.35)
				label = "CORE %dm" % int(round(float(it.dist)))
			else:
				col = COL_CYAN
				label = "ZONE %dm" % int(round(float(it.dist)))
			slot.has = true
			slot.target_x = float(it.x)
			if not bool(slot.get("shown", false)):
				slot.x = float(it.x)
				slot.shown = true
			(slot.tick as ColorRect).color = col
			(slot.label as Label).text = label
			(slot.label as Label).add_theme_color_override("font_color", col)
		else:
			slot.has = false
	_nav_boss = boss


func debug_feed_count() -> int:
	return _feed.active_count() if _feed != null else 0


func debug_feed_text(slot: int) -> String:
	if _feed == null or slot < 0 or slot >= _feed.slots.size():
		return ""
	return str(_feed.slots[slot].get("text", ""))


func debug_feed_find(key: String) -> String:
	if _feed == null:
		return ""
	var i := _feed.find_key(key)
	return str(_feed.slots[i].get("text", "")) if i >= 0 else ""


func debug_feed_key_text(key: String) -> String:
	return debug_feed_find(key)


func debug_feed_key_offset(key: String) -> float:
	if _feed == null:
		return 0.0
	var i := _feed.find_key(key)
	if i < 0:
		return 999.0
	return _feed.row_offset(i, _hud_motion()).x


func debug_feed_key_count(key: String) -> int:
	if _feed == null:
		return 0
	var i := _feed.find_key(key)
	return int(_feed.slots[i].count) if i >= 0 else 0


func debug_feed_offset(slot: int) -> float:
	if _feed == null or slot < 0 or slot >= _feed.slots.size():
		return 0.0
	return _feed.row_offset(slot, _hud_motion()).x


func debug_feed_y(slot: int) -> float:
	if _feed == null or slot < 0 or slot >= _feed.slots.size():
		return 0.0
	return float(_feed.slots[slot].get("y", 0.0))


func debug_feed_y_target(slot: int) -> float:
	if _feed == null or slot < 0 or slot >= _feed.slots.size():
		return 0.0
	return float(_feed.slots[slot].get("y_target", 0.0))


func debug_hud_scale() -> float:
	return _hud_scale


func debug_rank_idx() -> int:
	return _rank_idx_shown


func debug_nav_visible_count() -> int:
	var n := 0
	for slot: Dictionary in _nav_ticks:
		if bool(slot.get("has", false)):
			n += 1
	return n


## Legacy entry point kept for compatibility: all style popups now flow through the feed bus.
func popup(text: String, points: float, color: Color = COL_ACCENT) -> void:
	push_feed(text, "", color, int(points), "popup:" + text)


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
	_hp_frac_now = frac
	if _low_hp <= 0.0 and frac < _hp_ghost_frac:
		_hp_ghost_t = 0.4
	_hp_fill.offset_right = _hp_fill.offset_left + 300.0 * frac
	_hp_fill.color = (
		COL_HP.lerp(Color(1.0, 0.75, 0.2), clampf((frac - 0.3) / 0.4, 0.0, 1.0))
		if frac > 0.3
		else COL_HP
	)
	_hp_num.add_theme_color_override("font_color", COL_TEXT if frac > 0.3 else COL_RED)
	_low_hp = clampf((0.35 - frac) / 0.35, 0.0, 1.0)
	if frac > _hp_ghost_frac:
		_hp_ghost_frac = frac
		_hp_ghost_t = 0.0
	var dash := float(info.dash)
	if bool(info.get("dash_flash", false)):
		_dash_flash_t = 0.28
	for i in _dash_pips.size():
		var fill := clampf(dash - float(i), 0.0, 1.0)
		var pc := COL_CYAN if fill >= 1.0 else Color(0.2, 0.32, 0.42, 0.7)
		if _dash_flash_t > 0.0:
			pc = pc.lerp(Color(1.0, 0.95, 0.75), clampf(_dash_flash_t / 0.28, 0.0, 1.0))
		_dash_pips[i].color = pc
		_dash_pips[i].modulate.a = 1.0 if fill <= 0.0 else (0.55 + 0.45 * fill)
	_parry_label.text = "PARRY READY" if bool(info.parry_ready) else "PARRY ..."
	_parry_label.add_theme_color_override(
		"font_color", COL_CYAN if bool(info.parry_ready) else COL_DIM
	)
	# ---- pressure bar (M2): fills, boils at 100, shows VENT hint
	_pressure_target = clampf(float(info.get("pressure", 0.0)), 0.0, 100.0)
	var vent_ready := bool(info.get("vent_ready", _pressure_target >= 99.5))
	_pressure_bar.visible = true
	_pressure_fill.visible = true
	_pressure_label.visible = true
	_pressure_hint.visible = vent_ready
	_pressure_hint.text = "[X] VENT OVERPRESSURE"
	_pressure_label.text = (
		"PRESSURE %d  ·  VENT READY" % int(round(_pressure_target))
		if vent_ready
		else "PRESSURE %d" % int(round(_pressure_target))
	)
	_pressure_label.add_theme_color_override(
		"font_color", COL_ACCENT if not vent_ready else Color(1.0, 0.85, 0.4)
	)
	# ---- planet nature indicator (tide / squall / whiteout)
	var nature: Dictionary = info.get("nature", {})
	var has_nature := not nature.is_empty()
	_nature_label.visible = has_nature
	_nature_bar_bg.visible = has_nature
	_nature_fill.visible = has_nature
	if has_nature:
		var n_active := bool(nature.get("active", false))
		_nature_label.text = (
			"%s  ·  %s" % [str(nature.get("label", "")), str(nature.get("value", ""))]
		)
		_nature_label.add_theme_color_override("font_color", COL_ACCENT if n_active else COL_CYAN)
		_nature_fill.color = COL_ACCENT if n_active else COL_CYAN
		_nature_bar_bg.color = Color(0.16, 0.1, 0.05, 0.85) if n_active else COL_BAR_BG
		_nature_fill.offset_right = (
			_nature_fill.offset_left + 240.0 * clampf(float(nature.get("frac", 0.0)), 0.0, 1.0)
		)
	# ---- top-left labels
	var pfx := ""
	if str(info.get("planet_name", "")) != "":
		pfx = str(info.planet_name) + "  ·  "
	if bool(info.get("ng_plus", false)):
		pfx = "NG+  ·  " + pfx
	var mode := str(info.get("mode", "campaign"))
	if mode == "endless":
		_wave_label.text = "%sENDLESS  ·  WAVE %02d" % [pfx, int(info.wave)]
	elif mode == "training":
		_wave_label.text = "%sTRAINING RANGE  ·  FREE ROAM" % pfx
	elif info.has("chapter"):
		_wave_label.text = (
			"%sCH.%02d/%02d  ·  WAVE %02d/%02d"
			% [
				pfx,
				int(info.chapter),
				int(info.chapter_count),
				int(info.wave),
				int(info.total_waves)
			]
		)
	else:
		_wave_label.text = (
			"%sCH.01  ·  WAVE %02d/%02d" % [pfx, int(info.wave), int(info.total_waves)]
		)
	_enemy_label.text = "HOSTILES %d" % int(info.alive)
	_score_label.text = "SCORE %d" % int(info.score)
	_inter_label.text = str(info.intermission_text)
	# ---- kinetic rank panel
	var ri := clampi(int(info.rank_idx), 0, Style.RANKS.size() - 1)
	if ri != _rank_prev_idx:
		if ri > _rank_prev_idx:
			_rank_anim_scale = 1.25
			_rank_flash = 0.4
			_rank_streak_t = 0.34
		elif ri < _rank_prev_idx:
			_rank_shake = 0.32
			_rank_bar_red = 0.4
		_rank_prev_idx = ri
	_rank_idx_shown = ri
	_rank_label.text = Style.RANKS[ri]
	var rc: Color = Style.COLORS[ri]
	_rank_label.add_theme_color_override("font_color", rc)
	var tier := clampf(float(info.tier_frac), 0.0, 1.0)
	var seg_val := tier * 12.0
	for i in _rank_segs.size():
		var fill_amt := clampf(seg_val - float(i), 0.0, 1.0)
		var sc := Color(0.14, 0.17, 0.22, 0.9)
		if fill_amt > 0.01:
			sc = rc if _rank_bar_red <= 0.0 else COL_RED
			sc.a = 0.35 + 0.65 * fill_amt
		_rank_segs[i].color = sc
	_rank_ticks[0].color = Color(rc.r, rc.g, rc.b, 0.85)
	_pressure_target = clampf(float(info.get("pressure", 0.0)), 0.0, 100.0)
	_score_target = float(info.style_points)
	if not _score_shown_init:
		_score_shown = _score_target
		_score_shown_init = true
	var decaying := bool(info.get("decaying", false))
	_decay_label.modulate.a = (
		(0.55 + 0.45 * sin(_t * 8.0)) if (decaying and _style_decay_alpha_ok()) else 0.0
	)

	# ---- weapon panel
	var ws: Dictionary = info.weapon
	var idx := int(ws.index)
	var mag := int(ws.mag)
	var ammo := int(ws.ammo)
	if idx != _weapon_present_idx:
		if _weapon_present_idx >= 0:
			_weapon_swap_t = 0.14
		_weapon_present_idx = idx
		_ammo_prev = ammo
		_ammo_prev_idx = idx
		_ammo_pop_t = 0.0
		_weapon_name.text = str(ws.name)
	elif idx in [0, 1, 3] and ammo < _ammo_prev and _ammo_prev_idx == idx:
		_ammo_pop_t = 0.12
	if idx in [0, 1, 3]:
		_ammo_prev = ammo
		_ammo_prev_idx = idx
	if idx == 0:
		_ammo_label.text = (
			"RELOADING" if float(ws.reload_frac) >= 0.0 else ("%d / %d" % [ammo, mag])
		)
		_ammo_label.add_theme_color_override(
			"font_color",
			COL_ACCENT if float(ws.reload_frac) >= 0.0 else (COL_RED if ammo == 0 else COL_TEXT)
		)
		_ammo_pips_box.visible = false
		_charge_bar.visible = true
		_charge_fill.visible = true
		_charge_label.visible = true
		var alt_ready: bool = bool(ws.alt_ready) and ammo >= 8 and float(ws.reload_frac) < 0.0
		var alt_k := 1.0 if alt_ready else clampf(1.0 - float(ws.alt_frac), 0.0, 1.0)
		_charge_fill.offset_right = _charge_fill.offset_left + 280.0 * alt_k
		_charge_fill.color = COL_CYAN if alt_ready else Color(0.25, 0.3, 0.36, 0.85)
		_charge_run.visible = alt_ready
		_charge_label.add_theme_color_override("font_color", COL_CYAN if alt_ready else COL_DIM)
		_charge_label.text = (
			"RMB OVERCHARGE READY (8 RDS)  ·  HOLD LMB FIRE"
			if alt_ready
			else "HOLD LMB FIRE  ·  RMB OVERCHARGE CHARGING / NEEDS 8 RDS"
		)
	elif idx == 1:
		_ammo_label.text = (
			"RELOADING" if float(ws.reload_frac) >= 0.0 else ("%d / %d" % [ammo, mag])
		)
		_ammo_label.add_theme_color_override(
			"font_color",
			COL_ACCENT if float(ws.reload_frac) >= 0.0 else (COL_RED if ammo == 0 else COL_TEXT)
		)
		_ammo_pips_box.visible = true
		for i in _ammo_pips.size():
			_ammo_pips[i].visible = i < mag
			_ammo_pips[i].color = COL_ACCENT if i < ammo else Color(0.18, 0.2, 0.24, 0.75)
		_charge_bar.visible = false
		_charge_fill.visible = false
		_charge_run.visible = false
		_charge_label.visible = true
		_charge_label.add_theme_color_override("font_color", COL_CYAN)
		_charge_label.text = "HOLD LMB RAPID ROCKETS  ·  RMB REMOTE DETONATE (AIRBURST)"
	elif idx == 2:
		_ammo_label.text = "MELEE"
		_ammo_label.add_theme_color_override("font_color", COL_ACCENT)
		_ammo_pips_box.visible = false
		_charge_bar.visible = true
		_charge_fill.visible = true
		_charge_run.visible = false
		_charge_label.visible = true
		_charge_fill.color = COL_ACCENT
		_charge_label.add_theme_color_override("font_color", COL_ACCENT)
		_charge_fill.offset_right = _charge_fill.offset_left + 280.0 * float(ws.melee_cd)
		_charge_label.text = "LMB 3-HIT SLASH COMBO · DEFLECTS BOLTS · FINISHER LAUNCHES"
	elif idx == 3:
		_ammo_label.text = "%d / %d" % [ammo, mag]
		_ammo_label.add_theme_color_override("font_color", COL_ACCENT if ammo == 0 else COL_TEXT)
		_ammo_pips_box.visible = true
		for i in _ammo_pips.size():
			_ammo_pips[i].visible = i < mag
			_ammo_pips[i].color = COL_CYAN if i < ammo else Color(0.18, 0.2, 0.24, 0.75)
		var regen := float(ws.regen_frac)
		_charge_bar.visible = regen >= 0.0
		_charge_fill.visible = regen >= 0.0
		_charge_run.visible = false
		_charge_label.visible = true
		_charge_fill.color = COL_CYAN
		_charge_label.add_theme_color_override("font_color", COL_CYAN)
		_charge_label.text = (
			"RMB SELF-LAUNCH (NO SELF DAMAGE, 1.5s CD) · LMB SHOCK BLAST + STAGGER"
			+ ("  ·  RECHARGING..." if regen >= 0.0 else "")
		)
		if regen >= 0.0:
			_charge_fill.offset_right = _charge_fill.offset_left + 280.0 * regen
	_hints_label.modulate.a = lerpf(
		_hints_label.modulate.a,
		1.0 if int(info.wave) <= 1 and float(info.alive) <= 0 else 0.0,
		0.05
	)
	if _hint_bg != null:
		_hint_bg.modulate.a = _hints_label.modulate.a
	# ---- subtitles / tips priority: fade feed rows that would overlap the centre column
	if _feed_root != null:
		_feed_root.modulate.a = lerpf(
			_feed_root.modulate.a,
			0.45 if (_subtitle_t > 0.0 and _feed_scale_conflict()) else 1.0,
			0.12
		)


func _style_decay_alpha_ok() -> bool:
	return _hud_motion() != "off"


func _feed_scale_conflict() -> bool:
	return _hud_scale > 1.12


func _feed_draw(delta: float) -> void:
	if _feed == null or _feed_root == null:
		return
	var motion := _hud_motion()
	_feed.pitch = 62.0 * _hud_scale
	_feed.step(delta, motion)
	for i in FEED_ROWS:
		var row: Dictionary = _feed_rows[i]
		var slot: Dictionary = _feed.slots[i]
		var root := row.root as Control
		if slot.is_empty():
			root.visible = false
			continue
		root.visible = true
		var off := _feed.row_offset(i, motion)
		root.position = Vector2(off.x, float(slot.y) + off.y)
		root.modulate.a = _feed.row_alpha(i, motion)
		root.scale = Vector2.ONE * _feed.row_scale(i, motion)
		root.pivot_offset = Vector2(380.0, 26.0)
		var col: Color = slot.color
		(row.bar as ColorRect).color = col
		var big := row.big as Label
		big.text = str(slot.text)
		big.add_theme_color_override("font_color", col)
		var sub := row.sub as Label
		sub.text = str(slot.sub)
		sub.visible = str(slot.sub) != ""


func _process(delta: float) -> void:
	_t += delta
	if _transit_root != null and _transit_root.visible:
		_transit_prompt.modulate.a = ((0.55 + 0.45 * sin(_t * 6.0)) if _transit_can_skip else 0.35)
	_results_lock_t = maxf(0.0, _results_lock_t - delta)
	if _subtitle_t > 0.0 and _subtitle_label != null:
		_subtitle_t -= delta
		if _subtitle_t <= 0.0:
			var stw := create_tween().set_parallel(true)
			stw.tween_property(_subtitle_label, "modulate:a", 0.0, 0.4)
			if _subtitle_bg != null:
				stw.tween_property(_subtitle_bg, "modulate:a", 0.0, 0.4)
	if _tip_t > 0.0 and _tip_label != null:
		_tip_t -= delta
		if _tip_t <= 0.0:
			var ttw := create_tween().set_parallel(true)
			ttw.tween_property(_tip_label, "modulate:a", 0.0, 0.4)
			if _tip_bg != null:
				ttw.tween_property(_tip_bg, "modulate:a", 0.0, 0.4)
	_damage_flash = maxf(0.0, _damage_flash - delta * 2.4)
	if _dash_flash_t > 0.0:
		_dash_flash_t = maxf(0.0, _dash_flash_t - delta)
	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("damage", _damage_flash)
		_vignette_mat.set_shader_parameter("low_hp", _low_hp)
	if _title_root.visible and _deploy_label != null:
		_deploy_label.modulate.a = 0.72 + 0.28 * sin(_t * 4.2)
	if _results_root.visible and _results_hint != null:
		_results_hint.modulate.a = 0.72 + 0.28 * sin(_t * 4.2)
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t <= 0.0:
			var tw := create_tween().set_parallel(true)
			tw.tween_property(_banner_label, "modulate:a", 0.0, 0.35)
			tw.tween_property(_banner_sub, "modulate:a", 0.0, 0.35)
			if _banner_bg != null:
				tw.tween_property(_banner_bg, "modulate:a", 0.0, 0.35)
	if _banner_label.modulate.a > 0.01:
		_banner_label.scale = _banner_label.scale.lerp(Vector2.ONE, 1.0 - exp(-10.0 * delta))
	# ---- kinetic feed (pre-allocated rows, no runtime node creation)
	_feed_draw(delta)
	# ---- rank panel animation
	_rank_anim_scale = lerpf(_rank_anim_scale, 1.0, 1.0 - exp(-16.0 * delta))
	if _rank_anim_scale > 1.001 and _rank_label != null:
		_rank_label.scale = Vector2.ONE * _rank_anim_scale
	elif _rank_label != null and _rank_label.scale != Vector2.ONE:
		_rank_label.scale = Vector2.ONE
	_rank_flash = maxf(0.0, _rank_flash - delta * 2.6)
	if _rank_label != null:
		var f := _rank_flash
		_rank_label.modulate = Color(1.0 + f * 0.8, 1.0 + f * 0.55, 1.0 + f * 0.25)
		_rank_shake = maxf(0.0, _rank_shake - delta * 1.8)
		_rank_label.rotation = sin(_t * 76.0) * _rank_shake * 0.12
		if _rank_prev_idx > 0:
			var rc: Color = Style.COLORS[clampi(_rank_prev_idx, 0, Style.COLORS.size() - 1)]
			_rank_label.add_theme_color_override("font_color", rc.lerp(Color(1, 1, 1), f))
	_rank_bar_red = maxf(0.0, _rank_bar_red - delta * 1.6)
	if _rank_streak_t > 0.0:
		_rank_streak_t = maxf(0.0, _rank_streak_t - delta)
		var k := 1.0 - _rank_streak_t / 0.34
		for i in _rank_streaks.size():
			var st := _rank_streaks[i]
			st.modulate.a = 0.9 * (1.0 - k)
			_place(st, 1, 336.0 + k * 180.0 + float(i) * 10.0, 24.0 + float(i) * 28.0, 56.0, 3.0)
	elif _rank_streaks.size() > 0 and _rank_streaks[0].modulate.a > 0.0:
		for st2 in _rank_streaks:
			st2.modulate.a = 0.0
	# ---- score counter dot (lerp 0.15 s feel)
	if _score_shown_init:
		_score_shown = lerpf(_score_shown, _score_target, 1.0 - exp(-12.0 * delta))
		if absf(_score_shown - _score_target) < 0.6:
			_score_shown = _score_target
		if _style_score != null:
			_style_score.text = "STYLE %d" % int(round(_score_shown))
	# ---- pressure bar smoothing + boil
	_pressure_shown = lerpf(_pressure_shown, _pressure_target, 1.0 - exp(-14.0 * delta))
	if _pressure_fill != null:
		_pressure_fill.offset_right = (
			_pressure_fill.offset_left + 300.0 * clampf(_pressure_shown / 100.0, 0.0, 1.0)
		)
		var ready := _pressure_target >= 99.5
		var pc := COL_ACCENT
		if ready:
			pc = Color(1.0, 0.62, 0.22).lerp(Color(1.0, 0.95, 0.7), 0.5 + 0.5 * sin(_t * 16.0))
		elif _pressure_target > 70.0:
			pc = Color(1.0, 0.48, 0.16)
		_pressure_fill.color = pc
		_pressure_bar.modulate.a = 0.9 + 0.1 * sin(_t * 5.0)
	if _pressure_hint != null:
		_pressure_hint.modulate.a = 0.6 + 0.4 * sin(_t * 10.0)
	# ---- hp ghost + low glow
	if _hp_ghost_frac > 0.0 and _hp_ghost != null:
		if _hp_ghost_frac > 1.0:
			_hp_ghost_frac = 1.0
		_hp_ghost.offset_right = _hp_ghost.offset_left + 300.0 * _hp_ghost_frac
		_hp_ghost_t = maxf(0.0, _hp_ghost_t - delta)
		if _hp_ghost_t <= 0.0:
			_hp_ghost_frac = move_toward(_hp_ghost_frac, _hp_ghost_target_frac(), delta * 0.55)
	_low_edge.modulate.a = (
		((0.35 + 0.3 * sin(_t * 6.0)) * clampf(_low_hp, 0.0, 1.0))
		if bool(Game.settings.get("screen_shake", true))
		else 0.0
	)
	if _hp_fill != null and _low_hp > 0.0:
		_hp_fill.modulate.a = 0.75 + 0.25 * sin(_t * 6.5)
	elif _hp_fill != null:
		_hp_fill.modulate.a = 1.0
	# ---- weapon slide-in + ammo pop + overcharge running stripe
	if _weapon_slide != null:
		if _weapon_swap_t > 0.0:
			_weapon_swap_t = maxf(0.0, _weapon_swap_t - delta)
			var k := 1.0 - _weapon_swap_t / 0.14
			var e := 1.0 - pow(1.0 - k, 3.0)
			_weapon_slide.position = Vector2((1.0 - e) * 86.0, (1.0 - e) * 22.0)
			_weapon_slide.modulate.a = e
		elif _weapon_slide.position != Vector2.ZERO or _weapon_slide.modulate.a != 1.0:
			_weapon_slide.position = Vector2.ZERO
			_weapon_slide.modulate.a = 1.0
	if _ammo_label != null:
		if _ammo_pop_t > 0.0:
			_ammo_pop_t = maxf(0.0, _ammo_pop_t - delta)
			var k2 := 1.0 - _ammo_pop_t / 0.14
			_ammo_label.scale = Vector2.ONE * (1.0 + 0.18 * sin(clampf(k2, 0.0, 1.0) * PI))
		elif _ammo_label.scale != Vector2.ONE:
			_ammo_label.scale = Vector2.ONE
	if _charge_run != null and _charge_run.visible:
		var fill_w := maxf(_charge_fill.offset_right - _charge_fill.offset_left, 8.0)
		var span := maxf(fill_w - 44.0, 1.0)
		var rx := fmod(_t * 220.0, span)
		_charge_run.offset_left = _charge_fill.offset_left + rx
		_charge_run.offset_right = _charge_run.offset_left + 44.0
	# ---- relay icon fly-out animation
	for i in _relay_icons.size():
		var ic: Dictionary = _relay_icons[i]
		if not bool(ic.done):
			continue
		var anim := float(ic.get("anim", -1.0))
		if anim >= 0.0:
			anim += delta
			var k3 := clampf(anim / 0.32, 0.0, 1.0)
			var root := ic.root as Control
			root.position = Vector2(float(i) * 24.0 - 26.0 * k3, 2.0 + 6.0 * k3)
			root.modulate.a = 1.0 - k3
			(ic.stem as ColorRect).modulate.a = 1.0 - k3
			(ic.orb as ColorRect).modulate.a = 1.0 - k3
			(ic.dead as ColorRect).modulate.a = k3
			if k3 >= 1.0:
				ic.anim = -1.0
				root.position = Vector2(float(i) * 24.0, 2.0)
				root.modulate.a = 1.0
				(ic.stem as ColorRect).modulate.a = 0.0
				(ic.orb as ColorRect).modulate.a = 0.0
				(ic.dead as ColorRect).modulate.a = 1.0
	# ---- boss bar animation (slide-in, ghost damage, shield segments burst)
	if _boss_root != null and _boss_root.visible:
		_boss_in = move_toward(_boss_in, 1.0, delta / 0.18)
		var be := 1.0 - pow(1.0 - _boss_in, 3.0)
		_boss_root.offset_top = 92.0 - (1.0 - be) * 34.0
		_boss_root.offset_bottom = 92.0 + 110.0 - (1.0 - be) * 34.0
		_boss_root.modulate.a = be
		_boss_fill.offset_right = _boss_fill.offset_left + 880.0 * clampf(_boss_frac, 0.0, 1.0)
		if _boss_ghost_frac > _boss_frac:
			_boss_ghost_t = maxf(0.0, _boss_ghost_t - delta)
			if _boss_ghost_t <= 0.0:
				_boss_ghost_frac = maxf(_boss_frac, _boss_ghost_frac - delta * 0.45)
		else:
			_boss_ghost_frac = _boss_frac
		_boss_ghost.offset_right = (
			_boss_ghost.offset_left + 880.0 * clampf(_boss_ghost_frac, 0.0, 1.0)
		)
		if _boss_shield_burst > 0.0:
			_boss_shield_burst = maxf(0.0, _boss_shield_burst - delta)
			var bk := 1.0 - _boss_shield_burst / 0.42
			for i in _boss_shield_segs.size():
				var sg := _boss_shield_segs[i]
				sg.visible = true
				sg.modulate.a = 1.0 - bk
				_place(
					sg,
					0,
					60.0 + float(i) * 177.0 - 26.0 * bk * float(i + 1),
					72.0 + 12.0 * bk,
					172.0,
					10.0
				)
			if _boss_shield_burst <= 0.0:
				for i in _boss_shield_segs.size():
					var sg2 := _boss_shield_segs[i]
					sg2.modulate.a = 1.0
					sg2.visible = false
					_place(sg2, 0, 60.0 + float(i) * 177.0, 72.0, 172.0, 10.0)
		else:
			var smax := clampf(_boss_shield_frac, 0.0, 1.0) * 5.0
			for i in _boss_shield_segs.size():
				var sg3 := _boss_shield_segs[i]
				var sf := clampf(smax - float(i), 0.0, 1.0)
				sg3.visible = sf > 0.02
				sg3.offset_right = sg3.offset_left + 172.0 * sf
				sg3.modulate.a = 1.0
				sg3.position.y = 72.0
	# ---- nav strip (slides under boss bar; ticks lerp horizontally)
	_nav_y = lerpf(_nav_y, 208.0 if _nav_boss else 28.0, 1.0 - exp(-10.0 * delta))
	if _nav_root != null:
		_nav_root.offset_top = _nav_y
		_nav_root.offset_bottom = _nav_y + 40.0
		for i in _nav_ticks.size():
			var slot: Dictionary = _nav_ticks[i]
			var root := slot.root as Control
			if bool(slot.get("has", false)):
				root.visible = true
				slot.x = lerpf(
					float(slot.x), float(slot.get("target_x", 500.0)), 1.0 - exp(-9.0 * delta)
				)
				root.position = Vector2(float(slot.x) - 60.0, 0.0)
				var edge := clampf(1.0 - (absf(float(slot.x) - 500.0) / 470.0) * 0.5, 0.35, 1.0)
				root.modulate.a = edge
			else:
				root.visible = false


func _hp_ghost_target_frac() -> float:
	return _hp_frac_now
