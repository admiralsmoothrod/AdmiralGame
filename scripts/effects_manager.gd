extends Node

## Utility for spawning advanced particle effects in the Admiral Game.
## Attach this to your main game scene or a dedicated EffectsManager.

const ExplosionScene := preload("res://effects/explosion.tscn")
const WaterImpactScene := preload("res://effects/water_impact.tscn")
const MuzzleFlashScene := preload("res://effects/muzzle_flash.tscn")

func spawn_explosion(pos: Vector2) -> void:
	var fx := ExplosionScene.instantiate()
	get_tree().current_scene.add_child(fx)
	fx.global_position = pos
	fx.play()

func spawn_water_impact(pos: Vector2) -> void:
	var fx := WaterImpactScene.instantiate()
	get_tree().current_scene.add_child(fx)
	fx.global_position = pos
	fx.play()

func spawn_muzzle_flash(pos: Vector2, rotation_rad: float = 0.0) -> void:
	var fx := MuzzleFlashScene.instantiate()
	get_tree().current_scene.add_child(fx)
	fx.global_position = pos
	fx.rotation = rotation_rad
	fx.emitting = true
	# Auto-free after lifetime
	await get_tree().create_timer(0.2).timeout
	if is_instance_valid(fx):
		fx.queue_free()

## Example usage from a player or enemy script:
# EffectsManager.spawn_explosion(enemy.global_position)
# EffectsManager.spawn_water_impact(impact_position)
# EffectsManager.spawn_muzzle_flash(gun_position, gun_rotation)
