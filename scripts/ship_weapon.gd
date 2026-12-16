class_name ShipWeapon
extends Resource

## A fitted weapon. kind is cannon, ballista, harpoon, or ram.

@export var weapon_id: String = ""
@export var display_name: String = ""
@export var kind: String = "cannon"
@export var reload: float = 1.2
@export var damage: int = 1
@export var shot_speed: float = 380.0
@export var snare_time: float = 0.0
