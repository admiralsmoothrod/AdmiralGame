extends Node3D

## Top-down 3D picture. The boats keep sailing in 2D.

const Waves = preload("res://scripts/ocean_waves.gd")
const OCEAN_SHADER := preload("res://shaders/ocean.gdshader")

var camera: Camera3D
var ocean: MeshInstance3D
var ocean_mat: ShaderMaterial
var sun: DirectionalLight3D
var foam: MeshInstance3D
var _ships: Dictionary = {}
var _shots: Dictionary = {}
var _fx: Dictionary = {}
var _bursts: Array = []
var camera_scale := 1.0

func _ready() -> void:
	add_to_group("view3d")
	name = "View3D"
	_environment()
	_sun()
	_camera()
	_ocean()
	_foam_mesh()

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.63, 0.75, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.66, 0.74)
	env.ambient_light_energy = 0.62
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.00022
	env.fog_light_color = Color(0.66, 0.76, 0.84)
	env.fog_aerial_perspective = 0.35
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

func _sun() -> void:
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.35
	sun.shadow_enabled = VisualSettings.shadows_on()
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 2200.0
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 1.2
	var ray := Vector3(0.48, -1.2, 0.68).normalized()
	sun.rotation = Basis.looking_at(ray, Vector3.UP).get_euler()
	add_child(sun)

func _camera() -> void:
	camera = Camera3D.new()
	camera.fov = 22.0
	camera.near = 1.0
	camera.far = 8000.0
	camera.current = true
	add_child(camera)
	if VisualSettings.quality > 0:
		get_viewport().msaa_3d = Viewport.MSAA_2X if VisualSettings.quality == 1 else Viewport.MSAA_4X

func _ocean() -> void:
	var subdiv := VisualSettings.ocean_subdiv()
	var span := VisualSettings.ocean_size()
	var plane := PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Y
	plane.size = Vector2(span, span)
	plane.subdivide_width = subdiv
	plane.subdivide_depth = subdiv
	ocean = MeshInstance3D.new()
	ocean.mesh = plane
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ocean_mat = ShaderMaterial.new()
	ocean_mat.shader = OCEAN_SHADER
	ocean_mat.set_shader_parameter("detail_a", Waves.detail_normal(3))
	ocean_mat.set_shader_parameter("detail_b", Waves.detail_normal(11))
	var sun_to := -Vector3(0.48, -1.2, 0.68).normalized()
	ocean_mat.set_shader_parameter("sun_dir", sun_to)
	ocean.material_override = ocean_mat
	add_child(ocean)

func _foam_mesh() -> void:
	foam = MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.9, 0.96, 0.97, 1.0)
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	foam.material_override = mat
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(foam)

func _process(delta: float) -> void:
	var game := get_tree().get_first_node_in_group("game")
	var wind := Vector2.RIGHT
	if game and "wind_to" in game:
		wind = game.wind_to
	Waves.advance(delta, wind)
	if ocean_mat:
		Waves.apply(ocean_mat)
	if sun:
		sun.shadow_enabled = VisualSettings.shadows_on()
	_follow()
	_ships_tick()
	_shots_tick()
	_fx_tick()
	_hide_flat_particles()
	_foam_tick()

func _follow() -> void:
	var focus := Vector2.ZERO
	var player := get_tree().get_first_node_in_group("player")
	if player is Node2D:
		focus = (player as Node2D).global_position
	var shake := Vector2.ZERO
	var cam2d := get_viewport().get_camera_2d()
	if cam2d:
		shake = cam2d.offset
	var target := Vector3(focus.x + shake.x, 0.0, focus.y + shake.y)
	var pull := clampf(camera_scale, 0.35, 1.6)
	camera.global_position = target + Vector3(0.0, 1500.0 * pull, 640.0 * pull)
	camera.look_at(target, Vector3(0, 0, -1))
	if ocean:
		ocean.global_position = Vector3(target.x, 0.0, target.z)

func _ships_tick() -> void:
	var seen := {}
	for group_name in ["player", "enemy"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if not node is Node2D:
				continue
			var id := node.get_instance_id()
			seen[id] = true
			if not _ships.has(id):
				var visual := preload("res://scripts/ship_visual.gd").new()
				add_child(visual)
				visual.bind(node)
				_ships[id] = visual
	var gone: Array = []
	for id in _ships.keys():
		if not seen.has(id):
			gone.append(id)
	for id in gone:
		var visual: Node = _ships[id]
		if is_instance_valid(visual):
			visual.queue_free()
		_ships.erase(id)

func _shots_tick() -> void:
	var seen := {}
	var host := get_tree().get_first_node_in_group("entities")
	if host == null:
		return
	for child in host.get_children():
		if not ("direction" in child) or not child is Node2D:
			continue
		var id := child.get_instance_id()
		seen[id] = true
		if not _shots.has(id):
			_shots[id] = _make_shot(child)
		_place_shot(_shots[id], child)
	var gone: Array = []
	for id in _shots.keys():
		if not seen.has(id):
			gone.append(id)
	for id in gone:
		_free_shot(_shots[id])
		_shots.erase(id)

func _make_shot(proj: Node) -> Dictionary:
	var style := str(proj.get("style"))
	var ball := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	if style == "harpoon":
		mesh.radius = 0.45
		mesh.height = 8.0
	elif style == "ballista":
		mesh.radius = 0.55
		mesh.height = 6.0
	else:
		mesh.radius = 1.5
		mesh.height = 3.0
	ball.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.08, 0.09) if style == "cannon" else Color(0.55, 0.4, 0.22)
	mat.metallic = 0.4 if style == "cannon" else 0.0
	mat.roughness = 0.35
	ball.material_override = mat
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(ball)
	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 2.2
	disc.bottom_radius = 2.2
	disc.height = 0.15
	shadow.mesh = disc
	var shade := StandardMaterial3D.new()
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.albedo_color = Color(0.02, 0.03, 0.05, 0.35)
	shadow.material_override = shade
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	return {"ball": ball, "shadow": shadow}

func _place_shot(item: Dictionary, proj: Node2D) -> void:
	var life := float(proj.get("life"))
	var arc := sin(clampf(life * 3.2, 0.0, PI)) * 26.0
	var style := str(proj.get("style"))
	if style == "harpoon":
		arc *= 0.45
	elif style == "ballista":
		arc *= 0.7
	var at: Vector2 = proj.global_position
	var y := Waves.height(at.x, at.y)
	var ball: MeshInstance3D = item["ball"]
	var shadow: MeshInstance3D = item["shadow"]
	ball.global_position = Vector3(at.x, y + arc + 1.5, at.y)
	shadow.global_position = Vector3(at.x, y + 0.4, at.y)
	var dir: Vector2 = proj.direction
	if dir.length() > 0.01 and style != "cannon":
		ball.look_at(ball.global_position + Vector3(dir.x, 0, dir.y), Vector3.UP)

func _free_shot(item: Dictionary) -> void:
	if is_instance_valid(item["ball"]):
		item["ball"].queue_free()
	if is_instance_valid(item["shadow"]):
		item["shadow"].queue_free()

func _fx_tick() -> void:
	var host := get_tree().get_first_node_in_group("entities")
	if host == null:
		return
	var seen := {}
	for child in host.get_children():
		if child is GPUParticles2D and not _bursts.has(child.get_instance_id()):
			_bursts.append(child.get_instance_id())
			_burst(child as Node2D, float(child.scale.x))
		if not child is BattleFx:
			continue
		var id := child.get_instance_id()
		seen[id] = true
		if not _fx.has(id):
			_fx[id] = _make_fx(str(child.kind))
		_place_fx(_fx[id], child)
	var gone: Array = []
	for id in _fx.keys():
		if not seen.has(id):
			gone.append(id)
	for id in gone:
		var node: Node = _fx[id]
		if is_instance_valid(node):
			node.queue_free()
		_fx.erase(id)

func _burst(at: Node2D, scale_mul: float) -> void:
	var ball := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 6.0 * scale_mul
	mesh.height = 12.0 * scale_mul
	ball.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.72, 0.35, 0.8)
	ball.material_override = mat
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	var pos := at.global_position
	ball.global_position = Vector3(pos.x, Waves.height(pos.x, pos.y) + 4.0, pos.y)
	var tween := create_tween()
	tween.tween_property(ball, "scale", Vector3.ONE * (2.4 * scale_mul), 0.45)
	tween.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tween.finished.connect(func() -> void:
		if is_instance_valid(ball):
			ball.queue_free()
	)

func _make_fx(kind: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh: Mesh
	if kind == "smoke" or kind == "slick" or kind == "splinter":
		var puff := SphereMesh.new()
		puff.radius = 3.0
		puff.height = 6.0
		mesh = puff
	else:
		var ring := TorusMesh.new()
		ring.inner_radius = 1.2
		ring.outer_radius = 2.2
		mesh = ring
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.9, 0.96, 0.98, 0.7)
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _place_fx(node: MeshInstance3D, src: Node2D) -> void:
	var kind := str(src.kind)
	var t := clampf(float(src.age) / maxf(float(src.life), 0.01), 0.0, 1.0)
	var at: Vector2 = src.global_position
	var y := Waves.height(at.x, at.y)
	var mat := node.material_override as StandardMaterial3D
	if kind == "splash":
		node.global_position = Vector3(at.x, y + 0.6, at.y)
		node.scale = Vector3.ONE * lerpf(0.4, 3.2, t)
		if mat:
			mat.albedo_color = Color(0.9, 0.96, 0.98, (1.0 - t) * 0.75)
	elif kind == "smoke":
		node.global_position = Vector3(at.x, y + lerpf(2.0, 14.0, t), at.y)
		node.scale = Vector3.ONE * lerpf(0.6, 2.4, t)
		if mat:
			mat.albedo_color = Color(0.7, 0.68, 0.64, (1.0 - t) * 0.4)
	elif kind == "splinter":
		node.global_position = Vector3(at.x, y + lerpf(1.0, 6.0, t), at.y)
		node.scale = Vector3.ONE * lerpf(0.4, 1.6, t)
		if mat:
			mat.albedo_color = Color(0.72, 0.48, 0.24, 1.0 - t)
	else:
		node.global_position = Vector3(at.x, y + 0.3, at.y)
		node.scale = Vector3(lerpf(1.0, 4.0, t), 0.15, lerpf(0.6, 2.2, t))
		if mat:
			mat.albedo_color = Color(0.03, 0.04, 0.05, (1.0 - t) * 0.5)

func _hide_flat_particles() -> void:
	var host := get_tree().get_first_node_in_group("entities")
	if host == null:
		return
	for child in host.get_children():
		if child is GPUParticles2D and child.visible:
			child.visible = false

func _foam_tick() -> void:
	var ribbon := get_tree().get_first_node_in_group("wake")
	if ribbon == null:
		var game := get_tree().get_first_node_in_group("game")
		if game:
			ribbon = game.get_node_or_null("World/WakeRibbon")
	if ribbon == null or not ("trails" in ribbon):
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for id in ribbon.trails.keys():
		var points: Array = ribbon.trails[id]
		for i in range(1, points.size()):
			var a: Dictionary = points[i - 1]
			var b: Dictionary = points[i]
			var from: Vector2 = a.at
			var to: Vector2 = b.at
			var travel := to - from
			if travel.length_squared() < 1.0:
				continue
			var side := Vector2(-travel.y, travel.x).normalized()
			var fade := (1.0 - float(b.age) / 3.6) * float(b.strength)
			var wide_a := float(a.width) * (0.7 + float(a.age) * 0.45)
			var wide_b := float(b.width) * (0.7 + float(b.age) * 0.8)
			_foam_quad(st, from, to, side, wide_a, wide_b, fade)
			for sign_v in [-1.0, 1.0]:
				var sign := float(sign_v)
				var off_a: Vector2 = side * sign * (8.0 + float(a.age) * 11.0)
				var off_b: Vector2 = side * sign * (8.0 + float(b.age) * 11.0)
				_foam_quad(st, from + off_a, to + off_b, side, 2.2, 3.4, fade * 0.55)
			any = true
	if any:
		foam.mesh = st.commit()
	else:
		foam.mesh = null

func _foam_quad(st: SurfaceTool, a: Vector2, b: Vector2, side: Vector2, wide_a: float, wide_b: float, fade: float) -> void:
	var lift := 0.55
	var col := Color(0.9, 0.96, 0.97, clampf(fade, 0.0, 0.7))
	var p1 := _foam_vert(a + side * wide_a, lift)
	var p2 := _foam_vert(b + side * wide_b, lift)
	var p3 := _foam_vert(b - side * wide_b, lift)
	var p4 := _foam_vert(a - side * wide_a, lift)
	st.set_color(col)
	st.add_vertex(p1)
	st.set_color(col)
	st.add_vertex(p2)
	st.set_color(col)
	st.add_vertex(p3)
	st.set_color(col)
	st.add_vertex(p1)
	st.set_color(col)
	st.add_vertex(p3)
	st.set_color(col)
	st.add_vertex(p4)

func _foam_vert(at: Vector2, lift: float) -> Vector3:
	return Vector3(at.x, Waves.height(at.x, at.y) + lift, at.y)
