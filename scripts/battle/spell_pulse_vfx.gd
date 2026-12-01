class_name SpellPulseVFX
extends Node2D
## Expanding ring feedback spawned when a battle spell stencil casts.

var _radius: float = 128.0
var _color: Color = Color(0.1, 0.65, 0.25, 1.0)
var _progress: float = 0.0


static func spawn(parent: Node, world_pos: Vector2, radius: float, color: Color) -> void:
	if parent == null:
		return
	var vfx := SpellPulseVFX.new()
	vfx.global_position = world_pos
	vfx.z_index = 15
	vfx._radius = maxf(24.0, radius)
	vfx._color = color
	parent.add_child(vfx)


func _process(delta: float) -> void:
	_progress += delta * 2.4
	if _progress >= 1.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var r := lerpf(12.0, _radius, 1.0 - pow(1.0 - _progress, 2.0))
	var alpha := (1.0 - _progress) * 0.85
	var col := Color(_color.r, _color.g, _color.b, alpha)
	draw_circle(Vector2.ZERO, r, Color(col.r, col.g, col.b, alpha * 0.14))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, col, 2.5, true)
