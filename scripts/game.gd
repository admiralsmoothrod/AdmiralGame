extends Node2D

## Session flow: title, waves, pause, game over.

enum State { TITLE, PLAYING, PAUSED, DYING, GAME_OVER }

const ARENA := Rect2(-2600, -1700, 5200, 3400)
const SAVE_PATH := "user://admiral_highscore.cfg"
const EXPLOSION := preload("res://effects/explosion.tscn")
const SPLASH := preload("res://effects/water_impact.tscn")
const ENEMY_SCENE := preload("res://scenes/enemy_ship.tscn")
const PICKUP_SCENE := preload("res://scenes/pickup.tscn")
const SEA_SHADER := preload("res://shaders/sea.gdshader")
const SailInput := preload("res://scripts/sail_input.gd")

var state: State = State.TITLE
var score: int = 0
var high_score: int = 0
var wave: int = 1
var run_id: int = 0
var intermission: bool = false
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
var admiralty: CanvasLayer
var admiralty_box: VBoxContainer
var pending_difficulty := "story"
var pending_hull := "cutter"
const SLOT_COUNT := 4
const DIFFICULTIES := ["story", "easy", "normal", "permadeath"]

func _ready() -> void:
	SailInput.install()
	add_to_group("game")
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = $World/PlayerBoat
	entities = $World/Entities
	entities.add_to_group("entities")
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
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	SailInput.note_key(key)
	var debug_key := key.keycode == KEY_F3 or key.physical_keycode == KEY_F3 or key.key_label == KEY_F3
	if debug_key and key.pressed and not key.echo:
		input_debug_on = not input_debug_on
		if input_debug:
			input_debug.visible = input_debug_on
	# Gameplay keys are claimed before GUI focus navigation. ui_* letter
	# bindings and a focused control never see them. The Input singleton
	# already recorded the event, so is_action_pressed still works.
	if debug_key or SailInput.is_gameplay_key(key):
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_suppress_ime()
	if state == State.PLAYING:
		get_viewport().gui_release_focus()
	if input_debug_on and input_debug_label:
		var focus := get_viewport().gui_get_focus_owner()
		var focus_name := str(focus.get_path()) if focus else "(none)"
		input_debug_label.text = "focus: %s\n%s" % [focus_name, SailInput.debug_text()]
	if Input.is_action_just_pressed("pause"):
		if state == State.PLAYING:
			_set_paused(true)
		elif state == State.PAUSED:
			_set_paused(false)
	if Input.is_action_just_pressed("ui_accept"):
		if state == State.TITLE or state == State.GAME_OVER:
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
	if sea_mat:
		sea_mat.set_shader_parameter("scroll", wind_to * wind_phase * 0.05)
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
	intermission = false
	_clear_entities()
	if hull_id == "":
		hull_id = "cutter"
	player.apply_hull(HullCatalog.hull(hull_id))
	player.reset_for_run()
	_save_slot()
	score = 0
	wave = 1
	state = State.PLAYING
	get_tree().paused = false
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
	toast("Wave 1")
	_spawn_wave()

func arena_rect() -> Rect2:
	return ARENA

func clamp_to_arena(pos: Vector2, margin: float = 48.0) -> Vector2:
	var box := ARENA.grow(-margin)
	return Vector2(
		clampf(pos.x, box.position.x, box.end.x),
		clampf(pos.y, box.position.y, box.end.y)
	)

func spawn_plan(wave_number: int) -> Dictionary:
	if wave_number > 0 and wave_number % 4 == 0:
		return {"chaser": 2, "tank": 1, "gunner": 1, "boss": 1}
	return {
		"chaser": mini(2 + wave_number, 7),
		"tank": 0 if wave_number < 2 else mini(int(wave_number / 2.0), 3),
		"gunner": 0 if wave_number < 3 else mini(wave_number - 2, 3),
		"boss": 0,
	}

func on_enemy_killed(enemy: Node) -> void:
	if state != State.PLAYING and state != State.DYING:
		return
	score += int(enemy.score_value)
	player.note_kill()
	_maybe_drop(enemy)
	_update_hud()
	call_deferred("_check_wave_clear")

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

func _spawn_wave() -> void:
	var plan := spawn_plan(wave)
	for key in ["chaser", "tank", "gunner", "boss"]:
		var kind := _kind_id(key)
		for _i in int(plan[key]):
			_spawn_enemy(kind)

func _kind_id(key: String) -> int:
	match key:
		"tank":
			return 1
		"gunner":
			return 2
		"boss":
			return 3
		_:
			return 0

func _spawn_enemy(kind: int) -> void:
	var enemy := ENEMY_SCENE.instantiate()
	enemy.kind = kind
	enemy.wave_number = wave
	var angle := randf() * TAU
	var pos := player.global_position + Vector2.from_angle(angle) * randf_range(2200.0, 2800.0)
	pos = clamp_to_arena(pos, 90.0)
	if pos.distance_to(player.global_position) < 1500.0:
		var away := pos - player.global_position
		if away.length() < 1.0:
			away = Vector2.from_angle(angle)
		pos = clamp_to_arena(player.global_position + away.normalized() * 2300.0, 90.0)
	enemy.global_position = pos
	entities.add_child(enemy)

func _maybe_drop(enemy: Node) -> void:
	var boss := int(enemy.kind) == 3
	if not boss and randf() > 0.34:
		return
	var kind := 0 if boss or randf() < 0.45 else 1
	var pickup := PICKUP_SCENE.instantiate()
	pickup.kind = kind
	pickup.global_position = enemy.global_position + Vector2(randf_range(-24, 24), randf_range(-24, 24))
	entities.add_child(pickup)

func _check_wave_clear() -> void:
	if state != State.PLAYING or intermission:
		return
	if not get_tree().get_nodes_in_group("enemy").is_empty():
		return
	intermission = true
	score += 50 * wave
	_update_hud()
	_advance_wave(run_id)

func _advance_wave(token: int) -> void:
	toast("Wave clear   +%d" % (50 * wave))
	await get_tree().create_timer(0.9).timeout
	if token != run_id or state != State.PLAYING:
		intermission = false
		return
	wave += 1
	if wave % 4 == 0:
		toast("Boss wave %d" % wave)
	else:
		toast("Wave %d" % wave)
	_spawn_wave()
	intermission = false
	_update_hud()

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
	over_wave.text = "Reached wave %d. %s" % [wave, _sandbox_loss_note()]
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
	wave_label.text = "Wave %d    ·    %d afloat" % [wave, left]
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
	var sea := ColorRect.new()
	sea.name = "Sea"
	sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sea.position = ARENA.position - Vector2(600, 420)
	sea.size = ARENA.size + Vector2(1200, 840)
	sea.z_index = -20
	sea.process_mode = Node.PROCESS_MODE_ALWAYS
	var mat := ShaderMaterial.new()
	mat.shader = SEA_SHADER
	sea.material = mat
	sea_mat = mat
	$World.add_child(sea)
	$World.move_child(sea, 0)
	var ribbon := preload("res://scripts/wake_ribbon.gd").new()
	ribbon.name = "WakeRibbon"
	$World.add_child(ribbon)
	$World.move_child(ribbon, 1)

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
	$World.add_child(line)

func _build_ui() -> void:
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
	wave_label = _label("Wave 1", 28)
	wave_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	wave_label.offset_top = 16
	wave_label.offset_left = -220
	wave_label.offset_right = 220
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(wave_label)
	level_label = _label("Level 1", 28)
	level_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	level_label.offset_left = -220
	level_label.offset_top = 18
	level_label.offset_right = -28
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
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
	over_wave = _label("Reached wave 1", 22)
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

func _open_admiralty() -> void:
	title_layer.visible = false
	game_over_layer.visible = false
	admiralty.visible = true
	_show_slot_list()

func _build_admiralty() -> void:
	admiralty = _overlay(15, "Admiralty")
	admiralty.visible = false
	admiralty_box = _center_box(admiralty)
	admiralty_box.offset_top = -300
	admiralty_box.offset_bottom = 300

func _clear_admiralty() -> void:
	for child in admiralty_box.get_children():
		admiralty_box.remove_child(child)
		# The pressed signal of one of these buttons is still running.
		child.queue_free()

func _show_slot_list() -> void:
	_clear_admiralty()
	admiralty_box.add_child(_label("Four careers", 40))
	admiralty_box.add_child(_label("Each slot keeps its own sea.", 18))
	for i in SLOT_COUNT:
		var data := _read_slot(i)
		var text := "Slot %d    empty" % [i + 1]
		if not data.is_empty():
			var found: ShipHull = HullCatalog.hull(str(data["hull_id"]))
			var hull_name := str(data["hull_id"])
			if found:
				hull_name = found.display_name
			text = "Slot %d    %s · %s" % [i + 1, hull_name, str(data["difficulty"])]
		var button := _button(text)
		button.pressed.connect(_on_slot_pressed.bind(i))
		admiralty_box.add_child(button)
	var back := _button("Back")
	back.pressed.connect(func() -> void:
		admiralty.visible = false
		_show_title()
	)
	admiralty_box.add_child(back)

func _on_slot_pressed(index: int) -> void:
	slot_index = index
	var data := _read_slot(index)
	if data.is_empty():
		pending_difficulty = "story"
		pending_hull = "cutter"
		_show_new_admiral()
		return
	difficulty = str(data["difficulty"])
	hull_id = str(data["hull_id"])
	slot_seed = int(data["seed"])
	seed(slot_seed)
	admiralty.visible = false
	start_game()

func _show_new_admiral() -> void:
	_clear_admiralty()
	admiralty_box.add_child(_label("New admiral", 36))
	admiralty_box.add_theme_constant_override("separation", 6)
	admiralty_box.add_child(_label("If the ship is lost. Highlighted row is the pick.", 16))
	for mode in DIFFICULTIES:
		var button := _choice(_difficulty_label(mode))
		button.pressed.connect(_pick_difficulty.bind(mode))
		admiralty_box.add_child(button)
	admiralty_box.add_child(_label("Starter hull", 16))
	for item in HullCatalog.all():
		var picked := "    selected" if item.hull_id == pending_hull else ""
		var button := _choice(item.display_name + picked)
		button.pressed.connect(_pick_hull.bind(item.hull_id))
		admiralty_box.add_child(button)
	var confirm := _button("Take the helm")
	confirm.pressed.connect(_confirm_admiral)
	admiralty_box.add_child(confirm)

func _difficulty_label(mode: String) -> String:
	match mode:
		"story":
			return "Story    respawn, lose nothing" if pending_difficulty != "story" else "Story    selected"
		"easy":
			return "Easy    lose the hold" if pending_difficulty != "easy" else "Easy    selected"
		"normal":
			return "Normal    lose the ship" if pending_difficulty != "normal" else "Normal    selected"
		_:
			return "Permadeath    full restart" if pending_difficulty != "permadeath" else "Permadeath    selected"

func _pick_difficulty(mode: String) -> void:
	pending_difficulty = mode
	_show_new_admiral.call_deferred()

func _pick_hull(id: String) -> void:
	pending_hull = id
	_show_new_admiral.call_deferred()

func _choice(text: String) -> Button:
	var button := _button(text)
	button.custom_minimum_size = Vector2(520, 34)
	button.add_theme_font_size_override("font_size", 18)
	return button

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

func _confirm_admiral() -> void:
	difficulty = pending_difficulty
	hull_id = pending_hull
	slot_seed = randi()
	if slot_seed == 0:
		slot_seed = 1
	seed(slot_seed)
	_save_slot()
	admiralty.visible = false
	start_game()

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
	}

func _save_slot() -> void:
	DirAccess.make_dir_recursive_absolute("user://admirals")
	var config := ConfigFile.new()
	config.set_value("admiral", "seed", slot_seed)
	config.set_value("admiral", "difficulty", difficulty)
	config.set_value("admiral", "hull_id", hull_id)
	config.set_value("admiral", "lose_fitted_gear", true)
	var crew := "knocked_out"
	if difficulty == "normal" or difficulty == "permadeath":
		crew = "dead"
	config.set_value("admiral", "crew_loss", crew)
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
