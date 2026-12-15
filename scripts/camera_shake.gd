extends Camera2D

var trauma: float = 0.0

func kick(amount: float) -> void:
	trauma = minf(trauma + amount, 22.0)

func _process(delta: float) -> void:
	if trauma > 0.05:
		offset = Vector2(randf_range(-trauma, trauma), randf_range(-trauma, trauma))
		trauma = move_toward(trauma, 0.0, delta * 32.0)
	else:
		trauma = 0.0
		offset = Vector2.ZERO
