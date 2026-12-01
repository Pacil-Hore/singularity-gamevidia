class_name PatternSpriteSlot
extends Control
## Lightweight Control wrapper that hosts an editable Pattern Sprite2D scene inside
## HUD containers or FloatingText callouts while preserving exact Sprite2D layout.

var _sprite: Sprite2D = null
var _target_height: float = 16.0
var _base_sprite_scale: Vector2 = Vector2.ONE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _sprite != null:
		_sprite.position = size * 0.5


func setup(pattern_def: PatternDef, target_height: float = 16.0) -> void:
	_target_height = target_height
	clear()
	if pattern_def == null:
		visible = false
		return

	_sprite = pattern_def.instantiate_sprite()
	if _sprite == null:
		visible = false
		return

	_base_sprite_scale = _sprite.scale
	var rect_size := _sprite.get_rect().size * _base_sprite_scale
	if rect_size.x <= 0.0 or rect_size.y <= 0.0:
		rect_size = Vector2(12.0, 12.0)

	var fit_scale := 1.0
	if target_height > 0.0 and rect_size.y > 0.0:
		fit_scale = target_height / rect_size.y
	_sprite.scale = _base_sprite_scale * fit_scale

	var final_size := rect_size * fit_scale
	custom_minimum_size = Vector2(ceilf(final_size.x), ceilf(final_size.y))
	add_child(_sprite)
	_sprite.position = size * 0.5 if size.x > 0.0 and size.y > 0.0 else custom_minimum_size * 0.5
	visible = true


func clear() -> void:
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.queue_free()
	_sprite = null
	custom_minimum_size = Vector2.ZERO
