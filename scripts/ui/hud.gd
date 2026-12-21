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
var _hint_bg: ColorRect
var _subtitle_bg: ColorRect
var _tip_label: Label
var _tip_bg: ColorRect
var _tip_t := 0.0
var _boss_root: Control
var _boss_name: Label
var _boss_phase: Label
var _boss_fill: ColorRect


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
	_relay_label = _label("RELAYS 0 / 3", _f_mono, 20, COL_ACCENT)
	_outline(_relay_label, 5)
	_place(_relay_label, 0, 42.0, 132.0, 320.0, 28.0)
	_play_root.add_child(_relay_label)
	_inter_label = _label("", _f_bebas, 34, COL_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_inter_label, 8)
	_place(_inter_label, 0, 460.0, 34.0, 1000.0, 42.0)
	_play_root.add_child(_inter_label)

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

	_popups = VBoxContainer.new()
	_popups.alignment = BoxContainer.ALIGNMENT_BEGIN
	_popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popups.add_theme_constant_override("separation", 2)
	_place(_popups, 1, 40.0, 190.0, 380.0, 320.0)
	_play_root.add_child(_popups)

	# bottom-left: health / dash / parry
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

	# bottom-right: weapon
	_weapon_list = _label(
		"[1] VULCAN  [2] HAVOC  [3] REAVER  [4] THUMPER",
		_f_mono,
		15,
		COL_DIM,
		HORIZONTAL_ALIGNMENT_RIGHT
	)
	_outline(_weapon_list, 4)
	_place(_weapon_list, 3, 40.0, 190.0, 540.0, 22.0)
	_play_root.add_child(_weapon_list)
	_weapon_name = _label("VULCAN", _f_bebas, 46, COL_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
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
	_place(_charge_label, 3, 40.0, 46.0, 560.0, 22.0)
	_play_root.add_child(_charge_label)

	var hint_bg := _plate(Color(0.01, 0.015, 0.03, 0.62))
	_place(hint_bg, 4, -640.0, 452.0, 1280.0, 34.0)
	_play_root.add_child(hint_bg)
	_hint_bg = hint_bg
	_hints_label = _label(
		"WASD MOVE · SPACE JUMP (HOLD = BHOP) · SHIFT DASH · CTRL SLIDE / AIR = SLAM · F PARRY · R RELOAD · LMB FIRE · RMB ALT · 1-4 WEAPONS",
		_f_mono,
		17,
		Color(0.9, 0.93, 0.97, 0.95),
		HORIZONTAL_ALIGNMENT_CENTER
	)
	_outline(_hints_label, 5)
	_hints_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_hints_label, 4, -640.0, 452.0, 1280.0, 34.0)
	_play_root.add_child(_hints_label)

	var tip_bg := _plate(Color(0.03, 0.05, 0.08, 0.82))
	_place(tip_bg, 4, -420.0, 404.0, 840.0, 40.0)
	tip_bg.name = "TipBg"
	_play_root.add_child(tip_bg)
	_tip_label = _label("", _f_mono, 21, COL_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_tip_label, 6)
	_tip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_tip_label, 4, -420.0, 404.0, 840.0, 40.0)
	_tip_label.modulate.a = 0.0
	_tip_label.name = "TipLabel"
	_play_root.add_child(_tip_label)
	_tip_bg = tip_bg

	var sub_bg := _plate(Color(0.01, 0.015, 0.03, 0.7))
	_place(sub_bg, 4, -640.0, 286.0, 1280.0, 92.0)
	sub_bg.name = "SubtitleBg"
	sub_bg.modulate.a = 0.0
	_play_root.add_child(sub_bg)
	_subtitle_bg = sub_bg
	_subtitle_label = _label("", _f_mono, 24, COL_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_subtitle_label, 8, Color(0.01, 0.015, 0.03, 0.92))
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_subtitle_label, 4, -620.0, 290.0, 1240.0, 84.0)
	_subtitle_label.modulate.a = 0.0
	_play_root.add_child(_subtitle_label)

	# --- boss bar (top centre, shown during the OVERPRESSURE CORE fight)
	_boss_root = Control.new()
	_boss_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_boss_root, 0, 460.0, 96.0, 1000.0, 74.0)
	_boss_root.visible = false
	_play_root.add_child(_boss_root)
	_boss_name = _label("OVERPRESSURE CORE", _f_bebas, 46, COL_RED, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_boss_name, 8)
	_place(_boss_name, 0, 0.0, 0.0, 1000.0, 46.0)
	_boss_root.add_child(_boss_name)
	var boss_bg := _plate(Color(0.02, 0.03, 0.05, 0.85))
	_place(boss_bg, 0, 60.0, 50.0, 880.0, 18.0)
	_boss_root.add_child(boss_bg)
	_boss_fill = _rect(COL_RED)
	_place(_boss_fill, 0, 60.0, 50.0, 880.0, 18.0)
	_boss_root.add_child(_boss_fill)
	_boss_phase = _label("", _f_mono, 18, COL_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_outline(_boss_phase, 5)
	_place(_boss_phase, 0, 0.0, 72.0, 1000.0, 24.0)
	_boss_root.add_child(_boss_phase)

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
		"v2.2 · Godot 4.8 Forward+ / Vulkan · open districts + interplanetary transit · GPU compute particles · original assets",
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
	return _results_title.text + " | " + _results_sub.text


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
	_settings_content.add_theme_constant_override("separation", 4)
	_place(_settings_content, 0, 120.0, 200.0, 1720.0, 810.0)
	_settings_root.add_child(_settings_content)
	_gpu_info_label = _label("", _f_mono, 14, COL_DIM)
	_place(_gpu_info_label, 0, 120.0, 1044.0, 1720.0, 22.0)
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
	r.custom_minimum_size = Vector2(1720.0, 42.0)
	return r


func _row_label(text: String) -> Label:
	var l := _label(text, _f_mono, 21, COL_TEXT)
	l.custom_minimum_size = Vector2(620.0, 40.0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _add_option(text: String, options: Array, selected: int, cb: Callable) -> void:
	var r := _row()
	r.add_child(_row_label(text))
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(520.0, 40.0)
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
	cb_btn.custom_minimum_size = Vector2(120.0, 40.0)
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
	sl.custom_minimum_size = Vector2(560.0, 30.0)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.focus_mode = Control.FOCUS_NONE
	var val_l := _label(fmt % value, _f_mono, 20, COL_ACCENT)
	val_l.custom_minimum_size = Vector2(110.0, 40.0)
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
		_title_hint.text = (
			"v2.2 · Godot 4.8 Forward+ / Vulkan · open districts + interplanetary transit · GPU compute particles · original assets"
			+ extra
		)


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


func update_relays(done: int, total: int) -> void:
	if _relay_label == null:
		return
	if total <= 0:
		_relay_label.visible = false
		return
	_relay_label.visible = true
	_relay_label.text = "RELAYS %d / %d" % [done, total]
	_relay_label.add_theme_color_override("font_color", COL_CYAN if done >= total else COL_ACCENT)


func update_boss(title: String, frac: float, phase_text: String = "") -> void:
	if _boss_root == null:
		return
	_boss_root.visible = true
	_boss_name.text = title
	_boss_phase.text = phase_text
	_boss_fill.offset_right = _boss_fill.offset_left + 880.0 * clampf(frac, 0.0, 1.0)


func hide_boss() -> void:
	if _boss_root != null:
		_boss_root.visible = false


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
	var dash := float(info.dash)
	for i in _dash_pips.size():
		var fill := clampf(dash - float(i), 0.0, 1.0)
		_dash_pips[i].color = COL_CYAN if fill >= 1.0 else Color(0.2, 0.32, 0.42, 0.7)
		_dash_pips[i].modulate.a = 1.0 if fill <= 0.0 else (0.55 + 0.45 * fill)
	_parry_label.text = "PARRY READY" if bool(info.parry_ready) else "PARRY ..."
	_parry_label.add_theme_color_override(
		"font_color", COL_CYAN if bool(info.parry_ready) else COL_DIM
	)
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
	var ri := int(info.rank_idx)
	_rank_label.text = Style.RANKS[clampi(ri, 0, Style.RANKS.size() - 1)]
	_rank_label.add_theme_color_override(
		"font_color", Style.COLORS[clampi(ri, 0, Style.COLORS.size() - 1)]
	)
	_style_fill.offset_right = _style_fill.offset_left + 260.0 * float(info.tier_frac)
	_style_fill.color = Style.COLORS[clampi(ri, 0, Style.COLORS.size() - 1)]
	_style_score.text = "STYLE %d" % int(info.style_points)

	# --- weapon panel ---
	var ws: Dictionary = info.weapon
	_weapon_name.text = str(ws.name)
	var idx := int(ws.index)
	var mag := int(ws.mag)
	var ammo := int(ws.ammo)
	if idx == 0:
		# VULCAN plasma rifle: ammo count + overcharge burst readiness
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
		_charge_label.add_theme_color_override("font_color", COL_CYAN if alt_ready else COL_DIM)
		_charge_label.text = (
			"RMB OVERCHARGE READY (8 RDS)  ·  HOLD LMB FIRE"
			if alt_ready
			else "HOLD LMB FIRE  ·  RMB OVERCHARGE CHARGING / NEEDS 8 RDS"
		)
	elif idx == 1:
		# HAVOC rapid rocket launcher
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
		_charge_label.visible = true
		_charge_label.add_theme_color_override("font_color", COL_CYAN)
		_charge_label.text = "HOLD LMB RAPID ROCKETS  ·  RMB REMOTE DETONATE (AIRBURST)"
	elif idx == 2:
		# REAVER plasma cleaver
		_ammo_label.text = "MELEE"
		_ammo_label.add_theme_color_override("font_color", COL_ACCENT)
		_ammo_pips_box.visible = false
		_charge_bar.visible = true
		_charge_fill.visible = true
		_charge_label.visible = true
		_charge_fill.color = COL_ACCENT
		_charge_label.add_theme_color_override("font_color", COL_ACCENT)
		_charge_fill.offset_right = _charge_fill.offset_left + 280.0 * float(ws.melee_cd)
		_charge_label.text = "LMB 3-HIT SLASH COMBO · DEFLECTS BOLTS · FINISHER LAUNCHES"
	elif idx == 3:
		# THUMPER kinetic projector
		_ammo_label.text = "%d / %d" % [ammo, mag]
		_ammo_label.add_theme_color_override("font_color", COL_ACCENT if ammo == 0 else COL_TEXT)
		_ammo_pips_box.visible = true
		for i in _ammo_pips.size():
			_ammo_pips[i].visible = i < mag
			_ammo_pips[i].color = COL_CYAN if i < ammo else Color(0.18, 0.2, 0.24, 0.75)
		var regen := float(ws.regen_frac)
		_charge_bar.visible = regen >= 0.0
		_charge_fill.visible = regen >= 0.0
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
	if _banner_label.modulate.a > 0.01:
		_banner_label.scale = _banner_label.scale.lerp(Vector2.ONE, 1.0 - exp(-10.0 * delta))
