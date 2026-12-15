extends CharacterBody2D

## Player Admiral Boat
## Top-down movement, shooting, wake particles, upgrades.

@export var speed: float = 220.0
@export var rotation_speed: float = 3.5
@export var fire_rate: float = 0.35
@export var projectile_scene: PackedScene
@export var muzzle_flash_scene: PackedScene
@export var wake_scene: PackedScene

var can_fire: bool = true
var kills: int = 0
var level: int = 1

@onready var sprite: Sprite2D = $Sprite2D
@onready var muzzle: Marker2D = $Muzzle
@onready var wake_point: Marker2D = $WakePoint

func _ready() -> void:
	# Attach continuous wake
	if wake_scene:
		var wake = wake_scene.instantiate()
		wake_point.add_child(wake)

func _physics_process(delta: float) -> void:
	# Rotation
	var rot_input := Input.get_axis("ui_left", "ui_right")
	rotation += rot_input * rotation_speed * delta
	
	# Forward/back movement
	var move_input := Input.get_axis("ui_down", "ui_up")
	velocity = transform.x * move_input * speed
	move_and_slide()
	
	# Shooting
	if Input.is_action_pressed("ui_accept") and can_fire:
		shoot()

func shoot() -> void:
	can_fire = false
	if projectile_scene:
		var proj = projectile_scene.instantiate()
		proj.global_position = muzzle.global_position
		proj.rotation = rotation
		proj.direction = transform.x
		get_tree().current_scene.add_child(proj)
	
	# Muzzle flash
	if muzzle_flash_scene:
		var flash = muzzle_flash_scene.instantiate()
		flash.global_position = muzzle.global_position
		flash.rotation = rotation
		get_tree().current_scene.add_child(flash)
		flash.emitting = true
	
	await get_tree().create_timer(fire_rate).timeout
	can_fire = true

func add_kill() -> void:
	kills += 1
	if kills % 5 == 0:
		level_up()

func level_up() -> void:
	level += 1
	speed += 20.0
	fire_rate = max(0.15, fire_rate - 0.04)
	# Visual upgrade could swap sprite here
	print("Admiral leveled up to ", level)
