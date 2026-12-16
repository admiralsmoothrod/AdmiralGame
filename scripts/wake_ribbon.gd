extends Node2D

## World-space wake. It is not parented to a hull, and it is not particles.

const LIFE := 3.6
const MIN_STEP := 7.0

var trails: Dictionary = {}

func _ready() -> void:
	z_index = -4
	add_to_group("wake")

func _physics_process(delta: float) -> void:
	for body in get_tree().get_nodes_in_group("player"):
		_sample(body)
	for body in get_tree().get_nodes_in_group("enemy"):
		_sample(body)
	var dead: Array[int] = []
	for id in trails.keys():
		var points: Array = trails[id]
		var kept: Array = []
		for point in points:
			point.age += delta
			if point.age < LIFE:
				kept.append(point)
		if kept.is_empty():
			dead.append(int(id))
		else:
			trails[id] = kept
	for id in dead:
		trails.erase(id)
	queue_redraw()

func _sample(body: Node) -> void:
	if not body is Node2D or not ("velocity" in body):
		return
	var ship := body as Node2D
	var speed := float((ship.get("velocity") as Vector2).length())
	if speed < 18.0:
		return
	var stern := float(ship.call("length_stern")) if ship.has_method("length_stern") else 42.0
	var beam := float(ship.call("wake_beam")) if ship.has_method("wake_beam") else 16.0
	var at: Vector2 = ship.to_global(Vector2(0, stern))
	var id := ship.get_instance_id()
	var points: Array = trails.get(id, [])
	if not points.is_empty() and points.back().at.distance_to(at) < MIN_STEP:
		return
	points.append({
		"at": at,
		"width": beam * clampf(speed / 130.0, 0.2, 1.35),
		"age": 0.0,
		"strength": clampf(speed / 150.0, 0.2, 1.0),
	})
	if points.size() > 90:
		points.pop_front()
	trails[id] = points

func _draw() -> void:
	if get_tree().get_first_node_in_group("view3d"):
		return
	for body in get_tree().get_nodes_in_group("player"):
		_bow_wave(body)
	for body in get_tree().get_nodes_in_group("enemy"):
		_bow_wave(body)
	for id in trails.keys():
		_kelvin(trails[id])
	for id in trails.keys():
		var points: Array = trails[id]
		for i in range(1, points.size()):
			var a: Dictionary = points[i - 1]
			var b: Dictionary = points[i]
			var fade: float = (1.0 - float(b.age) / LIFE) * float(b.strength)
			var travel: Vector2 = b.at - a.at
			if travel.length_squared() < 1.0:
				continue
			# One perpendicular for the whole segment. Mixing each sample's
			# own side folds the quad when a hull yaws, and that polygon
			# fails to triangulate.
			var side := Vector2(-travel.y, travel.x).normalized()
			var age_b := float(b.age)
			var wobble := sin(age_b * 11.0 + b.at.x * 0.07) * age_b * 7.0
			var wide_a := float(a.width) * (0.55 + float(a.age) * 0.35)
			var wide_b := float(b.width) * (0.55 + age_b * 0.7)
			var foam := Color(0.86, 0.94, 0.95, 0.34 * fade)
			draw_colored_polygon(PackedVector2Array([
				a.at + side * wide_a,
				b.at + side * wide_b + side * wobble,
				b.at - side * wide_b + side * wobble,
				a.at - side * wide_a,
			]), foam)
			var core := Color(0.93, 0.97, 0.96, 0.2 * fade)
			var mid_a: Vector2 = a.at
			var mid_b: Vector2 = b.at
			draw_line(mid_a, mid_b, core, maxf(1.5, float(b.width) * 0.22))

func _kelvin(points: Array) -> void:
	# 19.5 degrees is the Kelvin wedge. Older samples sit farther out, so the
	# two arms diverge behind the ship and follow a turn.
	var spread := 0.35
	for sign in [-1.0, 1.0]:
		for i in range(1, points.size()):
			var a: Dictionary = points[i - 1]
			var b: Dictionary = points[i]
			var travel: Vector2 = b.at - a.at
			if travel.length_squared() < 1.0:
				continue
			var side := Vector2(-travel.y, travel.x).normalized()
			var fade := (1.0 - float(b.age) / LIFE) * float(b.strength)
			var off_a: Vector2 = side * float(sign) * (6.0 + float(a.age) * 34.0 * spread)
			var off_b: Vector2 = side * float(sign) * (6.0 + float(b.age) * 34.0 * spread)
			var col := Color(0.82, 0.9, 0.93, 0.22 * fade)
			draw_line(a.at + off_a, b.at + off_b, col, maxf(1.2, 2.4 * fade))

func _bow_wave(body: Node) -> void:
	if not body is Node2D or not ("velocity" in body):
		return
	var ship := body as Node2D
	var speed := float((ship.get("velocity") as Vector2).length())
	if speed < 28.0:
		return
	var reach := float(ship.call("length_stern")) if ship.has_method("length_stern") else 42.0
	var bow: Vector2 = ship.to_global(Vector2(0, -reach))
	var forward: Vector2 = -ship.global_transform.y
	var side := Vector2(-forward.y, forward.x)
	var nose := bow + forward * (8.0 + speed * 0.08)
	var wide := 6.0 + speed * 0.045
	var alpha := clampf(speed / 170.0, 0.12, 0.62)
	var foam := Color(0.93, 0.97, 0.98, alpha)
	draw_line(bow + side * 3.0, nose + side * wide, foam, 2.2 + speed * 0.01)
	draw_line(bow - side * 3.0, nose - side * wide, foam, 2.2 + speed * 0.01)
	draw_circle(nose, 1.5 + speed * 0.01, Color(1, 1, 1, alpha * 0.7))
