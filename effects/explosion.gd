extends GPUParticles2D

## Advanced explosion effect for ship destruction.
## Call play() or just set emitting = true for one-shot.

func _ready() -> void:
	emitting = false

func play(pos: Vector2 = Vector2.ZERO) -> void:
	if pos != Vector2.ZERO:
		global_position = pos
	restart()
	emitting = true

func _on_finished() -> void:
	queue_free()
