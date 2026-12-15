extends Area2D

## Floating crate. Sail over it to collect.

enum Kind { REPAIR, RAPID, SPREAD }

@export var kind: Kind = Kind.REPAIR

var _age: float = 0.0
var _collected: bool = false
var _home: Vector2 = Vector2.ZERO
const LIFE: float = 14.0

func _ready() -> void:
	collision_layer = 16
	collision_mask = 1
	z_index = 4
	monitoring = true
	monitorable = false
	var color := Color(0.45, 0.95, 0.55)
	match kind:
		Kind.RAPID:
			color = Color(1.0, 0.86, 0.25)
		Kind.SPREAD:
			color = Color(0.45, 0.85, 1.0)
	$Gem.color = color
	_home = global_position
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if _collected:
		return
	_age += delta
	global_position = _home + Vector2(0, sin(_age * 3.0) * 7.0)
	rotation = sin(_age * 2.0) * 0.18
	if _age > LIFE - 3.0:
		modulate.a = 0.45 + 0.55 * absf(sin(_age * 10.0))
	if _age >= LIFE:
		queue_free()
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			_collect(body)
			return

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_collect(body)

func _collect(body: Node) -> void:
	if _collected:
		return
	_collected = true
	var game := get_tree().get_first_node_in_group("game")
	if game and game.has_method("on_pickup"):
		game.on_pickup(kind, body)
	elif body.has_method("apply_pickup"):
		body.apply_pickup(kind)
	queue_free()
