extends CanvasLayer

## Clouds sit above the 3D sea and the ships, under the HUD.
## The shader is unchanged. A full-screen rect keeps the same overhead read.

var _cloud_mat: ShaderMaterial
var _shade_mat: ShaderMaterial
var _time := 0.0

func _ready() -> void:
	layer = 0
	_shade_mat = _sheet(preload("res://shaders/cloud_shadow.gdshader"), 1)
	_cloud_mat = _sheet(preload("res://shaders/clouds.gdshader"), 2)

func _sheet(shader: Shader, z: int) -> ShaderMaterial:
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = z
	var mat := ShaderMaterial.new()
	mat.shader = shader
	rect.material = mat
	add_child(rect)
	return mat

func _process(delta: float) -> void:
	_time += delta
	var wind := Vector2.RIGHT
	var origin := Vector2.ZERO
	var game := get_tree().get_first_node_in_group("game")
	if game and "wind_to" in game:
		wind = game.wind_to
	var player := get_tree().get_first_node_in_group("player")
	if player is Node2D:
		origin = (player as Node2D).global_position
	var slide := origin * 0.00011 + wind * _time * 0.0035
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
