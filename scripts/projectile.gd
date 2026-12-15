extends Area2D

## Simple projectile with trail

@export var speed: float = 480.0
@export var damage: int = 1
@export var trail_scene: PackedScene

var direction: Vector2 = Vector2.RIGHT

func _ready() -> void:
	if trail_scene:
		var trail = trail_scene.instantiate()
		add_child(trail)
		trail.position = Vector2(-8, 0)
	
	# Auto-destroy after time
	await get_tree().create_timer(2.5).timeout
	queue_free()

func _physics_process(delta: float) -> void:
	position += direction * speed * delta

func _on_body_entered(body: Node2D) -> void:
	if body.has_method("take_damage"):
		body.take_damage(damage)
	queue_free()
