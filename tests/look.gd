extends SceneTree

## Headless checks for the drawn hulls and the world-space wake.
## A screenshot still needs a real window; this only checks the wiring.

var errors: PackedStringArray = []

func _initialize() -> void:
	_run()

func _run() -> void:
	var shader: Shader = load("res://shaders/sea.gdshader")
	var code := shader.code
	check(code.contains("shoal_color") and code.contains("foam_color") and code.contains("swell"), "the sea shader has depth color, swell, and foam")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.start_game()
	await process_frame
	for _i in 20:
		await physics_frame
	var boat: Node = main.player
	check(_particle_count(boat) == 0, "the player hull has no particle layer")
	check(boat.get_node_or_null("HullArt") != null, "the player draws a hull")
	var ribbon := main.get_node_or_null("World/WakeRibbon")
	check(ribbon != null, "a wake ribbon exists in the world")
	check(ribbon != null and not boat.is_ancestor_of(ribbon), "the wake is not parented to the boat")
	check(boat.hull_art.profile == "cutter", "the drawn hull follows the sailed class")
	main.player.apply_hull(HullCatalog.hull("galley"))
	check(boat.hull_art.oared, "the galley drawing is the oared hull")
	var enemy = load("res://scenes/enemy_ship.tscn").instantiate()
	main.entities.add_child(enemy)
	await process_frame
	check(enemy.get_node_or_null("HullArt") != null, "enemies draw a wooden hull")
	check(_particle_count(enemy) == 0, "enemies have no particle layer on the hull")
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

func _particle_count(node: Node) -> int:
	var count := 0
	if node is GPUParticles2D:
		count += 1
	for child in node.get_children():
		count += _particle_count(child)
	return count
