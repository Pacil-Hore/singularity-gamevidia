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
## How long an army hit by a spell shows the spell's coloured outline (B-17).
@export_range(0.1, 3.0, 0.05, "suffix:s") var spell_outline_sec: float = 0.6
## Colour of every speed boost (haste ring on armies, Haste Spark pickup).
## Keep equal to bolt_speed.tres tint_color (B-17).
@export var haste_color: Color = Color(0.86, 0.64, 0.04, 1.0)
@export_range(0.1, 1.0, 0.05) var neutral_zone_damage_multiplier: float = 0.65

@export_group("Guardian & Caps")
@export_range(0.0, 1.0, 0.05) var guardian_absorb_cap_ratio: float = 0.50
@export_range(0.0, 1.0, 0.05) var max_enemy_slow_ratio: float = 0.30
@export_range(0.0, 1.0, 0.05) var max_damage_reduction_ratio: float = 0.50
## In battle a Medic walks until it is this close to the ally it follows
## (its tether partner, else the most hurt army, else the player) (R-07).
@export_range(8.0, 120.0, 2.0, "suffix:px") var medic_follow_distance_px: float = 36.0

@export_group("Shop")
## B-19: ink for the first Buff Shop refresh between two waves; each further
## refresh in the same break costs this much more.
@export_range(0, 20) var shop_refresh_cost: int = 2
@export_range(0, 10) var shop_refresh_cost_step: int = 1

@export_group("Zone Pickups")
## B-13 neutral-zone pickup payouts.
@export var pickup_ink_amount: int = 3
@export var pickup_heal_amount: float = 18.0

@export_group("Audio")
## S-01 mixer levels and the code-synthesized draw/erase ticks.
## The tick sounds are placeholders (see SfxDef.placeholder for S-02 sounds).
@export_range(-60.0, 6.0, 0.5) var sfx_bus_volume_db: float = -6.0
@export_range(-60.0, 6.0, 0.5) var music_bus_volume_db: float = -10.0
@export_range(1, 32) var sfx_voice_count: int = 8
## Repeats of one sfx id closer than this are dropped (keeps drag-painting crisp).
@export_range(0.0, 0.5, 0.005) var sfx_min_interval_sec: float = 0.03
@export_range(0.0, 0.5, 0.01) var sfx_pitch_jitter: float = 0.06
@export var draw_tick_hz: float = 1760.0
@export var erase_tick_hz: float = 880.0
@export_range(0.005, 0.2, 0.005) var tick_length_sec: float = 0.04
@export var tick_decay_per_sec: float = 110.0
@export_range(-40.0, 6.0, 0.5) var tick_volume_db: float = -8.0

@export_group("Run")
## P-01: losing a stage costs one life; the run ends at zero lives.
@export_range(1, 10) var run_max_lives: int = 3
## P-01: share of the ink left at defeat that carries into the next stage.
@export_range(0.0, 1.0, 0.05) var defeat_ink_ratio: float = 0.5
