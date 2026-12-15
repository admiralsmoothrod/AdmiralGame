extends Area2D

## Shot fired from the bow. Visual points up, matching the boat art.

@export var speed: float = 520.0
@export var damage: int = 1
@export var trail_scene: PackedScene

var direction: Vector2 = Vector2.UP

func _ready() -> void:
	collision_layer = 4
	collision_mask = 2
	monitoring = true
	monitorable = false
	if trail_scene:
		var trail := trail_scene.instantiate()
		add_child(trail)
		# Stern of the shot is local +Y.
		trail.position = Vector2(0, 8)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	get_tree().create_timer(2.5).timeout.connect(_expire)

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

func _on_body_entered(body: Node2D) -> void:
	if body.has_method("take_damage"):
		body.take_damage(damage)
		queue_free()

func _expire() -> void:
	if is_instance_valid(self):
		queue_free()
