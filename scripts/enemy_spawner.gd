extends Node2D

## Simple enemy spawner

@export var enemy_scene: PackedScene
@export var spawn_interval: float = 3.5
@export var spawn_radius: float = 600.0

var player: Node2D

func _ready() -> void:
	player = get_tree().get_first_node_in_group("player")
	spawn_loop()

func spawn_loop() -> void:
	while true:
		await get_tree().create_timer(spawn_interval).timeout
		if player and enemy_scene:
			var angle = randf() * TAU
			var pos = player.global_position + Vector2(cos(angle), sin(angle)) * spawn_radius
			var enemy = enemy_scene.instantiate()
			enemy.global_position = pos
			get_tree().current_scene.add_child(enemy)
