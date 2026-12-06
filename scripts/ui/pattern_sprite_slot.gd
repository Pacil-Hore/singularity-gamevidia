class_name PatternSpriteSlot
extends Control
## Lightweight Control wrapper that hosts an editable Pattern Sprite2D scene inside
## HUD containers or FloatingText callouts while preserving exact Sprite2D layout.

const PIXEL_TINT_SHADER := preload("res://shaders/pixel_tint.gdshader")

var _sprite: Sprite2D = null
var _target_height: float = 16.0
var _base_sprite_scale: Vector2 = Vector2.ONE
var _has_silhouette_color: bool = false
var _silhouette_color: Color = Color.WHITE


func set_silhouette_color(col: Color) -> void:
	_has_silhouette_color = true
	_silhouette_color = col
	_apply_silhouette_material()


func clear_silhouette_color() -> void:
	_has_silhouette_color = false
	_apply_silhouette_material()


func _apply_silhouette_material() -> void:
	if _sprite == null or not is_instance_valid(_sprite):
		return
	if _has_silhouette_color:
		var mat := ShaderMaterial.new()
		mat.shader = PIXEL_TINT_SHADER
		mat.set_shader_parameter("tint_color", _silhouette_color)
		_sprite.material = mat
	else:
		_sprite.material = null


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
	_apply_silhouette_material()
	visible = true


func clear() -> void:
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.queue_free()
	_sprite = null
	custom_minimum_size = Vector2.ZERO
