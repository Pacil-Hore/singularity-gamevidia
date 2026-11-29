class_name SquareCharacter
extends "res://scripts/stencil_entity.gd"
## Stencil character ("Square") that pops into FLOAT (hoverboard idle),
## shows its intro dialogue, and transitions to WANDER once dismissed.


func _ready() -> void:
	if entity_id.is_empty():
		entity_id = "square"
	super._ready()


func _on_popped() -> void:
	dialogue_requested.emit("Square", "test", func() -> void: start_wander())
