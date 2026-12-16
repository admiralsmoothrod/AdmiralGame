extends SceneTree

## Headless checks for the WASD hold bug and the extra effect layers.
## This does not prove a particular keyboard layout. It does prove the match
## rule that made physical-only tests pass, and that a held key now turns and
## thrusts for many physics frames.

const SailInput := preload("res://scripts/sail_input.gd")

var errors: PackedStringArray = []

func _initialize() -> void:
	_run()

func _run() -> void:
	_prove_physical_only_mismatch()
	_check_effects()
	await process_frame
	await _check_sailing()
	await _check_after_menu()
	await _check_echo_hold()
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

func _key(code: int, physical: int, label: int, pressed: bool, echo: bool) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code as Key
	ev.physical_keycode = physical as Key
	ev.key_label = label as Key
	ev.pressed = pressed
	ev.echo = echo
	ev.unicode = 119 if code == KEY_W else 0
	ev.location = KEY_LOCATION_LEFT if code != 0 or physical != 0 else KEY_LOCATION_UNSPECIFIED
	return ev

func _prove_physical_only_mismatch() -> void:
	if not InputMap.has_action("_proof_phys"):
		InputMap.add_action("_proof_phys", 0.2)
	InputMap.action_erase_events("_proof_phys")
	var only_physical := InputEventKey.new()
	only_physical.physical_keycode = KEY_W
	InputMap.action_add_event("_proof_phys", only_physical)

	var synthetic := _key(0, KEY_W, 0, true, false)
	var realistic := _key(KEY_W, 0, KEY_W, true, false)
	check(InputMap.event_is_action(synthetic, "_proof_phys"), "synthetic physical-only event matches a physical-only binding")
	check(not InputMap.event_is_action(realistic, "_proof_phys"), "real keycode event with physical_keycode 0 does not match a physical-only binding")

	var echoed := _key(KEY_W, 0, KEY_W, true, true)
	Input.parse_input_event(echoed)
	Input.flush_buffered_events()
	check(not Input.is_key_pressed(KEY_W), "an echo does not set is_key_pressed")
	check(not Input.is_action_pressed("_proof_phys"), "physical-only action does not press for a keycode echo with no scan code")

	SailInput.install()
	for action in ["throttle_forward", "throttle_back", "turn_left", "turn_right", "fire"]:
		var fields: Dictionary = SailInput.fields_for(action)
		check(fields["code"] and fields["physical"] and fields["label"], "%s is bound by keycode, physical key, and key label" % action)
	check(InputMap.event_is_action(realistic, "throttle_forward"), "keycode-only W matches throttle_forward after install")
	check(InputMap.event_is_action(synthetic, "throttle_forward"), "physical-only W still matches throttle_forward")
	var label_only := _key(0, 0, KEY_W, true, false)
	check(InputMap.event_is_action(label_only, "throttle_forward"), "key-label W matches throttle_forward")

	var echoed_again := echoed.duplicate()
	Input.parse_input_event(echoed_again)
	Input.flush_buffered_events()
	SailInput.note_key(echoed_again)
	check(Input.is_action_pressed("throttle_forward"), "keycode binding stays pressed for an echo that has no scan code")
	check(not Input.is_key_pressed(KEY_W), "is_key_pressed is still false for that echo, which is why polling it was not enough")
	check(SailInput.down("throttle_forward"), "SailInput.down stays true from the action")

	var false_echo := _key(KEY_W, KEY_W, KEY_W, false, true)
	Input.parse_input_event(false_echo)
	Input.flush_buffered_events()
	SailInput.note_key(false_echo)
	check(SailInput.axis("throttle_back", "throttle_forward") > 0.5, "a pressed=false echo does not drop the hold")
	var joy_stick := false
	var joy_fire := false
	for ev in InputMap.action_get_events("throttle_forward"):
		if ev is InputEventJoypadMotion:
			joy_stick = true
	for ev in InputMap.action_get_events("fire"):
		if ev is InputEventJoypadButton:
			joy_fire = true
	check(joy_stick, "throttle_forward keeps the left stick")
	check(joy_fire, "fire keeps the joypad button")
	check(SailInput.debug_text().contains("F3") and SailInput.debug_text().contains("last key"), "debug text lists the raw key fields")

func _check_effects() -> void:
	var specs := [
		["res://effects/ship_wake.tscn", false],
		["res://effects/muzzle_flash.tscn", true],
		["res://effects/projectile_trail.tscn", false],
		["res://effects/explosion.tscn", true],
		["res://effects/water_impact.tscn", true],
	]
	for spec in specs:
		var particles := load(spec[0]).instantiate() as GPUParticles2D
		var shader_children := 0
		for child in particles.get_children():
			if child is GPUParticles2D:
				shader_children += 1
		check(shader_children == 0, "%s has no extra particle layer" % spec[0])
		check(particles.process_material is ParticleProcessMaterial, "%s uses ParticleProcessMaterial" % spec[0])
		check(not (particles.process_material is ShaderMaterial), "%s does not use a particle shader as the process material" % spec[0])
		if spec[0].ends_with("ship_wake.tscn") or spec[0].ends_with("projectile_trail.tscn"):
			check(particles.local_coords == false, "%s leaves particles in world space" % spec[0])
		if spec[1]:
			check(particles.one_shot, "%s stays one-shot" % spec[0])
		particles.free()

func _check_sailing() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.start_game()
	await process_frame
	var boat: CharacterBody2D = main.player
	var focus_sink := Button.new()
	focus_sink.focus_mode = Control.FOCUS_ALL
	focus_sink.position = Vector2(400, 400)
	focus_sink.size = Vector2(120, 40)
	root.add_child(focus_sink)
	focus_sink.grab_focus()

	await _hold_key(KEY_W, 0, KEY_W)
	check(boat.velocity.length() > 50.0, "held W (keycode set, physical 0) thrusts, speed=%.1f" % boat.velocity.length())
	_release_all()
	await process_frame
	await process_frame
	boat.velocity = Vector2.ZERO
	boat.rotation = 0.0
	boat.global_position = Vector2.ZERO

	await _hold_key(0, KEY_W, 0)
	check(boat.velocity.length() > 50.0, "held W (physical only) thrusts, speed=%.1f" % boat.velocity.length())
	_release_all()
	await process_frame
	await process_frame
	boat.velocity = Vector2.ZERO
	boat.rotation = 0.0

	var before := boat.rotation
	await _hold_key(KEY_A, KEY_A, KEY_A)
	var turned := absf(boat.rotation - before)
	check(turned > 0.4, "held A turns continuously (%.2f rad, one frame would be ~0.04)" % turned)
	var stopped_at := boat.rotation
	_release_all()
	await process_frame
	await process_frame
	for _i in 18:
		await physics_frame
	check(absf(boat.rotation - stopped_at) < 0.28, "releasing A stops the turn")

	boat.rotation = 0.0
	boat.velocity = Vector2.ZERO
	var shots_before := _count_shots(main)
	Input.parse_input_event(_key(KEY_SPACE, KEY_SPACE, KEY_SPACE, true, false))
	Input.parse_input_event(_key(KEY_RIGHT, KEY_RIGHT, KEY_RIGHT, true, false))
	await process_frame
	for _i in 20:
		focus_sink.grab_focus()
		await physics_frame
	check(absf(boat.rotation) > 0.4, "held right arrow turns while a control has focus")
	check(_count_shots(main) > shots_before, "held space fires together with the turn")
	_release_all()

func _check_after_menu() -> void:
	for i in 4:
		DirAccess.remove_absolute("user://admirals/slot_%d.cfg" % i)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var title := main.find_child("TitleSail", true, false) as Button
	check(title != null, "the title has a Set Sail button")
	title.pressed.emit()
	await process_frame
	var make := main.find_child("NewCareer_0", true, false) as Button
	check(make != null, "an empty slot offers a new career")
	make.pressed.emit()
	await process_frame
	var next := main.find_child("NextButton", true, false) as Button
	check(next != null, "the admiralty has a Next button")
	next.pressed.emit()
	await process_frame
	next.pressed.emit()
	await process_frame
	var confirm := main.find_child("ConfirmSail", true, false) as Button
	check(confirm != null, "the last step is the Set Sail button")
	confirm.grab_focus()
	confirm.pressed.emit()
	await process_frame
	await process_frame
	check(not main._admiralty_open(), "the menu closes when the voyage starts")
	check(main.admiralty.process_mode == Node.PROCESS_MODE_DISABLED, "the closed menu does not keep processing")
	check(not main.get_tree().paused, "the voyage is not left paused")
	check(root.get_viewport().gui_get_focus_owner() == null, "leaving the menu releases focus")
	var letter := InputEventKey.new()
	letter.keycode = KEY_W
	letter.pressed = true
	check(not letter.is_action("ui_up"), "W is not bound as a menu key")
	var boat: CharacterBody2D = main.player
	main.wind_locked = true
	main.wind_to = Vector2.RIGHT
	main.wind_strength = 1.0
	boat.sail_amount = 0.2
	boat.velocity = Vector2.ZERO
	var physical := InputEventKey.new()
	physical.device = -1
	physical.keycode = KEY_NONE
	physical.physical_keycode = KEY_W
	physical.key_label = KEY_NONE
	physical.unicode = 0
	physical.pressed = true
	Input.parse_input_event(physical)
	await process_frame
	for _i in 36:
		await physics_frame
	check(boat.last_trim > 0.5, "physical-only W resolves to sail trim %.2f" % boat.last_trim)
	check(boat.sail_amount > 0.55, "physical-only W raises sail after the menu, sail=%.2f" % boat.sail_amount)
	_release_all()
	await process_frame
	boat.sail_amount = 0.2
	boat.velocity = Vector2.ZERO
	var only_unicode := InputEventKey.new()
	only_unicode.unicode = 119
	only_unicode.pressed = true
	Input.parse_input_event(only_unicode)
	await process_frame
	for _i in 30:
		await physics_frame
	check(boat.sail_amount > 0.45, "a unicode-only W still raises sail after the menu, sail=%.2f" % boat.sail_amount)
	check(boat.velocity.length() > 40.0, "a unicode-only W still sails after the menu, speed=%.1f" % boat.velocity.length())
	for key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE]:
		var up := InputEventKey.new()
		up.keycode = key
		up.unicode = 119 if key == KEY_W else 0
		up.pressed = false
		Input.parse_input_event(up)
	Input.flush_buffered_events()
	await process_frame
	boat.velocity = Vector2.ZERO
	boat.rotation = 0.0
	var focus_sink := Button.new()
	focus_sink.focus_mode = Control.FOCUS_ALL
	root.add_child(focus_sink)
	focus_sink.grab_focus()
	var before := boat.rotation
	Input.parse_input_event(_key(0, KEY_A, 0, true, false))
	await process_frame
	for _i in 25:
		focus_sink.grab_focus()
		await physics_frame
	check(absf(boat.rotation - before) > 0.4, "physical-only A turns while a control has focus (%.2f)" % absf(boat.rotation - before))
	main.input_debug_on = true
	main._process(0.016)
	var readout: String = main.input_debug_label.text
	check(readout.contains("trim") and readout.contains("steer") and readout.contains("last key"), "F3 shows raw keys and the resolved trim and steer")
	_release_all()

func _check_echo_hold() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.start_game()
	main.wind_locked = true
	main.wind_to = Vector2.RIGHT
	main.wind_strength = 1.0
	var boat: CharacterBody2D = main.player
	var down := _key(KEY_W, KEY_W, KEY_W, true, false)
	down.unicode = 119
	Input.parse_input_event(down)
	for _i in 14:
		await physics_frame
	check(boat.last_trim > 0.8, "trim settles while W is held, trim=%.2f" % boat.last_trim)
	var dropped := false
	var lowest: float = boat.last_trim
	for _i in 30:
		# Windows repeat: ToUnicode posts a real KEYUP, then the next echo.
		var spurious := _key(KEY_W, KEY_W, KEY_W, false, false)
		spurious.unicode = 119
		var echo_down := _key(KEY_W, KEY_W, KEY_W, true, true)
		echo_down.unicode = 119
		Input.parse_input_event(spurious)
		Input.parse_input_event(echo_down)
		await physics_frame
		lowest = minf(lowest, boat.last_trim)
		if not SailInput.down("throttle_forward") or boat.last_trim < 0.75:
			dropped = true
	check(not dropped, "held W never drops across Windows echo repeats, lowest trim %.2f" % lowest)
	Input.parse_input_event(_key(KEY_W, KEY_W, KEY_W, false, false))
	await physics_frame
	check(SailInput.down("throttle_forward"), "a lone KEYUP does not drop the hold before the next repeat")
	var again := _key(KEY_W, KEY_W, KEY_W, true, true)
	again.unicode = 119
	Input.parse_input_event(again)
	await physics_frame
	check(SailInput.down("throttle_forward") and boat.last_trim > 0.75, "the following echo keeps trim steady, trim=%.2f" % boat.last_trim)
	_release_all()

func _hold_key(code: int, physical: int, label: int) -> void:
	Input.parse_input_event(_key(code, physical, label, true, false))
	await process_frame
	await process_frame
	for _i in 25:
		await physics_frame

func _release_all() -> void:
	for key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SPACE]:
		Input.parse_input_event(_key(key, key, key, false, false))
	Input.flush_buffered_events()

func _count_shots(main: Node) -> int:
	var count := 0
	for child in main.entities.get_children():
		if "from_player" in child and bool(child.from_player):
			count += 1
	return count
