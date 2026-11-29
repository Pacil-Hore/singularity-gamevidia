class_name TriangleCharacter
extends "res://scripts/stencil_entity.gd"
## Example scripted stencil character ("Triangle").
## Pops directly into WANDER and hovers while interacted with.


func _ready() -> void:
	if entity_id.is_empty():
		entity_id = "triangle"
	super._ready()


func _on_popped() -> void:
	# Place one-time Triangle wake-up effects or setup here.
	pass
