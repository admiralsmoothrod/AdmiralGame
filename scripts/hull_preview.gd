extends Control

## Small top-down preview that uses the same hull drawing as the boats.

var art: Node2D
var _hull_length := 96.0

func _init(hull: ShipHull) -> void:
	name = "HullPreview"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(120, 124)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_contents = true
	_hull_length = maxf(hull.length, 40.0)
	art = load("res://scripts/hull_art.gd").new()
	art.name = "Art"
	var fit := 108.0 / _hull_length
	art.scale = Vector2(fit, fit)
	add_child(art)
	art.configure_from_hull(hull)

func _ready() -> void:
	resized.connect(_place)
	_place()

func _place() -> void:
	if art:
		art.position = size * 0.5
	queue_redraw()

func _draw() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return
	var center := size * 0.5
	_oval(center + Vector2(0, 10), Vector2(minf(size.x * 0.22, 40), 9), Color(0.01, 0.02, 0.04, 0.45))
	_oval(center, Vector2(minf(size.x * 0.16, 34), minf(size.y * 0.30, 40)), Color(0.08, 0.18, 0.24, 0.9))

func _oval(center: Vector2, radius: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 18:
		var angle := TAU * float(i) / 18.0
		points.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	draw_colored_polygon(points, color)
