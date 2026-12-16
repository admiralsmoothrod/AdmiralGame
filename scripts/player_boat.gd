extends CharacterBody2D

## Player boat. The sprite faces up, so the bow is local -Y.

signal health_changed(current: int, maximum: int)
signal leveled_up(new_level: int)
signal died

const BASE_SPEED := 165.0
const BASE_FIRE := 0.36
const MAX_HEALTH := 8
const ACCEL := 240.0
const COAST := 75.0
const REVERSE_SCALE := 0.45
const CONTACT_REACH := 64.0
const SailInput := preload("res://scripts/sail_input.gd")

@export var speed: float = BASE_SPEED
@export var rotation_speed: float = 2.5
@export var fire_rate: float = BASE_FIRE
@export var projectile_scene: PackedScene
@export var muzzle_flash_scene: PackedScene
@export var wake_scene: PackedScene

var can_fire: bool = true
var kills: int = 0
var level: int = 1
var health: int = MAX_HEALTH
var max_health: int = MAX_HEALTH
var alive: bool = true
var invuln: float = 0.0
var rapid_time: float = 0.0
var spread_time: float = 0.0
var shot_token: int = 0
var fire_cooldown: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var muzzle: Marker2D = $Muzzle
@onready var wake_point: Marker2D = $WakePoint
@onready var hurtbox: Area2D = $Hurtbox

func _ready() -> void:
	SailInput.install()
	add_to_group("player")
	motion_mode = MOTION_MODE_FLOATING
	# Enemies are not solid. Contact is a knockback, not a wall.
	collision_mask = 0
	if wake_scene and wake_point.get_child_count() == 0:
		wake_point.add_child(wake_scene.instantiate())
	health_changed.emit(health, max_health)

func _physics_process(delta: float) -> void:
	if not alive:
		velocity = Vector2.ZERO
		return
	if invuln > 0.0:
		invuln = maxf(0.0, invuln - delta)
		sprite.modulate = Color(1, 0.45, 0.4) if sin(invuln * 28.0) > 0.0 else Color.WHITE
	else:
		sprite.modulate = Color.WHITE
	rapid_time = maxf(0.0, rapid_time - delta)
	spread_time = maxf(0.0, spread_time - delta)
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	can_fire = fire_cooldown <= 0.0

	# Actions carry each letter as keycode, physical key, and key label.
	# The latch covers holds the action map drops (echo, scan code 0).
	var turn := SailInput.axis("turn_left", "turn_right")
	var throttle := SailInput.axis("throttle_back", "throttle_forward")
	rotation += turn * rotation_speed * delta
	var forward := -global_transform.y
	var target := forward * throttle * speed
	if throttle < 0.0:
		target *= REVERSE_SCALE
	var rate := ACCEL if absf(throttle) > 0.05 else COAST
	velocity = velocity.move_toward(target, rate * delta)
	move_and_slide()
	_clamp_arena()
	_touch_enemies()

	if SailInput.down("fire") and fire_cooldown <= 0.0:
		_fire_volley()

func _touch_enemies() -> void:
	if invuln > 0.0:
		return
	for node in get_tree().get_nodes_in_group("enemy"):
		var ship := node as Node2D
		if ship == null or not ship.has_method("get_contact_damage"):
			continue
		if ship.has_method("is_in_grace") and ship.is_in_grace():
			continue
		if global_position.distance_to(ship.global_position) > CONTACT_REACH:
			continue
		if ship.has_method("knock_back"):
			ship.knock_back(global_position)
		take_damage(int(ship.get_contact_damage()))
		return

func _clamp_arena() -> void:
	var game := get_tree().get_first_node_in_group("game")
	if game and game.has_method("clamp_to_arena"):
		global_position = game.clamp_to_arena(global_position, 36.0)

func _fire_volley() -> void:
	var forward := -global_transform.y
	var dirs: Array[Vector2] = [forward]
	if spread_time > 0.0:
		dirs = [forward.rotated(-0.24), forward, forward.rotated(0.24)]
	for dir in dirs:
		_spawn_shot(dir)
	_muzzle_flash()
	fire_cooldown = fire_rate * (0.42 if rapid_time > 0.0 else 1.0)
	can_fire = false
	var game := get_tree().get_first_node_in_group("game")
	if game and game.has_method("play_sfx"):
		game.play_sfx("shoot")

func _spawn_shot(dir: Vector2) -> void:
	if projectile_scene == null:
		return
	var proj := projectile_scene.instantiate()
	proj.setup(dir, true, 1)
	proj.global_position = muzzle.global_position
	proj.global_rotation = dir.angle() + PI * 0.5
	_entities().add_child(proj)

func _muzzle_flash() -> void:
	if muzzle_flash_scene == null:
		return
	var flash := muzzle_flash_scene.instantiate()
	flash.global_position = muzzle.global_position
	flash.global_rotation = global_rotation
	_entities().add_child(flash)
	flash.restart()
	flash.emitting = true
	get_tree().create_timer(0.22).timeout.connect(func() -> void:
		if is_instance_valid(flash):
			flash.queue_free()
	)

func _entities() -> Node:
	var node := get_tree().get_first_node_in_group("entities")
	return node if node else get_tree().current_scene

func take_damage(amount: int) -> void:
	if not alive or invuln > 0.0 or amount <= 0:
		return
	health = maxi(0, health - amount)
	invuln = 0.9
	health_changed.emit(health, max_health)
	var game := get_tree().get_first_node_in_group("game")
	if game and game.has_method("on_player_hit"):
		game.on_player_hit(amount)
	if health <= 0:
		_die()

func apply_pickup(kind: int) -> void:
	match kind:
		0:
			health = mini(max_health, health + 3)
			health_changed.emit(health, max_health)
		1:
			rapid_time = 8.0
		2:
			spread_time = 8.0

func note_kill() -> void:
	kills += 1
	if kills % 5 == 0:
		level += 1
		speed = minf(BASE_SPEED + float(level - 1) * 6.0, 200.0)
		fire_rate = maxf(0.16, BASE_FIRE - float(level - 1) * 0.025)
		leveled_up.emit(level)

func _die() -> void:
	if not alive:
		return
	alive = false
	can_fire = false
	velocity = Vector2.ZERO
	collision_layer = 0
	hurtbox.monitoring = false
	sprite.modulate = Color(0.5, 0.5, 0.55, 0.45)
	var game := get_tree().get_first_node_in_group("game")
	if muzzle_flash_scene:
		var boom_pos := global_position
		if game and game.has_method("spawn_explosion"):
			game.spawn_explosion(boom_pos, 1.4)
	died.emit()

func reset_for_run() -> void:
	global_position = Vector2.ZERO
	global_rotation = 0.0
	velocity = Vector2.ZERO
	health = MAX_HEALTH
	max_health = MAX_HEALTH
	alive = true
	invuln = 0.0
	rapid_time = 0.0
	spread_time = 0.0
	kills = 0
	level = 1
	speed = BASE_SPEED
	fire_rate = BASE_FIRE
	can_fire = true
	fire_cooldown = 0.0
	shot_token += 1
	collision_layer = 1
	collision_mask = 0
	hurtbox.monitoring = true
	sprite.modulate = Color.WHITE
	sprite.self_modulate = Color.WHITE
	health_changed.emit(health, max_health)
