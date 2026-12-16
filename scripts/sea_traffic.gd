extends Node

## Ambient sails. Replaces the hunting wave. A few ships are always out,
## doing their own work, and a flagship is uncommon.

const ENEMY_SCENE := preload("res://scenes/enemy_ship.tscn")

var wait := 0.0

func fill() -> void:
	var game := get_parent()
	if game == null:
		return
	var include_flag := randf() < Disposition.FLAGSHIP_CHANCE
	if include_flag:
		_spawn(game, 3)
	var guard := 0
	while _alive() < Disposition.POPULATION and guard < 12:
		guard += 1
		_spawn(game, _merchant())

func tick(delta: float) -> void:
	wait += delta
	if wait < Disposition.RESPAWN_AFTER:
		return
	wait = 0.0
	if _alive() >= Disposition.POPULATION:
		return
	var game := get_parent()
	if game == null:
		return
	var kind := 3 if not _flag_alive() and randf() < 0.15 else _merchant()
	_spawn(game, kind)

func _merchant() -> int:
	var roll := randf()
	if roll < 0.45:
		return 0
	if roll < 0.75:
		return 2
	return 1

func _spawn(game: Node, kind: int) -> void:
	var enemy := ENEMY_SCENE.instantiate()
	enemy.kind = kind
	enemy.wave_number = 1
	var player: Node2D = game.get("player")
	var origin := player.global_position if player else Vector2.ZERO
	var near := randf() < 0.5
	var dist := randf_range(720.0, 1280.0) if near else randf_range(1600.0, 2400.0)
	var pos := origin + Vector2.from_angle(randf() * TAU) * dist
	if game.has_method("clamp_to_arena"):
		pos = game.clamp_to_arena(pos, 140.0)
	enemy.global_position = pos
	var entities: Node = game.get("entities")
	entities.add_child(enemy)

func _alive() -> int:
	return get_tree().get_nodes_in_group("enemy").size()

func _flag_alive() -> bool:
	for ship in get_tree().get_nodes_in_group("enemy"):
		if int(ship.kind) == 3:
			return true
	return false
