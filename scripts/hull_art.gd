extends Node2D

## Shaded top-down hull. Drawn, not a particle layer. Bow is local -Y.

var length := 96.0
var beam := 28.0
var wood := Color(0.42, 0.26, 0.13)
var profile := "cutter"
var oared := false
var cloth := Color(0.9, 0.88, 0.78)

func _ready() -> void:
	z_index = 1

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

func _draw() -> void:
	var hull := _hull_points()
	var shadow := Vector2(12.0, 16.0).rotated(-global_rotation)
	for i in 3:
		var spread := 4.0 + float(i) * 5.0
		var faded := PackedVector2Array()
		for point in hull:
			faded.append(point + shadow + shadow.normalized() * spread * 0.15)
		draw_colored_polygon(faded, Color(0.01, 0.02, 0.04, 0.1 - float(i) * 0.02))
	var lit := wood.lightened(0.18)
	var shade := wood.darkened(0.28)
	draw_colored_polygon(hull, shade)
	draw_colored_polygon(_inset(hull, 0.78), lit)
	draw_colored_polygon(_inset(hull, 0.62), wood.darkened(0.08))
	_planks()
	_gunwale(hull)
	if oared:
		_oars()
	else:
		_sails()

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

func _sail_cloth(points: PackedVector2Array, amount: float) -> void:
	var fill := cloth
	fill.a = 0.92
	draw_colored_polygon(points, fill)
	var seam := cloth.darkened(0.18)
	seam.a = 0.7
	if points.size() >= 3:
		draw_line(points[0].lerp(points[1], 0.5), points[2], seam, 1.0)
	var shade := Color(0.55, 0.5, 0.4, 0.18 + (1.0 - amount) * 0.1)
	draw_polyline(points, shade, 1.4)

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
