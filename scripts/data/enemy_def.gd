class_name EnemyDef
extends Resource
## Data definition for an enemy archetype (B-05).

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var counter_hint: String = ""
## Pixel shape in relative grid cells (each rendered as a pixel unit).
@export var pixel_mask: Array[Vector2i] = [Vector2i.ZERO]

@export_group("Combat Stats")
@export var max_hp: float = 20.0
@export var attack_damage: float = 5.0
@export var attack_interval: float = 1.0
@export var move_speed: float = 42.0
@export var attack_range_px: float = 28.0
@export var ink_reward: int = 3

@export_group("Behavior")
@export var ai_behavior_id: StringName = &"chase_nearest"
@export var destroys_pixels: bool = false
@export var is_gold_variant_allowed: bool = true
@export_range(0.5, 3.0, 0.05) var target_army_bias: float = 1.25
@export var visual_color: Color = Color(0.15, 0.15, 0.15, 1.0)
