extends Node
## Persistent run state across stages (N-02): tracks current stage index and carried run ink.
## Armies persist only across waves within a stage and reset between stages or on retry.

var current_stage_index: int = 1
var run_ink: int = -1


func reset_run() -> void:
	current_stage_index = 1
	run_ink = -1
