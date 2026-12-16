extends SceneTree

## Clicks every Admiralty button with pressed.emit, the same path as a real click.
## Immediate free() on that path prints "Object is locked".

var errors: PackedStringArray = []

func _initialize() -> void:
	_run()

func _run() -> void:
	_wipe_slots()
	await _back_to_title()
	await _new_career()
	await _continue_slot()
	await _permadeath()
	_wipe_slots()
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

func _wipe_slots() -> void:
	DirAccess.make_dir_recursive_absolute("user://admirals")
	var folder := DirAccess.open("user://admirals")
	if folder:
		for i in 4:
			folder.remove("slot_%d.cfg" % i)

func _boot() -> Node:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	return main

func _find_button(main: Node, fragment: String) -> Button:
	for node in main.find_children("*", "Button", true, false):
		if node is Button and fragment in node.text:
			return node
	return null

func _press(main: Node, fragment: String) -> void:
	var button := _find_button(main, fragment)
	check(button != null, "found '%s'" % fragment)
	if button:
		button.pressed.emit()

func _back_to_title() -> void:
	var main := await _boot()
	_press(main, "Set Sail")
	check(main.admiralty.visible, "Set Sail opens the admiralty")
	_press(main, "Back")
	check(main.title_layer.visible and not main.admiralty.visible, "Back returns to the title")
	main.queue_free()
	await process_frame

func _new_career() -> void:
	var main := await _boot()
	_press(main, "Set Sail")
	_press(main, "Slot 1")
	check(_find_button(main, "Take the helm") != null, "an empty slot opens the new admiral screen")
	for mode in ["Easy", "Normal", "Permadeath", "Story", "Easy"]:
		_press(main, mode)
		await process_frame
		await process_frame
	for hull_name in ["Cutter", "Ballista skiff", "Oared galley", "Harpooner", "Fast sloop"]:
		_press(main, hull_name)
		await process_frame
		await process_frame
	var easy := _find_button(main, "Easy")
	var sloop := _find_button(main, "Fast sloop")
	check(easy != null and "selected" in easy.text, "Easy stays selected")
	check(sloop != null and "selected" in sloop.text, "the sloop stays selected")
	_press(main, "Take the helm")
	await process_frame
	check(main.state == main.State.PLAYING, "Take the helm reaches the sea")
	check(main.difficulty == "easy" and main.hull_id == "sloop", "the sea uses Easy and the sloop")
	check(main.player.hull != null and main.player.hull.hull_id == "sloop", "the boat is the saved sloop")
	var saved: Dictionary = main._read_slot(0)
	check(str(saved.get("hull_id", "")) == "sloop" and int(saved.get("seed", 0)) != 0, "slot 1 stored the ship and a seed")
	main.queue_free()
	await process_frame

func _continue_slot() -> void:
	var main := await _boot()
	var before: Dictionary = main._read_slot(0)
	_press(main, "Set Sail")
	_press(main, "Slot 1")
	await process_frame
	check(main.state == main.State.PLAYING, "an existing slot continues into the sea")
	check(main.hull_id == "sloop" and main.difficulty == "easy", "continue keeps the saved ship and mode")
	check(int(main.slot_seed) == int(before.get("seed", -1)), "continue keeps that slot's seed")
	check(_find_button(main, "Take the helm") == null, "continue does not open a new admiral")
	main.queue_free()
	await process_frame

func _permadeath() -> void:
	var main := await _boot()
	_press(main, "Set Sail")
	_press(main, "Slot 2")
	_press(main, "Permadeath")
	await process_frame
	await process_frame
	_press(main, "Oared galley")
	await process_frame
	await process_frame
	_press(main, "Take the helm")
	await process_frame
	check(main.difficulty == "permadeath" and main.hull_id == "galley", "permadeath puts the galley to sea")
	check(not main._read_slot(1).is_empty(), "the permadeath slot is stored")
	main.player.take_damage(50)
	await create_timer(1.2, true).timeout
	check(main.state == main.State.GAME_OVER, "a loss reaches game over")
	check(main._read_slot(1).is_empty(), "permadeath deletes that slot")
	_press(main, "Sail again")
	await process_frame
	check(main.admiralty.visible, "Sail again after permadeath returns to the admiralty")
	var slot := _find_button(main, "Slot 2")
	check(slot != null and "empty" in slot.text, "the deleted slot shows as empty")
	_press(main, "Back")
	check(main.title_layer.visible and not main.admiralty.visible, "Back still leaves the admiralty")
	main.queue_free()
	await process_frame
