extends SceneTree

## Calm ships mind their business. A shot wakes them and their neighbors.
## Pressing in makes them wary, then hostile. A needy ship can raid.
## A broken hull flees.

var errors: PackedStringArray = []

func _initialize() -> void:
	_run()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.start_game()
	main.wind_locked = true
	for child in main.entities.get_children():
		child.queue_free()
	await process_frame
	_distant(main)
	await _shot_and_ally(main)
	_press_in(main)
	_raid(main)
	_flee(main)
	if errors.is_empty():
		print("ALL CHECKS PASSED")
		quit(0)
	else:
		print("FAILED %d checks" % errors.size())
		quit(1)

func check(ok: bool, message: String) -> void:
	if ok:
		print("ok: ", message)
	else:
		errors.append(message)
		print("FAIL: ", message)

func _ship(main: Node) -> Node:
	var enemy = load("res://scenes/enemy_ship.tscn").instantiate()
	enemy.kind = enemy.Kind.CHASER
	enemy.wave_number = 1
	main.entities.add_child(enemy)
	enemy.supplies = 1.0
	return enemy

func _distant(main: Node) -> void:
	var ship := _ship(main)
	ship.global_position = Vector2.ZERO
	ship.waypoint = Vector2(800, 0)
	main.player.global_position = Vector2(0, -2500)
	ship.player = main.player
	for _i in 5:
		ship.update_disposition(0.2)
	var aim: Vector2 = ship.aim_direction()
	check(ship.disposition == Disposition.State.CALM, "a distant ship stays calm")
	check(aim.dot(Vector2.RIGHT) > aim.dot(Vector2.UP), "a calm ship follows its own course, not the player")
	ship.queue_free()

func _shot_and_ally(main: Node) -> void:
	var ship := _ship(main)
	var ally := _ship(main)
	var far := _ship(main)
	ship.global_position = Vector2.ZERO
	ally.global_position = Vector2(90, 0)
	far.global_position = Vector2(2200, 0)
	var shot = load("res://scenes/projectile.tscn").instantiate()
	shot.setup(Vector2.DOWN, true, 1)
	shot.global_position = ship.global_position + Vector2(36, 0)
	main.entities.add_child(shot)
	ship.update_disposition(0.05)
	check(ship.disposition == Disposition.State.HOSTILE, "a shot at a ship makes it hostile")
	check(ally.disposition == Disposition.State.HOSTILE, "a nearby ally joins")
	check(far.disposition == Disposition.State.CALM, "a far ship of the same faction stays calm")
	ship.queue_free()
	ally.queue_free()
	far.queue_free()
	shot.queue_free()
	await process_frame

func _press_in(main: Node) -> void:
	var ship := _ship(main)
	ship.global_position = Vector2(2400, 2400)
	main.player.global_position = ship.global_position + Vector2(0, -180)
	main.player.rotation = PI
	ship.player = main.player
	ship.update_disposition(0.2)
	check(ship.disposition == Disposition.State.WARY, "lingering close, guns on them, makes them wary")
	ship.update_disposition(Disposition.WARY_TIME)
	check(ship.disposition == Disposition.State.HOSTILE, "staying on a wary ship makes it hostile")
	ship.queue_free()

func _raid(main: Node) -> void:
	var ship := _ship(main)
	ship.global_position = Vector2(600, 0)
	main.player.global_position = Vector2(-600, 0)
	main.player.health = 2
	ship.player = main.player
	ship.supplies = 0.1
	ship.disposition = Disposition.State.CALM
	check(ship.try_raid(0.0), "a needy ship raids a damaged hull")
	check(ship.disposition == Disposition.State.HOSTILE, "the raid turns it hostile")
	ship.disposition = Disposition.State.CALM
	ship.supplies = 1.0
	check(not ship.try_raid(0.0), "a supplied ship does not raid")
	check(Disposition.easy_target(1, 2, 1.0, 4, 4), "a lower class is an easy target")
	check(Disposition.easy_target(1, 1, 1.0, 2, 4), "two fewer crew berths is an easy target")
	main.player.health = main.player.max_health
	ship.queue_free()

func _flee(main: Node) -> void:
	var ship := _ship(main)
	ship.global_position = Vector2(0, 500)
	main.player.global_position = Vector2(0, -500)
	ship.player = main.player
	ship.disposition = Disposition.State.HOSTILE
	ship.max_health = 10
	ship.health = 1
	ship.update_disposition(0.2)
	check(ship.disposition == Disposition.State.FLEEING, "a badly damaged ship flees")
	ship.queue_free()
