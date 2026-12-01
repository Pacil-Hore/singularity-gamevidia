class_name WaveSpawnEntry
extends Resource
## Single enemy spawn group inside a wave (B-02, L-01).

enum Edge { LEFT, RIGHT, TOP, BOTTOM }

@export var enemy_id: StringName = &""
@export var count: int = 1
@export var spawn_edge: Edge = Edge.RIGHT
@export var delay_sec: float = 0.0
@export var interval_sec: float = 0.8
@export var force_gold: bool = false
