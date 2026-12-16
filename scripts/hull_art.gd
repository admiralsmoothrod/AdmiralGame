extends Node2D

## Shaded top-down hull. Drawn, not a particle layer. Bow is local -Y.

var length := 96.0
var beam := 28.0
var wood := Color(0.42, 0.26, 0.13)
var profile := "cutter"
var oared := false
var cloth := Color(0.9, 0.88, 0.78)
var marks: Array[Vector2] = []
var _wood: Texture2D
var _canvas: Texture2D

func _ready() -> void:
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# The 3D hull is the picture at sea. The admiralty preview is not a body.
	if get_parent() is CharacterBody2D:
		visible = false
	_wood = load("res://assets/textures/wood.png")
	_canvas = load("res://assets/textures/canvas.png")

func _process(_delta: float) -> void:
	queue_redraw()

func configure_from_hull(hull: ShipHull) -> void:
	if hull == null:
		return
	length = hull.length
	beam = hull.beam
	wood = hull.hull_color
	profile = hull.hull_id
	oared = hull.propulsion == "oar"
	queue_redraw()

func configure_enemy(kind_id: int) -> void:
	oared = false
	match kind_id:
		1:
			profile = "skiff"
			length = 104.0
			beam = 46.0
			wood = Color(0.3, 0.17, 0.1)
		2:
			profile = "harpooner"
			length = 92.0
			beam = 30.0
			wood = Color(0.36, 0.2, 0.12)
		3:
			profile = "galley"
			length = 136.0
			beam = 36.0
			wood = Color(0.2, 0.11, 0.09)
			oared = true
		_:
			profile = "cutter"
			length = 86.0
			beam = 30.0
			wood = Color(0.45, 0.16, 0.12)
	var boat := get_parent()
	if boat and "bar_y" in boat:
		boat.bar_y = -length * 0.5 - 16.0
	queue_redraw()

func add_mark(local_pos: Vector2) -> void:
	marks.append(local_pos)
	if marks.size() > 10:
		marks.remove_at(0)
	queue_redraw()

func _draw() -> void:
	var hull := _shifted(_hull_points())
	_shadow(hull)
	_waterline(hull)
	_wood_hull(hull)
	_deck()
	_weapons()
	_gunwale(hull)
	_damage()
	if oared:
		_oars()
	else:
		_sails()

func _hurt() -> float:
	var boat := get_parent()
	if boat == null or not ("health" in boat) or not ("max_health" in boat):
		return 0.0
	return 1.0 - clampf(float(boat.health) / float(maxi(1, int(boat.max_health))), 0.0, 1.0)

func _shifted(points: PackedVector2Array) -> PackedVector2Array:
	var list := _hurt() * 0.1
	var out := PackedVector2Array()
	for point in points:
		out.append(Vector2(point.x + point.y * list, point.y))
	return out

func _shadow(points: PackedVector2Array) -> void:
	var base := VisualSettings.shadow_offset(14.0).rotated(-global_rotation)
	for i in 4:
		var faded := PackedVector2Array()
		var extra := base.normalized() * (3.0 + float(i) * 4.0)
		for point in points:
			faded.append(point + base + extra)
		draw_colored_polygon(faded, Color(0.01, 0.015, 0.03, 0.09 - float(i) * 0.015))

func _waterline(points: PackedVector2Array) -> void:
	var boat := get_parent()
	var speed := 0.0
	if boat and "velocity" in boat:
		speed = float((boat.get("velocity") as Vector2).length())
	if speed < 18.0:
		return
	var fringe := PackedVector2Array()
	for point in points:
		fringe.append(point * 1.14)
	var alpha := clampf(speed / 180.0, 0.08, 0.4)
	draw_colored_polygon(fringe, Color(0.9, 0.96, 0.97, alpha))

func _wood_hull(points: PackedVector2Array) -> void:
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var tint := wood.lightened(0.08)
	tint = tint.darkened(_hurt() * 0.35)
	for point in points:
		colors.append(tint)
		uvs.append(Vector2(point.x / maxf(beam, 1.0) + 0.5, point.y / maxf(length, 1.0) + 0.5))
	if _wood:
		draw_polygon(points, colors, uvs, _wood)
	else:
		draw_colored_polygon(points, tint)
	var deck := _shifted(_inset(_hull_points(), 0.72))
	var deck_colors := PackedColorArray()
	var deck_uvs := PackedVector2Array()
	var deck_tint := wood.lightened(0.28).darkened(_hurt() * 0.2)
	for point in deck:
		deck_colors.append(deck_tint)
		deck_uvs.append(Vector2(point.x / maxf(beam, 1.0) + 0.5, point.y / maxf(length, 1.0) + 0.5))
	if _wood:
		draw_polygon(deck, deck_colors, deck_uvs, _wood)
	else:
		draw_colored_polygon(deck, deck_tint)

func _deck() -> void:
	var hatch := wood.darkened(0.25)
	draw_rect(Rect2(-beam * 0.12, length * 0.02, beam * 0.24, length * 0.12), hatch)
	draw_circle(Vector2(0, length * 0.22), 3.2, wood.darkened(0.35))
	var rows := 7 if VisualSettings.quality > 0 else 4
	var line := wood.darkened(0.18)
	line.a = 0.65
	for i in rows:
		var y := lerpf(-length * 0.22, length * 0.28, float(i) / float(rows - 1))
		var half := beam * 0.26 * (1.0 - absf(y) / (length * 0.6))
		draw_line(Vector2(-half, y), Vector2(half, y), line, 1.0)
	if VisualSettings.quality > 0:
		for i in 3:
			var cy := lerpf(-length * 0.05, length * 0.18, float(i) / 2.0)
			draw_circle(Vector2(-beam * 0.08, cy), 1.3, Color(0.15, 0.1, 0.08, 0.8))
			draw_circle(Vector2(beam * 0.08, cy), 1.3, Color(0.15, 0.1, 0.08, 0.8))

func _weapons() -> void:
	var boat := get_parent()
	if boat == null or not ("hull" in boat) or boat.hull == null:
		return
	for mount in boat.hull.mounts:
		var origin: Vector2 = _shifted(PackedVector2Array([mount.local_position]))[0]
		var aim := Vector2.from_angle(mount.facing)
		var metal := Color(0.18, 0.17, 0.16)
		if boat.hull.weapons.size() > 0 and str(boat.hull.weapons[0].kind) == "ballista":
			draw_line(origin, origin + aim * 10.0, Color(0.42, 0.3, 0.16), 2.0)
		elif boat.hull.weapons.size() > 0 and str(boat.hull.weapons[0].kind) == "harpoon":
			draw_line(origin, origin + aim * 12.0, Color(0.75, 0.78, 0.8), 1.6)
		else:
			draw_line(origin, origin + aim * 9.0, metal, 3.0)
			draw_circle(origin + aim * 9.0, 1.8, metal.lightened(0.2))

func _damage() -> void:
	var hurt := _hurt()
	for spot in marks:
		var at := _shifted(PackedVector2Array([spot]))[0]
		draw_circle(at, 3.5, Color(0.08, 0.05, 0.04, 0.85))
		if hurt > 0.35:
			draw_arc(at, 6.0, 0.0, TAU, 10, Color(0.2, 0.08, 0.04, 0.7), 1.4)
	if hurt > 0.55:
		var flame := Color(0.95, 0.45, 0.12, 0.55 + 0.2 * sin(Time.get_ticks_msec() * 0.02))
		draw_circle(Vector2(beam * 0.05, length * 0.05), 5.0 + hurt * 4.0, flame)

func _hull_points() -> PackedVector2Array:
	var nose := -length * 0.5
	var tail := length * 0.46
	var half := beam * 0.5
	if profile == "skiff":
		return PackedVector2Array([
			Vector2(0, nose + 6.0),
			Vector2(half * 0.85, nose * 0.35),
			Vector2(half, 0),
			Vector2(half * 0.9, tail * 0.55),
			Vector2(half * 0.45, tail),
			Vector2(-half * 0.45, tail),
			Vector2(-half * 0.9, tail * 0.55),
			Vector2(-half, 0),
			Vector2(-half * 0.85, nose * 0.35),
		])
	if profile == "galley":
		return PackedVector2Array([
			Vector2(0, nose - 8.0),
			Vector2(half * 0.35, nose + 10.0),
			Vector2(half, nose * 0.15),
			Vector2(half * 0.85, tail * 0.2),
			Vector2(half * 0.4, tail),
			Vector2(-half * 0.4, tail),
			Vector2(-half * 0.85, tail * 0.2),
			Vector2(-half, nose * 0.15),
			Vector2(-half * 0.35, nose + 10.0),
		])
	if profile == "sloop":
		return PackedVector2Array([
			Vector2(0, nose),
			Vector2(half * 0.45, nose * 0.45),
			Vector2(half * 0.95, 4.0),
			Vector2(half * 0.7, tail * 0.45),
			Vector2(half * 0.28, tail),
			Vector2(-half * 0.28, tail),
			Vector2(-half * 0.7, tail * 0.45),
			Vector2(-half * 0.95, 4.0),
			Vector2(-half * 0.45, nose * 0.45),
		])
	return PackedVector2Array([
		Vector2(0, nose),
		Vector2(half * 0.55, nose * 0.42),
		Vector2(half, 2.0),
		Vector2(half * 0.72, tail * 0.5),
		Vector2(half * 0.32, tail),
		Vector2(-half * 0.32, tail),
		Vector2(-half * 0.72, tail * 0.5),
		Vector2(-half, 2.0),
		Vector2(-half * 0.55, nose * 0.42),
	])

func _inset(points: PackedVector2Array, amount: float) -> PackedVector2Array:
	var shrunk := PackedVector2Array()
	for point in points:
		shrunk.append(point * amount)
	return shrunk

func _planks() -> void:
	var line := wood.darkened(0.22)
	var rows := 5
	for i in rows:
		var y := lerpf(-length * 0.28, length * 0.32, float(i) / float(rows - 1))
		var half := beam * 0.28 * (1.0 - absf(y) / (length * 0.55))
		draw_line(Vector2(-half, y), Vector2(half, y), line, 1.2)

func _gunwale(points: PackedVector2Array) -> void:
	var sun := Vector2(-0.55, -0.75).normalized()
	var sun_local := global_transform.basis_xform_inv(sun)
	var highlight := wood.lightened(0.45)
	highlight.a = 0.85
	var rail := PackedVector2Array()
	for point in points:
		rail.append(point)
	if rail.size() > 2:
		rail.append(points[0])
		draw_polyline(rail, Color(0.86, 0.8, 0.68, 0.7), 1.4)
	for i in points.size():
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		var mid := (a + b) * 0.5
		var bright := clampf(mid.normalized().dot(sun_local) * 0.5 + 0.5, 0.0, 1.0)
		draw_line(a, b, highlight, 1.4 + bright * 2.2)

func _sails() -> void:
	var amount := _sail_amount()
	if amount < 0.04:
		draw_line(Vector2(0, -length * 0.05), Vector2(0, -length * 0.42), Color(0.35, 0.24, 0.14), 2.0)
		return
	var wind := _wind_local()
	var lean := Vector2(wind.x, wind.y * 0.25).limit_length(1.0)
	if _luffing():
		amount *= 0.28
		lean += Vector2(sin(Time.get_ticks_msec() * 0.01) * 0.35, 0.0)
	if profile == "skiff":
		var lateen := PackedVector2Array([
			Vector2(-beam * 0.42, length * 0.02),
			Vector2(beam * 0.05, -length * 0.55 * amount),
			Vector2(beam * 0.5, length * 0.08) + lean * 14.0,
		])
		draw_line(lateen[0], lateen[1], Color(0.28, 0.18, 0.1), 2.2)
		_sail_cloth(lateen, amount)
		return
	var height := length * (0.78 if profile == "sloop" else 0.62) * amount
	var mast := Vector2(0, -length * 0.02)
	draw_line(mast, mast + Vector2(0, -height), Color(0.28, 0.18, 0.1), 2.4)
	var head := mast + Vector2(0, -height)
	var tack := mast + Vector2(-beam * 0.08, 6.0)
	var clew := mast + Vector2(beam * 0.55, 8.0) + lean * (16.0 + 18.0 * amount)
	_sail_cloth(PackedVector2Array([tack, head, clew]), amount)
	if profile == "sloop" or profile == "cutter":
		var jib_foot := Vector2(0, -length * 0.22)
		var jib_head := Vector2(0, -length * 0.5 - 8.0 * amount)
		var jib_clew := jib_foot + Vector2(beam * 0.15, 10.0) + lean * (10.0 * amount)
		draw_line(Vector2(0, -length * 0.16), jib_head, Color(0.28, 0.18, 0.1), 1.6)
		_sail_cloth(PackedVector2Array([jib_foot, jib_head, jib_clew]), amount * 0.85)
	_rig(mast if profile != "skiff" else Vector2(0, -length * 0.2), amount)

func _luffing() -> bool:
	var game := get_tree().get_first_node_in_group("game")
	var wind := Vector2.RIGHT
	if game and "wind_to" in game:
		wind = game.wind_to
	return Sailing.point_factor(-global_transform.y, wind) < 0.16

func _rig(mast: Vector2, amount: float) -> void:
	if amount < 0.05:
		return
	var head := mast + Vector2(0, -length * 0.55 * amount)
	var rope := Color(0.22, 0.16, 0.12, 0.75)
	draw_line(mast, head, Color(0.28, 0.18, 0.1), 2.2)
	draw_line(Vector2(-beam * 0.32, length * 0.02), head, rope, 1.0)
	draw_line(Vector2(beam * 0.32, length * 0.02), head, rope, 1.0)
	draw_line(Vector2(0, -length * 0.38), head, rope, 1.0)

func _sail_cloth(points: PackedVector2Array, amount: float) -> void:
	var torn := _hurt()
	var fill := cloth
	fill.a = 0.94 - torn * 0.35
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	for i in points.size():
		var shade := 0.82 + 0.18 * float(i % 2)
		colors.append(Color(fill.r * shade, fill.g * shade, fill.b * shade, fill.a))
		uvs.append(Vector2(0.48 + float(i) * 0.03, 0.5))
	if _canvas:
		draw_polygon(points, colors, uvs, _canvas)
	else:
		draw_colored_polygon(points, fill)
	if points.size() >= 3:
		draw_line(points[0].lerp(points[1], 0.45), points[2], Color(0.72, 0.66, 0.55, 0.45), 1.0)
	if torn > 0.4 and points.size() >= 3:
		draw_line(points[1], points[1].lerp(points[2], 0.45), Color(0.25, 0.18, 0.12, 0.8), 1.3)
	var shade := Color(0.35, 0.32, 0.28, 0.16 + (1.0 - amount) * 0.12)
	draw_polyline(points, shade, 1.5)

func _oars() -> void:
	var effort := clampf(absf(_sail_amount()), 0.15, 1.0)
	var reach := beam * 0.85 * effort
	var count := 4
	for i in count:
		var y := lerpf(-length * 0.28, length * 0.22, float(i) / float(count - 1))
		var blade := Color(0.55, 0.4, 0.24)
		draw_line(Vector2(-beam * 0.42, y), Vector2(-beam * 0.42 - reach, y + 7.0), blade, 2.2)
		draw_line(Vector2(beam * 0.42, y), Vector2(beam * 0.42 + reach, y + 7.0), blade, 2.2)
		draw_circle(Vector2(-beam * 0.42 - reach, y + 7.0), 2.4, blade.lightened(0.2))
		draw_circle(Vector2(beam * 0.42 + reach, y + 7.0), 2.4, blade.lightened(0.2))

func _sail_amount() -> float:
	var boat := get_parent()
	if boat and "sail_amount" in boat:
		return clampf(float(boat.sail_amount), 0.0, 1.0)
	return 0.72

func _wind_local() -> Vector2:
	var game := get_tree().get_first_node_in_group("game")
	var wind := Vector2.RIGHT
	if game and "wind_to" in game:
		wind = game.wind_to
	if wind.length() < 0.001:
		return Vector2.RIGHT
	return global_transform.basis_xform_inv(wind.normalized())
