extends GPUParticles2D

## Water splash / impact effect for cannon hits or boat collisions on water.

func play(pos: Vector2 = Vector2.ZERO) -> void:
	if pos != Vector2.ZERO:
		global_position = pos
	restart()
	emitting = true

func _on_finished() -> void:
	queue_free()
