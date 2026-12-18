extends CharacterBody2D

## Player boat. The sprite faces up, so the bow is local -Y.

signal health_changed(current: int, maximum: int)
signal leveled_up(new_level: int)
signal died

const BASE_SPEED := 165.0
const BASE_FIRE := 0.36
const MAX_HEALTH := 8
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
var hull: ShipHull
var sail_amount: float = 0.6
var ammo: int = 24
var mount_cooldown: Array[float] = []
var boarded: Dictionary = {}
var hull_art: Node2D
var last_trim := 0.0
var last_rudder := 0.0
var _smooth_trim := 0.0
var _smooth_rudder := 0.0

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
	# The wake lives in the world. No particle layer on the hull.
	hull_art = preload("res://scripts/hull_art.gd").new()
	hull_art.name = "HullArt"
	add_child(hull_art)
	sprite.visible = false
	if hull:
		hull_art.configure_from_hull(hull)
	health_changed.emit(health, max_health)

func _physics_process(delta: float) -> void:
	SailInput.settle()
	if not alive:
		velocity = Vector2.ZERO
		_smooth_trim = 0.0
		_smooth_rudder = 0.0
		last_trim = 0.0
		last_rudder = 0.0
		return
	if invuln > 0.0:
		invuln = maxf(0.0, invuln - delta)
		sprite.modulate = Color(1, 0.45, 0.4) if sin(invuln * 28.0) > 0.0 else Color.WHITE
	else:
		sprite.modulate = Color.WHITE
	if hull_art:
		hull_art.modulate = sprite.modulate
	rapid_time = maxf(0.0, rapid_time - delta)
	spread_time = maxf(0.0, spread_time - delta)
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	can_fire = fire_cooldown <= 0.0

	# W/S trim the sails (or the oars). A/D is the rudder. SailInput is unchanged.
	var rudder_target := SailInput.axis("turn_left", "turn_right")
	var trim_target := SailInput.axis("throttle_back", "throttle_forward")
	var follow := 1.0 - exp(-delta * 22.0)
	_smooth_rudder = lerpf(_smooth_rudder, rudder_target, follow)
	_smooth_trim = lerpf(_smooth_trim, trim_target, follow)
	last_rudder = _smooth_rudder
	last_trim = _smooth_trim
	_step_sailing(delta, _smooth_rudder, _smooth_trim)
	move_and_slide()
	_clamp_arena()
	_touch_enemies()
	_tick_mounts(delta)

	if SailInput.down("fire") and fire_cooldown <= 0.0:
		_fire_volley()

func _step_sailing(delta: float, rudder: float, trim: float) -> void:
	var stats := _hull_stats()
	var stepped := Sailing.step(
		delta,
		-global_transform.y,
		velocity,
		sail_amount,
		trim,
		rudder,
		_wind_to(),
		_wind_strength(),
		float(stats["max_speed"]),
		float(stats["turn"]),
		bool(stats["oar"])
	)
	sail_amount = float(stepped["sail_amount"])
	velocity = stepped["velocity"]
	rotation += float(stepped["yaw"])

func _hull_stats() -> Dictionary:
	if hull == null:
		return {"oar": false, "max_speed": speed, "turn": rotation_speed}
	return {
		"oar": hull.propulsion == "oar",
		"max_speed": hull.max_speed + _level_bonus(),
		"turn": hull.turn_factor,
	}

func _level_bonus() -> float:
	return minf(float(maxi(0, level - 1)) * 4.0, 20.0)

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

func apply_hull(next: ShipHull) -> void:
	hull = next
	mount_cooldown.clear()
	if hull:
		mount_cooldown.resize(hull.mounts.size())
		ammo = hull.starting_ammo
		sail_amount = 0.55 if hull.propulsion == "sail" else 0.0
	boarded.clear()
	if hull_art and hull:
		hull_art.configure_from_hull(hull)

func _tick_mounts(delta: float) -> void:
	for i in mount_cooldown.size():
		mount_cooldown[i] = maxf(0.0, mount_cooldown[i] - delta)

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
		if ship.has_method("notice_contact"):
			ship.notice_contact()
		if hull and hull.propulsion == "oar" and ship.has_method("take_damage") and not boarded.has(ship):
			boarded[ship] = true
			ship.take_damage(2)
			var game := get_tree().get_first_node_in_group("game")
			var bow := Vector2.from_angle(global_rotation - PI * 0.5)
			set_meta("recoil_dir", -bow)
			set_meta("recoil", 1.0)
			BattleFx.place(_entities(), to_global(Vector2(0, -length_stern())), "ram", bow, "ram", 1.45)
			if game and game.has_method("shake"):
				game.shake(11.0)
			if game and game.has_method("toast"):
				game.toast("Boarding party away")
		take_damage(int(ship.get_contact_damage()))
		return

func _clamp_arena() -> void:
	var game := get_tree().get_first_node_in_group("game")
	if game and game.has_method("clamp_to_arena"):
		global_position = game.clamp_to_arena(global_position, 36.0)

func _fire_volley() -> void:
	if hull == null or projectile_scene == null:
		return
	var fired := false
	var slowest := 0.4
	var kick := Vector2.ZERO
	var shake_amt := 0.0
	for i in hull.mounts.size():
		if i >= hull.weapons.size() or mount_cooldown[i] > 0.0:
			continue
		var weapon: ShipWeapon = hull.weapons[i]
		if weapon.kind == "ram":
			continue
		if ammo <= 0:
			break
		var mount: ShipMount = hull.mounts[i]
		var dir := Vector2.from_angle(global_rotation + mount.facing)
		var proj := projectile_scene.instantiate()
		proj.setup(dir, true, weapon.damage)
		proj.speed = weapon.shot_speed
		proj.snare_time = weapon.snare_time
		var style := _shot_style(weapon)
		if style == "ballista":
			proj.style = "ballista"
			proj.tint = Color(0.75, 0.55, 0.3)
		elif style == "harpoon":
			proj.style = "harpoon"
			proj.tint = Color(0.85, 0.9, 0.95)
		elif style == "pop":
			proj.style = "pop"
			proj.tint = Color(1.0, 0.96, 0.75)
		else:
			proj.style = "cannon"
		ammo -= 1
		var muzzle_at := to_global(mount.local_position)
		proj.global_position = muzzle_at
		proj.global_rotation = dir.angle() + PI * 0.5
		_entities().add_child(proj)
		_shot_fx(muzzle_at, dir, style)
		shake_amt = maxf(shake_amt, _shot_shake(style))
		mount_cooldown[i] = weapon.reload
		slowest = maxf(slowest, weapon.reload)
		fired = true
		kick += -dir
	if not fired:
		return
	if kick.length() > 0.01:
		set_meta("recoil_dir", kick.normalized())
		set_meta("recoil", 1.0)
	_muzzle_flash()
	fire_cooldown = slowest
	can_fire = false
	var game := get_tree().get_first_node_in_group("game")
	if game and game.has_method("shake"):
		game.shake(shake_amt)
	if game and game.has_method("play_sfx"):
		game.play_sfx("shoot")

func add_ammo(amount: int) -> void:
	var cap := 40
	if hull:
		cap = maxi(hull.starting_ammo + 12, 16)
	ammo = mini(cap, ammo + amount)

func _muzzle_flash() -> void:
	if muzzle_flash_scene == null:
		return
	var flash := muzzle_flash_scene.instantiate()
	flash.global_position = _bow_point()
	flash.global_rotation = global_rotation
	flash.set_meta("quiet", true)
	_entities().add_child(flash)
	flash.restart()
	flash.emitting = true
	get_tree().create_timer(0.22).timeout.connect(func() -> void:
		if is_instance_valid(flash):
			flash.queue_free()
	)

func _shot_style(weapon: ShipWeapon) -> String:
	if weapon.kind == "ballista":
		return "ballista"
	if weapon.kind == "harpoon":
		return "harpoon"
	if str(weapon.weapon_id) == "pop_gun":
		return "pop"
	return "cannon"

func _shot_shake(style: String) -> float:
	if style == "cannon":
		return 9.0
	if style == "harpoon":
		return 6.5
	if style == "pop":
		return 5.5
	return 4.0

func _shot_fx(at: Vector2, dir: Vector2, style: String) -> void:
	var host := _entities()
	if host == null:
		return
	var punch := 1.15
	if style == "pop":
		punch = 0.72
	elif style == "ballista":
		punch = 0.62
	elif style == "harpoon":
		punch = 0.9
	BattleFx.place(host, at, "flash", dir, style, punch)
	if style == "ballista":
		BattleFx.place(host, at + dir * 10.0, "smoke", dir, style, 0.35)
	else:
		BattleFx.place(host, at + dir * 16.0, "smoke", dir, style, 0.7)
		BattleFx.place(host, at + dir * 30.0, "smoke", dir, style, 0.4)

func _bow_point() -> Vector2:
	if hull == null or hull.mounts.is_empty():
		return muzzle.global_position
	var bow: Vector2 = hull.mounts[0].local_position
	for mount in hull.mounts:
		if mount.local_position.y < bow.y:
			bow = mount.local_position
	return to_global(bow)

func length_stern() -> float:
	if hull:
		return hull.length * 0.46
	return 48.0

func wake_beam() -> float:
	if hull:
		return hull.beam * 0.45
	return 14.0

func add_hull_mark() -> void:
	if hull_art and hull_art.has_method("add_mark"):
		hull_art.add_mark(Vector2(randf_range(-beam_span(), beam_span()), randf_range(-length_span(), length_span())))

func beam_span() -> float:
	return hull.beam * 0.2 if hull else 8.0

func length_span() -> float:
	return hull.length * 0.2 if hull else 12.0

func _entities() -> Node:
	var node := get_tree().get_first_node_in_group("entities")
	return node if node else get_tree().current_scene

func take_damage(amount: int) -> void:
	if not alive or invuln > 0.0 or amount <= 0:
		return
	health = maxi(0, health - amount)
	add_hull_mark()
	invuln = 0.9
	health_changed.emit(health, max_health)
	var game := get_tree().get_first_node_in_group("game")
	if game and game.has_method("on_player_hit"):
		game.on_player_hit(amount)
	if health <= 0:
		_die()

func apply_pickup(kind: int) -> void:
	if kind == 0:
		health = mini(max_health, health + 3)
		health_changed.emit(health, max_health)
	else:
		add_ammo(8)

func note_kill() -> void:
	kills += 1
	if kills % 5 == 0:
		level += 1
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
	var host := _entities()
	if host:
		BattleFx.place(host, global_position, "slick")
	if hull_art:
		var sink := create_tween()
		sink.tween_property(hull_art, "modulate:a", 0.2, 0.7)
		sink.parallel().tween_property(hull_art, "rotation", 0.55, 0.7)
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
	sail_amount = 0.55 if hull == null or hull.propulsion == "sail" else 0.0
	if hull:
		ammo = hull.starting_ammo
		mount_cooldown.resize(hull.mounts.size())
		mount_cooldown.fill(0.0)
	boarded.clear()
	can_fire = true
	fire_cooldown = 0.0
	shot_token += 1
	collision_layer = 1
	collision_mask = 0
	hurtbox.monitoring = true
	sprite.modulate = Color.WHITE
	sprite.self_modulate = Color.WHITE
	if hull_art:
		hull_art.modulate = Color.WHITE
		hull_art.scale = Vector2.ONE
	health_changed.emit(health, max_health)
