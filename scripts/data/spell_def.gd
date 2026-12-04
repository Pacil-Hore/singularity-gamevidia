class_name SpellDef
extends Resource
## Data definition for drawable battle spell stencils (B-10, B-11).
## Ink cost is not a field: runes cost 1 ink per pixel drawn in the spell zone (GameBalance.ink_per_pixel),
## refunded if the zone is cancelled, spent on cast.

enum EffectType { HEAL_ALLIES_AND_PLAYER, SPEED_BOOST, BARRICADE, SHOCKWAVE_BLAST }

@export var id: StringName = &""
@export var display_name: String = ""
## Short label for the battle rune bar (falls back to display_name).
@export var short_name: String = ""
## Left-to-right position on the battle rune bar (lower comes first).
@export var bar_order: int = 0
@export var pattern_id: StringName = &""
@export var effect_type: EffectType = EffectType.HEAL_ALLIES_AND_PLAYER
@export var cooldown_sec: float = 4.0
@export var magnitude: float = 20.0
@export var duration_sec: float = 4.0
@export var radius_px: float = 128.0
## SHOCKWAVE_BLAST: outward push speed (px/s) given to enemies in radius.
@export var knockback_speed: float = 0.0
