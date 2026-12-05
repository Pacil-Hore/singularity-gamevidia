class_name ArenaFrame
extends Node2D
## Draws a double-ruled architectural frame and corner registration crosshairs around the arena bounds.

var bounds: Rect2 = Rect2()


func setup(p_bounds: Rect2) -> void:
	bounds = p_bounds
	z_index = -5
	queue_redraw()


func _draw() -> void:
	if bounds.size.x <= 8.0 or bounds.size.y <= 8.0:
		return

	var outer := bounds.grow(-4.0)
	var inner := bounds.grow(-10.0)
	var outer_col := Color(0.12, 0.12, 0.14, 0.55)
	var inner_col := Color(0.12, 0.12, 0.14, 0.20)
	var tick_col := Color(0.10, 0.10, 0.12, 0.72)

	draw_rect(outer, outer_col, false, 2.0)
	draw_rect(inner, inner_col, false, 1.0)

	# Corner registration crosshairs
	var arm := 8.0
	var corners := [
		outer.position,
		Vector2(outer.end.x, outer.position.y),
		Vector2(outer.position.x, outer.end.y),
		outer.end,
	]
	for pt: Vector2 in corners:
		draw_line(pt + Vector2(-arm, 0.0), pt + Vector2(arm, 0.0), tick_col, 1.5)
		draw_line(pt + Vector2(0.0, -arm), pt + Vector2(0.0, arm), tick_col, 1.5)
