extends Node
## Persistent run state across stages (N-02): tracks current stage index, carried run ink,
## intro completion, and per-run narrative advisor hints.

var current_stage_index: int = 1
var current_world_index: int = 1
var win_count: int = 0
var run_ink: int = 0
var dev_starting_ink_override: int = 0
var stage_start_ink_snapshot: int = 0
var stage_start_win_count_snapshot: int = 0
var stage_start_world_index_snapshot: int = 1
var open_tutorial_list_on_title: bool = false
var intro_seen: bool = false
var pending_big_bang_inversion: bool = false
var seen_advisors: Dictionary = {}


func reset_run() -> void:
	current_stage_index = 1
	run_ink = 0
	dev_starting_ink_override = 0
	open_tutorial_list_on_title = false
	seen_advisors.clear()


func reset_full_cycle() -> void:
	reset_run()
	current_world_index = 1
	win_count = 0
	intro_seen = false
	dev_starting_ink_override = 0
