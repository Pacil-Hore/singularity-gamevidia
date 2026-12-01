extends Node
## Persistent run state across waves and stages (D-06, N-02).
## Stores saved army blueprints keyed by army_id so shapes persist across stages.

## army_id (StringName) -> { "role_id": StringName, "local_cells": Array[Vector2i], "deployed": bool }
var saved_armies: Dictionary = {}
var current_stage_index: int = 1
var run_ink: int = -1


## Saves an army's shape blueprint for persistence across stages.
func save_army_blueprint(army_id: StringName, role_id: StringName, local_cells: Array[Vector2i], deployed: bool = true) -> void:
	saved_armies[army_id] = {
		"role_id": role_id,
		"local_cells": local_cells.duplicate(),
		"deployed": deployed,
	}


func get_army_blueprint(army_id: StringName) -> Dictionary:
	return saved_armies.get(army_id, {})


func remove_army_blueprint(army_id: StringName) -> void:
	saved_armies.erase(army_id)


func reset_run() -> void:
	saved_armies.clear()
	current_stage_index = 1
	run_ink = -1
