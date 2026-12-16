extends CharacterBody2D

## Enemy hull. The sprite faces up, so the bow is local -Y.

enum Kind { CHASER, TANK, GUNNER, BOSS }

@export var explosion_scene: PackedScene
@export var water_impact_scene: PackedScene
@export var muzzle_flash_scene: PackedScene
@export var projectile_scene: PackedScene

var kind: Kind = Kind.CHASER
var wave_number: int = 1
var speed: float = 120.0
var hull: ShipHull
var sail_amount: float = 0.85
var tack: float = 1.0
var health: int = 3
var max_health: int = 3
var contact_damage: int = 1
var score_value: int = 100
var shot_damage: int = 1
var fire_cooldown: float = 0.0
var dead: bool = false
var grace: float = 1.7
var stun: float = 0.0
var snare: float = 0.0
var player: Node2D
var base_modulate: Color = Color.WHITE
var bar_width: float = 42.0
var bar_y: float = -70.0

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	add_to_group("enemy")
	motion_mode = MOTION_MODE_FLOATING
	# Never a solid wall for the player. Shots still see collision_layer 2.
	collision_mask = 0
	player = get_tree().get_first_node_in_group("player")
	_apply_kind()
	var art := preload("res://scripts/hull_art.gd").new()
	art.name = "HullArt"
	add_child(art)
	if hull:
		art.configure_from_hull(hull)
		art.profile = _silhouette()
	else:
		art.configure_enemy(kind)
	sprite.visible = false
	_update_bar()

func is_in_grace() -> bool:
	return grace > 0.0

func apply_snare(seconds: float) -> void:
	snare = maxf(snare, seconds)

func knock_back(from: Vector2) -> void:
	var away := global_position - from
	if away.length() < 1.0:
		away = Vector2.RIGHT
	away = away.normalized()
	# Bias off the centerline so a ram doesn't leave them on the bow.
	var side := Vector2(-away.y, away.x)
	velocity = (away + side * 0.22).normalized() * 130.0
	stun = 0.22

func get_contact_damage() -> int:
	return contact_damage

func _apply_kind() -> void:
	var visual := 0.11
	var hull_file := "enemy_chaser"
	match kind:
		Kind.CHASER:
			visual = 0.10
			hull_file = "enemy_chaser"
			max_health = 2 + int(wave_number / 3.0)
			contact_damage = 1
			score_value = 100
			base_modulate = Color(1.0, 0.72, 0.66)
		Kind.TANK:
			visual = 0.17
			hull_file = "enemy_tank"
			max_health = 7 + wave_number
			contact_damage = 2
			score_value = 250
			base_modulate = Color(0.62, 0.78, 0.95)
		Kind.GUNNER:
			visual = 0.125
			hull_file = "enemy_gunner"
			max_health = 3 + int(wave_number / 2.0)
			contact_damage = 1
			shot_damage = 1
			score_value = 175
			fire_cooldown = 0.8
			base_modulate = Color(0.7, 0.95, 0.72)
		Kind.BOSS:
			visual = 0.26
			hull_file = "enemy_boss"
			max_health = 26 + wave_number * 4
			contact_damage = 2
			shot_damage = 1
			score_value = 1000
			fire_cooldown = 1.0
			base_modulate = Color(1.0, 0.38, 0.32)
	hull = load("res://data/hulls/%s.tres" % hull_file) as ShipHull
	speed = hull.max_speed if hull else 120.0
	sail_amount = 0.85 if hull == null or hull.propulsion == "sail" else 0.7
	health = max_health
	sprite.scale = Vector2.ONE * visual
	sprite.modulate = base_modulate
	var shape := RectangleShape2D.new()
	shape.size = Vector2(42, 96) * (visual / 0.11)
	$CollisionShape2D.shape = shape
	bar_width = 78.0 if kind == Kind.BOSS else 42.0
	bar_y = -58.0 * (visual / 0.11)
	$Muzzle.position = Vector2(0, -52.0 * (visual / 0.11))
	queue_redraw()

func _physics_process(delta: float) -> void:
	if dead:
		return
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	grace = maxf(0.0, grace - delta)
	stun = maxf(0.0, stun - delta)
	snare = maxf(0.0, snare - delta)
	if grace > 0.0:
		sprite.modulate = Color(base_modulate.r, base_modulate.g, base_modulate.b, 0.45)
	elif sprite.modulate.a < 0.95 and stun <= 0.0:
		sprite.modulate = base_modulate
	if stun > 0.0:
		move_and_slide()
		var game_stun := get_tree().get_first_node_in_group("game")
		if game_stun and game_stun.has_method("clamp_to_arena"):
			global_position = game_stun.clamp_to_arena(global_position, 20.0)
		return
	var to_player: Vector2 = player.global_position - global_position
	var dist := to_player.length()
	var desired := _desired_heading(to_player, dist)
	var wind_to := _wind_to()
	var oared := hull != null and hull.propulsion == "oar"
	var aim := desired
	if not oared:
		_keep_tack(desired, wind_to)
		aim = Sailing.course(desired, wind_to, tack)
	var forward := -global_transform.y
	var err := wrapf(aim.angle() - forward.angle(), -PI, PI)
	var rudder := clampf(err / 0.55, -1.0, 1.0)
	var pace := speed * (0.45 if snare > 0.0 else 1.0)
	var stepped := Sailing.step(
		delta,
		forward,
		velocity,
		sail_amount,
		_sheet(dist),
		rudder,
		wind_to,
		_wind_strength(),
		pace,
		_turn_factor(),
		oared
	)
	sail_amount = float(stepped["sail_amount"])
	velocity = stepped["velocity"]
	rotation += float(stepped["yaw"])
	move_and_slide()
	var game := get_tree().get_first_node_in_group("game")
	if game and game.has_method("clamp_to_arena"):
		global_position = game.clamp_to_arena(global_position, 20.0)
	var bearing := absf(wrapf(to_player.angle() - forward.angle(), -PI, PI))
	var arc := 0.9 if kind == Kind.BOSS else 0.75
	if fire_cooldown <= 0.0 and (kind == Kind.GUNNER or kind == Kind.BOSS) and dist < 740.0 and bearing < arc:
		_shoot(forward)

func _silhouette() -> String:
	match kind:
		Kind.TANK:
			return "skiff"
		Kind.GUNNER:
			return "harpooner"
		Kind.BOSS:
			return "galley"
		_:
			return "cutter"

func _turn_factor() -> float:
	if hull:
		return hull.turn_factor
	return 1.6

func _wind_to() -> Vector2:
	var game := get_tree().get_first_node_in_group("game")
	if game and "wind_to" in game:
		return game.wind_to
	return Vector2.RIGHT

func _wind_strength() -> float:
	var game := get_tree().get_first_node_in_group("game")
	if game and "wind_strength" in game:
		return float(game.wind_strength)
	return 0.9

func _desired_heading(to_player: Vector2, dist: float) -> Vector2:
	var aim := to_player / dist if dist > 1.0 else Vector2.UP
	if kind == Kind.GUNNER:
		if dist < 250.0:
			aim = -aim
		elif dist < 480.0:
			aim = aim.rotated(0.4 * tack)
	var push := _separate()
	if push.length() > 1.0:
		aim = aim + push.normalized() * 0.3
	if aim.length() < 0.001:
		return Vector2.UP
	return aim.normalized()

func _keep_tack(desired: Vector2, wind_to: Vector2) -> void:
	if wind_to.length() < 0.001 or desired.length() < 0.001:
		return
	var wind_from := -wind_to.normalized()
	var into := absf(wrapf(desired.angle() - wind_from.angle(), -PI, PI))
	if into >= Sailing.INTO_IRONS + Sailing.LAY_OFF:
		return
	var lay := Sailing.INTO_IRONS + Sailing.LAY_OFF
	var port := wind_from.rotated(lay)
	var starboard := wind_from.rotated(-lay)
	var port_err := absf(wrapf(desired.angle() - port.angle(), -PI, PI))
	var starboard_err := absf(wrapf(desired.angle() - starboard.angle(), -PI, PI))
	if tack > 0.0 and port_err > starboard_err + 0.45:
		tack = -1.0
	elif tack < 0.0 and starboard_err > port_err + 0.45:
		tack = 1.0

func _sheet(dist: float) -> float:
	var want := 1.0
	if kind == Kind.GUNNER and dist < 280.0:
		want = 0.4
	elif kind == Kind.GUNNER and dist < 460.0:
		want = 0.72
	if sail_amount < want - 0.04:
		return 1.0
	if sail_amount > want + 0.04:
		return -1.0
	return 0.0

func _separate() -> Vector2:
	var push := Vector2.ZERO
	for other in get_tree().get_nodes_in_group("enemy"):
		if other == self:
			continue
		var away: Vector2 = global_position - other.global_position
		var d := away.length()
		if d > 1.0 and d < 90.0:
			push += away / d * (90.0 - d) * 1.4
	return push

func _shoot(dir: Vector2) -> void:
	if projectile_scene == null:
		return
	fire_cooldown = 1.35 if kind == Kind.GUNNER else 1.55
	if kind == Kind.BOSS:
		for angle in [-0.45, -0.22, 0.0, 0.22, 0.45]:
			_spawn_shot(dir.rotated(angle))
	else:
		_spawn_shot(dir)
	var game := get_tree().get_first_node_in_group("game")
	if game and game.has_method("play_sfx"):
		game.play_sfx("shoot")

func _spawn_shot(dir: Vector2) -> void:
	var proj := projectile_scene.instantiate()
	proj.setup(dir, false, shot_damage)
	proj.speed = 200.0
	proj.global_position = $Muzzle.global_position
	proj.global_rotation = dir.angle() + PI * 0.5
	_entities().add_child(proj)

func take_damage(amount: int) -> void:
	if dead:
		return
	health -= amount
	_update_bar()
	_flash()
	var game := get_tree().get_first_node_in_group("game")
	if health <= 0:
		die()
	elif game and game.has_method("play_sfx"):
		game.play_sfx("enemy_hit")
		if muzzle_flash_scene:
			var spark := muzzle_flash_scene.instantiate()
			spark.global_position = global_position
			spark.scale = Vector2(0.55, 0.55)
			_entities().add_child(spark)
			spark.emitting = true

func _flash() -> void:
	_paint(Color(2.2, 2.2, 2.2))
	get_tree().create_timer(0.06).timeout.connect(func() -> void:
		if not dead:
			_paint(base_modulate)
	)

func _paint(color: Color) -> void:
	if is_instance_valid(sprite):
		sprite.modulate = color
	var art := get_node_or_null("HullArt")
	if art:
		art.modulate = color

func _update_bar() -> void:
	queue_redraw()

func _draw() -> void:
	if dead:
		return
	var ratio := clampf(float(health) / float(maxi(1, max_health)), 0.0, 1.0)
	draw_rect(Rect2(-bar_width * 0.5 - 1.0, bar_y, bar_width + 2.0, 7.0), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(-bar_width * 0.5, bar_y + 1.5, bar_width * ratio, 4.0), Color(1.0 - ratio * 0.55, 0.32 + ratio * 0.6, 0.2))

func die() -> void:
	if dead:
		return
	dead = true
	remove_from_group("enemy")
	var game := get_tree().get_first_node_in_group("game")
	var boom := 1.15
	match kind:
		Kind.TANK:
			boom = 1.5
		Kind.BOSS:
			boom = 2.2
	if game and game.has_method("spawn_explosion"):
		game.spawn_explosion(global_position, boom, true)
		if kind == Kind.BOSS:
			game.spawn_explosion(global_position + Vector2(28, -16), 1.35, false)
	elif explosion_scene:
		var burst := explosion_scene.instantiate()
		burst.global_position = global_position
		_entities().add_child(burst)
		burst.play()
	collision_layer = 0
	set_physics_process(false)
	if game and game.has_method("on_enemy_killed"):
		game.on_enemy_killed(self)
	var art := get_node_or_null("HullArt") as Node2D
	var sink := create_tween()
	if art:
		sink.tween_property(art, "modulate:a", 0.0, 0.42)
		sink.parallel().tween_property(art, "scale", Vector2(0.45, 0.18), 0.42)
		sink.finished.connect(queue_free)
	elif is_instance_valid(sprite):
		sink.tween_property(sprite, "modulate:a", 0.0, 0.42)
		sink.parallel().tween_property(sprite, "scale", sprite.scale * Vector2(0.45, 0.18), 0.42)
		sink.finished.connect(queue_free)
	else:
		queue_free()

func length_stern() -> float:
	var art := get_node_or_null("HullArt")
	if art:
		return float(art.length) * 0.46
	return 40.0

func wake_beam() -> float:
	var art := get_node_or_null("HullArt")
	if art:
		return float(art.beam) * 0.4
	return 14.0

func _entities() -> Node:
	var node := get_tree().get_first_node_in_group("entities")
	return node if node else get_tree().current_scene
