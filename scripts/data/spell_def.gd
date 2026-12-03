class_name SpellDef
extends Resource
## Data definition for drawable battle spell stencils (B-10, B-11).

enum EffectType { HEAL_ALLIES_AND_PLAYER, SPEED_BOOST, BARRICADE, SHOCKWAVE_BLAST }

@export var id: StringName = &""
@export var display_name: String = ""
@export var pattern_id: StringName = &""
@export var effect_type: EffectType = EffectType.HEAL_ALLIES_AND_PLAYER
@export var cost_ink: int = 4
@export var cooldown_sec: float = 4.0
@export var magnitude: float = 20.0
@export var duration_sec: float = 4.0
@export var radius_px: float = 128.0
