class_name BuffDef
extends Resource
## Data definition for wave shop, permanent, multi-wave, petak, and subpixel buffs (E-11).

enum Category { SUBPIXEL_PATTERN, PERMANENT, MULTI_WAVE, PETAK_EXPANSION }
enum StatTarget {
	ATK_FLAT,
	ATK_MULT,
	HP_PER_PIXEL,
	SPEED_MULT,
	DAMAGE_REDUCTION,
	ENEMY_SLOW,
	INK_BONUS,
	PETAK_ROW,
	PETAK_COL,
	HITBOX_SHRINK,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: Category = Category.SUBPIXEL_PATTERN
## Target role id (&"" applies globally across all roles).
@export var target_role_id: StringName = &""
## Pattern required to activate this buff when category == SUBPIXEL_PATTERN.
## Keyed by (target_role_id, pattern_id) so same-role + same-pattern overwrites.
@export var pattern_id: StringName = &""
@export var stat_target: StatTarget = StatTarget.ATK_FLAT
@export var value: float = 0.0
## Additive hard cap (<= 0.0 means uncapped).
@export var hard_cap: float = 0.0
@export var cost_ink: int = 5
## 0 = stage/permanent, > 0 = lasts N waves (E-07).
@export var duration_waves: int = 0
@export_range(0.05, 10.0, 0.05) var rarity_weight: float = 1.0
