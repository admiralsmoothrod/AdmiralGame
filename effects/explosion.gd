extends GPUParticles2D

## One-shot ship explosion. Call play() to fire it.

func _ready() -> void:
	emitting = false
	one_shot = true
	if not finished.is_connected(_on_finished):
		finished.connect(_on_finished)

func play(pos: Vector2 = Vector2.ZERO) -> void:
	if pos != Vector2.ZERO:
		global_position = pos
	_burst(self)

func _burst(particles: GPUParticles2D) -> void:
	particles.restart()
	particles.emitting = true
	for child in particles.get_children():
		if child is GPUParticles2D:
			_burst(child)

func _on_finished() -> void:
	queue_free()
