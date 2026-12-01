class_name RoleBuffEffect
extends Resource
## Stat effect applied to a specific army role when its parent subpixel pattern is matched.

@export var role_id: StringName = &""
@export_enum(
	"ATK Flat:0",
	"ATK Mult:1",
	"HP Per Pixel:2",
	"Speed Mult:3",
	"Damage Reduction:4",
	"Enemy Slow:5",
	"Ink Bonus:6",
	"Petak Row:7",
	"Petak Col:8",
	"Hitbox Shrink:9"
) var stat_target: int = 0
@export var value: float = 0.0
@export var hard_cap: float = 0.0
