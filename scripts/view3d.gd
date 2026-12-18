extends Node3D

## Top-down 3D picture. The boats keep sailing in 2D.

const Waves = preload("res://scripts/ocean_waves.gd")
const BED_SHADER := preload("res://shaders/seabed.gdshader")
const WATER_SCRIPT := preload("res://addons/ocean_waves/water.gd")
const CASCADE := preload("res://addons/ocean_waves/wave_cascade_parameters.gd")

var camera: Camera3D
var ocean: Node3D
var seabed: MeshInstance3D
var seabed_mat: ShaderMaterial
var sun: DirectionalLight3D
var foam: MeshInstance3D
var _ships: Dictionary = {}
var _shots: Dictionary = {}
var _fx: Dictionary = {}
var _bursts: Array = []
var camera_scale := 1.0
# 1.5 times the old 720 / 306 stand-off. Same 23° tilt, half again as much sea.
const CAM_HEIGHT := 1080.0
const CAM_BACK := 459.0
const ZOOM_MIN := 0.58
const ZOOM_MAX := 1.65
const ZOOM_STEP := 1.08
var _zoom := 1.0
var _zoom_target := 1.0

func _ready() -> void:
	add_to_group("view3d")
	name = "View3D"
	_environment()
	_sun()
	_camera()
	_seabed()
	_ocean()
	_foam_mesh()

func _environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.52, 0.78)
	sky_mat.sky_horizon_color = Color(0.7, 0.78, 0.84)
	sky_mat.ground_horizon_color = Color(0.4, 0.48, 0.52)
	sky_mat.ground_bottom_color = Color(0.1, 0.14, 0.16)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.000025
	env.fog_light_color = Color(0.62, 0.72, 0.8)
	env.fog_aerial_perspective = 0.04
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

func _sun() -> void:
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.05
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

func _seabed() -> void:
	var span := _sea_span()
	var subdiv := VisualSettings.bed_subdiv()
	var plane := PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Y
	plane.size = Vector2(span, span)
	plane.subdivide_width = subdiv
	plane.subdivide_depth = subdiv
	seabed = MeshInstance3D.new()
	seabed.mesh = plane
	seabed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seabed_mat = ShaderMaterial.new()
	seabed_mat.shader = BED_SHADER
	seabed.material_override = seabed_mat
	add_child(seabed)

func _ocean() -> void:
	if RenderingServer.get_rendering_device() == null:
		return
	var water: Node3D = WATER_SCRIPT.new()
	water.name = "FFTOcean"
	add_child(water)
	var q := clampi(VisualSettings.quality, 0, 2)
	water.map_size = 128 if q == 0 else (512 if q == 2 else 256)
	water.updates_per_second = 20.0 if q == 0 else (40.0 if q == 2 else 30.0)
	water.displacement_updates_per_second = 8 if q == 0 else 12
	# The clipmap is nested squares. Scaling it up made those squares larger
	# on screen. A single even grid has no block edge.
	water.scale = Vector3.ONE
	water.mesh = _sea_mesh(q)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.water_color = Color(0.015, 0.07, 0.09)
	water.foam_color = Color(0.93, 0.95, 0.92)
	water.parameters = _cascades(q)
	ocean = water
	Waves.bind_water(water)

func _sea_span() -> float:
	return 2200.0

func _sea_mesh(q: int) -> PlaneMesh:
	var span := _sea_span()
	# About 2 metres between vertices on the default. Coarser than that
	# aliases the wave map into a cell pattern.
	var subdiv := 640 if q == 0 else (1200 if q == 2 else 1000)
	var plane := PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Y
	plane.size = Vector2(span, span)
	plane.subdivide_width = subdiv
	plane.subdivide_depth = subdiv
	return plane

func _cascades(q: int) -> Array[WaveCascadeParameters]:
	# Tile length, displacement, swell, detail. Tiles stay larger than the
	# view so a cascade does not stamp a repeating patch across the frame.
	var specs := [
		[1200.0, 1.7, 0.9, 0.22],
		[420.0, 0.55, 0.35, 0.5],
		[160.0, 0.18, 0.12, 0.8],
		[70.0, 0.06, 0.04, 1.0],
	]
	var count := 2 if q == 0 else (4 if q == 2 else 3)
	var list: Array[WaveCascadeParameters] = []
	for i in count:
		var spec: Array = specs[i]
		var params := CASCADE.new() as WaveCascadeParameters
		params.tile_length = Vector2(float(spec[0]), float(spec[0]))
		params.displacement_scale = float(spec[1])
		params.normal_scale = 1.05
		params.swell = float(spec[2])
		params.detail = float(spec[3])
		params.spread = 0.32
		params.whitecap = 0.7
		params.foam_amount = 2.4
		params.wind_speed = 12.0
		params.fetch_length = 400.0
		list.append(params)
	return list

func _foam_mesh() -> void:
	foam = MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.9, 0.96, 0.97, 1.0)
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 2
	foam.material_override = mat
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(foam)

func _unhandled_input(event: InputEvent) -> void:
	if not _at_sea():
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_step_zoom(-1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_step_zoom(1.0)
	elif event is InputEventKey and event.pressed:
		var step := 0.45 if event.echo else 1.0
		if _zoom_key(event, false):
			_step_zoom(step)
		elif _zoom_key(event, true):
			_step_zoom(-step)

func _at_sea() -> bool:
	var game := get_tree().get_first_node_in_group("game")
	return game != null and int(game.state) == 1

func _zoom_key(event: InputEventKey, zoom_in: bool) -> bool:
	var key_a: int = KEY_EQUAL if zoom_in else KEY_MINUS
	var key_b: int = KEY_KP_ADD if zoom_in else KEY_KP_SUBTRACT
	return event.keycode == key_a or event.physical_keycode == key_a or event.key_label == key_a or event.keycode == key_b or event.physical_keycode == key_b or event.key_label == key_b

func _step_zoom(steps: float) -> void:
	_zoom_target = clampf(_zoom_target * pow(ZOOM_STEP, steps), ZOOM_MIN, ZOOM_MAX)
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	var game := get_tree().get_first_node_in_group("game")
	var wind := Vector2.RIGHT
	if game and "wind_to" in game:
		wind = game.wind_to
	Waves.advance(delta, wind)
	var seed_value := 1.0
	if game and "slot_seed" in game:
		seed_value = float(game.slot_seed)
	var focus := _focus_point()
	Waves.set_view(focus, seed_value)
	if seabed_mat:
		Waves.apply_bed(seabed_mat)
	_feed_wind(wind)
	_zoom = lerpf(_zoom, _zoom_target, 1.0 - exp(-delta * 7.0))
	if sun:
		sun.shadow_enabled = VisualSettings.shadows_on()
	_follow()
	_ships_tick()
	_shots_tick()
	_fx_tick()
	_hide_flat_particles()
	_foam_tick()

func _feed_wind(wind: Vector2) -> void:
	if ocean == null or not ("parameters" in ocean):
		return
	var game := get_tree().get_first_node_in_group("game")
	var strength := 0.9
	if game and "wind_strength" in game:
		strength = float(game.wind_strength)
	var degrees := rad_to_deg(atan2(wind.y, wind.x))
	var speed := lerpf(7.0, 16.0, clampf(strength, 0.0, 1.0))
	for params in ocean.parameters:
		if absf(float(params.wind_direction) - degrees) > 2.0:
			params.wind_direction = degrees
		if absf(float(params.wind_speed) - speed) > 0.6:
			params.wind_speed = speed

func _focus_point() -> Vector2:
	var player := get_tree().get_first_node_in_group("player")
	if player is Node2D:
		return (player as Node2D).global_position
	return Vector2.ZERO

func _follow() -> void:
	var focus := _focus_point()
	var shake := Vector2.ZERO
	var cam2d := get_viewport().get_camera_2d()
	if cam2d:
		shake = cam2d.offset
	var target := Vector3(focus.x + shake.x, 0.0, focus.y + shake.y)
	var pull := clampf(_zoom * camera_scale, ZOOM_MIN, ZOOM_MAX)
	camera.global_position = target + Vector3(0.0, CAM_HEIGHT * pull, CAM_BACK * pull)
	camera.look_at(target, Vector3(0, 0, -1))
	_match_flat_camera(target)
	# The mesh origin follows the boat. Shaders sample local.xz plus a wrapped
	# world phase, so the pattern stays nailed to the world and does not slide
	# with the camera.
	var origin := Vector3(focus.x, 0.0, focus.y)
	if ocean:
		ocean.global_position = origin
	if seabed:
		seabed.global_position = origin

func _match_flat_camera(target: Vector3) -> void:
	# 2D sprites (pickups) share this viewport. Match their scale to the sea
	# at the boat so a zoom does not leave them floating at the old size.
	var cam2d := get_viewport().get_camera_2d()
	if cam2d == null:
		return
	var dist := camera.global_position.distance_to(target)
	var view := get_viewport().get_visible_rect().size
	if view.y < 1.0:
		return
	var aspect := view.x / view.y
	var half := tan(deg_to_rad(camera.fov) * 0.5) * aspect
	var world_w := 2.0 * dist * half
	cam2d.zoom = Vector2.ONE * (view.x / world_w)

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
		mesh.radius = 0.7
		mesh.height = 16.0
	elif style == "ballista":
		mesh.radius = 0.85
		mesh.height = 12.0
	else:
		mesh.radius = 4.2
		mesh.height = 9.0
	ball.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if style == "cannon":
		mat.albedo_color = Color(1.0, 0.82, 0.35)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.72, 0.25)
		mat.emission_energy_multiplier = 2.4
	else:
		mat.albedo_color = Color(0.95, 0.78, 0.42)
		mat.emission_enabled = true
		mat.emission = Color(0.8, 0.5, 0.15)
		mat.emission_energy_multiplier = 1.2
	ball.material_override = mat
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	var streak := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.4, 2.4, 26.0 if style == "cannon" else 16.0)
	streak.mesh = box
	var streak_mat := StandardMaterial3D.new()
	streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak_mat.albedo_color = Color(1.0, 0.9, 0.55, 0.55)
	streak_mat.emission_enabled = true
	streak_mat.emission = Color(1.0, 0.75, 0.3)
	streak_mat.emission_energy_multiplier = 1.6
	streak.material_override = streak_mat
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(streak)
	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 5.5
	disc.bottom_radius = 5.5
	disc.height = 0.2
	shadow.mesh = disc
	var shade := StandardMaterial3D.new()
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.albedo_color = Color(0.01, 0.02, 0.04, 0.55)
	shadow.material_override = shade
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	return {"ball": ball, "streak": streak, "shadow": shadow}

func _place_shot(item: Dictionary, proj: Node2D) -> void:
	var life := float(proj.get("life"))
	var arc := sin(clampf(life * 3.2, 0.0, PI)) * 42.0
	var style := str(proj.get("style"))
	if style == "harpoon":
		arc *= 0.45
	elif style == "ballista":
		arc *= 0.7
	var at: Vector2 = proj.global_position
	var y := Waves.height_at(at.x, at.y)
	var ball: MeshInstance3D = item["ball"]
	var streak: MeshInstance3D = item["streak"]
	var shadow: MeshInstance3D = item["shadow"]
	ball.global_position = Vector3(at.x, y + arc + 2.0, at.y)
	streak.global_position = ball.global_position
	shadow.global_position = Vector3(at.x, y + 0.5, at.y)
	shadow.scale = Vector3(lerpf(0.45, 1.15, clampf(arc / 42.0, 0.0, 1.0)), 1.0, 1.0)
	var dir: Vector2 = proj.direction
	if dir.length() > 0.01:
		var aim := ball.global_position + Vector3(dir.x, 0, dir.y)
		ball.look_at(aim, Vector3.UP)
		streak.look_at(aim, Vector3.UP)

func _free_shot(item: Dictionary) -> void:
	if is_instance_valid(item["ball"]):
		item["ball"].queue_free()
	if is_instance_valid(item["streak"]):
		item["streak"].queue_free()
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
	mesh.radius = 10.0 * scale_mul
	mesh.height = 20.0 * scale_mul
	ball.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.92, 0.55, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.28)
	mat.emission_energy_multiplier = 3.0
	ball.material_override = mat
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	var pos := at.global_position
	var y := Waves.height_at(pos.x, pos.y)
	ball.global_position = Vector3(pos.x, y + 6.0, pos.y)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.82, 0.45)
	light.light_energy = 6.0 * scale_mul
	light.omni_range = 90.0 * scale_mul
	light.shadow_enabled = false
	light.position = ball.position
	add_child(light)
	var tween := create_tween()
	tween.tween_property(ball, "scale", Vector3.ONE * (3.2 * scale_mul), 0.16)
	tween.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.18)
	tween.parallel().tween_property(light, "light_energy", 0.0, 0.16)
	tween.finished.connect(func() -> void:
		if is_instance_valid(ball):
			ball.queue_free()
		if is_instance_valid(light):
			light.queue_free()
	)

func _make_fx(kind: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh: Mesh
	if kind == "smoke" or kind == "slick" or kind == "splinter":
		var puff := SphereMesh.new()
		puff.radius = 5.5 if kind == "smoke" else 4.0
		puff.height = 11.0 if kind == "smoke" else 8.0
		mesh = puff
	else:
		var ring := TorusMesh.new()
		ring.inner_radius = 2.4
		ring.outer_radius = 4.6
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
	var y := Waves.height_at(at.x, at.y)
	var mat := node.material_override as StandardMaterial3D
	if kind == "splash":
		node.global_position = Vector3(at.x, y + 1.2, at.y)
		node.scale = Vector3.ONE * lerpf(0.8, 6.5, t)
		if mat:
			mat.albedo_color = Color(0.92, 0.97, 0.99, (1.0 - t) * 0.9)
	elif kind == "smoke":
		node.global_position = Vector3(at.x, y + lerpf(4.0, 28.0, t), at.y)
		node.scale = Vector3.ONE * lerpf(1.1, 4.8, t)
		if mat:
			mat.albedo_color = Color(0.62, 0.6, 0.56, (1.0 - t) * 0.55)
	elif kind == "splinter":
		node.global_position = Vector3(at.x, y + lerpf(2.0, 12.0, t), at.y)
		node.scale = Vector3.ONE * lerpf(0.8, 3.4, t)
		if mat:
			mat.albedo_color = Color(0.78, 0.5, 0.22, 1.0 - t)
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
			var wide_a := float(a.width) * (0.55 + float(a.age) * 0.35)
			var wide_b := float(b.width) * (0.85 + float(b.age) * 0.9)
			var sink_a := -1.1 * float(a.strength) * (1.0 - float(a.age) / 3.6)
			var sink_b := -1.6 * float(b.strength) * fade
			_foam_quad(st, from, to, side, wide_a * 0.65, wide_b * 0.65, sink_a, sink_b, Color(0.9, 0.96, 0.97, clampf(fade * 0.55, 0.0, 0.4)))
			for sign_v in [-1.0, 1.0]:
				var sign := float(sign_v)
				var arm_a := 4.0 + float(a.age) * 36.0
				var arm_b := 4.0 + float(b.age) * 36.0
				var off_a: Vector2 = side * sign * arm_a
				var off_b: Vector2 = side * sign * arm_b
				var lift_a := 0.7 * float(a.strength) * (1.0 - float(a.age) / 3.6)
				var lift_b := 0.9 * float(b.strength) * fade
				_foam_quad(st, from + off_a, to + off_b, side, 1.4, 2.2, lift_a, lift_b, Color(0.88, 0.94, 0.96, clampf(fade * 0.4, 0.0, 0.28)))
			any = true
	_bow_waves(st)
	any = true
	if any:
		foam.mesh = st.commit()
	else:
		foam.mesh = null

func _bow_waves(st: SurfaceTool) -> void:
	for group_name in ["player", "enemy"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if not node is Node2D or not ("velocity" in node):
				continue
			var ship := node as Node2D
			var speed := float((ship.get("velocity") as Vector2).length())
			if speed < 24.0:
				continue
			var reach := 42.0
			if ship.has_method("length_stern"):
				reach = float(ship.call("length_stern"))
			var bow: Vector2 = ship.to_global(Vector2(0, -reach))
			var forward: Vector2 = -ship.global_transform.y
			var side := Vector2(-forward.y, forward.x)
			var push := clampf(speed / 90.0, 0.2, 1.8)
			var nose: Vector2 = bow + forward * (6.0 + speed * 0.06)
			var lift := 2.2 + push * 3.4
			for sign_v in [-1.0, 1.0]:
				var sign := float(sign_v)
				var inner: Vector2 = bow + side * sign * 3.0
				var outer: Vector2 = nose + side * sign * (8.0 + speed * 0.04)
				_foam_quad(st, inner, outer, side * sign, 1.5, 3.5 + push * 2.0, lift * 0.4, lift, Color(0.94, 0.98, 0.99, 0.55 * push))

func _foam_quad(st: SurfaceTool, a: Vector2, b: Vector2, side: Vector2, wide_a: float, wide_b: float, lift_a: float, lift_b: float, col: Color) -> void:
	var p1 := _foam_vert(a + side * wide_a, lift_a)
	var p2 := _foam_vert(b + side * wide_b, lift_b)
	var p3 := _foam_vert(b - side * wide_b, lift_b)
	var p4 := _foam_vert(a - side * wide_a, lift_a)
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
	return Vector3(at.x, Waves.height_at(at.x, at.y) + lift, at.y)
