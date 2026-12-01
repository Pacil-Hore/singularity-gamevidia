class_name RoleDef
extends Resource
## Data definition for an army role (R-01).
## Defines HP multiplier, special ability, and default petak footprint.

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""

@export_group("Stats & Ability")
@export var hp_per_pixel: float = 10.0
@export var special_ability_id: StringName = &""
@export var aura_radius_px: float = 0.0
@export var ability_rate: float = 0.0
@export var requires_tethered_host: bool = false

@export_group("Petak & Visuals")
## Default rectangular petak dimensions (used when custom_petak_cells is empty).
@export var default_petak_size: Vector2i = Vector2i(4, 4)
## Optional custom/asymmetric cell mask relative to petak origin (L-04).
@export var custom_petak_cells: Array[Vector2i] = []
@export var unlocked_by_default: bool = true
@export var visual_tint: Color = Color.BLACK


## Returns the relative cell list that defines this role's default petak shape.
func get_petak_cells() -> Array[Vector2i]:
	if not custom_petak_cells.is_empty():
		return custom_petak_cells.duplicate()
	var cells: Array[Vector2i] = []
	for x in range(default_petak_size.x):
		for y in range(default_petak_size.y):
			cells.append(Vector2i(x, y))
	return cells
