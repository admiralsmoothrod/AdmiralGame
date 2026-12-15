extends Node

## Minimal compute shader particle physics driver for Godot 4.
## Demonstrates dispatching a compute shader that updates particle positions/velocities on the GPU.
##
## Note: This is a simplified educational example. A production system would also
## handle rendering (e.g. via a custom draw or feeding data back to GPUParticles2D).

const COMPUTE_SHADER_PATH := "res://compute_shaders/particle_physics.glsl"

var rd: RenderingDevice
var shader: RID
var pipeline: RID
var buffer: RID
var uniform_set: RID

const PARTICLE_COUNT := 4096
const PARTICLE_STRUCT_SIZE := 32  # bytes (vec2+vec2+float+float+vec2 padding)

func _ready() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null:
		push_error("RenderingDevice not available")
		return
	_setup_compute()

func _setup_compute() -> void:
	# Load and compile compute shader
	var shader_file := load(COMPUTE_SHADER_PATH)
	var shader_spirv: RDShaderSPIRV = shader_file.get_spirv()
	shader = rd.shader_create_from_spirv(shader_spirv)
	pipeline = rd.compute_pipeline_create(shader)

	# Create particle buffer
	var buffer_size := PARTICLE_COUNT * PARTICLE_STRUCT_SIZE
	var initial_data := PackedByteArray()
	initial_data.resize(buffer_size)
	# (In a real implementation you would fill this with initial positions/velocities)

	buffer = rd.storage_buffer_create(buffer_size, initial_data)

	# Uniform set
	var uniform := RDUniform.new()
	uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	uniform.binding = 0
	uniform.add_id(buffer)
	uniform_set = rd.uniform_set_create([uniform], shader, 0)

func _process(delta: float) -> void:
	if pipeline == RID():
		return

	var compute_list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(compute_list, pipeline)
	rd.compute_list_bind_uniform_set(compute_list, uniform_set, 0)

	# Push constants
	var push := PackedFloat32Array([
		delta,          # delta
		180.0,          # gravity
		0.8,            # drag
		400.0,          # bounds
		float(PARTICLE_COUNT)
	])
	var push_bytes := push.to_byte_array()
	rd.compute_list_set_push_constant(compute_list, push_bytes, push_bytes.size())

	# Dispatch
	var groups := int(ceil(float(PARTICLE_COUNT) / 64.0))
	rd.compute_list_dispatch(compute_list, groups, 1, 1)
	rd.compute_list_end()

func _exit_tree() -> void:
	if rd:
		if buffer: rd.free_rid(buffer)
		if pipeline: rd.free_rid(pipeline)
		if shader: rd.free_rid(shader)
