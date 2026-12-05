class_name CombatSlashVFX
extends Node2D
## Crisp 1-bit ink slash arc + spark ticks spawned on melee strikes.

var _dir: Vector2 = Vector2.RIGHT
var _color: Color = Color(0.06, 0.06, 0.08, 0.95)
var _radius: float = 15.0
var _progress: float = 0.0
var _flip: float = 1.0


static func spawn(
	parent: Node,
	world_pos: Vector2,
	dir: Vector2,
	color: Color = Color(0.06, 0.06, 0.08, 0.95),
	radius: float = 15.0
) -> void:
	if parent == null:
		return
	var vfx := CombatSlashVFX.new()
	vfx.global_position = world_pos
	vfx.z_index = 18
	vfx._dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	vfx._color = color
	vfx._radius = radius
	vfx._flip = -1.0 if randf() < 0.5 else 1.0
	parent.add_child(vfx)


func _process(delta: float) -> void:
	_progress += delta * 6.5
	if _progress >= 1.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var base_angle := _dir.angle()
	var sweep := 1.85 * _flip
	var start_a := base_angle - sweep * 0.55
	var end_a := lerpf(start_a, base_angle + sweep * 0.55, minf(1.0, _progress * 1.4))
	var alpha := clampf((1.0 - _progress) * 1.25, 0.0, 1.0)
	var col := Color(_color.r, _color.g, _color.b, alpha)
	var width := lerpf(3.5, 0.8, _progress)
	var r := lerpf(_radius * 0.8, _radius * 1.15, _progress)

	draw_arc(Vector2.ZERO, r, minf(start_a, end_a), maxf(start_a, end_a), 12, col, width, true)

	# Crisp ink spark ticks flying off the slash tip.
	var tip_dir := Vector2.from_angle(end_a)
	var spark_dist := _radius * (0.9 + _progress * 0.65)
	draw_line(tip_dir * (spark_dist - 4.0), tip_dir * spark_dist, col, 1.5)
	var perp := Vector2(-tip_dir.y, tip_dir.x) * _flip
	draw_line(tip_dir * (spark_dist * 0.8) + perp * 2.0, tip_dir * (spark_dist * 0.95) + perp * 6.0, col, 1.2)
