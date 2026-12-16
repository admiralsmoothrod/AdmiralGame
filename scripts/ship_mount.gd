class_name ShipMount
extends Resource

## One place a weapon can sit. Facing is local: 0 is starboard (+X), bow is -PI/2.

@export var mount_id: String = ""
@export var arc_name: String = "bow"
@export var local_position: Vector2 = Vector2(0, -36)
@export var facing: float = -PI * 0.5
@export var half_arc: float = 0.45
@export var size: int = 1
