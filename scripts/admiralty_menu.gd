class_name AdmiraltyMenu
extends CanvasLayer

## Stepped career setup: Slot, Difficulty, Ship, Confirm.
## Children are removed with remove_child then queue_free. Never free() from a signal.

const STEPS := ["slot", "difficulty", "ship", "confirm"]
const STEP_LABELS := ["Slot", "Difficulty", "Ship", "Confirm"]
const MODES := ["story", "easy", "normal", "permadeath"]
const MODE_TITLE := {
	"story": "Story",
	"easy": "Easy",
	"normal": "Normal",
	"permadeath": "Permadeath",
}
const MODE_LOSS := {
	"story": "Lose nothing. Respawn at the nearest visited port within one class, or home.",
	"easy": "Lose the cargo in the hold.",
	"normal": "Lose the ship, fitted gear, and the hold. Keep gold and unlocks.",
	"permadeath": "Full restart. Nothing of this admiral remains.",
}

const PREVIEW := preload("res://scripts/hull_preview.gd")
const INK := Color(0.045, 0.075, 0.11, 0.96)
const CARD := Color(0.09, 0.14, 0.19, 0.96)
const CARD_EDGE := Color(0.30, 0.42, 0.50, 0.9)
const GOLD := Color(0.93, 0.76, 0.38)
const GOLD_DEEP := Color(0.16, 0.11, 0.05)
const CREAM := Color(0.96, 0.93, 0.86)
const FOAM := Color(0.72, 0.84, 0.90)
const MUTED := Color(0.62, 0.72, 0.78)
const SEA := Color(0.05, 0.12, 0.16, 1)

var content: VBoxContainer
var step := "slot"
var drafting := false
var slot_index := 0
var delete_index := 0
var pending_difficulty := "story"
var pending_hull := "cutter"
var pending_lose_gear := false
var pending_crew := "knocked_out"
var advanced_open := false

var _subtitle: Label
var _back: Button
var _next: Button
var _hint: Label
var _pills: Dictionary = {}
var _focus_target: Control

func _init() -> void:
	name = "Admiralty"
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

func _ready() -> void:
	_ensure_pad_back()
	_build_chrome()

func _ensure_pad_back() -> void:
	if not InputMap.has_action("ui_cancel"):
		return
	for event in InputMap.action_get_events("ui_cancel"):
		if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B:
			return
	var pad := InputEventJoypadButton.new()
	pad.device = -1
	pad.button_index = JOY_BUTTON_B
	InputMap.action_add_event("ui_cancel", pad)

var dim: ColorRect

func set_blocking(on: bool) -> void:
	visible = on
	process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_DISABLED
	if dim:
		dim.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	if not on:
		_focus_target = null

func _process(_delta: float) -> void:
	if _focus_target == null:
		return
	if not is_instance_valid(_focus_target) or not _focus_target.is_inside_tree():
		_focus_target = null
		return
	if visible and _focus_target.is_visible_in_tree() and _focus_target.focus_mode != Control.FOCUS_NONE:
		_focus_target.grab_focus()
	_focus_target = null

func current_step() -> String:
	return step

func show_slots() -> void:
	drafting = false
	advanced_open = false
	_show_step("slot")

func begin_draft(index: int) -> void:
	slot_index = index
	drafting = true
	pending_difficulty = "story"
	pending_hull = "cutter"
	pending_lose_gear = _game().default_lose_fitted_gear("story")
	pending_crew = _game().default_crew_loss("story")
	advanced_open = false
	_show_step("difficulty")

func go_back() -> void:
	_step_back()

func move_focus(dir: Vector2) -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	var side := _side(dir)
	var current := viewport.gui_get_focus_owner()
	if current == null or not is_ancestor_of(current) or not current.is_visible_in_tree():
		_grab(_focus_target)
		return
	var nxt := current.find_valid_focus_neighbor(side)
	if nxt and is_ancestor_of(nxt) and nxt.is_visible_in_tree() and nxt.focus_mode != Control.FOCUS_NONE and not nxt.disabled:
		nxt.grab_focus()

func _side(dir: Vector2) -> Side:
	if dir.x > 0.0:
		return SIDE_RIGHT
	if dir.x < 0.0:
		return SIDE_LEFT
	if dir.y < 0.0:
		return SIDE_TOP
	return SIDE_BOTTOM

func activate_focused() -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	var owner := viewport.gui_get_focus_owner()
	if not owner is BaseButton:
		return
	if not is_ancestor_of(owner) or not owner.is_visible_in_tree() or owner.disabled:
		return
	var button := owner as BaseButton
	# Crew choices stay on once picked. A second press must not clear them.
	if str(button.name).begins_with("Crew_"):
		if not button.button_pressed:
			button.button_pressed = true
		return
	if button.toggle_mode:
		button.button_pressed = not button.button_pressed
		return
	button.pressed.emit()

static func firepower(hull: ShipHull) -> float:
	var total := 0.0
	for weapon in hull.weapons:
		total += float(weapon.damage)
	return total

static func stat_ratios(hull: ShipHull) -> Dictionary:
	var max_speed := 1.0
	var max_turn := 0.1
	var max_hold := 1.0
	var max_fire := 1.0
	for item in HullCatalog.all():
		max_speed = maxf(max_speed, item.max_speed)
		max_turn = maxf(max_turn, item.turn_factor)
		max_hold = maxf(max_hold, float(item.hold_size))
		max_fire = maxf(max_fire, firepower(item))
	return {
		"speed": clampf(hull.max_speed / max_speed, 0.0, 1.0),
		"turn": clampf(hull.turn_factor / max_turn, 0.0, 1.0),
		"hold": clampf(float(hull.hold_size) / max_hold, 0.0, 1.0),
		"fire": clampf(firepower(hull) / max_fire, 0.0, 1.0),
	}

static func weapon_note(hull: ShipHull) -> String:
	var names: PackedStringArray = []
	var arcs: PackedStringArray = []
	var paired := mini(hull.weapons.size(), hull.mounts.size())
	for i in paired:
		names.append(hull.weapons[i].display_name)
		var arc := hull.mounts[i].arc_name
		if arc not in arcs:
			arcs.append(arc)
	for i in range(paired, hull.weapons.size()):
		names.append(hull.weapons[i].display_name)
	if names.is_empty():
		return "No weapon fitted"
	if arcs.is_empty():
		return ", ".join(names)
	return "%s  ·  %s" % [", ".join(names), _join_and(arcs)]

static func _join_and(parts: PackedStringArray) -> String:
	if parts.size() <= 1:
		return parts[0] if parts.size() == 1 else ""
	if parts.size() == 2:
		return "%s and %s" % [parts[0], parts[1]]
	var head: PackedStringArray = []
	for i in parts.size() - 1:
		head.append(parts[i])
	return ", ".join(head) + ", and " + parts[parts.size() - 1]

func _game() -> Node:
	return get_parent()

func _build_chrome() -> void:
	dim = ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.01, 0.03, 0.06, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var frame := MarginContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		frame.add_theme_constant_override(side, 20)
	add_child(frame)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel_box())
	frame.add_child(panel)

	var inset := MarginContainer.new()
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		inset.add_theme_constant_override(side, 18)
	panel.add_child(inset)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	inset.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	var title := _label("Admiralty", 30, CREAM)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(title)
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override("separation", 6)
	steps.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in STEPS.size():
		if i > 0:
			var dash := _label("—", 14, Color(0.45, 0.38, 0.24))
			dash.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			dash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			steps.add_child(dash)
		var pill := Button.new()
		pill.name = "Step_" + STEPS[i]
		pill.text = "%d  %s" % [i + 1, STEP_LABELS[i]]
		pill.focus_mode = Control.FOCUS_NONE
		pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pill.custom_minimum_size = Vector2(118, 34)
		pill.add_theme_font_size_override("font_size", 15)
		pill.pressed.connect(_on_pill.bind(STEPS[i]))
		steps.add_child(pill)
		_pills[STEPS[i]] = pill
	header.add_child(steps)
	column.add_child(header)

	_subtitle = _label("", 15, MUTED)
	column.add_child(_subtitle)

	var rule := ColorRect.new()
	rule.color = Color(0.62, 0.50, 0.30, 0.75)
	rule.custom_minimum_size = Vector2(0, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(rule)

	content = VBoxContainer.new()
	content.name = "Content"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	column.add_child(content)

	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.add_theme_constant_override("separation", 12)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	_back = Button.new()
	_back.name = "BackButton"
	_back.text = "Back"
	_back.focus_mode = Control.FOCUS_ALL
	_back.custom_minimum_size = Vector2(148, 48)
	_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_back.add_theme_font_size_override("font_size", 18)
	_back.pressed.connect(_step_back)
	_paint_quiet(_back, false)
	footer.add_child(_back)
	_hint = _label("Arrows or pad   ·   Enter or A   ·   Esc or B back", 13, Color(0.55, 0.64, 0.70))
	_hint.name = "KeyHint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_hint)
	_next = Button.new()
	_next.name = "NextButton"
	_next.text = "Next"
	_next.focus_mode = Control.FOCUS_ALL
	_next.custom_minimum_size = Vector2(180, 48)
	_next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next.add_theme_font_size_override("font_size", 20)
	_next.pressed.connect(_on_next)
	_paint_primary(_next)
	footer.add_child(_next)
	column.add_child(footer)
	_refresh_chrome()

func _show_step(id: String) -> void:
	step = id
	if id == "slot":
		drafting = false
	_clear(content)
	match id:
		"difficulty":
			_build_difficulty()
		"ship":
			_build_ships()
		"confirm":
			_build_confirm()
		"delete":
			_build_delete()
		_:
			step = "slot"
			_build_slots()
	_refresh_chrome()
	_link_focus()

func _clear(node: Node) -> void:
	var kids := node.get_children()
	for child in kids:
		node.remove_child(child)
		child.queue_free()

func _refresh_chrome() -> void:
	var lines := {
		"slot": "Four careers. Each one keeps its own sea.",
		"difficulty": "What you lose if the ship is sunk.",
		"ship": "Pick a starter hull. You can refit it later.",
		"confirm": "Read it back, then put to sea.",
		"delete": "This removes the career and its sea.",
	}
	_subtitle.text = str(lines.get(step, ""))
	var show_next := step == "difficulty" or step == "ship" or step == "confirm"
	_next.visible = show_next
	_next.focus_mode = Control.FOCUS_ALL if show_next else Control.FOCUS_NONE
	if step == "confirm":
		_next.name = "ConfirmSail"
		_next.text = "Set Sail"
		_next.custom_minimum_size = Vector2(380, 72)
		_next.add_theme_font_size_override("font_size", 30)
	else:
		_next.name = "NextButton"
		_next.text = "Next"
		_next.custom_minimum_size = Vector2(180, 48)
		_next.add_theme_font_size_override("font_size", 20)
	if show_next:
		_paint_primary(_next)
	var here_id := "slot" if step == "delete" else step
	var here := STEPS.find(here_id)
	for i in STEPS.size():
		var id: String = STEPS[i]
		var pill: Button = _pills[id]
		var state_name := "future"
		if i == here:
			state_name = "current"
		elif drafting and i < here:
			state_name = "done"
		_paint_pill(pill, state_name)
		pill.disabled = state_name == "future"
		pill.focus_mode = Control.FOCUS_NONE

func _on_pill(id: String) -> void:
	var pill: Button = _pills[id]
	if pill.disabled or id == step:
		return
	_show_step(id)

func _step_back() -> void:
	match step:
		"delete":
			_show_step("slot")
		"confirm":
			_show_step("ship")
		"ship":
			_show_step("difficulty")
		"difficulty":
			_show_step("slot")
		_:
			visible = false
			var game := _game()
			if game and game.has_method("_show_title"):
				game._show_title()

func _on_next() -> void:
	match step:
		"difficulty":
			_show_step("ship")
		"ship":
			_show_step("confirm")
		"confirm":
			_game()._commit_new_admiral(slot_index, pending_difficulty, pending_hull, pending_lose_gear, pending_crew)

func _build_slots() -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	content.add_child(row)
	for i in 4:
		row.add_child(_slot_card(i))
	_focus_target = _slot_primary(0)

func _slot_card(index: int) -> PanelContainer:
	var data: Dictionary = _game()._read_slot(index)
	var filled := not data.is_empty()
	var card := PanelContainer.new()
	card.name = "SlotCard_%d" % index
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _card_box(filled))
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 14)
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	var kicker_row := HBoxContainer.new()
	kicker_row.add_theme_constant_override("separation", 8)
	var pip := ColorRect.new()
	pip.custom_minimum_size = Vector2(8, 8)
	pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pip.color = Color(0.55, 0.78, 0.48) if filled else Color(0.40, 0.48, 0.54)
	kicker_row.add_child(pip)
	var kicker := _label("Slot %d" % (index + 1), 13, GOLD if filled else MUTED)
	kicker.name = "SlotKicker_%d" % index
	kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kicker_row.add_child(kicker)
	box.add_child(kicker_row)

	var state := _label("", 22, CREAM)
	state.name = "SlotState_%d" % index
	var detail := _label("", 15, FOAM)
	detail.name = "SlotDetail_%d" % index
	var played := _label("", 13, MUTED)
	played.name = "SlotPlayed_%d" % index
	if filled:
		var hull: ShipHull = HullCatalog.hull(str(data.get("hull_id", "")))
		var hull_name := str(data.get("hull_id", "Career"))
		if hull:
			hull_name = hull.display_name
		state.text = hull_name
		var mode := str(data.get("difficulty", "story"))
		detail.text = str(MODE_TITLE.get(mode, mode.capitalize()))
		played.text = _played_line(int(data.get("last_played", 0)))
	else:
		state.text = "Empty career"
		state.add_theme_color_override("font_color", MUTED)
		detail.text = "A new sea, when you want it."
		played.text = ""
	box.add_child(state)
	box.add_child(detail)
	box.add_child(played)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)

	if filled:
		var cont := _action_button("Continue_%d" % index, "Continue", true)
		cont.pressed.connect(_continue_slot.bind(index))
		box.add_child(cont)
		var delete := _action_button("Delete_%d" % index, "Delete", false)
		_paint_danger(delete)
		delete.pressed.connect(_ask_delete.bind(index))
		box.add_child(delete)
	else:
		var make := _action_button("NewCareer_%d" % index, "New career", true)
		make.pressed.connect(begin_draft.bind(index))
		box.add_child(make)
	return card

func _continue_slot(index: int) -> void:
	_game()._continue_slot(index)

func _ask_delete(index: int) -> void:
	delete_index = index
	_show_step("delete")

func _build_delete() -> void:
	var data: Dictionary = _game()._read_slot(delete_index)
	var hull_name := "this career"
	var mode_name := ""
	if not data.is_empty():
		var hull: ShipHull = HullCatalog.hull(str(data.get("hull_id", "")))
		hull_name = hull.display_name if hull else str(data.get("hull_id", "this career"))
		mode_name = str(MODE_TITLE.get(str(data.get("difficulty", "")), ""))
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_theme_constant_override("separation", 8)
	content.add_child(wrap)
	var sheet := PanelContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sheet.custom_minimum_size = Vector2(640, 0)
	var edge := _card_box(true)
	edge.border_color = Color(0.72, 0.38, 0.32)
	sheet.add_theme_stylebox_override("panel", edge)
	wrap.add_child(sheet)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 22)
	sheet.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	var heading := _label("Delete slot %d?" % (delete_index + 1), 28, CREAM)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(heading)
	var which := hull_name if mode_name == "" else "%s on %s" % [hull_name, mode_name]
	var body := _label("The %s career will be erased, along with its sea." % which, 16, FOAM)
	box.add_child(body)
	var note := _label("This cannot be undone.", 15, Color(0.90, 0.62, 0.52))
	box.add_child(note)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	var keep := _action_button("KeepCareer", "Keep career", true)
	keep.custom_minimum_size = Vector2(220, 52)
	keep.pressed.connect(_show_step.bind("slot"))
	var drop := _action_button("DeleteCareer", "Delete career", false)
	drop.custom_minimum_size = Vector2(220, 52)
	_paint_danger(drop)
	drop.pressed.connect(_do_delete)
	actions.add_child(keep)
	actions.add_child(drop)
	box.add_child(actions)
	_focus_target = keep

func _do_delete() -> void:
	_game()._clear_slot(delete_index)
	_show_step("slot")

func _build_difficulty() -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size = Vector2(0, 180)
	row.add_theme_constant_override("separation", 12)
	content.add_child(row)
	for mode in MODES:
		var card := _choice_card(mode, mode == pending_difficulty, Vector2(160, 168))
		card.pressed.connect(_select_mode.bind(mode))
		var box := card.get_node("Body") as VBoxContainer
		var title := _label(str(MODE_TITLE[mode]), 22, CREAM if mode != "permadeath" else Color(0.95, 0.68, 0.55))
		box.add_child(title)
		var loss := _label(str(MODE_LOSS[mode]), 14, FOAM)
		loss.name = "LossLine"
		box.add_child(loss)
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(spacer)
		var mark := _label("Selected", 14, GOLD)
		mark.name = "SelectedMark"
		mark.modulate.a = 1.0 if mode == pending_difficulty else 0.0
		box.add_child(mark)
		row.add_child(card)

	var advanced := Button.new()
	advanced.name = "AdvancedToggle"
	advanced.toggle_mode = true
	advanced.focus_mode = Control.FOCUS_ALL
	advanced.alignment = HORIZONTAL_ALIGNMENT_LEFT
	advanced.custom_minimum_size = Vector2(0, 40)
	advanced.add_theme_font_size_override("font_size", 16)
	advanced.button_pressed = advanced_open
	advanced.text = _advanced_caption(advanced_open)
	advanced.toggled.connect(_on_advanced)
	_paint_quiet(advanced, advanced_open)
	content.add_child(advanced)

	var body := VBoxContainer.new()
	body.name = "AdvancedBody"
	body.visible = advanced_open
	body.add_theme_constant_override("separation", 8)
	content.add_child(body)
	var intro := _label("Optional. These already match the difficulty. Switching difficulty restores them.", 13, MUTED)
	body.add_child(intro)

	var gear := Button.new()
	gear.name = "GearToggle"
	gear.toggle_mode = true
	gear.focus_mode = Control.FOCUS_ALL
	gear.alignment = HORIZONTAL_ALIGNMENT_LEFT
	gear.custom_minimum_size = Vector2(280, 40)
	gear.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	gear.add_theme_font_size_override("font_size", 16)
	gear.toggled.connect(_on_gear)
	body.add_child(gear)
	var gear_hint := _label("", 13, MUTED)
	gear_hint.name = "GearHint"
	body.add_child(gear_hint)

	var crew_label := _label("When crew fall", 14, FOAM)
	body.add_child(crew_label)
	var crew_row := HBoxContainer.new()
	crew_row.add_theme_constant_override("separation", 10)
	body.add_child(crew_row)
	var crew_group := ButtonGroup.new()
	crew_group.allow_unpress = false
	var knocked := _crew_button("knocked_out", "Knocked out", crew_group)
	var dead := _crew_button("dead", "Dead until rehired", crew_group)
	crew_row.add_child(knocked)
	crew_row.add_child(dead)
	var crew_hint := _label("", 13, MUTED)
	crew_hint.name = "CrewHint"
	body.add_child(crew_hint)
	_sync_advanced()
	_focus_target = content.find_child("Choice_" + pending_difficulty, true, false) as Control

func _crew_button(kind: String, caption: String, group: ButtonGroup) -> Button:
	var button := Button.new()
	button.name = "Crew_" + kind
	button.text = caption
	button.toggle_mode = true
	button.button_group = group
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(180, 42)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 15)
	button.toggled.connect(_on_crew.bind(kind))
	return button

func _advanced_caption(open: bool) -> String:
	if open:
		return "Advanced    ·    hide"
	return "Advanced    ·    optional, defaults already set"

func _on_advanced(open: bool) -> void:
	advanced_open = open
	var body := content.find_child("AdvancedBody", true, false)
	if body:
		body.visible = open
	var toggle := content.find_child("AdvancedToggle", true, false) as Button
	if toggle:
		toggle.text = _advanced_caption(open)
		_paint_quiet(toggle, open)
	_link_focus()

func _select_mode(mode: String) -> void:
	if pending_difficulty == mode:
		return
	pending_difficulty = mode
	pending_lose_gear = _game().default_lose_fitted_gear(mode)
	pending_crew = _game().default_crew_loss(mode)
	_refresh_choices(MODES, pending_difficulty)
	_sync_advanced()
	_link_focus()

func _on_gear(on: bool) -> void:
	if pending_difficulty != "normal":
		return
	pending_lose_gear = on
	_sync_advanced()

func _on_crew(on: bool, kind: String) -> void:
	if not on:
		if pending_crew == kind:
			var button := content.find_child("Crew_" + kind, true, false) as Button
			if button:
				button.set_pressed_no_signal(true)
		return
	pending_crew = kind
	_paint_crew()
	_sync_crew_hint()

func _sync_advanced() -> void:
	var gear := content.find_child("GearToggle", true, false) as Button
	if gear == null:
		return
	var normal := pending_difficulty == "normal"
	var on := pending_lose_gear if normal else false
	gear.disabled = not normal
	gear.focus_mode = Control.FOCUS_ALL if normal else Control.FOCUS_NONE
	gear.set_pressed_no_signal(on)
	gear.text = "Lose fitted gear    " + ("On" if on else "Off")
	if not normal:
		_paint_quiet(gear, false)
		gear.add_theme_color_override("font_disabled_color", Color(0.62, 0.68, 0.72))
	elif on:
		_paint_choice(gear, true)
	else:
		_paint_quiet(gear, false)
	var gear_hint := content.find_child("GearHint", true, false) as Label
	if gear_hint:
		if normal:
			gear_hint.text = "On, the fitted guns go down with the ship. Off keeps them and loses the hull and the hold."
		else:
			gear_hint.text = "Fitted gear is only lost on Normal."
	_paint_crew()
	_sync_crew_hint()

func _paint_crew() -> void:
	for kind in ["knocked_out", "dead"]:
		var button := content.find_child("Crew_" + kind, true, false) as Button
		if button == null:
			continue
		var on: bool = pending_crew == kind
		button.set_pressed_no_signal(on)
		_paint_choice(button, on)

func _sync_crew_hint() -> void:
	var hint := content.find_child("CrewHint", true, false) as Label
	if hint == null:
		return
	if pending_crew == "dead":
		hint.text = "They stay dead until you hire someone in port."
	else:
		hint.text = "They are out for the fight, then they come to."

func _build_ships() -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)
	for hull in HullCatalog.all():
		var card := _choice_card(hull.hull_id, hull.hull_id == pending_hull, Vector2(150, 300))
		card.pressed.connect(_select_hull.bind(hull.hull_id))
		var box := card.get_node("Body") as VBoxContainer
		box.add_child(PREVIEW.new(hull))
		var title := _label(hull.display_name, 18, CREAM)
		box.add_child(title)
		var role := _label(hull.role_line if hull.role_line != "" else "A starter hull.", 13, FOAM)
		role.name = "RoleLine"
		box.add_child(role)
		var ratios := stat_ratios(hull)
		box.add_child(_stat_bar("speed", "Speed", float(ratios["speed"])))
		box.add_child(_stat_bar("turn", "Turn", float(ratios["turn"])))
		box.add_child(_stat_bar("hold", "Hold", float(ratios["hold"])))
		box.add_child(_stat_bar("fire", "Fire", float(ratios["fire"])))
		var note := _label(weapon_note(hull), 12, MUTED)
		note.name = "WeaponLine"
		box.add_child(note)
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(spacer)
		var mark := _label("Selected", 13, GOLD)
		mark.name = "SelectedMark"
		mark.modulate.a = 1.0 if hull.hull_id == pending_hull else 0.0
		box.add_child(mark)
		row.add_child(card)
	_focus_target = content.find_child("Choice_" + pending_hull, true, false) as Control

func _select_hull(id: String) -> void:
	pending_hull = id
	var ids: PackedStringArray = []
	for hull in HullCatalog.all():
		ids.append(hull.hull_id)
	_refresh_choices(ids, pending_hull)

func _build_confirm() -> void:
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(wrap)
	var sheet := PanelContainer.new()
	sheet.name = "Summary"
	sheet.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sheet.custom_minimum_size = Vector2(760, 0)
	sheet.add_theme_stylebox_override("panel", _card_box(true))
	wrap.add_child(sheet)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 18)
	sheet.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	margin.add_child(row)
	var hull := HullCatalog.hull(pending_hull)
	if hull:
		var preview: Control = PREVIEW.new(hull)
		preview.custom_minimum_size = Vector2(150, 150)
		row.add_child(preview)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 8)
	row.add_child(lines)
	lines.add_child(_summary("SummarySlot", "Slot", "Slot %d" % (slot_index + 1)))
	var mode_title := str(MODE_TITLE.get(pending_difficulty, pending_difficulty))
	var mode_loss := str(MODE_LOSS.get(pending_difficulty, ""))
	lines.add_child(_summary("SummaryDifficulty", "Difficulty", "%s. %s" % [mode_title, mode_loss]))
	lines.add_child(_summary("SummaryCrew", "Crew", _crew_line()))
	lines.add_child(_summary("SummaryGear", "Fitted gear", _gear_line()))
	var ship_text := pending_hull
	if hull:
		ship_text = "%s\n%s\n%s" % [hull.display_name, hull.role_line, weapon_note(hull)]
	lines.add_child(_summary("SummaryShip", "Ship", ship_text))
	_focus_target = _next

func _summary(node_name: String, title: String, value: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var key := _label(title, 14, MUTED)
	key.custom_minimum_size = Vector2(120, 0)
	key.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	key.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	row.add_child(key)
	var val := _label(value, 16, CREAM)
	val.name = node_name
	row.add_child(val)
	return row

func _crew_line() -> String:
	if pending_crew == "dead":
		return "Dead until you hire a replacement."
	return "Knocked out. They recover after the fight."

func _gear_line() -> String:
	if pending_difficulty != "normal":
		return "Not at risk on %s." % str(MODE_TITLE.get(pending_difficulty, pending_difficulty))
	if pending_lose_gear:
		return "Lost with the ship."
	return "Kept. You lose the hull and the hold."

func _refresh_choices(ids: PackedStringArray, selected_id: String) -> void:
	for id in ids:
		var button := content.find_child("Choice_" + id, true, false) as Button
		if button == null:
			continue
		var on := id == selected_id
		_paint_choice(button, on)
		var mark := button.find_child("SelectedMark", true, false) as CanvasItem
		if mark:
			mark.modulate.a = 1.0 if on else 0.0

func _link_focus() -> void:
	_back.focus_neighbor_left = NodePath()
	_back.focus_neighbor_right = NodePath()
	_back.focus_neighbor_top = NodePath()
	_back.focus_neighbor_bottom = NodePath()
	_next.focus_neighbor_left = NodePath()
	_next.focus_neighbor_right = NodePath()
	_next.focus_neighbor_top = NodePath()
	_next.focus_neighbor_bottom = NodePath()
	match step:
		"difficulty":
			_link_difficulty()
		"ship":
			_link_ship()
		"confirm":
			_link_pair(_back, _next)
			_focus_target = _next
		"delete":
			var keep := content.find_child("KeepCareer", true, false) as Control
			var drop := content.find_child("DeleteCareer", true, false) as Control
			_link_row([_back, keep, drop])
			_focus_target = keep
		_:
			_link_slots()

func _link_slots() -> void:
	var primaries: Array[Control] = []
	var deletes: Array[Control] = []
	for i in 4:
		var primary := _slot_primary(i)
		if primary:
			primaries.append(primary)
		var delete := content.find_child("Delete_%d" % i, true, false) as Control
		if primary and delete:
			_down(primary, delete)
			_up(delete, primary)
			_down(delete, _back)
			deletes.append(delete)
		elif primary:
			_down(primary, _back)
	_link_row(primaries)
	_link_row(deletes)
	if not primaries.is_empty():
		_up(_back, primaries[0])
		if _focus_target == null:
			_focus_target = primaries[0]

func _slot_primary(index: int) -> Control:
	var cont := content.find_child("Continue_%d" % index, true, false) as Control
	if cont:
		return cont
	return content.find_child("NewCareer_%d" % index, true, false) as Control

func _link_difficulty() -> void:
	var cards: Array[Control] = []
	for mode in MODES:
		var card := content.find_child("Choice_" + mode, true, false) as Control
		if card:
			cards.append(card)
	_link_row(cards)
	var advanced := content.find_child("AdvancedToggle", true, false) as Control
	var selected := content.find_child("Choice_" + pending_difficulty, true, false) as Control
	if advanced == null:
		return
	for card in cards:
		_down(card, advanced)
	if selected:
		_up(advanced, selected)
	var gear := content.find_child("GearToggle", true, false) as Control
	var knocked := content.find_child("Crew_knocked_out", true, false) as Control
	var dead := content.find_child("Crew_dead", true, false) as Control
	var gear_button := gear as BaseButton
	var gear_live: bool = gear_button != null and advanced_open and pending_difficulty == "normal" and not gear_button.disabled
	if not advanced_open:
		_down(advanced, _next)
		_up(_next, advanced)
		_up(_back, advanced)
	else:
		var after_adv := gear if gear_live else knocked
		if after_adv:
			_down(advanced, after_adv)
			_up(after_adv, advanced)
		if gear_live and knocked:
			_down(gear, knocked)
			_up(knocked, gear)
			if dead:
				_up(dead, gear)
		elif knocked:
			_up(knocked, advanced)
			if dead:
				_up(dead, advanced)
		if knocked and dead:
			_link_row([knocked, dead])
			_down(knocked, _next)
			_down(dead, _next)
		_up(_next, dead if pending_crew == "dead" and dead else knocked)
		_up(_back, knocked if knocked else advanced)
	_link_pair(_back, _next)

func _link_ship() -> void:
	var cards: Array[Control] = []
	var selected: Control
	for hull in HullCatalog.all():
		var card := content.find_child("Choice_" + hull.hull_id, true, false) as Control
		if card == null:
			continue
		cards.append(card)
		_down(card, _next)
		if hull.hull_id == pending_hull:
			selected = card
	_link_row(cards)
	if selected == null and not cards.is_empty():
		selected = cards[0]
	_up(_next, selected)
	_up(_back, selected)
	_link_pair(_back, _next)

func _link_row(items: Array[Control]) -> void:
	for i in items.size():
		if i > 0:
			_left(items[i], items[i - 1])
			_right(items[i - 1], items[i])

func _link_pair(left_node: Control, right_node: Control) -> void:
	if left_node == null or right_node == null or not right_node.visible:
		return
	_right(left_node, right_node)
	_left(right_node, left_node)

func _down(from: Control, to: Control) -> void:
	if from and to:
		from.focus_neighbor_bottom = from.get_path_to(to)

func _up(from: Control, to: Control) -> void:
	if from and to:
		from.focus_neighbor_top = from.get_path_to(to)

func _left(from: Control, to: Control) -> void:
	if from and to:
		from.focus_neighbor_left = from.get_path_to(to)

func _right(from: Control, to: Control) -> void:
	if from and to:
		from.focus_neighbor_right = from.get_path_to(to)

func _grab(control: Control) -> void:
	if control and is_instance_valid(control) and control.is_inside_tree() and control.is_visible_in_tree():
		control.grab_focus()

func _choice_card(id: String, selected: bool, minimum: Vector2) -> Button:
	var button := Button.new()
	button.name = "Choice_" + id
	button.text = ""
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = minimum
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.clip_contents = true
	button.set_meta("selected", selected)
	var box := VBoxContainer.new()
	box.name = "Body"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 12
	box.offset_top = 10
	box.offset_right = -12
	box.offset_bottom = -10
	box.add_theme_constant_override("separation", 4)
	button.add_child(box)
	_paint_choice(button, selected)
	return button

func _stat_bar(id: String, title: String, ratio: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Bar_" + id
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size = Vector2(0, 16)
	var caption := _label(title, 12, MUTED)
	caption.custom_minimum_size = Vector2(44, 0)
	caption.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_child(caption)
	var track := ColorRect.new()
	track.name = "Track"
	track.color = Color(1, 1, 1, 0.08)
	track.custom_minimum_size = Vector2(36, 8)
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(track)
	var fill := ColorRect.new()
	fill.name = "Fill"
	fill.color = GOLD
	fill.anchor_left = 0.0
	fill.anchor_top = 0.0
	fill.anchor_right = clampf(ratio, 0.0, 1.0)
	fill.anchor_bottom = 1.0
	fill.offset_left = 0
	fill.offset_top = 0
	fill.offset_right = 0
	fill.offset_bottom = 0
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(fill)
	return row

func _action_button(node_name: String, caption: String, primary: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(0, 42)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 16)
	if primary:
		_paint_primary(button)
	else:
		_paint_quiet(button, false)
	return button

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _played_line(unix_time: int) -> String:
	if unix_time <= 0:
		return ""
	var when := Time.get_datetime_dict_from_unix_time(unix_time)
	var months: PackedStringArray = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	var month := int(when.get("month", 0))
	if month < 1 or month > 12:
		return ""
	return "Last played %d %s" % [int(when.get("day", 0)), months[month - 1]]

func _panel_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = INK
	box.border_color = Color(0.62, 0.50, 0.30, 0.9)
	box.set_border_width_all(1)
	box.set_corner_radius_all(12)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 18
	box.shadow_offset = Vector2(0, 8)
	return box

func _card_box(filled: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = CARD if filled else Color(0.06, 0.10, 0.14, 0.92)
	box.border_color = Color(0.46, 0.58, 0.64, 0.85) if filled else Color(0.24, 0.32, 0.38, 0.8)
	box.set_border_width_all(1)
	box.set_corner_radius_all(10)
	box.content_margin_left = 4
	box.content_margin_right = 4
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box

func _paint_choice(button: Button, selected: bool) -> void:
	button.set_meta("selected", selected)
	var normal := _choice_box(selected, false)
	var hover := _choice_box(selected, true)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("hover_pressed", hover)
	button.add_theme_stylebox_override("disabled", _choice_box(false, false))
	button.add_theme_stylebox_override("focus", _focus_ring())
	_font_colors(button, GOLD if selected else CREAM)

func _choice_box(selected: bool, hover: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	if selected:
		box.bg_color = Color(0.20, 0.16, 0.08, 0.98) if not hover else Color(0.28, 0.22, 0.10, 1)
		box.border_color = Color(1.0, 0.92, 0.62) if hover else GOLD
		box.set_border_width_all(3)
	else:
		box.bg_color = Color(0.10, 0.16, 0.21, 0.96) if not hover else Color(0.14, 0.22, 0.28, 1)
		box.border_color = Color(0.55, 0.72, 0.80) if hover else CARD_EDGE
		box.set_border_width_all(2 if hover else 1)
	box.set_corner_radius_all(10)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box

func _paint_primary(button: Button) -> void:
	var normal := _flat(Color(0.84, 0.66, 0.32), GOLD, 0)
	var hover := _flat(Color(0.93, 0.78, 0.46), Color(1, 0.95, 0.8), 0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("hover_pressed", hover)
	button.add_theme_stylebox_override("disabled", _flat(Color(0.35, 0.30, 0.20), Color(0.35, 0.30, 0.20), 0))
	button.add_theme_stylebox_override("focus", _focus_ring())
	_font_colors(button, GOLD_DEEP)

func _paint_quiet(button: Button, selected: bool) -> void:
	var bg := Color(0.16, 0.20, 0.24) if not selected else Color(0.20, 0.18, 0.12)
	var edge := CARD_EDGE if not selected else GOLD
	var hover := _flat(bg.lightened(0.08), Color(0.70, 0.82, 0.88), 1)
	button.add_theme_stylebox_override("normal", _flat(bg, edge, 1))
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("hover_pressed", hover)
	button.add_theme_stylebox_override("disabled", _flat(Color(0.08, 0.10, 0.12), Color(0.2, 0.24, 0.28), 1))
	button.add_theme_stylebox_override("focus", _focus_ring())
	_font_colors(button, CREAM)

func _paint_danger(button: Button) -> void:
	var normal := _flat(Color(0.16, 0.09, 0.09), Color(0.72, 0.38, 0.32), 1)
	var hover := _flat(Color(0.28, 0.12, 0.12), Color(0.92, 0.50, 0.42), 2)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("hover_pressed", hover)
	button.add_theme_stylebox_override("disabled", normal)
	button.add_theme_stylebox_override("focus", _focus_ring())
	_font_colors(button, Color(0.96, 0.78, 0.72))

func _paint_pill(button: Button, state_name: String) -> void:
	var bg := Color(0.08, 0.11, 0.14)
	var fg := Color(0.45, 0.52, 0.58)
	var edge := Color(0.18, 0.22, 0.26)
	var width := 1
	if state_name == "current":
		bg = GOLD
		fg = GOLD_DEEP
		edge = GOLD
		width = 0
	elif state_name == "done":
		bg = Color(0.12, 0.16, 0.20)
		fg = GOLD
		edge = Color(0.62, 0.50, 0.30)
	var box := _flat(bg, edge, width)
	box.set_corner_radius_all(16)
	var hover := box.duplicate() as StyleBoxFlat
	if state_name != "future":
		hover.bg_color = bg.lightened(0.06)
	button.add_theme_stylebox_override("normal", box)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("disabled", box)
	button.add_theme_stylebox_override("focus", _focus_ring())
	_font_colors(button, fg)
	button.add_theme_color_override("font_disabled_color", Color(0.40, 0.46, 0.50))
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW if state_name == "future" else Control.CURSOR_POINTING_HAND

func _flat(bg: Color, edge: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(8)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box

func _focus_ring() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.border_color = Color(0.96, 0.94, 0.86)
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	box.set_expand_margin_all(3)
	return box

func _font_colors(button: Button, color: Color) -> void:
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(which, color)
