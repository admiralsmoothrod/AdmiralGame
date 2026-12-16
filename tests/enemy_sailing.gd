extends SceneTree

## Same wind, same heading: the sloop is faster than a chaser, and a chaser
## will not drive straight upwind. The oared flagship still can.

var errors: PackedStringArray = []

func _initialize() -> void:
	_run()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.start_game()
	main.wind_locked = true
	main.wind_strength = 1.0
	for child in main.entities.get_children():
		child.queue_free()
	await process_frame
	var player = main.player
	player.apply_hull(HullCatalog.hull("sloop"))
	var enemy := _spawn(main, 0)
	enemy.become_hostile(false)
	check(enemy.hull != null and enemy.hull.max_speed < player.hull.max_speed, "chaser hull is slower than the sloop on paper")
	check(enemy.hull.propulsion == "sail", "the chaser is a sailing hull")
	await _beam_reach(main, player, enemy)
	await _upwind(main, player, enemy)
	enemy.queue_free()
	await process_frame
	var boss := _spawn(main, 3)
	boss.become_hostile(false)
	await _oars_upwind(main, boss)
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

func _spawn(main: Node, kind: int) -> Node:
	var enemy = load("res://scenes/enemy_ship.tscn").instantiate()
	enemy.kind = kind
	enemy.wave_number = 1
	main.entities.add_child(enemy)
	return enemy

func _place(boat, at: Vector2) -> void:
	boat.global_position = at
	boat.global_rotation = 0.0
	boat.velocity = Vector2.ZERO
	boat.sail_amount = 1.0

func _beam_reach(main: Node, player, enemy) -> void:
	main.wind_to = Vector2.RIGHT
	_place(player, Vector2(0, -700))
	_place(enemy, Vector2(0, 500))
	for _i in 100:
		await physics_frame
	var sloop_speed: float = player.velocity.length()
	var chaser_speed: float = enemy.velocity.length()
	check(sloop_speed > chaser_speed, "on the same reach the sloop is faster (%.1f vs %.1f)" % [sloop_speed, chaser_speed])
	check(chaser_speed > sloop_speed * 0.75, "the chaser is in the same range, not crawling (%.1f vs %.1f)" % [chaser_speed, sloop_speed])
	check(sloop_speed > 140.0, "the sloop is actually making way (%.1f)" % sloop_speed)

func _upwind(main: Node, player, enemy) -> void:
	main.wind_to = Vector2.DOWN
	_place(player, Vector2(0, -1400))
	_place(enemy, Vector2(0, 0))
	for _i in 120:
		await physics_frame
	var forward: Vector2 = -enemy.global_transform.y
	var into := absf(wrapf(forward.angle() - Vector2.UP.angle(), -PI, PI))
	var north: float = enemy.velocity.dot(Vector2.UP)
	check(into >= 0.7, "the chaser will not point into the wind (%.2f rad off)" % into)
	check(north < 55.0, "the chaser is not driving straight upwind (northward %.1f)" % north)
	check(absf(enemy.velocity.x) > 15.0, "the chaser is reaching off on a tack (%.1f)" % enemy.velocity.x)

func _oars_upwind(main: Node, boss) -> void:
	main.wind_to = Vector2.DOWN
	_place(main.player, Vector2(0, -1400))
	_place(boss, Vector2(400, 0))
	for _i in 100:
		await physics_frame
	var north: float = boss.velocity.dot(Vector2.UP)
	var forward: Vector2 = -boss.global_transform.y
	var into := absf(wrapf(forward.angle() - Vector2.UP.angle(), -PI, PI))
	check(boss.hull.propulsion == "oar", "the flagship is oared")
	check(north > 70.0, "oars still make way into the wind (%.1f)" % north)
	check(into < 0.45, "the flagship can point at the prey (%.2f rad off)" % into)
