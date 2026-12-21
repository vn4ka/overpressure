class_name Hologram
extends Node3D
## Floating holographic billboard (OVERPRESSURE taunts / district signage): a translucent
## additive pane, a Label3D headline + subline and a slowly rotating ring emblem.

var text := "OVERPRESSURE // NETWORK LIVE"
var tint := Color(1.0, 0.42, 0.16)
var _pane: MeshInstance3D
var _pane_mat: StandardMaterial3D
var _label: Label3D
var _sub: Label3D
var _ring: MeshInstance3D
var _t := 0.0
var _phase := 0.0


func _ready() -> void:
	_phase = float(get_instance_id() % 17) * 0.37
	_pane_mat = StandardMaterial3D.new()
	_pane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pane_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_pane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_pane_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.07)
	_pane_mat.albedo_texture = load("res://assets/textures/fx/ring.png")
	_pane = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(9.0, 2.7)
	_pane.mesh = qm
	_pane.material_override = _pane_mat
	_pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pane)
	var font := load("res://assets/fonts/BebasNeue-Regular.ttf") as Font
	_label = Label3D.new()
	_label.font = font
	_label.font_size = 96
	_label.pixel_size = 0.0085
	_label.modulate = Color(tint.r, tint.g, tint.b, 0.95)
	_label.outline_modulate = Color(0.0, 0.0, 0.0, 0.65)
	_label.outline_size = 10
	_label.position = Vector3(0.0, 0.22, 0.02)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = false
	_label.shaded = false
	add_child(_label)
	_sub = Label3D.new()
	_sub.font = load("res://assets/fonts/JetBrainsMono-Variable.ttf") as Font
	_sub.font_size = 34
	_sub.pixel_size = 0.006
	_sub.modulate = Color(0.9, 0.94, 1.0, 0.85)
	_sub.outline_modulate = Color(0.0, 0.0, 0.0, 0.6)
	_sub.outline_size = 6
	_sub.text = "SIGNAL // LIVE FEED"
	_sub.position = Vector3(0.0, -0.62, 0.02)
	_sub.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sub.shaded = false
	add_child(_sub)
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.3
	tm.outer_radius = 0.36
	tm.rings = 20
	tm.ring_segments = 6
	_ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(tint.r, tint.g, tint.b)
	rm.emission_enabled = true
	rm.emission = tint
	rm.emission_energy_multiplier = 3.0
	_ring.material_override = rm
	_ring.position = Vector3(0.0, 1.75, 0.0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)


func setup(headline: String, subtitle: String, color: Color) -> void:
	text = headline
	tint = color
	if _label != null:
		_label.text = headline
		_label.modulate = Color(color.r, color.g, color.b, 0.95)
	if _sub != null:
		_sub.text = subtitle
	if _pane_mat != null:
		_pane_mat.albedo_color = Color(color.r, color.g, color.b, 0.07)


func _process(delta: float) -> void:
	_t += delta
	if _ring != null:
		_ring.rotation.y += delta * 1.3
		_ring.rotation.x += delta * 0.7
	if _label != null:
		# subtle hologram flicker
		var f := 0.86 + 0.1 * sin(_t * 23.0 + _phase) + 0.04 * sin(_t * 7.3)
		_label.modulate.a = 0.9 * f
		_label.position.y = 0.22 + sin(_t * 1.1 + _phase) * 0.05
	if _pane != null:
		_pane.rotation.y = sin(_t * 0.4 + _phase) * 0.05
