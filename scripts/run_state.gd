extends Node
## Persistent run state across stages (N-02): tracks current stage index, carried run ink,
## intro completion, and per-run narrative advisor hints.

var current_stage_index: int = 1
var run_ink: int = -1
## P-01: lives left this run; -1 until the first stage sets it from GameBalance.
var run_lives: int = -1
var open_tutorial_list_on_title: bool = false
var intro_seen: bool = false
## L-09: the Buff Shop explains itself once per run.
var buff_shop_intro_seen: bool = false
var pending_big_bang_inversion: bool = false
var seen_advisors: Dictionary = {}
## B-20: rune spells bought in the Buff Shop this run.
var unlocked_runes: Array[StringName] = []


func reset_run() -> void:
	current_stage_index = 1
	run_ink = -1
	run_lives = -1
	open_tutorial_list_on_title = false
	buff_shop_intro_seen = false
	seen_advisors.clear()
	unlocked_runes.clear()
