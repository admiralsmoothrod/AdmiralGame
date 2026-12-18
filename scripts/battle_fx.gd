class_name BattleFx
extends Node2D

## Short-lived world effects. Never parented to a hull.

var kind := "splash"
var age := 0.0
var life := 0.8
var dir := Vector2.UP
var style := "cannon"
var power := 1.0

static func place(host: Node, at: Vector2, fx_kind: String, shot_dir: Vector2 = Vector2.UP, shot_style: String = "cannon", shot_power: float = 1.0) -> void:
	if host == null:
		return
	var fx := BattleFx.new()
	fx.kind = fx_kind
	fx.dir = shot_dir
	fx.style = shot_style
	fx.power = shot_power
	if fx_kind == "slick":
		fx.life = 1.6
	elif fx_kind == "flash":
		fx.life = 0.32
	elif fx_kind == "smoke":
		fx.life = 1.5
	elif fx_kind == "ram":
		fx.life = 1.15
	elif fx_kind == "splash" or fx_kind == "splinter":
		fx.life = 1.2
	else:
		fx.life = 0.7
	host.add_child(fx)
	fx.global_position = at
	fx.z_index = 3 if fx_kind != "slick" else -3

func _process(delta: float) -> void:
	age += delta
	if kind == "smoke":
		var wind := Vector2.RIGHT
		var game := get_tree().get_first_node_in_group("game")
		if game and "wind_to" in game:
			wind = game.wind_to
		global_position += wind * 34.0 * delta
	if age >= life:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	if get_tree().get_first_node_in_group("view3d"):
		return
	var t := clampf(age / life, 0.0, 1.0)
	if kind == "splash":
		var radius := lerpf(4.0, 28.0, t)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 22, Color(0.9, 0.96, 0.98, (1.0 - t) * 0.75), 2.0)
		draw_arc(Vector2.ZERO, radius * 0.55, 0.0, TAU, 16, Color(0.85, 0.93, 0.96, (1.0 - t) * 0.4), 1.4)
	elif kind == "splinter":
		for i in 6:
			var dir := Vector2.from_angle(float(i) * 1.05 + 0.3)
			var tip := dir * lerpf(4.0, 16.0, t)
			draw_line(dir * 2.0, tip, Color(0.62, 0.42, 0.22, 1.0 - t), 1.6)
		draw_circle(Vector2.ZERO, lerpf(3.0, 8.0, t), Color(1.0, 0.85, 0.45, (1.0 - t) * 0.45))
	elif kind == "smoke":
		var puff := lerpf(4.0, 18.0, t)
		draw_circle(Vector2.ZERO, puff, Color(0.75, 0.74, 0.7, (1.0 - t) * 0.35))
		draw_circle(Vector2(3, -2), puff * 0.6, Color(0.55, 0.54, 0.5, (1.0 - t) * 0.28))
	elif kind == "slick":
		var grow := lerpf(10.0, 46.0, t)
		draw_colored_polygon(_oval(grow, grow * 0.42), Color(0.02, 0.04, 0.05, (1.0 - t) * 0.45))
		for i in 4:
			var dir := Vector2.from_angle(float(i) * 1.4)
			draw_circle(dir * lerpf(6.0, 22.0, t), 2.2, Color(0.35, 0.28, 0.18, 1.0 - t))

func _oval(rx: float, ry: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 14:
		var angle := TAU * float(i) / 14.0
		points.append(Vector2(cos(angle) * rx, sin(angle) * ry))
	return points
