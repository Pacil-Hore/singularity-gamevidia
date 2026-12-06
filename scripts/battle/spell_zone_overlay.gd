class_name SpellZoneOverlay
extends Node2D
## Renders the player-activated 5x5 Spell Zone grid, pulsating green/red spell
## outlines, and recognized spell / overlap status text.

enum ZoneState { INACTIVE, DRAWING, VALID, OVERLAP }

const ZONE_SIZE := 5

@export_range(1.0, 20.0, 0.5) var pulse_speed: float = 8.0
@export_range(1.0, 6.0, 0.5) var outline_width: float = 2.5

var is_active: bool = false
var center_cell: Vector2i = Vector2i.ZERO
var origin_cell: Vector2i = Vector2i.ZERO
var state: ZoneState = ZoneState.INACTIVE
var recognized_spell: SpellDef = null
var matched_world_cells: Array[Vector2i] = []

var _reference_layer: TileMapLayer = null
var _outline_set: Dictionary = {}
var _status_label: Label


func _ready() -> void:
	z_index = 22
	visible = false
	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0, 0.95))
	_status_label.add_theme_constant_override("outline_size", 3)
	_status_label.visible = false
	add_child(_status_label)


func _process(_delta: float) -> void:
	if is_active:
		queue_redraw()


func activate(p_center_cell: Vector2i, p_reference_layer: TileMapLayer) -> void:
	_reference_layer = p_reference_layer
	center_cell = p_center_cell
	origin_cell = p_center_cell - Vector2i(2, 2)
	is_active = true
	visible = true
	set_feedback(ZoneState.DRAWING, null, ([] as Array[Vector2i]))


func deactivate() -> void:
	is_active = false
	state = ZoneState.INACTIVE
	recognized_spell = null
	matched_world_cells.clear()
	_outline_set.clear()
	visible = false
	if _status_label != null:
		_status_label.visible = false


func contains_cell(cell: Vector2i) -> bool:
	if not is_active:
		return false
	return (
		cell.x >= origin_cell.x and cell.x < origin_cell.x + ZONE_SIZE
		and cell.y >= origin_cell.y and cell.y < origin_cell.y + ZONE_SIZE
	)


func get_all_world_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if not is_active:
		return cells
	for dy in range(ZONE_SIZE):
		for dx in range(ZONE_SIZE):
			cells.append(origin_cell + Vector2i(dx, dy))
	return cells


func set_feedback(
	p_state: ZoneState,
	p_spell: SpellDef = null,
	p_outline_world_cells: Array[Vector2i] = []
) -> void:
	state = p_state
	recognized_spell = p_spell
	matched_world_cells.clear()
	_outline_set.clear()
	for c: Vector2i in p_outline_world_cells:
		if not _outline_set.has(c):
			_outline_set[c] = true
			matched_world_cells.append(c)

	_update_status_label()
	queue_redraw()


func _update_status_label() -> void:
	if _status_label == null or not is_active or _reference_layer == null:
		return
	var is_dark_world: bool = RunState != null and RunState.current_world_index >= 2
	var outline_col := Color(0.03, 0.03, 0.05, 0.95) if is_dark_world else Color(1.0, 1.0, 1.0, 0.95)
	_status_label.add_theme_color_override("font_outline_color", outline_col)
	match state:
		ZoneState.VALID:
			var sname := recognized_spell.display_name if recognized_spell != null else "Rune"
			_status_label.text = "READY: %s [Enter] to Cast!" % sname
			_status_label.add_theme_color_override("font_color", Color("#7AE582") if is_dark_world else Color(0.08, 0.5, 0.18, 1.0))
		ZoneState.OVERLAP:
			_status_label.text = "Pattern Overlap"
			_status_label.add_theme_color_override("font_color", Color("#FF4D6D") if is_dark_world else Color(0.85, 0.14, 0.14, 1.0))
		_:
			_status_label.text = "Hold Space + WASD or Click to Draw  |  [Enter] Cast  |  [P / RMB] Close"
			_status_label.add_theme_color_override("font_color", Color("#F4F1EA") if is_dark_world else Color(0.16, 0.3, 0.65, 1.0))

	_status_label.visible = true
	_status_label.reset_size()
	var rect := _get_zone_local_rect()
	_status_label.position = Vector2(
		rect.position.x + (rect.size.x - _status_label.size.x) * 0.5,
		rect.position.y - _status_label.size.y - 4.0
	)


func _get_zone_local_rect() -> Rect2:
	if _reference_layer == null:
		return Rect2()
	var ts := float(GameConfig.TILE_SIZE)
	var half := Vector2(ts * 0.5, ts * 0.5)
	var tl_cell := to_local(_reference_layer.to_global(_reference_layer.map_to_local(origin_cell))) - half
	return Rect2(tl_cell, Vector2(ts * ZONE_SIZE, ts * ZONE_SIZE))


func _draw() -> void:
	if not is_active or _reference_layer == null:
		return

	var rect := _get_zone_local_rect()
	var ts := float(GameConfig.TILE_SIZE)
	var half := Vector2(ts * 0.5, ts * 0.5)

	var bg_col := Color(0.2, 0.36, 0.72, 0.08)
	var border_col := Color(0.18, 0.32, 0.7, 0.85)
	var grid_col := Color(0.2, 0.36, 0.72, 0.28)
	if state == ZoneState.VALID:
		bg_col = Color(0.12, 0.65, 0.25, 0.09)
		border_col = Color(0.12, 0.58, 0.22, 0.85)
	elif state == ZoneState.OVERLAP:
		bg_col = Color(0.85, 0.15, 0.15, 0.1)
		border_col = Color(0.85, 0.15, 0.15, 0.85)

	draw_rect(rect, bg_col, true)
	for i in range(1, ZONE_SIZE):
		var x := rect.position.x + float(i) * ts
		draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), grid_col, 1.0)
		var y := rect.position.y + float(i) * ts
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), grid_col, 1.0)
	draw_rect(rect, border_col, false, 1.5)

	# Subtle marker on center cell
	var center_local := to_local(_reference_layer.to_global(_reference_layer.map_to_local(center_cell)))
	draw_circle(center_local, 2.5, Color(border_col.r, border_col.g, border_col.b, 0.45))

	if (state == ZoneState.VALID or state == ZoneState.OVERLAP) and not matched_world_cells.is_empty():
		var pulse := (sin(float(Time.get_ticks_msec()) * 0.001 * pulse_speed) + 1.0) * 0.5
		var c1 := Color(0.12, 0.7, 0.28, 1.0) if state == ZoneState.VALID else Color(0.9, 0.16, 0.16, 1.0)
		var c2 := Color(0.65, 1.0, 0.72, 1.0) if state == ZoneState.VALID else Color(1.0, 0.62, 0.62, 1.0)
		var outline_col := c1.lerp(c2, pulse)
		var pad := outline_width * 0.5
		for cell: Vector2i in matched_world_cells:
			var cc := to_local(_reference_layer.to_global(_reference_layer.map_to_local(cell)))
			var tl := cc - half
			var tr := tl + Vector2(ts, 0.0)
			var bl := tl + Vector2(0.0, ts)
			var br := tl + Vector2(ts, ts)
			if not _outline_set.has(cell + Vector2i.UP):
				draw_line(tl + Vector2(-pad, -pad), tr + Vector2(pad, -pad), outline_col, outline_width)
			if not _outline_set.has(cell + Vector2i.DOWN):
				draw_line(bl + Vector2(-pad, pad), br + Vector2(pad, pad), outline_col, outline_width)
			if not _outline_set.has(cell + Vector2i.LEFT):
				draw_line(tl + Vector2(-pad, -pad), bl + Vector2(-pad, pad), outline_col, outline_width)
			if not _outline_set.has(cell + Vector2i.RIGHT):
				draw_line(tr + Vector2(pad, -pad), br + Vector2(pad, pad), outline_col, outline_width)
