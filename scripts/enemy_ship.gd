extends CharacterBody2D

## Enemy ship. The sprite faces up, so the bow is local -Y.

@export var speed: float = 140.0
@export var health: int = 3
@export var explosion_scene: PackedScene
@export var water_impact_scene: PackedScene

var player: Node2D

func _ready() -> void:
	player = get_tree().get_first_node_in_group("player")

func _physics_process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
	var dir := (player.global_position - global_position).normalized()
	velocity = dir * speed
	# Point the bow (local -Y) along the chase direction.
	global_rotation = dir.angle() + PI * 0.5
	move_and_slide()

func take_damage(amount: int) -> void:
	health -= amount
	if health <= 0:
		die()

func die() -> void:
	if explosion_scene:
		var exp := explosion_scene.instantiate()
		exp.global_position = global_position
		get_tree().current_scene.add_child(exp)
		if exp.has_method("play"):
			exp.play()

	if water_impact_scene:
		var splash := water_impact_scene.instantiate()
		splash.global_position = global_position
		get_tree().current_scene.add_child(splash)
		if splash.has_method("play"):
			splash.play()

	if player and is_instance_valid(player) and player.has_method("add_kill"):
		player.add_kill()

	queue_free()
