extends Area2D

## Cannon shot. The polygon points up, matching the boats' bow.

@export var speed: float = 420.0
@export var damage: int = 1
@export var trail_scene: PackedScene

var direction: Vector2 = Vector2.UP
var from_player: bool = true
var snare_time: float = 0.0
var tint: Color = Color(1, 0.93, 0.5)
var style := "cannon"
var life := 0.0
var spent := false
var _puff_at := 0.0

func setup(dir: Vector2, player_shot: bool, dmg: int) -> void:
	direction = dir
	from_player = player_shot
	damage = dmg
	if not player_shot:
		trail_scene = null

func _ready() -> void:
	monitoring = true
	monitorable = false
	z_index = 2
	$Polygon2D.visible = false
	if from_player:
		collision_layer = 4
		collision_mask = 2
	else:
		collision_layer = 8
		collision_mask = 1
		speed = minf(speed, 200.0)
		style = "cannon"
		tint = Color(0.25, 0.22, 0.2)
	if trail_scene:
		var trail := trail_scene.instantiate()
		add_child(trail)
		trail.position = Vector2(0, 8)
		if get_tree().get_first_node_in_group("view3d"):
			trail.visible = false
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	get_tree().create_timer(2.4).timeout.connect(_expire)

func _process(delta: float) -> void:
	life += delta
	_puff_trail()
	queue_redraw()

func _puff_trail() -> void:
	if style != "cannon" and style != "pop":
		return
	if life - _puff_at < 0.16:
		return
	_puff_at = life
	var host := get_tree().get_first_node_in_group("entities")
	if host == null:
		return
	var live := 0
	for child in host.get_children():
		if child is BattleFx and str(child.kind) == "smoke":
			live += 1
	if live > 28:
		return
	BattleFx.place(host, global_position, "smoke", direction, style, 0.42 if style == "pop" else 0.55)

func _draw() -> void:
	if get_tree().get_first_node_in_group("view3d"):
		return
	var shadow := VisualSettings.shadow_offset(5.0 + sin(minf(life, 1.2) * PI) * 7.0)
	shadow = shadow.rotated(-global_rotation)
	draw_circle(shadow, 2.4, Color(0.0, 0.0, 0.02, 0.32))
	draw_line(Vector2(0, 12), Vector2.ZERO, Color(tint.r, tint.g, tint.b, 0.35), 2.2)
	if style == "harpoon":
		draw_line(Vector2(0, 7), Vector2(0, -16), Color(0.82, 0.86, 0.9), 1.7)
		draw_line(Vector2(-3.2, -11), Vector2(0, -16), Color(0.82, 0.86, 0.9), 1.4)
		draw_line(Vector2(3.2, -11), Vector2(0, -16), Color(0.82, 0.86, 0.9), 1.4)
	elif style == "ballista":
		draw_line(Vector2(0, 7), Vector2(0, -13), Color(0.52, 0.36, 0.18), 2.4)
		draw_circle(Vector2(0, -13), 1.6, Color(0.35, 0.24, 0.12))
	else:
		draw_circle(Vector2.ZERO, 3.2, Color(0.1, 0.1, 0.11))
		draw_circle(Vector2(-0.9, -0.9), 1.1, Color(0.55, 0.55, 0.58, 0.85))

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	var game := get_tree().get_first_node_in_group("game")
	if game and game.has_method("arena_rect"):
		if not game.arena_rect().grow(120.0).has_point(global_position):
			queue_free()

func _on_body_entered(body: Node2D) -> void:
	if from_player and body.is_in_group("enemy") and body.has_method("take_damage"):
		_impact("splinter")
		if body.has_method("add_hull_mark"):
			body.add_hull_mark()
		body.take_damage(damage)
		if snare_time > 0.0 and body.has_method("apply_snare"):
			body.apply_snare(snare_time)
		spent = true
		queue_free()
	elif not from_player and body.is_in_group("player") and body.has_method("take_damage"):
		_impact("splinter")
		if body.has_method("add_hull_mark"):
			body.add_hull_mark()
		body.take_damage(damage)
		spent = true
		queue_free()

func _expire() -> void:
	if is_instance_valid(self) and not spent:
		_impact("splash")
		queue_free()

func _impact(fx_kind: String) -> void:
	if not is_inside_tree():
		return
	var host := get_tree().get_first_node_in_group("entities")
	if host:
		var punch := 1.25 if style == "cannon" else 0.95
		if style == "pop":
			punch = 0.8
		elif style == "harpoon":
			punch = 1.05
		BattleFx.place(host, global_position, fx_kind, direction, style, punch)
		if fx_kind == "splinter":
			BattleFx.place(host, global_position, "flash", direction, style, punch * 0.7)
			BattleFx.place(host, global_position, "smoke", direction, style, 0.65)
