class_name GpuSwarm
extends Node3D
## Blackwell-era GPU particle field: 8192 embers simulated entirely on the GPU by a Vulkan compute
## shader (RenderingDevice compute pipeline + push constants -> RGBA32F storage textures) and drawn
## in one MultiMesh draw call whose vertex shader fetches particles with texelFetch + Texture2DRD.
## Explosions (Blast.detonate) push the field: particles inside the expanding shock front are
## kicked radially in the compute shader. CPU cost per frame: one dispatch + 64-byte push constant.

const W := 64
const H := 128
const COUNT := W * H
const COMPUTE_PATH := "res://shaders/swarm_compute.glsl"
const DRAW_SHADER := preload("res://shaders/swarm_draw.gdshader")

var enabled := false
var _rd: RenderingDevice
var _pipeline: RID
var _u_set: RID
var _tex_pos: RID
var _tex_vel: RID
var _tex_pos2d: Texture2DRD
var _tex_vel2d: Texture2DRD
var _mat: ShaderMaterial
var _mmi: MultiMeshInstance3D
var _time := 0.0
var _emitter := Vector3(0, 0.4, 0)
var _emitter_radius := 0.55
var _blast_origin := Vector3.ZERO
var _blast_front := -1.0
var _blast_speed := 85.0
var _blast_max := 8.0
var _blast_power := 0.0
var _blast_active := false


func _ready() -> void:
	add_to_group("gpu_swarm")
	_setup()


func _setup() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	var shader_file := load(COMPUTE_PATH) as RDShaderFile
	if shader_file == null:
		push_warning("GpuSwarm: compute shader missing")
		return
	var spirv := shader_file.get_spirv()
	if spirv == null or spirv.compile_error_compute != "":
		push_warning(
			(
				"GpuSwarm: compute compile error: %s"
				% (spirv.compile_error_compute if spirv != null else "no spirv")
			)
		)
		return
	var shader := _rd.shader_create_from_spirv(spirv)
	if not shader.is_valid():
		push_warning("GpuSwarm: shader_create_from_spirv failed")
		return
	_pipeline = _rd.compute_pipeline_create(shader)
	if not _pipeline.is_valid():
		push_warning("GpuSwarm: pipeline creation failed")
		return
	var fmt := RDTextureFormat.new()
	fmt.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	fmt.width = W
	fmt.height = H
	fmt.depth = 1
	fmt.array_layers = 1
	fmt.mipmaps = 1
	fmt.usage_bits = (
		RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
		| RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		| RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	)
	var zeros := PackedFloat32Array()
	zeros.resize(COUNT * 4)
	_tex_pos = _rd.texture_create(fmt, RDTextureView.new(), [zeros.to_byte_array()])
	_tex_vel = _rd.texture_create(fmt, RDTextureView.new(), [zeros.to_byte_array()])
	if _tex_pos == RID() or _tex_vel == RID():
		push_warning("GpuSwarm: texture creation failed")
		return
	var u0 := RDUniform.new()
	u0.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u0.binding = 0
	u0.add_id(_tex_pos)
	var u1 := RDUniform.new()
	u1.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u1.binding = 1
	u1.add_id(_tex_vel)
	_u_set = _rd.uniform_set_create([u0, u1], shader, 0)
	if _u_set == RID():
		push_warning("GpuSwarm: uniform set failed")
		return

	_tex_pos2d = Texture2DRD.new()
	_tex_pos2d.texture_rd_rid = _tex_pos
	_tex_vel2d = Texture2DRD.new()
	_tex_vel2d.texture_rd_rid = _tex_vel

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = COUNT
	var ident := Transform3D.IDENTITY
	for i in COUNT:
		mm.set_instance_transform(i, ident)
	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "SwarmView"
	_mmi.multimesh = mm
	_mat = ShaderMaterial.new()
	_mat.shader = DRAW_SHADER
	_mat.set_shader_parameter("pos_tex", _tex_pos2d)
	_mat.set_shader_parameter("vel_tex", _tex_vel2d)
	_mat.set_shader_parameter("tex_w", W)
	_mat.set_shader_parameter("size", 0.06)
	_mat.set_shader_parameter("intensity", 0.85)
	_mmi.material_override = _mat
	_mmi.custom_aabb = AABB(Vector3(-30.0, -4.0, -30.0), Vector3(60.0, 20.0, 60.0))
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi)
	enabled = true


func set_emitter(pos: Vector3, radius: float = 0.55) -> void:
	_emitter = pos
	_emitter_radius = radius


## Called by Blast.detonate: the expanding shock front kicks embers radially in the compute shader.
func push_blast(origin: Vector3, radius: float, power: float) -> void:
	_blast_origin = origin
	_blast_front = 0.4
	_blast_max = radius
	_blast_power = clampf(power * 0.085, 2.0, 9.0)
	_blast_active = true


func particle_count() -> int:
	return COUNT if enabled else 0


func _process(delta: float) -> void:
	if not enabled:
		return
	_time += delta
	if _blast_active:
		_blast_front += _blast_speed * delta
		if _blast_front > _blast_max:
			_blast_active = false
			_blast_front = -1.0
	var dt := clampf(delta, 0.001, 0.05)
	var data := PackedFloat32Array(
		[
			_emitter.x,
			_emitter.y,
			_emitter.z,
			_emitter_radius,
			_blast_origin.x,
			_blast_origin.y,
			_blast_origin.z,
			_blast_front if _blast_active else -1.0,
			dt,
			_time,
			9.5,
			_blast_power,
			0.000032,
			0.5,
			0.0,
			1.234,
		]
	)
	var bytes := data.to_byte_array()
	var cl := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, _pipeline)
	_rd.compute_list_bind_uniform_set(cl, _u_set, 0)
	_rd.compute_list_set_push_constant(cl, bytes, bytes.size())
	_rd.compute_list_dispatch(cl, W / 8, H / 8, 1)
	_rd.compute_list_end()
