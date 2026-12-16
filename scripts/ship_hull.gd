class_name ShipHull
extends Resource

## Catalog hull. The sailed ship points at this by id; the fit lives on the save.

@export var hull_id: String = ""
@export var display_name: String = ""
@export var role_line: String = ""
@export var hull_class: int = 1
@export var hold_size: int = 8
@export var crew_slots: int = 4
@export var propulsion: String = "sail"
@export var max_speed: float = 140.0
@export var turn_factor: float = 2.1
@export var mass: float = 1.0
@export var length: float = 88.0
@export var beam: float = 28.0
@export var hull_color: Color = Color(0.45, 0.28, 0.14)
@export var starting_ammo: int = 24
@export var mounts: Array[ShipMount] = []
@export var weapons: Array[ShipWeapon] = []
