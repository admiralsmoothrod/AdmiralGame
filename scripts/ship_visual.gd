extends Node3D

## Procedural hull for one ship. Gameplay stays on the CharacterBody2D.
## Bow is local -Z, which is screen-up when the camera looks along -Z.

const Waves = preload("res://scripts/ocean_waves.gd")

const PROFILES := {
	"cutter": {"bow": 0.24, "stern": 0.16, "deck": 1.0, "keel": 1.0, "masts": [0.04], "sail": 0.95, "castle": 0.0, "ram": 0.0, "rake": 0.08},
	"skiff": {"bow": 0.12, "stern": 0.06, "deck": 0.82, "keel": 0.65, "masts": [0.0], "sail": 0.62, "castle": 0.0, "ram": 0.0, "rake": 0.02},
	"galley": {"bow": 0.36, "stern": 0.1, "deck": 0.7, "keel": 0.55, "masts": [-0.02], "sail": 0.7, "castle": 0.0, "ram": 1.0, "rake": 0.0},
	"harpooner": {"bow": 0.3, "stern": 0.14, "deck": 0.95, "keel": 0.9, "masts": [0.1], "sail": 0.78, "castle": 0.0, "ram": 0.0, "rake": 0.12},
	"sloop": {"bow": 0.28, "stern": 0.18, "deck": 1.05, "keel": 1.15, "masts": [-0.16, 0.2], "sail": 1.2, "castle": 0.0, "ram": 0.0, "rake": 0.16},
	"enemy_chaser": {"bow": 0.32, "stern": 0.2, "deck": 0.78, "keel": 0.85, "masts": [-0.1], "sail": 1.08, "castle": 0.0, "ram": 0.0, "rake": 0.2},
	"enemy_gunner": {"bow": 0.14, "stern": 0.1, "deck": 1.15, "keel": 0.9, "masts": [-0.04, 0.18], "sail": 0.82, "castle": 0.2, "ram": 0.0, "rake": 0.04},
	"enemy_tank": {"bow": 0.08, "stern": 0.06, "deck": 1.5, "keel": 0.7, "masts": [0.02], "sail": 0.55, "castle": 0.35, "ram": 0.0, "rake": 0.0},
	"enemy_boss": {"bow": 0.18, "stern": 0.08, "deck": 1.35, "keel": 0.85, "masts": [-0.2, 0.0, 0.22], "sail": 1.0, "castle": 0.55, "ram": 0.7, "rake": 0.06},
}

var body: Node2D
var length := 96.0
var beam := 28.0
var profile_id := "cutter"
var oared := false
var wood := Color(0.42, 0.26, 0.13)
var hull_mat: StandardMaterial3D
var deck_mat: StandardMaterial3D
var sail_nodes: Array[MeshInstance3D] = []
var oar_pivots: Array[Node3D] = []
var bar_fill: MeshInstance3D
var mark_mesh: MeshInstance3D
var _prev_yaw := 0.0
var _spec: Dictionary = {}
var _buoy_ready := false
var _buoy_y := 0.0
var _buoy_pitch := 0.0
var _buoy_roll := 0.0

func bind(target: Node2D) -> void:
	body = target
	_read_shape()
	_build()

func _read_shape() -> void:
	profile_id = "cutter"
	var art = body.get_node_or_null("HullArt")
	if art and "profile" in art:
		profile_id = str(art.profile)
	if body.get("hull") != null:
		var hull = body.hull
		length = float(hull.length)
		beam = float(hull.beam)
		wood = hull.hull_color
		oared = hull.propulsion == "oar"
		profile_id = str(hull.hull_id)
	elif art:
		length = float(art.length)
		beam = float(art.beam)
		wood = art.wood
		oared = bool(art.oared)
	if not PROFILES.has(profile_id):
		profile_id = "cutter"
	_spec = PROFILES[profile_id]

func _build() -> void:
	hull_mat = _mat(wood, 0.72)
	hull_mat.vertex_color_use_as_albedo = true
	deck_mat = _mat(Color.WHITE, 0.8)
	deck_mat.vertex_color_use_as_albedo = true
	var hull := MeshInstance3D.new()
	hull.mesh = _hull_mesh()
	hull.material_override = hull_mat
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(hull)
	var deck := MeshInstance3D.new()
	deck.mesh = _deck_mesh()
	deck.material_override = deck_mat
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(deck)
	_rails()
	_contact_shadow()
	_masts()
	_weapons()
	_oars()
	_status()
	if float(_spec["ram"]) > 0.0:
		_ram()
	if float(_spec["castle"]) > 0.0:
		_castle()

func _contact_shadow() -> void:
	var shade := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.25
	shade.mesh = disc
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.02, 0.05, 0.07, 0.38)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shade.material_override = mat
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.position = Vector3(0.0, 0.2, 0.0)
	shade.scale = Vector3(beam * 0.55, 1.0, length * 0.38)
	add_child(shade)

func _mat(color: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = 0.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	return mat

func _half(t: float) -> float:
	var bow := smoothstep(0.0, float(_spec["bow"]), t)
	var stern := smoothstep(0.0, float(_spec["stern"]), 1.0 - t)
	var belly := sin(clampf(t, 0.0, 1.0) * PI)
	return bow * stern * lerpf(0.62, 1.0, belly)

func _deck_y(t: float) -> float:
	var sheer := lerpf(0.85, 1.15, sin(t * PI))
	var castle := 0.0
	if t > 0.72:
		castle = float(_spec["castle"]) * smoothstep(0.72, 1.0, t) * beam * 0.35
	return beam * 0.16 * float(_spec["deck"]) * sheer + castle

func _keel_y(t: float) -> float:
	var mid := sin(clampf(t, 0.0, 1.0) * PI)
	return -beam * 0.22 * float(_spec["keel"]) * lerpf(0.35, 1.0, mid)

func _section(t: float) -> PackedVector3Array:
	var z := lerpf(-length * 0.5, length * 0.5, t)
	var half := beam * 0.5 * _half(t)
	var deck := _deck_y(t)
	var keel := _keel_y(t)
	var around := 9
	var ring := PackedVector3Array()
	for j in around:
		var u := float(j) / float(around - 1)
		var ang := lerpf(PI, TAU, u)
		var x := cos(ang) * half
		var y := sin(ang) * (deck - keel) + deck
		ring.append(Vector3(x, y, z))
	return ring

func _hull_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 18
	var prev := _section(0.0)
	for i in range(1, rings):
		var t := float(i) / float(rings - 1)
		var ring := _section(t)
		var seam := 0.78 if i % 2 == 0 else 1.0
		for j in prev.size() - 1:
			var a: Vector3 = prev[j]
			var b: Vector3 = prev[j + 1]
			var c: Vector3 = ring[j + 1]
			var d: Vector3 = ring[j]
			_tri(st, a, d, b, seam)
			_tri(st, b, d, c, seam * 0.94)
		prev = ring
	st.generate_normals()
	return st.commit()

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, shade: float) -> void:
	var col := Color(wood.r * shade, wood.g * shade, wood.b * shade)
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)

func _deck_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 18
	var prev := _section(0.0)
	for i in range(1, rings):
		var t := float(i) / float(rings - 1)
		var ring := _section(t)
		var port_a: Vector3 = prev[0] + Vector3(0, 0.15, 0)
		var star_a: Vector3 = prev[prev.size() - 1] + Vector3(0, 0.15, 0)
		var port_b: Vector3 = ring[0] + Vector3(0, 0.15, 0)
		var star_b: Vector3 = ring[ring.size() - 1] + Vector3(0, 0.15, 0)
		var plank := 0.72 if i % 2 == 0 else 1.05
		_tri(st, port_a, star_a, port_b, plank)
		_tri(st, star_a, star_b, port_b, plank * 0.94)
		prev = ring
	st.generate_normals()
	return st.commit()

func _rails() -> void:
	var mat := _mat(wood.darkened(0.28), 0.55)
	for side_v in [-1.0, 1.0]:
		var side := float(side_v)
		var rail := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.15, 1.35, length * 0.72)
		rail.mesh = box
		rail.material_override = mat
		var x := beam * 0.46 * side
		rail.position = Vector3(x, _deck_y(0.5) + 0.7, length * 0.02)
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(rail)

func _masts() -> void:
	var masts: Array = _spec["masts"]
	var sail_mat := _mat(Color(0.93, 0.91, 0.82), 0.88)
	sail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sail_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	sail_mat.emission_enabled = true
	sail_mat.emission = Color(0.35, 0.32, 0.24)
	sail_mat.emission_energy_multiplier = 0.35
	var canvas: Texture2D = load("res://assets/textures/canvas.png")
	if canvas:
		sail_mat.albedo_texture = canvas
	var wood_tex: Texture2D = load("res://assets/textures/wood.png")
	var spar := _mat(wood.darkened(0.35), 0.55)
	if wood_tex:
		spar.albedo_texture = wood_tex
	for index in masts.size():
		var along: float = masts[index]
		var z := along * length * 0.5
		var foot := _deck_y(clampf(along * 0.5 + 0.5, 0.0, 1.0))
		var mast_h := length * (0.62 if index == 0 else 0.48) * float(_spec["sail"])
		var mast := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.35
		cyl.bottom_radius = 0.55
		cyl.height = mast_h
		mast.mesh = cyl
		mast.material_override = spar
		mast.position = Vector3(0, foot + mast_h * 0.5, z)
		mast.rotation.z = -float(_spec["rake"])
		mast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mast)
		var yard := MeshInstance3D.new()
		var yard_mesh := BoxMesh.new()
		var yard_w := beam * (1.15 if index == 0 else 0.85) * float(_spec["sail"])
		yard_mesh.size = Vector3(yard_w, 0.45, 0.45)
		yard.mesh = yard_mesh
		yard.material_override = spar
		yard.position = Vector3(0, foot + mast_h * 0.72, z)
		add_child(yard)
		var sail := MeshInstance3D.new()
		sail.mesh = _sail_mesh(yard_w * 0.9, length * (0.42 if index == 0 else 0.3))
		sail.material_override = sail_mat
		sail.position = Vector3(0, foot + mast_h * 0.7, z)
		sail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(sail)
		sail_nodes.append(sail)
		_stay(Vector3(0, foot + mast_h, z), Vector3(-beam * 0.42, foot, z + length * 0.12), spar)
		_stay(Vector3(0, foot + mast_h, z), Vector3(beam * 0.42, foot, z + length * 0.12), spar)

func _sail_mesh(width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 6
	var rows := 4
	for r in rows:
		for c in cols:
			var u0 := float(c) / float(cols)
			var u1 := float(c + 1) / float(cols)
			var v0 := float(r) / float(rows)
			var v1 := float(r + 1) / float(rows)
			var p00 := _sail_point(u0, v0, width, height)
			var p10 := _sail_point(u1, v0, width, height)
			var p01 := _sail_point(u0, v1, width, height)
			var p11 := _sail_point(u1, v1, width, height)
			st.add_vertex(p00)
			st.add_vertex(p10)
			st.add_vertex(p11)
			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p01)
	st.generate_normals()
	return st.commit()

func _sail_point(u: float, v: float, width: float, depth: float) -> Vector3:
	var x := (u - 0.5) * width
	var z := (v - 0.55) * depth
	var arch := sin(u * PI) * sin(clampf(v, 0.0, 1.0) * PI) * minf(width, depth) * 0.18
	return Vector3(x, arch, z)

func _stay(a: Vector3, b: Vector3, mat: Material) -> void:
	var span := b - a
	if span.length() < 0.01:
		return
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.18, span.length(), 0.18)
	node.mesh = box
	node.material_override = mat
	node.position = (a + b) * 0.5
	node.basis = _align_y(span.normalized())
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _align_y(up: Vector3) -> Basis:
	var y := up.normalized()
	var x := y.cross(Vector3(0, 0, 1))
	if x.length() < 0.001:
		x = y.cross(Vector3(1, 0, 0))
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)

func _weapons() -> void:
	if body.get("hull") == null or body.hull == null:
		return
	var mounts: Array = body.hull.mounts
	var weapons: Array = body.hull.weapons
	for i in mounts.size():
		var mount: ShipMount = mounts[i]
		var kind := "cannon"
		if i < weapons.size() and weapons[i]:
			kind = str(weapons[i].kind)
		if kind == "ram" or kind == "none" or kind == "":
			continue
		var local: Vector2 = mount.local_position
		var gun := MeshInstance3D.new()
		gun.mesh = _gun_mesh(kind)
		gun.material_override = _mat(Color(0.12, 0.12, 0.13) if kind != "ballista" else Color(0.35, 0.24, 0.12), 0.45)
		gun.position = Vector3(local.x, _deck_y(0.35) + 0.8, local.y)
		if absf(local.x) > 6.0:
			gun.rotation.z = -PI * 0.5 * signf(local.x)
		else:
			gun.rotation.x = -PI * 0.5
		gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(gun)

func _gun_mesh(kind: String) -> Mesh:
	if kind == "ballista":
		var box := BoxMesh.new()
		box.size = Vector3(beam * 0.28, 0.7, 3.2)
		return box
	if kind == "harpoon":
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.22
		cyl.bottom_radius = 0.35
		cyl.height = beam * 0.7
		return cyl
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.55
	barrel.bottom_radius = 0.7
	barrel.height = beam * 0.45
	return barrel

func _oars() -> void:
	if not oared:
		return
	var mat := _mat(wood.darkened(0.15), 0.7)
	for i in 5:
		var t := 0.28 + float(i) / 5.0 * 0.5
		var z := lerpf(-length * 0.5, length * 0.5, t)
		var x := beam * 0.5 * _half(t) * 0.85
		var y := _deck_y(t)
		for side_v in [-1.0, 1.0]:
			var side := float(side_v)
			var pivot := Node3D.new()
			pivot.position = Vector3(x * side, y, z)
			var blade := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(beam * 0.55, 0.35, 0.9)
			blade.mesh = box
			blade.material_override = mat
			blade.position = Vector3(side * beam * 0.28, 0, 0)
			pivot.add_child(blade)
			add_child(pivot)
			oar_pivots.append(pivot)

func _ram() -> void:
	var ram := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.4
	cyl.bottom_radius = 1.3
	cyl.height = length * 0.16
	ram.mesh = cyl
	ram.material_override = _mat(wood.darkened(0.2), 0.5)
	ram.rotation.x = PI * 0.5
	ram.position = Vector3(0, _deck_y(0.05) * 0.4, -length * 0.5 - cyl.height * 0.35)
	add_child(ram)

func _castle() -> void:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(beam * 0.7, beam * 0.28 * float(_spec["castle"]) + 2.0, length * 0.22)
	box.mesh = mesh
	box.material_override = _mat(wood.darkened(0.08), 0.75)
	box.position = Vector3(0, _deck_y(0.9) + mesh.size.y * 0.4, length * 0.32)
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(box)

func _status() -> void:
	if not body.is_in_group("enemy"):
		return
	var bg := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(beam * 0.7, 2.2)
	bg.mesh = quad
	bg.material_override = _mat(Color(0.02, 0.02, 0.03), 1.0)
	bg.position = Vector3(0, length * 0.15, -length * 0.15)
	bg.rotation.x = -PI * 0.5
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bg)
	bar_fill = MeshInstance3D.new()
	var fill := QuadMesh.new()
	fill.size = Vector2(beam * 0.66, 1.5)
	bar_fill.mesh = fill
	bar_fill.material_override = _mat(Color(0.35, 0.75, 0.32), 1.0)
	bar_fill.position = bg.position + Vector3(0, 0.3, 0)
	bar_fill.rotation.x = -PI * 0.5
	bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bar_fill)
	mark_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.6
	sphere.height = 3.2
	mark_mesh.mesh = sphere
	mark_mesh.material_override = _mat(Color(0.9, 0.8, 0.3), 0.4)
	mark_mesh.position = bg.position + Vector3(0, 2.0, -6.0)
	mark_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark_mesh)

func _process(delta: float) -> void:
	if body == null or not is_instance_valid(body):
		queue_free()
		return
	var at: Vector2 = body.global_position
	var art = body.get_node_or_null("HullArt")
	var sink := 0.0
	var extra_pitch := 0.0
	var squash := 1.0
	if art:
		sink = (1.0 - art.modulate.a) * length * 0.45
		extra_pitch = art.rotation
		squash = clampf(art.scale.y, 0.2, 1.2)
		if hull_mat:
			hull_mat.albedo_color = art.modulate
	var bow: Vector2 = body.to_global(Vector2(0, -length * 0.42))
	var stern: Vector2 = body.to_global(Vector2(0, length * 0.42))
	var port: Vector2 = body.to_global(Vector2(-beam * 0.42, 0))
	var star: Vector2 = body.to_global(Vector2(beam * 0.42, 0))
	var bow_h := Waves.height_at(bow.x, bow.y)
	var stern_h := Waves.height_at(stern.x, stern.y)
	var port_h := Waves.height_at(port.x, port.y)
	var star_h := Waves.height_at(star.x, star.y)
	var surface := (bow_h + stern_h + port_h + star_h) * 0.25
	var crest := maxf(bow_h, maxf(stern_h, maxf(port_h, star_h)))
	var deck := maxf(beam * 0.12, 2.0)
	# Average keeps a draft. The crest term lifts the hull before a peak covers the deck.
	var target_y := maxf(surface - beam * 0.05, crest - deck)
	var target_pitch := atan2(bow_h - stern_h, length)
	var target_roll := atan2(star_h - port_h, beam)
	if not _buoy_ready:
		_buoy_y = target_y
		_buoy_pitch = target_pitch
		_buoy_roll = target_roll
		_buoy_ready = true
	else:
		var rise := 1.0 - exp(-delta * 12.0)
		var tilt := 1.0 - exp(-delta * 8.0)
		_buoy_y = lerpf(_buoy_y, target_y, rise)
		_buoy_pitch = lerpf(_buoy_pitch, target_pitch, tilt)
		_buoy_roll = lerpf(_buoy_roll, target_roll, tilt)
	global_position = Vector3(at.x, _buoy_y - sink, at.y)
	var yaw := -body.global_rotation
	var rate := wrapf(body.global_rotation - _prev_yaw, -PI, PI) / maxf(delta, 0.001)
	_prev_yaw = body.global_rotation
	var sail := 0.7
	if "sail_amount" in body:
		sail = float(body.sail_amount)
	var rudder := float(body.get("last_rudder")) if "last_rudder" in body else clampf(-rate / 2.2, -1.0, 1.0)
	var speed := 0.0
	if "velocity" in body:
		speed = float((body.get("velocity") as Vector2).length())
	var heading: Vector2 = -body.global_transform.y
	var cross := heading.cross(Waves.wind)
	var heel := -rudder * clampf(speed / 150.0, 0.0, 1.0) * 0.18 + clampf(cross, -1.0, 1.0) * sail * 0.06
	rotation = Vector3(_buoy_pitch + extra_pitch, yaw, _buoy_roll + heel)
	scale = Vector3(squash, squash, squash)
	_cloth(sail, heading)
	_row(speed, sail)
	_bar()

func _cloth(sail: float, heading: Vector2) -> void:
	var factor := Sailing.point_factor(heading, Waves.wind)
	var luff := factor < 0.16
	var fill := 0.16 if luff else lerpf(0.28, 1.0, sail)
	var flap := sin(Waves.time * (7.0 if luff else 1.6)) * (0.45 if luff else 0.05)
	for sail_node in sail_nodes:
		sail_node.scale = Vector3(fill, 1.0, 1.0)
		sail_node.rotation.y = flap

func _row(speed: float, sail: float) -> void:
	if oar_pivots.is_empty():
		return
	var effort := clampf(speed / 80.0, 0.0, 1.0) * clampf(sail, 0.0, 1.0)
	var i := 0
	for pivot in oar_pivots:
		var stroke := sin(Waves.time * 3.1 + float(i) * 0.7) * effort
		pivot.rotation.y = stroke * 0.55
		pivot.rotation.x = -0.25 + stroke * 0.2
		i += 1
	if effort < 0.05:
		for pivot in oar_pivots:
			pivot.rotation = Vector3(-0.15, 0, 0)

func _bar() -> void:
	if bar_fill == null or not ("health" in body):
		return
	var ratio := clampf(float(body.health) / float(maxi(1, int(body.max_health))), 0.0, 1.0)
	bar_fill.scale = Vector3(ratio, 1.0, 1.0)
	bar_fill.position.x = (ratio - 1.0) * beam * 0.33
	var fill_mat := bar_fill.material_override as StandardMaterial3D
	if fill_mat:
		fill_mat.albedo_color = Color(1.0 - ratio * 0.55, 0.32 + ratio * 0.6, 0.2)
	if mark_mesh and body.has_method("_mark_color"):
		var mark_mat := mark_mesh.material_override as StandardMaterial3D
		if mark_mat:
			mark_mat.albedo_color = body._mark_color()
