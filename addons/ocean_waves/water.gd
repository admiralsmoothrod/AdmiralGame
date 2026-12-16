# Adapted from https://github.com/Lucactus22/GodotOceanWaves_bouyancy/tree/main
@tool
extends MeshInstance3D
## Handles updating the displacement/normal maps for the water material as well as
## managing wave generation pipelines.

const WATER_SHADER := preload('res://addons/ocean_waves/shaders/spatial/water.gdshader')
const WATER_MESH_HIGH8K := preload('res://addons/ocean_waves/meshes/clipmap_high_8k.obj')
const WATER_MESH_HIGH := preload('res://addons/ocean_waves/meshes/clipmap_high.obj')
const WATER_MESH_LOW := preload('res://addons/ocean_waves/meshes/clipmap_low.obj')

enum MeshQuality { LOW, HIGH, HIGH8K }

# ----- Config Variables ----- #
@export_group('Wave Parameters')
@export_color_no_alpha var water_color : Color = Color(0.1, 0.15, 0.18) :
	set(value): water_color = value; RenderingServer.global_shader_parameter_set(&'water_color', water_color.srgb_to_linear())

@export_color_no_alpha var foam_color : Color = Color(0.73, 0.67, 0.62) :
	set(value): foam_color = value; RenderingServer.global_shader_parameter_set(&'foam_color', foam_color.srgb_to_linear())

## The parameters for wave cascades. Each parameter set represents one cascade.
## Recreates all compute piplines whenever a cascade is added or removed!
@export var parameters : Array[WaveCascadeParameters] :
	set(value):
		var new_size := len(value)
		# All below logic is basically just required for using in the editor!
		for i in range(new_size):
			# Ensure all values in the array have an associated cascade
			if not value[i]: value[i] = WaveCascadeParameters.new()
			if not value[i].is_connected(&'scale_changed', _update_scales_uniform):
				value[i].scale_changed.connect(_update_scales_uniform)
			value[i].spectrum_seed = Vector2i(rng.randi_range(-10000, 10000), rng.randi_range(-10000, 10000))
			value[i].time = 120.0 + PI*i # We make sure to choose a time offset such that cascades don't interfere!
		parameters = value
		_setup_wave_generator()
		_update_scales_uniform()

@export_group('Performance Parameters')
@export_enum('128x128:128', '256x256:256', '512x512:512', '1024x1024:1024') var map_size := 1024 :
	set(value):
		map_size = value
		_setup_wave_generator()

@export var mesh_quality := MeshQuality.HIGH8K :
	set(value):
		mesh_quality = value
		if mesh_quality == MeshQuality.LOW:
			mesh = WATER_MESH_LOW
		if mesh_quality == MeshQuality.HIGH:
			mesh = WATER_MESH_HIGH
		if mesh_quality == MeshQuality.HIGH8K:
			mesh = WATER_MESH_HIGH8K

## How many times the wave simulation should update per second.
## Note: This doesn't reduce the frame stutter caused by FFT calculation, only
##       minimizes GPU time taken by it!
@export_range(0, 60) var updates_per_second := 50.0 :
	set(value):
		next_update_time = next_update_time - (1.0/(updates_per_second + 1e-10) - 1.0/(value + 1e-10))
		updates_per_second = value

@export var displacement_updates_per_second := 10

# ----- Bookkeeping Variables ----- #
var wave_generator : WaveGenerator :
	set(value):
		if wave_generator: wave_generator.queue_free()
		wave_generator = value
		add_child(wave_generator)
var rng = RandomNumberGenerator.new()
var time := 0.0
var next_update_time := 0.0

var displacement_maps := Texture2DArrayRD.new()
var normal_maps := Texture2DArrayRD.new()

var _accumulator = 0.0;
var _displacement_update_rate: float;
var _imgs: Array[Image] = []
var _img_height: int;
var _img_width: int;
var map_scales : PackedVector4Array;
var _read_pending := false
var _read_started := 0
var _read_layer := 0
var water_material: ShaderMaterial

# ------ Public Interface ----- #
func get_wave_height(global_position: Vector3) -> float:
	if map_scales.is_empty() or _imgs.is_empty():
		return 0.0
	var uv := Vector2(global_position.x, global_position.z)
	var height := 0.0
	var count := mini(parameters.size(), _imgs.size())
	for i in count:
		if _imgs[i] == null:
			continue
		var scales: Vector4 = map_scales[i]
		var sample_uv := uv * Vector2(scales.x, scales.y)
		height += _sample_displacement(i, sample_uv).y * scales.z
	return height

# ------ Private Methods ----- #
func _init() -> void:
	rng.set_seed(1234) # This seed gives big waves!

func _ready() -> void:
	_ensure_material()
	map_scales.resize(len(parameters))
	RenderingServer.global_shader_parameter_set(&'water_color', water_color.srgb_to_linear())
	RenderingServer.global_shader_parameter_set(&'foam_color', foam_color.srgb_to_linear())
	_displacement_update_rate = 1.0 / maxf(float(displacement_updates_per_second), 1.0)
	if wave_generator:
		_kick_readback()

func _process(delta : float) -> void:
	# TODO: These should probably be the same update
	# Update waves once every 1.0/updates_per_second.
	if updates_per_second == 0 or time >= next_update_time:
		var target_update_delta := 1.0 / (updates_per_second + 1e-10)
		var update_delta := delta if updates_per_second == 0 else target_update_delta + (time - next_update_time)
		next_update_time = time + target_update_delta
		_update_water(update_delta)
	time += delta
	
	_accumulator += delta
	if _accumulator >= _displacement_update_rate:
		_accumulator -= _displacement_update_rate
		_kick_readback()

func _setup_wave_generator() -> void:
	if parameters.size() <= 0: return
	for param in parameters:
		param.should_generate_spectrum = true

	wave_generator = WaveGenerator.new()
	wave_generator.map_size = map_size
	wave_generator.init_gpu(maxi(2, parameters.size())) # FIXME: This is needed because my RenderContext API sucks...

	displacement_maps.texture_rd_rid = RID()
	normal_maps.texture_rd_rid = RID()
	displacement_maps.texture_rd_rid = wave_generator.descriptors[&'displacement_map'].rid
	normal_maps.texture_rd_rid = wave_generator.descriptors[&'normal_map'].rid

	RenderingServer.global_shader_parameter_set(&'num_cascades', parameters.size())
	RenderingServer.global_shader_parameter_set(&'displacements', displacement_maps)
	RenderingServer.global_shader_parameter_set(&'normals', normal_maps)

func _update_scales_uniform() -> void:
	map_scales.resize(len(parameters))
	for i in len(parameters):
		var params := parameters[i]
		var uv_scale := Vector2.ONE / params.tile_length
		map_scales[i] = Vector4(uv_scale.x, uv_scale.y, params.displacement_scale, params.normal_scale)
	
	_ensure_material()
	if water_material:
		water_material.set_shader_parameter(&'map_scales', map_scales)

func _update_water(delta : float) -> void:
	if parameters.is_empty():
		return
	if wave_generator == null:
		_setup_wave_generator()
	if wave_generator == null:
		return
	wave_generator.update(delta, parameters)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		displacement_maps.texture_rd_rid = RID()
		normal_maps.texture_rd_rid = RID()

func _ensure_material() -> void:
	if water_material:
		return
	water_material = ShaderMaterial.new()
	water_material.shader = WATER_SHADER
	water_material.render_priority = 1
	material_override = water_material
	var foam := _foam_noise()
	water_material.set_shader_parameter("foam_noise_tex", foam)
	water_material.set_shader_parameter("roughness", 0.1)
	water_material.set_shader_parameter("normal_strength", 1.15)
	water_material.set_shader_parameter("depth_color_consumption", Vector3(5.0, 14.0, 28.0))

func _foam_noise() -> ImageTexture:
	var res := 256
	var img := Image.create(res, res, false, Image.FORMAT_RGB8)
	for y in res:
		for x in res:
			var n := _noise(x, y) * 0.5 + _noise(x >> 1, y >> 1) * 0.3 + _noise(x >> 2, y >> 2) * 0.2
			img.set_pixel(x, y, Color(n, n, n))
	return ImageTexture.create_from_image(img)

func _noise(x: int, y: int) -> float:
	var n := (x * 374761393 + y * 668265263) & 2147483647
	n = (n ^ (n >> 13)) * 1274126177
	return float((n ^ (n >> 16)) & 65535) / 65535.0

func _kick_readback() -> void:
	if wave_generator == null or wave_generator.context == null:
		return
	if _read_pending:
		# Async copy never arrived (common on a software Vulkan device). Don't stay stuck.
		if Time.get_ticks_msec() - _read_started > 400:
			_read_pending = false
			_sync_readback()
		return
	var device: RenderingDevice = wave_generator.context.device
	var layers := maxi(parameters.size(), 1)
	if device and device.has_method("texture_get_data_async"):
		_read_layer = (_read_layer + 1) % layers
		_read_pending = true
		_read_started = Time.get_ticks_msec()
		var err: Error = device.texture_get_data_async(wave_generator.get_displacement_map_rid(0), _read_layer, _on_async_disp.bind(_read_layer))
		if err != OK:
			_read_pending = false
			_sync_readback()
		return
	_sync_readback()

func _on_async_disp(data: PackedByteArray, layer: int) -> void:
	_read_pending = false
	_store_layer(layer, data)

func _sync_readback() -> void:
	for i in parameters.size():
		while _imgs.size() <= i:
			_imgs.append(null)
		_imgs[i] = wave_generator.retrieve_displacement_map(i, _imgs[i])
		if _imgs[i]:
			_img_width = _imgs[i].get_width()
			_img_height = _imgs[i].get_height()

func _store_layer(layer: int, data: PackedByteArray) -> void:
	if data.is_empty() or map_size <= 0 or layer < 0:
		return
	var bytes_per_pixel := 8
	var layer_size := map_size * map_size * bytes_per_pixel
	var layer_data := data
	if data.size() > layer_size:
		var start := layer * layer_size
		if start + layer_size > data.size():
			start = 0
		layer_data = data.slice(start, start + layer_size)
	if layer_data.size() < layer_size:
		return
	var img := Image.create_from_data(map_size, map_size, false, Image.FORMAT_RGBAH, layer_data)
	img.convert(Image.FORMAT_RGBAF)
	while _imgs.size() <= layer:
		_imgs.append(null)
	_imgs[layer] = img
	_img_width = map_size
	_img_height = map_size

func _sample_displacement(cascade: int, uv: Vector2) -> Vector3:
	var img := _imgs[cascade]
	if img == null:
		return Vector3.ZERO
	uv.x = wrapf(uv.x, 0.0, 1.0)
	uv.y = wrapf(uv.y, 0.0, 1.0)
	var x: float = uv.x * float(_img_width - 1)
	var y: float = uv.y * float(_img_width - 1)
	var x0 := int(floor(x))
	var y0 := int(floor(y))
	var x1 = min(x0 + 1, _img_width - 1)
	var y1 = min(y0 + 1, _img_width - 1)
	var fx := x - float(x0)
	var fy := y - float(y0)
	var c00: Color = img.get_pixel(x0, y0)
	var c10: Color = img.get_pixel(x1, y0)
	var c01: Color = img.get_pixel(x0, y1)
	var c11: Color = img.get_pixel(x1, y1)
	
	# Bilinear interpolation
	var col_x0 := c00.lerp(c10, fx)
	var col_x1 := c01.lerp(c11, fx)
	var col := col_x0.lerp(col_x1, fy)
	
	return Vector3(col.r, col.g, col.b)
