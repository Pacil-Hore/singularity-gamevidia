class_name SpellDef
extends Resource
## Data definition for drawable battle spell stencils (B-10, B-11).
## Ink cost is not a field: runes cost ink per pixel drawn in the spell zone (GameBalance.ink_per_pixel),
## refunded if the zone is cancelled or the pixel erased, spent on cast.

enum EffectType { HEAL_ALLIES_AND_PLAYER, SPEED_BOOST, BARRICADE, SHOCKWAVE_BLAST }

@export var id: StringName = &""
@export var display_name: String = ""
@export var pattern_id: StringName = &""
@export var effect_type: EffectType = EffectType.HEAL_ALLIES_AND_PLAYER
@export var cooldown_sec: float = 4.0
@export var magnitude: float = 20.0
@export var duration_sec: float = 4.0
@export var radius_px: float = 128.0
## Colour of this spell's pulse, its outline flash on armies it hits and the
## frame around its icon in the rune bar (B-17).
@export var tint_color: Color = Color(0.06, 0.06, 0.08, 1.0)
