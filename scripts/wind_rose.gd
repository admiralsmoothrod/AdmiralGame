extends Control

## HUD compass. The arrow points where the wind is blowing toward.

var direction := Vector2.RIGHT
var strength := 1.0

func _ready() -> void:
	custom_minimum_size = Vector2(72, 72)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_wind(wind_to: Vector2, amount: float) -> void:
	direction = wind_to
	strength = amount
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	draw_arc(center, 22.0, 0.0, TAU, 28, Color(0.85, 0.93, 1.0, 0.45), 2.0)
	var tip := center + direction.normalized() * (16.0 + 6.0 * strength)
	draw_line(center, tip, Color(0.95, 0.98, 1.0), 3.0)
	draw_circle(tip, 3.2, Color(0.95, 0.98, 1.0))
