class_name GameBalance
extends Resource
## Global numeric tuning and formula parameters.
## Edit values in res://data/balance/default_balance.tres without modifying scripts.

@export_group("Economy")
@export var ink_per_pixel: int = 1
@export_range(0.0, 1.0, 0.05) var recycle_refund_ratio: float = 0.5
@export var gold_enemy_bonus_window_sec: float = 15.0
@export var gold_enemy_ink_multiplier: float = 2.0

@export_group("Army Stat Formulas")
## Speed = clamp(speed_numerator / max(1, width_tiles), min_army_speed, max_army_speed)
@export var speed_numerator: float = 120.0
@export var min_army_speed: float = 25.0
@export var max_army_speed: float = 120.0
@export var min_attack_damage: int = 1
@export var army_base_attack_interval: float = 0.85
@export var army_base_attack_range_px: float = 38.0
## Diagonal adjacency counts as connected for shape helpers (C-09 / D6).
@export var diagonal_counts_connected: bool = true

@export_group("Lasso Slam")
## A gliding (released) army slams enemies it passes while faster than this (px/s) (M-01).
@export var lasso_slam_min_speed: float = 130.0
@export var lasso_slam_radius_px: float = 34.0
## Slam damage = max(lasso_slam_min_damage, army ATK * lasso_slam_atk_ratio); each enemy is hit once per glide.
@export_range(0.0, 3.0, 0.05) var lasso_slam_atk_ratio: float = 0.75
@export var lasso_slam_min_damage: float = 2.0
@export var lasso_slam_knockback_speed: float = 220.0

@export_group("Player & Battle")
@export var player_max_hp: int = 100
@export_range(0.1, 1.0, 0.05) var battle_draw_time_scale: float = 0.70
@export_range(0.1, 1.0, 0.05) var neutral_zone_damage_multiplier: float = 0.65

@export_group("Guardian & Caps")
@export_range(0.0, 1.0, 0.05) var guardian_absorb_cap_ratio: float = 0.50
@export_range(0.0, 1.0, 0.05) var max_enemy_slow_ratio: float = 0.30
@export_range(0.0, 1.0, 0.05) var max_damage_reduction_ratio: float = 0.50
