extends RefCounted

## Held sailing keys.
##
## InputEventKey.action_match uses the first field set on the *binding*:
## keycode, otherwise physical_keycode, otherwise key_label. A binding with
## only physical_keycode set matches a headless event built the same way, and
## does not match a real event whose scan code is 0 (layout, XIM, or IME).
## Arrows are bound by keycode, which is what those keys actually send.
## Each gameplay key is therefore stored three times. Holds are also latched
## from _input, which runs before GUI focus navigation, and an echo never
## releases the latch.

const ACTIONS := {
	"throttle_forward": [KEY_W, KEY_UP],
	"throttle_back": [KEY_S, KEY_DOWN],
	"turn_left": [KEY_A, KEY_LEFT],
	"turn_right": [KEY_D, KEY_RIGHT],
	"fire": [KEY_SPACE],
}

const UI_ACTIONS := ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "ui_select", "ui_cancel"]
const LETTERS := [KEY_W, KEY_A, KEY_S, KEY_D]

static var held := {}
## A non-echo release is not applied on the frame it arrives. Windows posts a
## real KEYUP between letter repeats (ToUnicodeEx while translating WM_CHAR),
## then the next echo. Dropping the latch on that KEYUP is the F3 blink.
static var release_at := {}
const RELEASE_GRACE := 4
static var presses := 0
static var releases := 0
static var last_event := {
	"keycode": 0,
	"physical_keycode": 0,
	"key_label": 0,
	"pressed": false,
	"echo": false,
	"unicode": 0,
	"location": 0,
}

static func install() -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		var kept: Array[InputEvent] = []
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				continue
			kept.append(ev)
		InputMap.action_erase_events(action)
		for key in ACTIONS[action]:
			InputMap.action_add_event(action, _binding(key, true, false, false))
			InputMap.action_add_event(action, _binding(key, false, true, false))
			InputMap.action_add_event(action, _binding(key, false, false, true))
		for ev in kept:
			InputMap.action_add_event(action, ev)
	_strip_letters_from_ui()

static func _binding(key: Key, code: bool, physical: bool, label: bool) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.device = -1
	if code:
		ev.keycode = key
	if physical:
		ev.physical_keycode = key
	if label:
		ev.key_label = key
	return ev

static func _strip_letters_from_ui() -> void:
	for action in UI_ACTIONS:
		if not InputMap.has_action(action):
			continue
		var kept: Array[InputEvent] = []
		for ev in InputMap.action_get_events(action):
			if _event_is_letter(ev):
				continue
			kept.append(ev)
		InputMap.action_erase_events(action)
		for ev in kept:
			InputMap.action_add_event(action, ev)

static func _event_is_letter(ev: InputEvent) -> bool:
	if not (ev is InputEventKey):
		return false
	var key := ev as InputEventKey
	for letter in LETTERS:
		if key.keycode == letter or key.physical_keycode == letter or key.key_label == letter:
			return true
	return false

static func note_key(key: InputEventKey) -> void:
	last_event = {
		"keycode": int(key.keycode),
		"physical_keycode": int(key.physical_keycode),
		"key_label": int(key.key_label),
		"pressed": key.pressed,
		"echo": key.echo,
		"unicode": key.unicode,
		"location": int(key.location),
	}
	var codes := _codes(key)
	# Echo is a repeat, not a new press or a release. Ignore it for state
	# changes except to cancel a KEYUP that arrived just before the repeat.
	if key.echo:
		if key.pressed:
			for code in codes:
				held[code] = true
				release_at.erase(code)
		return
	if key.pressed:
		presses += 1
		for code in codes:
			held[code] = true
			release_at.erase(code)
		return
	releases += 1
	var frame := Engine.get_physics_frames()
	for code in codes:
		if _engine_down(code):
			held[code] = true
			release_at.erase(code)
		elif not release_at.has(code):
			release_at[code] = frame

static func settle() -> void:
	var frame := Engine.get_physics_frames()
	var drop: Array[int] = []
	for code in release_at.keys():
		var seen := int(release_at[code])
		if frame - seen < RELEASE_GRACE:
			continue
		if _engine_down(int(code)):
			held[int(code)] = true
		else:
			held.erase(int(code))
		drop.append(int(code))
	for code in drop:
		release_at.erase(code)

static func _engine_down(code: int) -> bool:
	return Input.is_key_pressed(code) or Input.is_physical_key_pressed(code) or Input.is_key_label_pressed(code)

static func is_gameplay_key(key: InputEventKey) -> bool:
	for code in _codes(key):
		if _is_gameplay_code(code):
			return true
	return false

static func down(action: String) -> bool:
	return Input.is_action_pressed(action) or _held_action(action)

static func axis(negative_action: String, positive_action: String) -> float:
	var from_hold := (1.0 if _held_action(positive_action) else 0.0) - (1.0 if _held_action(negative_action) else 0.0)
	# The latch is the hold. The engine action flickers on the same KEYUP
	# that Windows inserts between repeats, so it must not pull a hold down.
	if absf(from_hold) > 0.001:
		return clampf(from_hold, -1.0, 1.0)
	return Input.get_axis(negative_action, positive_action)

static func _held_action(action: String) -> bool:
	for key in ACTIONS[action]:
		if held.has(int(key)):
			return true
		if Input.is_key_pressed(key) or Input.is_physical_key_pressed(key) or Input.is_key_label_pressed(key):
			return true
	return false

static func _codes(key: InputEventKey) -> Array[int]:
	var codes: Array[int] = []
	if key.keycode != KEY_NONE:
		codes.append(int(key.keycode))
	if key.physical_keycode != KEY_NONE and int(key.physical_keycode) not in codes:
		codes.append(int(key.physical_keycode))
	if key.key_label != KEY_NONE and int(key.key_label) not in codes:
		codes.append(int(key.key_label))
	# Some layouts and IMEs deliver the letter only as unicode.
	var from_char := _unicode_key(key.unicode)
	if from_char != 0 and from_char not in codes:
		codes.append(from_char)
	return codes

static func _unicode_key(unicode: int) -> int:
	if unicode >= 97 and unicode <= 122:
		unicode -= 32
	if unicode == KEY_W or unicode == KEY_A or unicode == KEY_S or unicode == KEY_D or unicode == KEY_SPACE:
		return unicode
	return 0

static func release_latches() -> void:
	held.clear()
	release_at.clear()

## Keep a letter that Godot is not tracking. input.cpp only inserts a key
## into is_key_pressed / is_physical_key_pressed / is_key_label_pressed when
## that field is non-zero, so a unicode-only event lives entirely in `held`.
static func sync_held() -> void:
	for action in ACTIONS:
		for key in ACTIONS[action]:
			if Input.is_key_pressed(key) or Input.is_physical_key_pressed(key) or Input.is_key_label_pressed(key):
				held[int(key)] = true

static func _is_gameplay_code(code: int) -> bool:
	for action in ACTIONS:
		for key in ACTIONS[action]:
			if int(key) == code:
				return true
	return false

static func fields_for(action: String) -> Dictionary:
	var found := {"code": false, "physical": false, "label": false}
	if not InputMap.has_action(action):
		return found
	for ev in InputMap.action_get_events(action):
		if not (ev is InputEventKey):
			continue
		var key := ev as InputEventKey
		if key.keycode != KEY_NONE and key.physical_keycode == KEY_NONE and key.key_label == KEY_NONE:
			found["code"] = true
		if key.physical_keycode != KEY_NONE and key.keycode == KEY_NONE and key.key_label == KEY_NONE:
			found["physical"] = true
		if key.key_label != KEY_NONE and key.keycode == KEY_NONE and key.physical_keycode == KEY_NONE:
			found["label"] = true
	return found

static func debug_text() -> String:
	var lines: PackedStringArray = []
	lines.append("INPUT DEBUG   F3 hides")
	lines.append("last key  code=%s  phys=%s  label=%s" % [
		_key_name(int(last_event["keycode"])),
		_key_name(int(last_event["physical_keycode"])),
		_key_name(int(last_event["key_label"])),
	])
	lines.append("pressed=%s  echo=%s  unicode=%d  location=%d   presses=%d  releases=%d" % [
		last_event["pressed"],
		last_event["echo"],
		int(last_event["unicode"]),
		int(last_event["location"]),
		presses,
		releases,
	])
	var layout := "(unavailable)"
	if DisplayServer.get_name() != "headless" and DisplayServer.keyboard_get_layout_count() > 0:
		layout = DisplayServer.keyboard_get_layout_name(DisplayServer.keyboard_get_current_layout())
	lines.append("layout: %s" % layout)
	for action in ["throttle_forward", "throttle_back", "turn_left", "turn_right", "fire"]:
		var fields: Dictionary = fields_for(action)
		lines.append("%s  action=%s  hold=%s  strength=%.2f  map[code=%s phys=%s label=%s]" % [
			action,
			"DOWN" if Input.is_action_pressed(action) else "up",
			"DOWN" if _held_action(action) else "up",
			Input.get_action_strength(action),
			"y" if fields["code"] else "n",
			"y" if fields["physical"] else "n",
			"y" if fields["label"] else "n",
		])
	lines.append("key      held  code  phys  label")
	for key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SPACE]:
		var steady := held.has(int(key))
		lines.append("%-8s  %d     %d     %d     %d" % [
			OS.get_keycode_string(key),
			1 if steady else 0,
			1 if steady or Input.is_key_pressed(key) else 0,
			1 if steady or Input.is_physical_key_pressed(key) else 0,
			1 if steady or Input.is_key_label_pressed(key) else 0,
		])
	return "\n".join(lines)

static func _key_name(code: int) -> String:
	if code == 0:
		return "0"
	return "%s (%d)" % [OS.get_keycode_string(code), code]

static func reset_counts() -> void:
	presses = 0
	releases = 0
	held.clear()
	release_at.clear()
