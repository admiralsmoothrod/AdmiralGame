extends CharacterBody2D

## Player boat. The sprite faces up, so the bow is local -Y.

@export var speed: float = 220.0
@export var rotation_speed: float = 3.5
@export var fire_rate: float = 0.35
@export var projectile_scene: PackedScene
@export var muzzle_flash_scene: PackedScene
@export var wake_scene: PackedScene

var can_fire: bool = true
var kills: int = 0
var level: int = 1

@onready var muzzle: Marker2D = $Muzzle
@onready var wake_point: Marker2D = $WakePoint

func _ready() -> void:
	add_to_group("player")
	if wake_scene:
		var wake := wake_scene.instantiate()
		wake_point.add_child(wake)

func _physics_process(delta: float) -> void:
	var rot_input := Input.get_axis("ui_left", "ui_right")
	rotation += rot_input * rotation_speed * delta

	var move_input := Input.get_axis("ui_down", "ui_up")
	var forward := -global_transform.y
	velocity = forward * move_input * speed
	move_and_slide()

	if Input.is_action_pressed("ui_accept") and can_fire:
		shoot()

func shoot() -> void:
	can_fire = false
	var forward := -global_transform.y
	if projectile_scene:
		var proj := projectile_scene.instantiate()
		proj.global_position = muzzle.global_position
		proj.global_rotation = global_rotation
		proj.direction = forward
		get_tree().current_scene.add_child(proj)

	if muzzle_flash_scene:
		var flash := muzzle_flash_scene.instantiate()
		flash.global_position = muzzle.global_position
		flash.global_rotation = global_rotation
		get_tree().current_scene.add_child(flash)
		flash.emitting = true
		var tree := get_tree()
		tree.create_timer(0.25).timeout.connect(func() -> void:
			if is_instance_valid(flash):
				flash.queue_free()
		)

	await get_tree().create_timer(fire_rate).timeout
	if is_instance_valid(self):
		can_fire = true

func add_kill() -> void:
	kills += 1
	if kills % 5 == 0:
		level_up()

func level_up() -> void:
	level += 1
	speed += 20.0
	fire_rate = maxf(0.15, fire_rate - 0.04)
	print("Admiral leveled up to ", level)
