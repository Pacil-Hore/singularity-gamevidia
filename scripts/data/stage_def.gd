class_name StageDef
extends Resource
## External stage manifest defining petaks, waves, neutral zones, and starting ink (L-01).

@export var id: StringName = &""
@export var stage_index: int = 1
@export var display_name: String = ""
@export_file("*.tscn") var scene_path: String = ""
@export var starting_ink: int = 12
@export var player_spawn_cell: Vector2i = Vector2i.ZERO
@export var petaks: Array[PetakPlacement] = []
@export var waves: Array[WaveDef] = []
## World-space or tile-space neutral zones (interpreted in grid tile coordinates).
@export var neutral_zone_rects: Array[Rect2i] = []
@export var is_tutorial: bool = false
## P-02: enemies get tougher as the run goes on (1.0 = EnemyDef values).
@export_range(0.5, 5.0, 0.05) var enemy_hp_mult: float = 1.0
@export_range(0.5, 5.0, 0.05) var enemy_atk_mult: float = 1.0
## When true, every between-wave shop roll includes at least one compatible pattern buff
## (a buff with a pattern_id), e.g. for a tutorial lesson that asks the player to buy one.
@export var guarantee_pattern_buff_offer: bool = false
## B-20: runes usable in this stage without buying them (for tutorials).
@export var granted_runes: Array[StringName] = []
