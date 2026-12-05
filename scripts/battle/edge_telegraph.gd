class_name EdgeTelegraph
extends Node2D
## Draws pulsing spawn-edge warning markers during Prep / Inter-wave (B-02).

@export var marker_color: Color = Color(0.82, 0.16, 0.16, 0.9)
@export var gold_marker_color: Color = Color(0.88, 0.68, 0.1, 0.95)
@export var pulse_speed: float = 4.5

var _markers: Array[Dictionary] = [] # { "pos": Vector2, "dir": Vector2, "gold": bool }


func set_telegraphs(markers: Array[Dictionary]) -> void:
	_markers = markers
	visible = not _markers.is_empty()
	queue_redraw()


func clear_telegraphs() -> void:
	_markers.clear()
	visible = false
	queue_redraw()


func _process(_delta: float) -> void:
	if visible and not _markers.is_empty():
		queue_redraw()


func _draw() -> void:
	if _markers.is_empty():
		return
	var t := float(Time.get_ticks_msec()) * 0.001
	var pulse := 0.55 + 0.45 * sin(t * pulse_speed)
	var drift := sin(t * pulse_speed) * 3.0
	for m: Dictionary in _markers:
		var pos: Vector2 = m.get("pos", Vector2.ZERO)
		var inward: Vector2 = m.get("dir", Vector2.LEFT).normalized()
		var perp := Vector2(-inward.y, inward.x)
		var is_gold: bool = bool(m.get("gold", false))
		var col: Color = gold_marker_color if is_gold else marker_color
		col.a *= pulse
		var outline_col := Color(0.06, 0.06, 0.08, col.a * 0.85)

		for idx in range(2):
			var c_pos := pos + inward * (drift + float(idx) * 9.0)
			var tip := c_pos + inward * 8.0
			var wing_a := c_pos - inward * 3.0 + perp * 8.0
			var wing_b := c_pos - inward * 3.0 - perp * 8.0
			draw_polyline(PackedVector2Array([wing_a, tip, wing_b]), outline_col, 4.0, true)
			draw_polyline(PackedVector2Array([wing_a, tip, wing_b]), col, 2.2, true)
