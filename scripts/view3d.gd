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
	var hostile := not bool(proj.get("from_player"))
	var root := Node3D.new()
	add_child(root)
	var body := MeshInstance3D.new()
	var trail := MeshInstance3D.new()
	var body_color := Color(1.0, 0.78, 0.32)
	var trail_color := Color(1.0, 0.62, 0.18, 0.8)
	var trail_len := 78.0
	var trail_thick := 11.0
	if hostile and style == "cannon":
		body_color = Color(1.0, 0.42, 0.18)
		trail_color = Color(1.0, 0.28, 0.1, 0.85)
	if style == "pop":
		body_color = Color(1.0, 0.97, 0.82)
		trail_color = Color(1.0, 0.92, 0.6, 0.85)
		trail_len = 52.0
		trail_thick = 6.5
		var ball := SphereMesh.new()
		ball.radius = 6.2
		ball.height = 12.4
		body.mesh = ball
	elif style == "ballista":
		body_color = Color(0.62, 0.4, 0.18)
		trail_color = Color(0.95, 0.88, 0.62, 0.7)
		trail_len = 28.0
		trail_thick = 3.4
		body.mesh = _shaft_mesh(2.1, 32.0)
		body.rotation.x = -PI * 0.5
		_bolt_head(root, Color(0.78, 0.8, 0.82))
	elif style == "harpoon":
		body_color = Color(0.9, 0.94, 0.97)
		trail_color = Color(0.78, 0.82, 0.86, 0.8)
		trail_len = 70.0
		trail_thick = 2.4
		var shaft := QuadMesh.new()
		shaft.size = Vector2(5.5, 48.0)
		body.mesh = shaft
		_barb(root)
	else:
		var ball := SphereMesh.new()
		ball.radius = 8.5
		ball.height = 17.0
		body.mesh = ball
	body.material_override = _glow_mat(body_color, 2.2 if style == "cannon" or style == "pop" else 0.4)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(body)
	if style == "harpoon":
		var rope := QuadMesh.new()
		rope.size = Vector2(trail_thick, trail_len)
		trail.mesh = rope
		trail.position = Vector3(0, -trail_len * 0.55, 0.1)
	else:
		var box := BoxMesh.new()
		box.size = Vector3(trail_thick, trail_thick, trail_len)
		trail.mesh = box
		trail.position = Vector3(0, 0, trail_len * 0.48)
	trail.material_override = _glow_mat(trail_color, 1.8)
	trail.name = "Trail"
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(trail)
	var light := OmniLight3D.new()
	light.light_color = body_color
	light.light_energy = 3.5 if style == "ballista" or style == "harpoon" else 8.0
	light.omni_range = 70.0
	light.shadow_enabled = false
	root.add_child(light)
	var shadow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 6.5
	disc.bottom_radius = 6.5
	disc.height = 0.2
	shadow.mesh = disc
	var shade := StandardMaterial3D.new()
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.albedo_color = Color(0.01, 0.02, 0.04, 0.5)
	shadow.material_override = shade
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	return {"root": root, "shadow": shadow, "style": style}

func _shaft_mesh(radius: float, length: float) -> CylinderMesh:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.15
	cyl.height = length
	return cyl

func _bolt_head(root: Node3D, color: Color) -> void:
	var head := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.1
	cone.bottom_radius = 3.4
	cone.height = 7.0
	head.mesh = cone
	head.material_override = _glow_mat(color, 0.3)
	head.rotation.x = -PI * 0.5
	head.position = Vector3(0, 0, -18.0)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(head)

func _barb(root: Node3D) -> void:
	var barb := MeshInstance3D.new()
	var head := QuadMesh.new()
	head.size = Vector2(18.0, 5.0)
	barb.mesh = head
	barb.material_override = _glow_mat(Color(0.95, 0.97, 1.0), 0.8)
	barb.position = Vector3(0, 22.0, 0.2)
	barb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(barb)

func _glow_mat(color: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b)
	mat.emission_energy_multiplier = energy
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = 10
	return mat

func _place_shot(item: Dictionary, proj: Node2D) -> void:
	var life := float(proj.get("life"))
	var style := str(item.get("style", proj.get("style")))
	var arc := sin(clampf(life * 3.2, 0.0, PI)) * 48.0
	if style == "harpoon":
		arc *= 0.4
	elif style == "ballista":
		arc *= 0.62
	elif style == "pop":
		arc *= 0.85
	var at: Vector2 = proj.global_position
	var y := Waves.height_at(at.x, at.y)
	var root: Node3D = item["root"]
	var shadow: MeshInstance3D = item["shadow"]
	root.global_position = Vector3(at.x, y + arc + 3.0, at.y)
	shadow.global_position = Vector3(at.x, y + 0.45, at.y)
	var spread := clampf(arc / 48.0, 0.0, 1.0)
	shadow.scale = Vector3(lerpf(0.55, 1.6, spread), 1.0, lerpf(0.55, 1.6, spread))
	var dir: Vector2 = proj.direction
	if dir.length() > 0.01:
		var shot3 := Vector3(dir.x, 0.0, dir.y).normalized()
		var view := (camera.global_position - root.global_position).normalized()
		var side := view.cross(shot3)
		if side.length() < 0.001:
			side = Vector3.RIGHT
		side = side.normalized()
		var along := side.cross(view).normalized()
		if style == "harpoon":
			# Quad lies in local XY. Face the camera, and run its length along the shot.
			root.basis = Basis(side, along, view)
		elif style == "ballista":
			root.basis = Basis(side, view, -along)
		else:
			root.look_at(root.global_position + shot3, Vector3.UP)
			var trail := root.get_node_or_null("Trail") as MeshInstance3D
			if trail and trail.mesh is BoxMesh:
				var length := (trail.mesh as BoxMesh).size.z
				trail.global_position = root.global_position - along * length * 0.42
				trail.global_basis = Basis(side, view, -along)

func _free_shot(item: Dictionary) -> void:
	if is_instance_valid(item["root"]):
		item["root"].queue_free()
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
			if not child.has_meta("quiet"):
				_burst(child as Node2D, float(child.scale.x))
		if not child is BattleFx:
			continue
		var id := child.get_instance_id()
		seen[id] = true
		if not _fx.has(id):
			_fx[id] = _make_fx(child)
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

func _make_fx(src: Node) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var kind := str(src.kind)
	var style := str(src.get("style"))
	var power := float(src.get("power")) if "power" in src else 1.0
	if kind == "flash":
		_build_flash(root, style, power)
	elif kind == "smoke":
		_build_smoke(root, power)
	elif kind == "splinter":
		_build_splinter(root, power)
	elif kind == "splash" or kind == "ram":
		_build_splash(root, power, kind == "ram")
		if kind == "ram":
			_build_splinter(root, power * 0.8)
	elif kind == "slick":
		_build_slick(root)
	else:
		_build_smoke(root, power)
	return root

func _build_flash(root: Node3D, style: String, power: float) -> void:
	var hot := Color(1.0, 0.62, 0.16, 0.95)
	var core := 26.0 * power
	var cone_len := 46.0 * power
	if style == "pop":
		hot = Color(1.0, 0.96, 0.7, 0.95)
		core = 16.0 * power
		cone_len = 28.0 * power
	elif style == "ballista":
		hot = Color(0.97, 0.94, 0.8, 0.85)
		core = 14.0 * power
		cone_len = 12.0 * power
	elif style == "harpoon":
		hot = Color(0.7, 0.9, 1.0, 0.92)
		core = 16.0 * power
		cone_len = 30.0 * power
	elif style == "ram":
		hot = Color(0.9, 0.96, 1.0, 0.9)
	var ball := _fx_mesh(SphereMesh.new(), hot, 3.5)
	(ball.mesh as SphereMesh).radius = core
	(ball.mesh as SphereMesh).height = core * 2.0
	root.add_child(ball)
	var cone := _fx_mesh(CylinderMesh.new(), hot, 2.4)
	var cyl := cone.mesh as CylinderMesh
	cyl.top_radius = core * 0.15
	cyl.bottom_radius = core * 0.55
	cyl.height = cone_len
	cone.rotation.x = -PI * 0.5
	cone.position = Vector3(0, 0, -cone_len * 0.45)
	root.add_child(cone)
	if style == "cannon" or style == "pop":
		var light := OmniLight3D.new()
		light.light_color = hot
		light.light_energy = 16.0 * power
		light.omni_range = 170.0 * power
		light.shadow_enabled = false
		light.set_meta("energy", light.light_energy)
		root.add_child(light)

func _build_smoke(root: Node3D, power: float) -> void:
	for i in 3:
		var puff := _fx_mesh(SphereMesh.new(), Color(0.62, 0.6, 0.56, 0.34), 0.0)
		var mesh := puff.mesh as SphereMesh
		mesh.radius = (7.0 + float(i) * 2.2) * power
		mesh.height = mesh.radius * 2.0
		var ang := float(i) * 2.1
		puff.position = Vector3(cos(ang) * 3.0, float(i) * 1.5, sin(ang) * 3.0)
		puff.set_meta("puff", i)
		root.add_child(puff)

func _build_splinter(root: Node3D, power: float) -> void:
	for i in 8:
		var chip := _fx_mesh(BoxMesh.new(), Color(0.72, 0.46, 0.22, 1.0), 0.2)
		var box := chip.mesh as BoxMesh
		box.size = Vector3(2.8, 0.8, 8.0) * (0.8 + power * 0.5)
		var dir := Vector3(cos(float(i) * 0.8), 0.65 + float(i % 3) * 0.25, sin(float(i) * 1.3)).normalized()
		chip.set_meta("fly", dir)
		root.add_child(chip)
	var spark := _fx_mesh(SphereMesh.new(), Color(1.0, 0.82, 0.35, 0.9), 2.5)
	var glow := spark.mesh as SphereMesh
	glow.radius = 8.0 * power
	glow.height = 16.0 * power
	spark.name = "Spark"
	root.add_child(spark)

func _build_splash(root: Node3D, power: float, wide: bool) -> void:
	var ring := _fx_mesh(TorusMesh.new(), Color(0.9, 0.97, 1.0, 0.85), 0.15)
	var torus := ring.mesh as TorusMesh
	torus.inner_radius = 6.0
	torus.outer_radius = 12.0
	ring.name = "Ring"
	root.add_child(ring)
	var column := _fx_mesh(CylinderMesh.new(), Color(0.86, 0.95, 0.98, 0.72), 0.2)
	var cyl := column.mesh as CylinderMesh
	cyl.top_radius = 5.0 if not wide else 12.0
	cyl.bottom_radius = 16.0 if not wide else 28.0
	cyl.height = 52.0 * power
	column.name = "Column"
	column.position = Vector3(0, cyl.height * 0.5, 0)
	root.add_child(column)
	for i in 6:
		var drop := _fx_mesh(SphereMesh.new(), Color(0.92, 0.98, 1.0, 0.8), 0.1)
		var mesh := drop.mesh as SphereMesh
		mesh.radius = 3.6
		mesh.height = 7.2
		var ang := float(i) / 6.0 * TAU
		drop.set_meta("fly", Vector3(cos(ang), 1.0, sin(ang)).normalized())
		drop.name = "Drop"
		root.add_child(drop)

func _build_slick(root: Node3D) -> void:
	var disc := _fx_mesh(CylinderMesh.new(), Color(0.03, 0.04, 0.05, 0.45), 0.0)
	var cyl := disc.mesh as CylinderMesh
	cyl.top_radius = 8.0
	cyl.bottom_radius = 8.0
	cyl.height = 0.4
	disc.name = "Slick"
	root.add_child(disc)

func _fx_mesh(mesh: Mesh, color: Color, energy: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var mat := _glow_mat(color, energy)
	node.material_override = mat
	node.set_meta("tint", color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _place_fx(root: Node3D, src: Node2D) -> void:
	var kind := str(src.kind)
	var t := clampf(float(src.age) / maxf(float(src.life), 0.01), 0.0, 1.0)
	var at: Vector2 = src.global_position
	var y := Waves.height_at(at.x, at.y)
	var power := float(src.get("power")) if "power" in src else 1.0
	root.global_position = Vector3(at.x, y + 0.6, at.y)
	root.scale = Vector3.ONE
	if kind == "flash":
		var dir: Vector2 = src.dir if "dir" in src else Vector2.UP
		if dir.length() > 0.05:
			root.look_at(root.global_position + Vector3(dir.x, 0.15, dir.y), Vector3.UP)
		var punch := lerpf(1.0, 1.45, clampf(t * 2.4, 0.0, 1.0))
		root.scale = Vector3.ONE * punch
		_fade_fx(root, clampf(1.15 - t * 1.25, 0.0, 1.0))
	elif kind == "smoke":
		root.global_position.y = y + lerpf(3.0, 22.0, t)
		root.scale = Vector3.ONE * lerpf(0.85, 2.4, t)
		_fade_fx(root, (1.0 - t) * 0.8)
	elif kind == "splinter":
		_fly_bits(root, t, 26.0 * power)
		_fade_fx(root, 1.0 - t)
	elif kind == "splash" or kind == "ram":
		_place_splash(root, t, power, kind == "ram")
	else:
		var slick := root.get_node_or_null("Slick") as MeshInstance3D
		if slick:
			slick.scale = Vector3(lerpf(1.0, 4.2, t), 1.0, lerpf(0.7, 2.4, t))
			_tint_mesh(slick, Color(0.03, 0.04, 0.05, (1.0 - t) * 0.5))

func _place_splash(root: Node3D, t: float, power: float, wide: bool) -> void:
	var ring := root.get_node_or_null("Ring") as MeshInstance3D
	if ring:
		var grow := lerpf(1.4, 9.0 * power, t)
		if wide:
			grow *= 1.35
		ring.scale = Vector3(grow, 1.0, grow)
		_tint_mesh(ring, Color(0.9, 0.97, 1.0, (1.0 - t) * 0.8))
	var column := root.get_node_or_null("Column") as MeshInstance3D
	if column:
		var rise := sin(clampf(t, 0.0, 1.0) * PI)
		column.scale = Vector3(lerpf(1.0, 0.45, t), rise, lerpf(1.0, 0.45, t))
		column.position.y = 24.0 * power * rise
		_tint_mesh(column, Color(0.88, 0.96, 1.0, rise * 0.75))
	for child in root.get_children():
		if child is MeshInstance3D and child.name == "Drop":
			var fly: Vector3 = child.get_meta("fly", Vector3.UP)
			var hop := sin(clampf(t, 0.0, 1.0) * PI)
			child.position = Vector3(fly.x * t * 36.0 * power, hop * 42.0 * power, fly.z * t * 36.0 * power)
			_tint_mesh(child, Color(0.92, 0.98, 1.0, (1.0 - t) * 0.85))
		elif child is MeshInstance3D and child.has_meta("fly"):
			var chip_dir: Vector3 = child.get_meta("fly")
			child.position = chip_dir * t * 22.0 * power
			child.rotation.y = t * 6.0
			_tint_mesh(child, Color(0.72, 0.46, 0.22, 1.0 - t))
		elif child is MeshInstance3D and child.name == "Spark":
			child.scale = Vector3.ONE * lerpf(1.3, 0.15, t)
			_tint_mesh(child, Color(1.0, 0.82, 0.35, (1.0 - t) * 0.9))

func _fly_bits(root: Node3D, t: float, reach: float) -> void:
	for child in root.get_children():
		if child is MeshInstance3D and child.has_meta("fly"):
			var fly: Vector3 = child.get_meta("fly")
			child.position = fly * t * reach
			child.rotation.y = t * 7.0
		elif child is MeshInstance3D and child.name == "Spark":
			child.scale = Vector3.ONE * lerpf(1.4, 0.2, t)

func _fade_fx(root: Node3D, alpha: float) -> void:
	for child in root.get_children():
		if child is MeshInstance3D:
			var tint: Color = child.get_meta("tint", Color.WHITE)
			_tint_mesh(child, Color(tint.r, tint.g, tint.b, tint.a * alpha))
		elif child is OmniLight3D:
			child.light_energy = float(child.get_meta("energy", 8.0)) * alpha

func _tint_mesh(node: MeshInstance3D, color: Color) -> void:
	var mat := node.material_override as StandardMaterial3D
	if mat:
		mat.albedo_color = color
		mat.emission = Color(color.r, color.g, color.b)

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
