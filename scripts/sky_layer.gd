extends Node2D

## Clouds sit above the ships. Their shadows are a separate multiply pass
## on the water and hulls, offset along the sun.

var _cloud_mat: ShaderMaterial
var _shade_mat: ShaderMaterial
var _time := 0.0

func _ready() -> void:
	var extent := Vector2(2200, 1500)
	_shade_mat = _sheet(extent, preload("res://shaders/cloud_shadow.gdshader"), 16)
	_cloud_mat = _sheet(extent, preload("res://shaders/clouds.gdshader"), 90)

func _sheet(extent: Vector2, shader: Shader, z: int) -> ShaderMaterial:
	var rect := ColorRect.new()
	rect.size = extent
	rect.position = -extent * 0.5
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = z
	var mat := ShaderMaterial.new()
	mat.shader = shader
	rect.material = mat
	add_child(rect)
	return mat

func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_2d()
	if camera:
		global_position = camera.global_position
	var wind := Vector2.RIGHT
	var game := get_tree().get_first_node_in_group("game")
	if game and "wind_to" in game:
		wind = game.wind_to
	var slide := Vector2.ZERO
	if camera:
		slide = camera.global_position * 0.00011
	slide += wind * _time * 0.0035
	var cover := VisualSettings.cloud_coverage()
	var detail := VisualSettings.detail()
	if _cloud_mat:
		_cloud_mat.set_shader_parameter("drift", slide)
		_cloud_mat.set_shader_parameter("coverage", cover)
		_cloud_mat.set_shader_parameter("detail", detail)
	if _shade_mat:
		_shade_mat.set_shader_parameter("drift", slide + VisualSettings.sun_dir() * 0.035)
		_shade_mat.set_shader_parameter("coverage", cover * 0.85)
		_shade_mat.set_shader_parameter("detail", detail)
