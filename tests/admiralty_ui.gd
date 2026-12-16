extends SceneTree

## Drives every Admiralty path by emitting button signals.
## Rebuilding a step must remove_child + queue_free, or this prints "Object is locked".

var errors: PackedStringArray = []

func _initialize() -> void:
	_run()

func _run() -> void:
	_wipe_slots()
	await _back_to_title()
	await _keyboard()
	await _new_career()
	await _continue_slot()
	await _custom_toggles()
	await _delete_slot()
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

func _button(main: Node, node_name: String) -> Button:
	var node := main.find_child(node_name, true, false)
	check(node is Button, "found %s" % node_name)
	return node as Button

func _press(main: Node, node_name: String) -> void:
	var button := _button(main, node_name)
	if button:
		button.pressed.emit()

func _toggle(main: Node, node_name: String, on: bool) -> void:
	var button := main.find_child(node_name, true, false) as BaseButton
	check(button != null, "found %s" % node_name)
	if button:
		button.set_pressed_no_signal(on)
		button.toggled.emit(on)

func _press_text(main: Node, fragment: String) -> void:
	var found: Button = null
	for node in main.find_children("*", "Button", true, false):
		if node is Button and fragment in node.text and node.is_visible_in_tree():
			found = node
			break
	check(found != null, "found visible '%s'" % fragment)
	if found:
		found.pressed.emit()

func _key(main: Node, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	main._input(event)

func _gold(button: Button) -> bool:
	var style := button.get_theme_stylebox("normal") as StyleBoxFlat
	return style != null and style.border_color.r > 0.8 and style.get_border_width(SIDE_TOP) >= 3

func _label_text(main: Node, node_name: String) -> String:
	var label := main.find_child(node_name, true, false) as Label
	check(label != null, "found label %s" % node_name)
	return label.text if label else ""

func _shot(filename: String) -> void:
	var dir := OS.get_environment("ADMIRAL_SHOTS")
	if dir == "":
		return
	for _i in 3:
		await process_frame
	if DisplayServer.get_name() == "headless":
		print("shot skip headless ", filename)
		return
	var texture: ViewportTexture = root.get_viewport().get_texture()
	if texture == null:
		print("shot skip no texture ", filename)
		return
	var image := texture.get_image()
	if image == null or image.is_empty():
		print("shot skip empty ", filename)
		return
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(filename + ".png")
	var err := image.save_png(path)
	print("shot ", path, " ", err, " ", image.get_width(), "x", image.get_height(), " viewport ", root.size)

func _back_to_title() -> void:
	var main := await _boot()
	_press(main, "TitleSail")
	await process_frame
	check(main.admiralty.visible, "Set Sail opens the admiralty")
	check(main.admiralty.current_step() == "slot", "the admiralty opens on Slot")
	check(_label_text(main, "SlotState_0").to_lower().contains("empty"), "slot 1 starts empty")
	check(_label_text(main, "SlotKicker_3") == "Slot 4", "four slots are labeled")
	var slot_pill := _button(main, "Step_slot")
	var diff_pill := _button(main, "Step_difficulty")
	check(slot_pill != null and not slot_pill.disabled, "the Slot step is the current one")
	check(diff_pill != null and diff_pill.disabled, "later steps wait until a new career starts")
	await _shot("01-slots-empty")
	_press(main, "BackButton")
	check(main.title_layer.visible and not main.admiralty.visible, "Back returns to the title")
	main.queue_free()
	await process_frame

func _keyboard() -> void:
	var main := await _boot()
	_press(main, "TitleSail")
	_press(main, "NewCareer_0")
	await process_frame
	var focus := main.get_viewport().gui_get_focus_owner()
	check(focus != null and str(focus.name) == "Choice_story", "focus starts on Story")
	var story := _button(main, "Choice_story")
	var easy := _button(main, "Choice_easy")
	check(story.focus_mode == Control.FOCUS_ALL, "difficulty cards take keyboard focus")
	check(story.focus_neighbor_right == story.get_path_to(easy), "right from Story is Easy")
	check(easy.focus_neighbor_left == easy.get_path_to(story), "left from Easy is Story")
	var hover := story.get_theme_stylebox("hover") as StyleBoxFlat
	var normal := story.get_theme_stylebox("normal") as StyleBoxFlat
	var ring := story.get_theme_stylebox("focus") as StyleBoxFlat
	check(hover != null and normal != null and hover.border_color != normal.border_color, "cards have a hover border")
	check(ring != null and ring.bg_color.a < 0.2, "focus draws a ring over the card")
	_key(main, KEY_RIGHT)
	focus = main.get_viewport().gui_get_focus_owner()
	check(focus != null and str(focus.name) == "Choice_easy", "Right moves to Easy")
	_key(main, KEY_LEFT)
	focus = main.get_viewport().gui_get_focus_owner()
	check(focus != null and str(focus.name) == "Choice_story", "Left moves back to Story")
	_key(main, KEY_DOWN)
	focus = main.get_viewport().gui_get_focus_owner()
	check(focus != null and str(focus.name) == "AdvancedToggle", "Down reaches Advanced")
	_key(main, KEY_ENTER)
	check(main.admiralty.advanced_open, "Enter opens Advanced")
	_key(main, KEY_DOWN)
	focus = main.get_viewport().gui_get_focus_owner()
	check(focus != null and str(focus.name) == "Crew_knocked_out", "Down from Advanced reaches crew on Story")
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = 1.0
	main._input(motion)
	focus = main.get_viewport().gui_get_focus_owner()
	check(focus != null and str(focus.name) == "Crew_dead", "the stick moves to the other crew choice")
	motion.axis_value = 0.0
	main._input(motion)
	var cancel := InputEventJoypadButton.new()
	cancel.button_index = JOY_BUTTON_B
	cancel.pressed = true
	main._input(cancel)
	check(main.admiralty.current_step() == "slot", "B goes back to the slots")
	_key(main, KEY_ESCAPE)
	check(main.title_layer.visible and not main.admiralty.visible, "Esc leaves the admiralty")
	main.queue_free()
	await process_frame

func _new_career() -> void:
	var main := await _boot()
	_press(main, "TitleSail")
	_press(main, "NewCareer_0")
	await process_frame
	check(main.admiralty.current_step() == "difficulty", "an empty slot opens Difficulty")
	check(not _button(main, "Step_slot").disabled, "Slot stays available behind you")
	check(_button(main, "Step_ship").disabled, "Ship is not open yet")
	for mode in AdmiraltyMenu.MODES:
		var card := _button(main, "Choice_" + mode)
		var loss := card.find_child("LossLine", true, false) as Label
		check(loss != null and loss.text == str(AdmiraltyMenu.MODE_LOSS[mode]), "%s explains what you lose" % mode)
		_press(main, "Choice_" + mode)
		for other in AdmiraltyMenu.MODES:
			var other_card := _button(main, "Choice_" + other)
			var on: bool = other == mode
			check(bool(other_card.get_meta("selected")) == on, "%s selected is %s" % [other, on])
			check(_gold(other_card) == on, "%s highlight is %s" % [other, on])
	_press(main, "Choice_story")
	var gear := main.find_child("GearToggle", true, false) as BaseButton
	check(gear != null and gear.disabled and not gear.button_pressed, "Story does not offer fitted-gear loss")
	check(_button(main, "Crew_knocked_out").button_pressed, "Story defaults to knocked out")
	_toggle(main, "AdvancedToggle", true)
	await _shot("02-difficulty")
	_press(main, "Choice_normal")
	check(not gear.disabled and gear.button_pressed, "Normal defaults to losing fitted gear")
	check(_button(main, "Crew_dead").button_pressed, "Normal defaults to dead until rehired")
	await _shot("03-difficulty-advanced")
	_toggle(main, "GearToggle", false)
	_toggle(main, "Crew_knocked_out", true)
	check(not main.admiralty.pending_lose_gear, "the fitted-gear toggle can stay off")
	check(main.admiralty.pending_crew == "knocked_out", "crew can be knocked out on Normal")
	_press(main, "Choice_easy")
	check(gear.disabled and not gear.button_pressed, "leaving Normal restores the fitted-gear default")
	check(_button(main, "Crew_knocked_out").button_pressed, "Easy defaults back to knocked out")
	_press(main, "NextButton")
	await process_frame
	check(main.admiralty.current_step() == "ship", "Next opens the ships")
	var cutter_hull := HullCatalog.hull("cutter")
	var sloop_hull := HullCatalog.hull("sloop")
	var galley_hull := HullCatalog.hull("galley")
	var skiff_hull := HullCatalog.hull("skiff")
	for hull in HullCatalog.all():
		var card := _button(main, "Choice_" + hull.hull_id)
		var role := card.find_child("RoleLine", true, false) as Label
		var note := card.find_child("WeaponLine", true, false) as Label
		var preview := card.find_child("HullPreview", true, false)
		check(role != null and role.text == hull.role_line and hull.role_line != "", "%s shows its role" % hull.hull_id)
		check(note != null and note.text == AdmiraltyMenu.weapon_note(hull), "%s shows its weapon note" % hull.hull_id)
		check(note.text.contains(hull.weapons[0].display_name), "%s names the weapon from data" % hull.hull_id)
		check(preview != null and preview.get_node("Art").get_script() == load("res://scripts/hull_art.gd"), "%s draws the hull" % hull.hull_id)
		check(preview.get_node("Art").profile == hull.hull_id, "%s preview uses that hull" % hull.hull_id)
		var ratios: Dictionary = AdmiraltyMenu.stat_ratios(hull)
		for stat in ["speed", "turn", "hold", "fire"]:
			var fill: ColorRect = card.find_child("Bar_" + stat, true, false).get_node("Track/Fill")
			check(is_equal_approx(fill.anchor_right, float(ratios[stat])), "%s %s bar matches the hull data" % [hull.hull_id, stat])
	check(AdmiraltyMenu.weapon_note(skiff_hull).contains("port") and AdmiraltyMenu.weapon_note(skiff_hull).contains("starboard"), "the skiff note names both broadsides")
	var sloop_card := _button(main, "Choice_sloop")
	var galley_card := _button(main, "Choice_galley")
	var cutter_card := _button(main, "Choice_cutter")
	check(_bar(sloop_card, "speed") > _bar(galley_card, "speed"), "the sloop's speed bar is longer than the galley's")
	check(_bar(sloop_card, "hold") > _bar(cutter_card, "hold"), "the sloop's hold bar is longer than the cutter's")
	check(_bar(galley_card, "fire") > _bar(sloop_card, "fire"), "the galley's firepower bar is longer than the sloop's")
	check(cutter_hull.role_line != "" and sloop_hull.role_line != "" and galley_hull.role_line != "", "starter roles come from the hull resources")
	for hull in HullCatalog.all():
		_press(main, "Choice_" + hull.hull_id)
		for other in HullCatalog.all():
			var on: bool = other.hull_id == hull.hull_id
			check(bool(_button(main, "Choice_" + other.hull_id).get_meta("selected")) == on, "%s ship selected is %s" % [other.hull_id, on])
	_press(main, "Choice_sloop")
	await _shot("04-ships")
	if DisplayServer.get_name() != "headless" and OS.get_environment("ADMIRAL_SHOTS") != "":
		var window := main.get_window()
		window.size = Vector2i(1680, 720)
		await _shot("04-ships-wide")
		window.size = Vector2i(1280, 720)
		await process_frame
	_press(main, "BackButton")
	check(main.admiralty.current_step() == "difficulty", "Back from the ships returns to Difficulty")
	check(bool(_button(main, "Choice_easy").get_meta("selected")), "Easy is still selected")
	_press(main, "NextButton")
	await process_frame
	check(bool(_button(main, "Choice_sloop").get_meta("selected")), "the sloop is still selected")
	_press(main, "Step_difficulty")
	check(main.admiralty.current_step() == "difficulty", "the Difficulty step can be reopened")
	_press(main, "NextButton")
	await process_frame
	_press(main, "NextButton")
	await process_frame
	check(main.admiralty.current_step() == "confirm", "Next opens Confirm")
	check(_label_text(main, "SummarySlot") == "Slot 1", "confirm names the slot")
	check(_label_text(main, "SummaryDifficulty").contains("Easy") and _label_text(main, "SummaryDifficulty").contains("cargo"), "confirm repeats the Easy loss")
	check(_label_text(main, "SummaryCrew").contains("Knocked out"), "confirm repeats the crew rule")
	check(_label_text(main, "SummaryGear").contains("Not at risk"), "confirm says fitted gear is safe on Easy")
	check(_label_text(main, "SummaryShip").contains("Fast sloop") and _label_text(main, "SummaryShip").contains(sloop_hull.role_line), "confirm repeats the ship")
	var sail := _button(main, "ConfirmSail")
	check(sail != null and sail.text == "Set Sail" and sail.custom_minimum_size.y >= 64, "Confirm has a large Set Sail button")
	await _shot("05-confirm")
	_key(main, KEY_ESCAPE)
	check(main.admiralty.current_step() == "ship", "Esc on Confirm goes back to the ships")
	_press(main, "NextButton")
	await process_frame
	_press(main, "ConfirmSail")
	await process_frame
	check(main.state == main.State.PLAYING, "Set Sail reaches the sea")
	check(main.difficulty == "easy" and main.hull_id == "sloop", "the sea uses Easy and the sloop")
	check(main.player.hull != null and main.player.hull.hull_id == "sloop", "the boat is the saved sloop")
	check(main.crew_loss == "knocked_out" and not main.lose_fitted_gear, "Easy keeps the knocked-out crew default")
	var saved: Dictionary = main._read_slot(0)
	check(str(saved.get("hull_id", "")) == "sloop" and int(saved.get("seed", 0)) != 0, "slot 1 stored the ship and a seed")
	check(str(saved.get("crew_loss", "")) == "knocked_out" and not bool(saved.get("lose_fitted_gear", true)), "slot 1 stored the Easy defaults")
	check(int(saved.get("last_played", 0)) > 0, "slot 1 remembers when it was sailed")
	main.queue_free()
	await process_frame

func _bar(card: Button, stat: String) -> float:
	var fill: ColorRect = card.find_child("Bar_" + stat, true, false).get_node("Track/Fill")
	return fill.anchor_right

func _continue_slot() -> void:
	var main := await _boot()
	var before: Dictionary = main._read_slot(0)
	_press(main, "TitleSail")
	await process_frame
	check(_label_text(main, "SlotState_0") == "Fast sloop", "the filled slot names the hull")
	check(_label_text(main, "SlotDetail_0") == "Easy", "the filled slot names the difficulty")
	check(_label_text(main, "SlotPlayed_0").begins_with("Last played"), "the filled slot shows when it was sailed")
	await _shot("06-slots-filled")
	_press(main, "Continue_0")
	await process_frame
	check(main.state == main.State.PLAYING, "Continue puts that career back to sea")
	check(main.hull_id == "sloop" and main.difficulty == "easy", "continue keeps the saved ship and mode")
	check(int(main.slot_seed) == int(before.get("seed", -1)), "continue keeps that slot's seed")
	check(main.admiralty.current_step() != "confirm", "continue does not ask for a new admiral")
	check(main.find_child("ConfirmSail", true, false) == null or not main.admiralty.visible, "the confirm button is not part of continue")
	main.queue_free()
	await process_frame

func _custom_toggles() -> void:
	var main := await _boot()
	_press(main, "TitleSail")
	_press(main, "NewCareer_3")
	_press(main, "Choice_normal")
	_toggle(main, "AdvancedToggle", true)
	_toggle(main, "GearToggle", false)
	_toggle(main, "Crew_knocked_out", true)
	_press(main, "NextButton")
	await process_frame
	_press(main, "Choice_cutter")
	_press(main, "NextButton")
	await process_frame
	check(_label_text(main, "SummaryGear").contains("Kept"), "confirm says fitted gear is kept")
	check(_label_text(main, "SummaryCrew").contains("Knocked out"), "confirm says the crew was set to knocked out")
	check(_label_text(main, "SummarySlot") == "Slot 4", "the fourth slot is the one being confirmed")
	_press(main, "ConfirmSail")
	await process_frame
	var saved: Dictionary = main._read_slot(3)
	check(str(saved.get("difficulty", "")) == "normal" and str(saved.get("hull_id", "")) == "cutter", "slot 4 stored Normal and the cutter")
	check(not bool(saved.get("lose_fitted_gear", true)), "Normal can keep fitted gear when the toggle is off")
	check(str(saved.get("crew_loss", "")) == "knocked_out", "Normal can use knocked-out crew")
	main.queue_free()
	await process_frame

func _delete_slot() -> void:
	var main := await _boot()
	_press(main, "TitleSail")
	await process_frame
	check(not main._read_slot(0).is_empty(), "slot 1 still has a career before delete")
	_press(main, "Delete_0")
	await process_frame
	check(main.admiralty.current_step() == "delete", "Delete asks before it removes anything")
	check(_button(main, "KeepCareer") != null and _button(main, "DeleteCareer") != null, "delete offers keep and delete")
	await _shot("07-delete-confirm")
	_press(main, "KeepCareer")
	await process_frame
	check(not main._read_slot(0).is_empty(), "Keep career leaves the slot in place")
	check(_label_text(main, "SlotState_0") == "Fast sloop", "the card is unchanged after cancelling")
	_press(main, "Delete_0")
	await process_frame
	_press(main, "BackButton")
	await process_frame
	check(not main._read_slot(0).is_empty(), "Back also cancels the delete")
	_press(main, "Delete_0")
	await process_frame
	_press(main, "DeleteCareer")
	await process_frame
	check(main._read_slot(0).is_empty(), "Delete career removes the save")
	check(_label_text(main, "SlotState_0").to_lower().contains("empty"), "the card shows an empty career")
	check(main.find_child("Continue_0", true, false) == null, "an empty slot offers a new career instead of continue")
	_press(main, "BackButton")
	check(main.title_layer.visible and not main.admiralty.visible, "Back still leaves the admiralty")
	main.queue_free()
	await process_frame

func _permadeath() -> void:
	var main := await _boot()
	_press(main, "TitleSail")
	_press(main, "NewCareer_1")
	_press(main, "Choice_permadeath")
	await process_frame
	check(_button(main, "Crew_dead").button_pressed, "Permadeath defaults to dead until rehired")
	var gear := main.find_child("GearToggle", true, false) as BaseButton
	check(gear != null and gear.disabled, "Permadeath does not offer a fitted-gear toggle")
	_press(main, "NextButton")
	await process_frame
	_press(main, "Choice_galley")
	_press(main, "NextButton")
	await process_frame
	check(_label_text(main, "SummaryDifficulty").contains("Full restart"), "confirm states the permadeath loss")
	check(_label_text(main, "SummaryShip").contains("Oared galley"), "confirm names the galley")
	_press(main, "ConfirmSail")
	await process_frame
	check(main.difficulty == "permadeath" and main.hull_id == "galley", "permadeath puts the galley to sea")
	check(not main._read_slot(1).is_empty(), "the permadeath slot is stored")
	main.player.take_damage(50)
	await create_timer(1.2, true).timeout
	check(main.state == main.State.GAME_OVER, "a loss reaches game over")
	check(main._read_slot(1).is_empty(), "permadeath deletes that slot")
	_press_text(main, "Sail again")
	await process_frame
	check(main.admiralty.visible, "Sail again after permadeath returns to the admiralty")
	check(_label_text(main, "SlotState_1").to_lower().contains("empty"), "the deleted slot shows as empty")
	_press(main, "BackButton")
	check(main.title_layer.visible and not main.admiralty.visible, "Back still leaves the admiralty")
	if main.music:
		main.music.stop()
	# Let the game-over voice finish so the audio server is not holding it at exit.
	await create_timer(1.5, true).timeout
	main.queue_free()
	await process_frame
	await process_frame
