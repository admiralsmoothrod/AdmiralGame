extends SceneTree

## Headless checks for data-driven hulls, points of sail, and save slots.
## Feel, water, and whether a broadside pass is fun still need a real playtest.

var errors: PackedStringArray = []

func _initialize() -> void:
	_run()

func _run() -> void:
	_check_hulls()
	_check_points()
	await _check_play()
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

func _check_hulls() -> void:
	var found := HullCatalog.all()
	check(found.size() == 5, "five starter hulls load (%d)" % found.size())
	var by_id := {}
	for item in found:
		by_id[item.hull_id] = item
	var cutter: ShipHull = by_id["cutter"]
	check(cutter.mounts.size() == 1 and cutter.weapons.size() == 1, "cutter has one mount and one gun")
	check(cutter.weapons[0].kind == "cannon" and cutter.weapons[0].reload >= 1.2, "cutter gun is a slow cannon")
	check(is_equal_approx(cutter.mounts[0].facing, -PI * 0.5), "cutter mount faces the bow")
	var skiff: ShipHull = by_id["skiff"]
	check(skiff.mounts.size() == 2, "skiff has two mounts")
	check(skiff.mounts[0].arc_name == "port" and skiff.mounts[1].arc_name == "starboard", "skiff mounts are broadsides")
	check(skiff.weapons[0].kind == "ballista" and skiff.weapons[1].kind == "ballista", "skiff weapons are ballistae")
	var galley: ShipHull = by_id["galley"]
	check(galley.propulsion == "oar" and galley.weapons[0].kind == "ram", "galley is oared and rams")
	check(galley.crew_slots >= 4 and galley.hold_size > 0, "galley has crew slots and a hold")
	var harpooner: ShipHull = by_id["harpooner"]
	check(harpooner.weapons[0].kind == "harpoon" and harpooner.weapons[0].snare_time > 1.0, "harpooner snags")
	var sloop: ShipHull = by_id["sloop"]
	check(sloop.hold_size >= 16 and sloop.max_speed > cutter.max_speed, "sloop is fast and has the big hold")
	check(sloop.weapons[0].damage <= cutter.weapons[0].damage, "sloop gun is not the cutter's")

func _check_points() -> void:
	var north := Vector2.UP
	var irons := Sailing.point_factor(north, Vector2.DOWN)
	var close := Sailing.point_factor(north, -north.rotated(0.95))
	var beam := Sailing.point_factor(north, Vector2.RIGHT)
	var broad := Sailing.point_factor(north, -north.rotated(2.3))
	var running := Sailing.point_factor(north, Vector2.UP)
	check(irons < 0.1, "in irons is near zero (%.2f)" % irons)
	check(close > 0.3 and close < beam, "close-hauled is slow (%.2f)" % close)
	check(beam > 0.9 and beam >= broad and beam >= running, "beam reach is the fastest (%.2f)" % beam)
	check(broad > running and broad > 0.8, "broad reach stays fast (%.2f)" % broad)
	check(running > 0.5 and running < beam, "running is decent (%.2f)" % running)
	var slow := Sailing.turn_rate(1.0, 10.0, 150.0, 2.0)
	var fast := Sailing.turn_rate(1.0, 150.0, 150.0, 2.0)
	check(slow > fast * 2.0, "a slow hull turns tighter than a fast one")

func _check_play() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(main.get_node_or_null("HUD/WindRose") != null or main.wind_rose != null, "the HUD has a wind indicator")
	var pickup_script: Script = load("res://scripts/pickup.gd")
	check(pickup_script.get_script_constant_map().has("Kind"), "pickups still have a kind")
	var kind: Dictionary = pickup_script.get_script_constant_map()["Kind"]
	check(kind.has("REPAIR") and kind.has("AMMO") and not kind.has("RAPID") and not kind.has("SPREAD"), "only repair and ammo remain")

	main.slot_index = 3
	main.difficulty = "normal"
	main.hull_id = "sloop"
	main.slot_seed = 424242
	main._save_slot()
	var saved: Dictionary = main._read_slot(3)
	check(int(saved["seed"]) == 424242 and str(saved["hull_id"]) == "sloop", "a slot keeps its own seed and ship")
	check(str(saved["difficulty"]) == "normal" and str(saved["crew_loss"]) == "dead", "normal stores dead-until-hired crew")
	check(bool(saved["lose_fitted_gear"]), "normal stores the fitted-gear loss default")

	main.hull_id = "cutter"
	main.difficulty = "story"
	main.start_game()
	await process_frame
	var boat = main.player
	check(boat.hull != null and boat.hull.hull_id == "cutter", "the sandbox starts on the saved hull")
	main.wind_locked = true
	boat.sail_amount = 1.0
	boat.velocity = Vector2.ZERO
	boat.rotation = 0.0
	main.wind_to = Vector2.DOWN
	main.wind_strength = 1.0
	for _i in 30:
		await physics_frame
	check(boat.velocity.length() < 20.0, "a sailing hull in irons barely moves (%.1f)" % boat.velocity.length())

	boat.apply_hull(HullCatalog.hull("galley"))
	boat.sail_amount = 1.0
	boat.velocity = Vector2.ZERO
	boat.rotation = 0.0
	main.wind_to = Vector2.DOWN
	for _i in 40:
		await physics_frame
	check(boat.velocity.length() > 60.0, "oars make way in a headwind (%.1f)" % boat.velocity.length())

	var enemy_scene: PackedScene = load("res://scenes/enemy_ship.tscn")
	var enemy = enemy_scene.instantiate()
	enemy.kind = enemy.Kind.CHASER
	main.entities.add_child(enemy)
	enemy.grace = 0.0
	enemy.health = 10
	enemy.global_position = boat.global_position + Vector2(0, -40)
	var before_hp: int = enemy.health
	boat._touch_enemies()
	check(enemy.health < before_hp, "the galley boarding stub hurts on contact")

	boat.apply_hull(HullCatalog.hull("harpooner"))
	boat.ammo = 4
	boat.fire_cooldown = 0.0
	enemy.apply_snare(0.0)
	var shot = load("res://scenes/projectile.tscn").instantiate()
	shot.setup(Vector2.UP, true, 1)
	shot.snare_time = 3.5
	shot._on_body_entered(enemy)
	check(enemy.snare > 1.0, "a harpoon snare sticks")

	var ammo_before: int = boat.ammo
	boat.apply_pickup(1)
	check(boat.ammo == ammo_before + 8 and boat.rapid_time == 0.0, "ammo applies immediately and does not start a buff")
	boat.health = 4
	boat.apply_pickup(0)
	check(boat.health == 7, "repairs apply immediately")

	main._show_slot_list()
	main._show_new_admiral()
	check(main.find_child("Choice_story", true, false) != null, "a new admiral starts by choosing a sinking mode")
	check(main.find_child("Choice_cutter", true, false) == null, "the hull choice waits for its own step")
	main.difficulty = "permadeath"
	main.slot_index = 3
	main._save_slot()
	main._open_game_over()
	check(main._read_slot(3).is_empty(), "permadeath clears that slot")
	main._clear_slot(3)
