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
	var pulse := 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.001 * pulse_speed)
	for m: Dictionary in _markers:
		var pos: Vector2 = m.get("pos", Vector2.ZERO)
		var inward: Vector2 = m.get("dir", Vector2.LEFT).normalized()
		var perp := Vector2(-inward.y, inward.x)
		var is_gold: bool = bool(m.get("gold", false))
		var col: Color = gold_marker_color if is_gold else marker_color
		col.a *= pulse

		var tip := pos + inward * 12.0
		var left := pos - inward * 6.0 + perp * 9.0
		var right := pos - inward * 6.0 - perp * 9.0
		draw_colored_polygon(PackedVector2Array([tip, left, right]), col)
