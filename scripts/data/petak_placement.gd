class_name PetakPlacement
extends Resource
## Places a role's drawing plot (petak) at a grid origin inside a stage (D-01, L-01).

@export var petak_id: StringName = &"army_1"
@export var role_id: StringName = &"striker"
@export var grid_origin: Vector2i = Vector2i.ZERO
## Optional override cells; leaves empty to use RoleDef.get_petak_cells().
@export var override_cells: Array[Vector2i] = []
## Cells locked from erasing (e.g. starter/core pixels).
@export var protected_cells: Array[Vector2i] = []
