extends Node2D
## Draws pulsing red/white merged outer outlines over incorrectly
## drawn cells around active dormant stencils while leaving the tile fill black.

@export var red_color: Color = Color(1.0, 0.2, 0.2, 1.0)
@export var white_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export_range(1.0, 6.0, 0.5) var outline_width: float = 2.5
@export_range(1.0, 20.0, 0.5) var pulse_speed: float = 8.0

var _wrong_cell_set: Dictionary = {}
var _wrong_cells: Array[Vector2i] = []
var _reference_layer: TileMapLayer


func _ready() -> void:
	visible = false


func _process(_delta: float) -> void:
	if not _wrong_cells.is_empty():
		queue_redraw()


## Replaces the highlighted wrong cells and updates visibility.
func set_wrong_cells(cells: Array[Vector2i], reference_layer: TileMapLayer) -> void:
	_reference_layer = reference_layer
	_wrong_cells.clear()
	_wrong_cell_set.clear()

	for cell: Vector2i in cells:
		if not _wrong_cell_set.has(cell):
			_wrong_cell_set[cell] = true
			_wrong_cells.append(cell)

	visible = not _wrong_cells.is_empty()
	queue_redraw()


func _draw() -> void:
	if _wrong_cells.is_empty() or _reference_layer == null:
		return

	var ts := float(GameConfig.TILE_SIZE)
	var half := Vector2(ts * 0.5, ts * 0.5)
	var pulse := (sin(float(Time.get_ticks_msec()) * 0.001 * pulse_speed) + 1.0) * 0.5
	var outline_col := red_color.lerp(white_color, pulse)
	outline_col.a = 1.0

	# Draw outer outlines only along exposed edges so adjacent wrong cells merge cleanly.
	var pad := outline_width * 0.5
	for cell: Vector2i in _wrong_cells:
		var center := to_local(_reference_layer.to_global(_reference_layer.map_to_local(cell)))
		var tl := center - half
		var tr := tl + Vector2(ts, 0.0)
		var bl := tl + Vector2(0.0, ts)
		var br := tl + Vector2(ts, ts)

		if not _wrong_cell_set.has(cell + Vector2i.UP):
			draw_line(tl + Vector2(-pad, -pad), tr + Vector2(pad, -pad), outline_col, outline_width)
		if not _wrong_cell_set.has(cell + Vector2i.DOWN):
			draw_line(bl + Vector2(-pad, pad), br + Vector2(pad, pad), outline_col, outline_width)
		if not _wrong_cell_set.has(cell + Vector2i.LEFT):
			draw_line(tl + Vector2(-pad, -pad), bl + Vector2(-pad, pad), outline_col, outline_width)
		if not _wrong_cell_set.has(cell + Vector2i.RIGHT):
			draw_line(tr + Vector2(pad, -pad), br + Vector2(pad, pad), outline_col, outline_width)
