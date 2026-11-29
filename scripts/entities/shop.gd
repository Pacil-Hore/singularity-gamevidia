class_name ShopBuilding
extends "res://scripts/stencil_entity.gd"
## Stationary building stencil ("Shop").
## Pops out into SCRIPTED state with scripted_hover = false so it stays planted
## like a building (can still call start_float() or start_wander() later).


func _ready() -> void:
	if entity_id.is_empty():
		entity_id = "shop"
	super._ready()


func _on_popped() -> void:
	# Ready for shop setup or opening animation hooks later.
	pass
