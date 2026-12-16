extends Node2D

## World-space wake. It is not parented to a hull, and it is not particles.

const LIFE := 2.6
const MIN_STEP := 7.0

var trails: Dictionary = {}

func _ready() -> void:
	z_index = -4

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
			var foam := Color(0.82, 0.92, 0.93, 0.28 * fade)
			draw_colored_polygon(PackedVector2Array([
				a.at + side * float(a.width),
				b.at + side * float(b.width),
				b.at - side * float(b.width),
				a.at - side * float(a.width),
			]), foam)
			var core := Color(0.93, 0.97, 0.96, 0.2 * fade)
			var mid_a: Vector2 = a.at
			var mid_b: Vector2 = b.at
			draw_line(mid_a, mid_b, core, maxf(1.5, float(b.width) * 0.25))
