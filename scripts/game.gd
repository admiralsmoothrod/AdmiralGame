extends Node2D

## Session flow: title, admiralty, open sea, pause, game over.

enum State { TITLE, PLAYING, PAUSED, DYING, GAME_OVER }

const ARENA := Rect2(-2600, -1700, 5200, 3400)
const SAVE_PATH := "user://admiral_highscore.cfg"
const EXPLOSION := preload("res://effects/explosion.tscn")
const SPLASH := preload("res://effects/water_impact.tscn")
const PICKUP_SCENE := preload("res://scenes/pickup.tscn")
const SailInput := preload("res://scripts/sail_input.gd")

var state: State = State.TITLE
var score: int = 0
var high_score: int = 0
var traffic: Node
var run_id: int = 0
var toast_time: float = 0.0

var player: CharacterBody2D
var entities: Node2D
var camera: Camera2D
var music: AudioStreamPlayer
var sfx: Dictionary = {}
var sea_mat: ShaderMaterial

var hud: Control
var score_label: Label
var best_label: Label
var wave_label: Label
var level_label: Label
var buff_label: Label
var toast_label: Label
var health_fill: ColorRect
var health_text: Label
var title_layer: CanvasLayer
var pause_layer: CanvasLayer
var game_over_layer: CanvasLayer
var over_score: Label
var over_wave: Label
var over_best: Label
var over_new: Label
var input_debug: Control
var input_debug_label: Label
var input_debug_on := false
var wind_to := Vector2.RIGHT
var wind_strength := 0.9
var wind_phase := 0.0
var wind_locked := false
var slot_index := 0
var difficulty := "story"
var hull_id := "cutter"
var slot_seed := 1
var wind_rose: Control
var admiralty: AdmiraltyMenu
var admiralty_box: VBoxContainer
var lose_fitted_gear := true
var crew_loss := "knocked_out"
var toggles_chosen := false
var _menu_nav := {}
const SLOT_COUNT := 4

func _ready() -> void:
	SailInput.install()
	add_to_group("game")
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = $World/PlayerBoat
	entities = $World/Entities
	entities.add_to_group("entities")
	traffic = preload("res://scripts/sea_traffic.gd").new()
	traffic.name = "SeaTraffic"
	add_child(traffic)
	$World.process_mode = Node.PROCESS_MODE_PAUSABLE
	camera = player.get_node("Camera2D")
	_build_sea()
	_build_border()
	_build_ui()
	_build_admiralty()
	_load_audio()
	_load_score()
	player.health_changed.connect(_on_health)
	player.leveled_up.connect(_on_level)
	player.died.connect(_on_died)
	_on_health(player.health, player.max_health)
	_show_title()

func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key:
		SailInput.note_key(key)
		var debug_key := key.keycode == KEY_F3 or key.physical_keycode == KEY_F3 or key.key_label == KEY_F3
		if debug_key and key.pressed and not key.echo:
			input_debug_on = not input_debug_on
			if input_debug:
				input_debug.visible = input_debug_on
		if _admiralty_open():
			# note_key already ran. Do not clear the latch here. Godot never
			# stores a unicode-only letter in is_key_pressed, so wiping the
			# latch drops W/A/S/D and leaves the arrow keys, which always
			# carry a keycode.
			_admiralty_input(event)
			get_viewport().set_input_as_handled()
			return
		if state == State.PLAYING:
			get_viewport().gui_release_focus()
		# Gameplay keys are claimed before GUI focus navigation. ui_* letter
		# bindings and a focused control never see them. The Input singleton
		# already recorded the event, so is_action_pressed still works.
		if debug_key or SailInput.is_gameplay_key(key):
			get_viewport().set_input_as_handled()
		return
	if _admiralty_open():
		_admiralty_input(event)

func _process(delta: float) -> void:
	_suppress_ime()
	if state == State.PLAYING:
		if get_tree().paused:
			get_tree().paused = false
		if _admiralty_open():
			_shut_admiralty()
		get_viewport().gui_release_focus()
	if input_debug_on and input_debug_label:
		input_debug_label.text = _input_debug_text()
	if Input.is_action_just_pressed("pause"):
		if state == State.PLAYING:
			_set_paused(true)
		elif state == State.PAUSED:
			_set_paused(false)
	if not _admiralty_open() and Input.is_action_just_pressed("ui_accept"):
		if state == State.TITLE:
			_open_admiralty()
		elif state == State.GAME_OVER:
			start_game()
		elif state == State.PAUSED:
			_set_paused(false)
	if toast_time > 0.0:
		toast_time = maxf(0.0, toast_time - delta)
		toast_label.modulate.a = clampf(toast_time / 0.4, 0.0, 1.0)
		toast_label.visible = toast_time > 0.0
	if state == State.PLAYING or state == State.PAUSED or state == State.DYING:
		_update_hud()
	if state == State.PLAYING:
		_step_wind(delta)
		if traffic and traffic.has_method("tick"):
			traffic.tick(delta)
	if sea_mat:
		sea_mat.set_shader_parameter("scroll", wind_to * wind_phase * 0.04)
		sea_mat.set_shader_parameter("wind_dir", wind_to)
		sea_mat.set_shader_parameter("sun_dir", VisualSettings.sun_dir())
		sea_mat.set_shader_parameter("detail", VisualSettings.detail())
	if wind_rose:
		wind_rose.queue_redraw()

func start_game() -> void:
	if state == State.PLAYING or state == State.DYING:
		return
	if difficulty == "permadeath" and state == State.GAME_OVER:
		_show_title()
		_open_admiralty()
		return
	run_id += 1
	_clear_entities()
	if hull_id == "":
		hull_id = "cutter"
	player.apply_hull(HullCatalog.hull(hull_id))
	player.reset_for_run()
	_save_slot()
	score = 0
	state = State.PLAYING
	get_tree().paused = false
	# Rebind, then keep any letter Godot itself is not tracking.
	SailInput.install()
	SailInput.sync_held()
	_shut_admiralty()
	get_viewport().gui_release_focus()
	if music:
		music.stream_paused = false
		if not music.playing:
			music.play()
	title_layer.visible = false
	pause_layer.visible = false
	game_over_layer.visible = false
	hud.visible = true
	_update_hud()
	toast("Open water")
	if traffic and traffic.has_method("fill"):
		traffic.fill()

func arena_rect() -> Rect2:
	return ARENA

func clamp_to_arena(pos: Vector2, margin: float = 48.0) -> Vector2:
	var box := ARENA.grow(-margin)
	return Vector2(
		clampf(pos.x, box.position.x, box.end.x),
		clampf(pos.y, box.position.y, box.end.y)
	)

func on_enemy_killed(enemy: Node) -> void:
	if state != State.PLAYING and state != State.DYING:
		return
	score += int(enemy.score_value)
	player.note_kill()
	_maybe_drop(enemy)
	_update_hud()

func on_player_hit(_amount: int) -> void:
	shake(7.0)
	play_sfx("hit")
	_update_hud()

func on_pickup(kind: int, _body: Node) -> void:
	play_sfx("pickup")
	if kind == 0 and player.health >= player.max_health:
		score += 50
		toast("Hull already sound   +50")
	elif kind == 0:
		player.apply_pickup(0)
		toast("Repairs aboard")
	else:
		player.apply_pickup(1)
		toast("Shot locker  +8")
	_update_hud()

func spawn_explosion(pos: Vector2, scale_mul: float, with_sound: bool = true) -> void:
	var burst := EXPLOSION.instantiate()
	burst.scale = Vector2.ONE * scale_mul
	burst.global_position = pos
	entities.add_child(burst)
	if burst.has_method("play"):
		burst.play()
	var splash := SPLASH.instantiate()
	splash.scale = Vector2.ONE * scale_mul
	splash.global_position = pos
	entities.add_child(splash)
	if splash.has_method("play"):
		splash.play()
	shake(3.5 * scale_mul)
	if with_sound:
		play_sfx("explosion")

func shake(amount: float) -> void:
	if camera and camera.has_method("kick"):
		camera.kick(amount)

func play_sfx(clip_name: String) -> void:
	if not sfx.has(clip_name) or sfx[clip_name] == null:
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = sfx[clip_name]
	voice.volume_db = -6.0 if clip_name != "explosion" else -3.0
	voice.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(voice)
	voice.play()
	var length := 0.4
	if voice.stream and voice.stream.has_method("get_length"):
		length = maxf(0.1, voice.stream.get_length())
	get_tree().create_timer(length + 0.05, true).timeout.connect(func() -> void:
		if is_instance_valid(voice):
			voice.queue_free()
	)

func toast(text: String) -> void:
	toast_label.text = text
	toast_label.visible = true
	toast_label.modulate.a = 1.0
	toast_time = 1.7

func _maybe_drop(enemy: Node) -> void:
	var boss := int(enemy.kind) == 3
	if not boss and randf() > 0.34:
		return
	var kind := 0 if boss or randf() < 0.45 else 1
	var pickup := PICKUP_SCENE.instantiate()
	pickup.kind = kind
	pickup.global_position = enemy.global_position + Vector2(randf_range(-24, 24), randf_range(-24, 24))
	entities.add_child(pickup)

func _on_died() -> void:
	if state != State.PLAYING:
		return
	state = State.DYING
	shake(16.0)
	var token := run_id
	await get_tree().create_timer(0.85).timeout
	if token != run_id:
		return
	_open_game_over()

func _on_level(new_level: int) -> void:
	toast("Level %d  —  full sail" % new_level)
	_update_hud()

func _on_health(current: int, maximum: int) -> void:
	if health_fill == null:
		return
	var ratio := clampf(float(current) / float(maxi(1, maximum)), 0.0, 1.0)
	health_fill.size.x = 196.0 * ratio
	health_fill.color = Color(0.95 - ratio * 0.55, 0.28 + ratio * 0.62, 0.22)
	health_text.text = "Hull  %d / %d" % [current, maximum]

func _open_game_over() -> void:
	state = State.GAME_OVER
	var fresh := score > high_score
	if score > high_score:
		high_score = score
		_save_score()
	over_score.text = "Score  %d" % score
	over_wave.text = "Open sea. %s" % _sandbox_loss_note()
	over_best.text = "Best  %d" % high_score
	over_new.visible = fresh
	best_label.text = "Best  %d" % high_score
	if difficulty == "permadeath":
		_clear_slot(slot_index)
		over_wave.text = "That career is over"
	game_over_layer.visible = true
	pause_layer.visible = false
	hud.visible = false
	get_tree().paused = true
	play_sfx("game_over")

func _show_title() -> void:
	state = State.TITLE
	_shut_admiralty()
	title_layer.visible = true
	pause_layer.visible = false
	game_over_layer.visible = false
	hud.visible = false
	_refresh_title_best()
	get_tree().paused = true
	if music and not music.playing:
		music.play()

func _set_paused(paused_on: bool) -> void:
	if paused_on and state == State.PLAYING:
		state = State.PAUSED
		get_tree().paused = true
		pause_layer.visible = true
		if music:
			music.stream_paused = true
	elif not paused_on and state == State.PAUSED:
		state = State.PLAYING
		get_tree().paused = false
		pause_layer.visible = false
		if music:
			music.stream_paused = false

func _clear_entities() -> void:
	for child in entities.get_children():
		if child.is_in_group("enemy"):
			child.remove_from_group("enemy")
		child.queue_free()

func _update_hud() -> void:
	score_label.text = "Score  %d" % score
	best_label.text = "Best  %d" % high_score
	var left := get_tree().get_nodes_in_group("enemy").size()
	var hostile := 0
	for ship in get_tree().get_nodes_in_group("enemy"):
		if "disposition" in ship and int(ship.disposition) == Disposition.State.HOSTILE:
			hostile += 1
	wave_label.text = "%d hostile    ·    %d sails" % [hostile, left]
	var hull_name := "Boat"
	if player.hull:
		hull_name = player.hull.display_name
	level_label.text = "%s   ·   Lv %d" % [hull_name, player.level]
	var drive := "Oars" if player.hull and player.hull.propulsion == "oar" else "Sail"
	buff_label.text = "%s %d%%    Ammo %d    %s" % [
		drive,
		int(round(player.sail_amount * 100.0)),
		player.ammo,
		difficulty.capitalize(),
	]

func _load_score() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		high_score = int(config.get_value("meta", "high_score", 0))

func _save_score() -> void:
	var config := ConfigFile.new()
	config.set_value("meta", "high_score", high_score)
	config.save(SAVE_PATH)

func _load_audio() -> void:
	for clip_name in ["shoot", "hit", "enemy_hit", "explosion", "pickup", "game_over"]:
		sfx[clip_name] = load("res://audio/%s.wav" % clip_name)
	var stream: AudioStream = load("res://audio/music.wav")
	if stream is AudioStreamWAV:
		stream = stream.duplicate()
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	music = AudioStreamPlayer.new()
	music.stream = stream
	music.volume_db = -16.0
	music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(music)

func _build_sea() -> void:
	# The old flat sea is gone. sea.gdshader stays so the look check can
	# still see its depth, swell, and foam words. The picture is the 3D ocean.
	var ribbon := preload("res://scripts/wake_ribbon.gd").new()
	ribbon.name = "WakeRibbon"
	$World.add_child(ribbon)
	var sky := preload("res://scripts/sky_layer.gd").new()
	sky.name = "Sky"
	add_child(sky)
	var view := preload("res://scripts/view3d.gd").new()
	add_child(view)

func _build_grade() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Grade"
	layer.layer = 1
	add_child(layer)
	var veil := ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/grade.gdshader")
	mat.set_shader_parameter("strength", 0.12 if VisualSettings.quality == 0 else 0.22)
	veil.material = mat
	layer.add_child(veil)

func _build_border() -> void:
	var line := Line2D.new()
	line.name = "ArenaBorder"
	line.width = 8.0
	line.default_color = Color(0.78, 0.92, 0.96, 0.8)
	line.closed = true
	line.z_index = -5
	var a := ARENA.position
	var b := ARENA.position + Vector2(ARENA.size.x, 0)
	var c := ARENA.position + ARENA.size
	var d := ARENA.position + Vector2(0, ARENA.size.y)
	line.points = PackedVector2Array([a, b, c, d])
	line.visible = false
	$World.add_child(line)

func _build_ui() -> void:
	_build_grade()
	hud = _full_control()
	var hud_layer := CanvasLayer.new()
	hud_layer.name = "HUD"
	hud_layer.layer = 1
	add_child(hud_layer)
	hud_layer.add_child(hud)
	score_label = _label("Score  0", 32)
	score_label.position = Vector2(28, 18)
	hud.add_child(score_label)
	best_label = _label("Best  0", 18)
	best_label.position = Vector2(28, 56)
	best_label.modulate = Color(0.8, 0.9, 1.0)
	hud.add_child(best_label)
	wave_label = _label("Open sea", 28)
	wave_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	wave_label.offset_top = 16
	wave_label.offset_left = -220
	wave_label.offset_right = 220
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(wave_label)
	level_label = _label("Level 1", 22)
	level_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	level_label.offset_left = -560
	level_label.offset_top = 14
	level_label.offset_right = -16
	level_label.offset_bottom = 52
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	level_label.clip_text = false
	level_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	hud.add_child(level_label)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0, 0, 0, 0.55)
	bar_bg.position = Vector2(28, 0)
	bar_bg.size = Vector2(200, 16)
	bar_bg.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bar_bg.offset_top = -48
	bar_bg.offset_bottom = -32
	bar_bg.offset_left = 28
	bar_bg.offset_right = 228
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bar_bg)
	health_fill = ColorRect.new()
	health_fill.color = Color(0.35, 0.85, 0.4)
	health_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_fill.position = Vector2(2, 2)
	health_fill.size = Vector2(196, 12)
	bar_bg.add_child(health_fill)
	health_text = _label("Hull  8 / 8", 18)
	health_text.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	health_text.offset_left = 28
	health_text.offset_top = -76
	health_text.offset_bottom = -52
	hud.add_child(health_text)
	buff_label = _label("", 20)
	buff_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	buff_label.offset_top = -40
	buff_label.offset_bottom = -12
	buff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(buff_label)
	toast_label = _label("", 40)
	toast_label.set_anchors_preset(Control.PRESET_CENTER)
	toast_label.offset_left = -320
	toast_label.offset_right = 320
	toast_label.offset_top = -160
	toast_label.offset_bottom = -100
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.visible = false
	hud.add_child(toast_label)
	wind_rose = preload("res://scripts/wind_rose.gd").new()
	wind_rose.name = "WindRose"
	wind_rose.set_anchors_preset(Control.PRESET_CENTER_TOP)
	wind_rose.offset_left = -36
	wind_rose.offset_right = 36
	wind_rose.offset_top = 52
	wind_rose.offset_bottom = 124
	hud.add_child(wind_rose)

	title_layer = _overlay(10, "Title")
	var title_box := _center_box(title_layer)
	title_box.add_child(_label("ADMIRAL", 72))
	var sub := _label("Hold the bay. Outlast the fleet.", 22)
	sub.modulate = Color(0.75, 0.88, 1)
	title_box.add_child(sub)
	var best := _label("", 20)
	best.name = "TitleBest"
	title_box.add_child(best)
	var sail := _button("Set Sail")
	sail.name = "TitleSail"
	sail.pressed.connect(_open_admiralty)
	title_box.add_child(sail)
	var help := _label("W and S set the sail.  A and D steer.  Space fires.\nArrows do the same.  Esc or Start pauses.  F3 shows keys.", 18)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_box.add_child(help)
	_title_best = best

	pause_layer = _overlay(20, "Pause")
	var pause_box := _center_box(pause_layer)
	pause_box.add_child(_label("Paused", 64))
	var resume := _button("Resume")
	resume.pressed.connect(func() -> void: _set_paused(false))
	pause_box.add_child(resume)
	pause_box.add_child(_label("Space, Start, or Esc", 18))
	pause_layer.visible = false

	game_over_layer = _overlay(30, "GameOver")
	var over_box := _center_box(game_over_layer)
	over_box.add_child(_label("Hull breached", 56))
	over_score = _label("Score  0", 28)
	over_box.add_child(over_score)
	over_wave = _label("Open sea", 22)
	over_box.add_child(over_wave)
	over_best = _label("Best  0", 22)
	over_box.add_child(over_best)
	over_new = _label("New best", 24)
	over_new.modulate = Color(1.0, 0.85, 0.35)
	over_new.visible = false
	over_box.add_child(over_new)
	var again := _button("Sail again")
	again.pressed.connect(start_game)
	over_box.add_child(again)
	game_over_layer.visible = false
	_build_input_debug()

func _build_input_debug() -> void:
	var layer := CanvasLayer.new()
	layer.name = "InputDebug"
	layer.layer = 40
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	input_debug = _full_control()
	input_debug.visible = false
	input_debug.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(input_debug)
	var panel := ColorRect.new()
	panel.color = Color(0.02, 0.05, 0.08, 0.82)
	panel.position = Vector2(16, 96)
	panel.size = Vector2(980, 560)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	input_debug.add_child(panel)
	input_debug_label = _label("", 15)
	input_debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	input_debug_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	input_debug_label.add_theme_constant_override("outline_size", 3)
	input_debug_label.position = Vector2(28, 104)
	input_debug_label.size = Vector2(940, 520)
	input_debug_label.custom_minimum_size = Vector2(940, 520)
	input_debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	input_debug.add_child(input_debug_label)

var _title_best: Label

func _suppress_ime() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_ime_active(false)

func _refresh_title_best() -> void:
	if _title_best:
		_title_best.text = "Best  %d" % high_score

func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

func _full_control() -> Control:
	var control := Control.new()
	control.set_anchors_preset(Control.PRESET_FULL_RECT)
	control.offset_left = 0
	control.offset_top = 0
	control.offset_right = 0
	control.offset_bottom = 0
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return control

func _overlay(layer_index: int, node_name: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = node_name
	layer.layer = layer_index
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.05, 0.1, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.offset_left = 0
	dim.offset_top = 0
	dim.offset_right = 0
	dim.offset_bottom = 0
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	return layer

func _center_box(layer: CanvasLayer) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -300
	box.offset_top = -220
	box.offset_right = 300
	box.offset_bottom = 220
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)
	return box

func _step_wind(delta: float) -> void:
	if wind_locked:
		return
	wind_phase += delta
	wind_to = Vector2.RIGHT.rotated(sin(wind_phase * 0.045) * 0.5)
	wind_strength = clampf(0.84 + sin(wind_phase * 0.08) * 0.1, 0.6, 1.0)
	if wind_rose and wind_rose.has_method("set_wind"):
		wind_rose.set_wind(wind_to, wind_strength)

func _admiralty_open() -> bool:
	return admiralty != null and admiralty.visible

func _shut_admiralty() -> void:
	if admiralty and admiralty.has_method("set_blocking"):
		admiralty.set_blocking(false)
	get_viewport().gui_release_focus()

func _input_debug_text() -> String:
	var focus := get_viewport().gui_get_focus_owner()
	var focus_name := str(focus.get_path()) if focus else "(none)"
	var trim := 0.0
	var rudder := 0.0
	var sail := 0.0
	var speed := 0.0
	if player:
		trim = float(player.get("last_trim"))
		rudder = float(player.get("last_rudder"))
		sail = float(player.sail_amount)
		speed = player.velocity.length()
	var menu := "open" if _admiralty_open() else "closed"
	return "focus: %s\nresolved  trim %.2f  steer %.2f  sail %.0f%%  speed %.1f\npaused %s   menu %s   state %s\n%s" % [
		focus_name,
		trim,
		rudder,
		sail * 100.0,
		speed,
		str(get_tree().paused),
		menu,
		State.keys()[state],
		SailInput.debug_text(),
	]

func _admiralty_input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		_admiralty_joy_nav(event)
		return
	if not event.is_pressed():
		return
	if event.is_echo() and not (event.is_action("ui_left") or event.is_action("ui_right") or event.is_action("ui_up") or event.is_action("ui_down")):
		return
	if event.is_action("ui_cancel"):
		admiralty.go_back()
		get_viewport().set_input_as_handled()
		return
	if event.is_action("ui_accept"):
		admiralty.activate_focused()
		get_viewport().set_input_as_handled()
		return
	var dir := Vector2.ZERO
	if event.is_action("ui_left"):
		dir = Vector2.LEFT
	elif event.is_action("ui_right"):
		dir = Vector2.RIGHT
	elif event.is_action("ui_up"):
		dir = Vector2.UP
	elif event.is_action("ui_down"):
		dir = Vector2.DOWN
	if dir != Vector2.ZERO:
		admiralty.move_focus(dir)
		get_viewport().set_input_as_handled()

func _admiralty_joy_nav(event: InputEventJoypadMotion) -> void:
	var dirs := {
		"ui_left": Vector2.LEFT,
		"ui_right": Vector2.RIGHT,
		"ui_up": Vector2.UP,
		"ui_down": Vector2.DOWN,
	}
	for action in dirs:
		var down := event.is_action_pressed(action)
		var was: bool = bool(_menu_nav.get(action, false))
		if down and not was:
			admiralty.move_focus(dirs[action])
			get_viewport().set_input_as_handled()
		if event.is_action(action):
			_menu_nav[action] = down

func _open_admiralty() -> void:
	_menu_nav.clear()
	title_layer.visible = false
	game_over_layer.visible = false
	pause_layer.visible = false
	if admiralty.has_method("set_blocking"):
		admiralty.set_blocking(true)
	else:
		admiralty.visible = true
	SailInput.release_latches()
	admiralty.show_slots()

func _build_admiralty() -> void:
	admiralty = AdmiraltyMenu.new()
	add_child(admiralty)
	admiralty_box = admiralty.content

func _show_slot_list() -> void:
	admiralty.show_slots()

func _show_new_admiral() -> void:
	admiralty.begin_draft(slot_index)

func _continue_slot(index: int) -> void:
	var data := _read_slot(index)
	if data.is_empty():
		return
	slot_index = index
	difficulty = str(data["difficulty"])
	hull_id = str(data["hull_id"])
	slot_seed = int(data["seed"])
	lose_fitted_gear = bool(data["lose_fitted_gear"])
	crew_loss = str(data["crew_loss"])
	toggles_chosen = true
	seed(slot_seed)
	_shut_admiralty()
	start_game()

func _commit_new_admiral(index: int, mode: String, picked_hull: String, lose_gear: bool, crew: String) -> void:
	slot_index = index
	difficulty = mode
	hull_id = picked_hull
	lose_fitted_gear = lose_gear
	crew_loss = crew
	toggles_chosen = true
	slot_seed = randi()
	if slot_seed == 0:
		slot_seed = 1
	seed(slot_seed)
	_shut_admiralty()
	start_game()

func default_lose_fitted_gear(mode: String) -> bool:
	return mode == "normal"

func default_crew_loss(mode: String) -> String:
	if mode == "normal" or mode == "permadeath":
		return "dead"
	return "knocked_out"

func _sandbox_loss_note() -> String:
	match difficulty:
		"easy":
			return "On a voyage this would empty the hold."
		"normal":
			return "On a voyage this would lose the ship."
		"permadeath":
			return "That career is over."
		_:
			return "Story keeps the career."

func _slot_path(index: int) -> String:
	return "user://admirals/slot_%d.cfg" % index

func _read_slot(index: int) -> Dictionary:
	var config := ConfigFile.new()
	if config.load(_slot_path(index)) != OK:
		return {}
	return {
		"seed": int(config.get_value("admiral", "seed", 1)),
		"difficulty": str(config.get_value("admiral", "difficulty", "story")),
		"hull_id": str(config.get_value("admiral", "hull_id", "cutter")),
		"lose_fitted_gear": bool(config.get_value("admiral", "lose_fitted_gear", true)),
		"crew_loss": str(config.get_value("admiral", "crew_loss", "knocked_out")),
		"last_played": int(config.get_value("admiral", "last_played", 0)),
	}

func _save_slot() -> void:
	if not toggles_chosen:
		lose_fitted_gear = default_lose_fitted_gear(difficulty)
		crew_loss = default_crew_loss(difficulty)
	DirAccess.make_dir_recursive_absolute("user://admirals")
	var config := ConfigFile.new()
	config.set_value("admiral", "seed", slot_seed)
	config.set_value("admiral", "difficulty", difficulty)
	config.set_value("admiral", "hull_id", hull_id)
	config.set_value("admiral", "lose_fitted_gear", lose_fitted_gear)
	config.set_value("admiral", "crew_loss", crew_loss)
	config.set_value("admiral", "last_played", int(Time.get_unix_time_from_system()))
	config.save(_slot_path(slot_index))

func _clear_slot(index: int) -> void:
	var folder := DirAccess.open("user://admirals")
	if folder:
		folder.remove("slot_%d.cfg" % index)

func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(260, 54)
	button.add_theme_font_size_override("font_size", 24)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return button
