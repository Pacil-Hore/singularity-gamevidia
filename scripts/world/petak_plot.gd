@tool
class_name PetakPlot
extends Node2D
## Scene-baked drawing plot (petak) on the grid (D-01, C-04).
## Pure spatial/drawing plot: tracks allowed, protected, and drawn cells and emits signals only.

signal cells_changed(petak_id: StringName, local_cells: Array[Vector2i])
signal active_state_changed(petak_id: StringName, is_active: bool)

@export var petak_id: StringName = &"army_1":
	set(value):
		petak_id = value
		_refresh_visuals()

@export var display_label: String = "":
	set(value):
		display_label = value
		_refresh_visuals()

## Optional RoleDef used only for footprint size/label convenience in editor & runtime.
@export var role_def: RoleDef:
	set(value):
		role_def = value
		_apply_role_footprint()
		_refresh_visuals()

@export var use_role_footprint: bool = true:
	set(value):
		use_role_footprint = value
		_apply_role_footprint()
		_refresh_visuals()

@export var grid_size: Vector2i = Vector2i(4, 4):
	set(value):
		grid_size = Vector2i(maxi(1, value.x), maxi(1, value.y))
		_rebuild_allowed_local()
		_refresh_visuals()

## Optional custom cell mask relative to petak origin (0, 0) for L-shaped/hollow petaks (L-04).
@export var custom_local_cells: Array[Vector2i] = []:
	set(value):
		custom_local_cells = value
		_rebuild_allowed_local()
		_refresh_visuals()

## Locked cells relative to petak origin (0, 0) that cannot be drawn on or erased (C-04).
@export var protected_local_cells: Array[Vector2i] = []:
	set(value):
		protected_local_cells = value
		_rebuild_protected_local()
		_refresh_visuals()

@export_group("Visuals")
@export var tile_size: int = 32:
	set(value):
		tile_size = maxi(4, value)
		_refresh_visuals()
@export var border_width: float = 2.0
@export var idle_border_color: Color = Color(0.25, 0.25, 0.28, 0.65)
@export var active_border_color: Color = Color(0.05, 0.05, 0.06, 1.0)
@export var idle_fill_color: Color = Color(0.0, 0.0, 0.0, 0.03)
@export var active_fill_color: Color = Color(0.0, 0.0, 0.0, 0.08)
@export var protected_fill_color: Color = Color(0.55, 0.15, 0.15, 0.22)

@onready var title_label: Label = get_node_or_null("TitleLabel") as Label

var origin_cell: Vector2i = Vector2i.ZERO
var is_active: bool = false
var is_jammed: bool = false
var purge_progress: float = 0.0

var _allowed_local: Array[Vector2i] = []
var _allowed_local_set: Dictionary = {}
var _protected_local_set: Dictionary = {}
var _drawn_local_set: Dictionary = {}
var _recalled_local_set: Dictionary = {}
var _scar_local_set: Dictionary = {}
var recalled_current_hp: float = -1.0
var recalled_pixel_count: int = 0
var _reference_layer: TileMapLayer
var _world3_dark_mode: bool = false


func set_jammed(jammed: bool) -> void:
	if is_jammed == jammed:
		return
	is_jammed = jammed
	if not is_jammed:
		purge_progress = 0.0
	_refresh_visuals()


func set_purge_progress(ratio: float) -> void:
	var clamped: float = clampf(ratio, 0.0, 1.0)
	if is_equal_approx(purge_progress, clamped):
		return
	purge_progress = clamped
	queue_redraw()


func set_world3_dark_mode(enabled: bool) -> void:
	_world3_dark_mode = enabled
	if _world3_dark_mode:
		idle_border_color = Color(0.96, 0.95, 0.92, 0.72)
		active_border_color = Color("#FFFFFF")
		idle_fill_color = Color(0.96, 0.95, 0.92, 0.05)
		active_fill_color = Color(0.96, 0.95, 0.92, 0.14)
		protected_fill_color = Color(1.0, 0.30, 0.42, 0.32)
	_refresh_visuals()


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("petak_plots")
	_apply_role_footprint()
	_rebuild_allowed_local()
	_rebuild_protected_local()
	_refresh_visuals()


## Aligns this petak to the nearest grid cell on reference_layer and caches world cell mappings.
func sync_to_grid(reference_layer: TileMapLayer) -> void:
	_reference_layer = reference_layer
	if _reference_layer == null:
		return

	var ts := float(tile_size)
	var local_in_ref := _reference_layer.to_local(global_position)
	# Petak origin sits at the top-left corner of origin_cell; map center sits at +ts*0.5.
	origin_cell = _reference_layer.local_to_map(local_in_ref + Vector2(ts * 0.5, ts * 0.5))
	var aligned_tl := _reference_layer.map_to_local(origin_cell) - Vector2(ts * 0.5, ts * 0.5)
	global_position = _reference_layer.to_global(aligned_tl)
	_refresh_visuals()


## Configures this petak from a StageDef's PetakPlacement entry.
func configure_from_placement(placement: PetakPlacement, resolved_role: RoleDef, reference_layer: TileMapLayer) -> void:
	petak_id = placement.petak_id
	role_def = resolved_role
	use_role_footprint = placement.override_cells.is_empty()
	if not placement.override_cells.is_empty():
		custom_local_cells = placement.override_cells.duplicate()
	protected_local_cells = placement.protected_cells.duplicate()

	if reference_layer != null:
		var ts := float(tile_size)
		var aligned_tl := reference_layer.map_to_local(placement.grid_origin) - Vector2(ts * 0.5, ts * 0.5)
		global_position = reference_layer.to_global(aligned_tl)
	sync_to_grid(reference_layer)


func contains_world_cell(world_cell: Vector2i) -> bool:
	return _allowed_local_set.has(world_cell - origin_cell)


func is_protected_world_cell(world_cell: Vector2i) -> bool:
	return _protected_local_set.has(world_cell - origin_cell)


func has_drawn_world_cell(world_cell: Vector2i) -> bool:
	return _drawn_local_set.has(world_cell - origin_cell)


func can_draw_world_cell(world_cell: Vector2i) -> bool:
	if is_jammed:
		return false
	var local: Vector2i = world_cell - origin_cell
	return _allowed_local_set.has(local) and not _protected_local_set.has(local) and not _drawn_local_set.has(local)


func can_erase_world_cell(world_cell: Vector2i) -> bool:
	if is_jammed:
		return false
	var local: Vector2i = world_cell - origin_cell
	return _allowed_local_set.has(local) and not _protected_local_set.has(local) and _drawn_local_set.has(local)


func is_recalled_world_cell(world_cell: Vector2i) -> bool:
	return _recalled_local_set.has(world_cell - origin_cell)


func has_recalled_cells() -> bool:
	return not _recalled_local_set.is_empty()


## Updates a cell's drawn state inside this petak and emits pure spatial signals.
func set_world_cell_drawn(world_cell: Vector2i, drawn: bool) -> bool:
	var local := world_cell - origin_cell
	if not _allowed_local_set.has(local) or _protected_local_set.has(local):
		return false

	if drawn:
		if _drawn_local_set.has(local):
			return false
		_drawn_local_set[local] = true
		if _scar_local_set.erase(local):
			queue_redraw()
	else:
		if not _drawn_local_set.has(local):
			return false
		_drawn_local_set.erase(local)
		_recalled_local_set.erase(local)
		if _drawn_local_set.is_empty():
			recalled_current_hp = -1.0
			recalled_pixel_count = 0

	_emit_cells_changed()
	return true


## Loads saved cells, HP snapshot, and eroded scar tiles from a recalled army.
func load_recalled_local_cells(
	local_cells: Array[Vector2i],
	p_current_hp: float = -1.0,
	p_scar_cells: Array[Vector2i] = []
) -> void:
	_drawn_local_set.clear()
	_recalled_local_set.clear()
	_scar_local_set.clear()
	for local: Vector2i in local_cells:
		if _allowed_local_set.has(local) and not _protected_local_set.has(local):
			_drawn_local_set[local] = true
			_recalled_local_set[local] = true
	for sc: Vector2i in p_scar_cells:
		if _allowed_local_set.has(sc) and not _protected_local_set.has(sc) and not _drawn_local_set.has(sc):
			_scar_local_set[sc] = true
	recalled_current_hp = p_current_hp
	recalled_pixel_count = _drawn_local_set.size()
	queue_redraw()
	_emit_cells_changed()


func has_scar_cells() -> bool:
	return not _scar_local_set.is_empty()


func get_scar_local_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for sc: Vector2i in _scar_local_set.keys():
		out.append(sc)
	return out


func get_mirror_world_cell(world_cell: Vector2i) -> Vector2i:
	var bounds := ShapeUtils.get_bounds(_allowed_local)
	if bounds.size == Vector2i.ZERO:
		return world_cell
	var local := world_cell - origin_cell
	var mirrored_x := bounds.position.x + bounds.end.x - 1 - local.x
	return origin_cell + Vector2i(mirrored_x, local.y)


func compute_redeploy_hp(new_pixel_count: int, new_max_hp: float, effective_hp_per_px: float) -> float:
	if recalled_current_hp < 0.0 or recalled_pixel_count <= 0:
		return new_max_hp
	if new_pixel_count <= recalled_pixel_count:
		var ratio := float(new_pixel_count) / float(recalled_pixel_count)
		return clampf(recalled_current_hp * ratio, 1.0, new_max_hp)
	var added_pixels := new_pixel_count - recalled_pixel_count
	return clampf(recalled_current_hp + float(added_pixels) * effective_hp_per_px, 1.0, new_max_hp)


func clear_drawn_cells() -> void:
	if _drawn_local_set.is_empty() and _recalled_local_set.is_empty() and _scar_local_set.is_empty() and recalled_current_hp < 0.0:
		return
	_drawn_local_set.clear()
	_recalled_local_set.clear()
	_scar_local_set.clear()
	recalled_current_hp = -1.0
	recalled_pixel_count = 0
	queue_redraw()
	_emit_cells_changed()


func get_drawn_local_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for local: Vector2i in _drawn_local_set.keys():
		out.append(local)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x)
	)
	return out


func get_drawn_world_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for local: Vector2i in get_drawn_local_cells():
		out.append(origin_cell + local)
	return out


func get_allowed_local_cells() -> Array[Vector2i]:
	return _allowed_local.duplicate()


func get_world_center() -> Vector2:
	var bounds := ShapeUtils.get_bounds(_allowed_local)
	if bounds.size == Vector2i.ZERO:
		return global_position
	var ts := float(tile_size)
	return global_position + (Vector2(bounds.position) + Vector2(bounds.size) * 0.5) * ts


func set_active(active: bool) -> void:
	if is_active == active:
		return
	is_active = active
	_refresh_visuals()
	active_state_changed.emit(petak_id, is_active)


## Expands petak capacity by +cols / +rows (E-08), preserving asymmetric custom shapes.
func expand_grid(add_cols: int, add_rows: int) -> void:
	use_role_footprint = false
	if not custom_local_cells.is_empty():
		var next_cells: Array[Vector2i] = custom_local_cells.duplicate()
		var seen: Dictionary = {}
		for c: Vector2i in next_cells:
			seen[c] = true
		var bounds := ShapeUtils.get_bounds(next_cells)
		for i in range(maxi(0, add_cols)):
			var col_x := bounds.end.x + i
			for y in range(bounds.position.y, bounds.end.y):
				var nc := Vector2i(col_x, y)
				if not seen.has(nc):
					seen[nc] = true
					next_cells.append(nc)
		bounds = ShapeUtils.get_bounds(next_cells)
		for j in range(maxi(0, add_rows)):
			var row_y := bounds.end.y + j
			for x in range(bounds.position.x, bounds.end.x):
				var nc := Vector2i(x, row_y)
				if not seen.has(nc):
					seen[nc] = true
					next_cells.append(nc)
		custom_local_cells = next_cells
		return
	grid_size = Vector2i(maxi(1, grid_size.x + add_cols), maxi(1, grid_size.y + add_rows))


func _emit_cells_changed() -> void:
	var snapshot := get_drawn_local_cells()
	cells_changed.emit(petak_id, snapshot)
	if not Engine.is_editor_hint() and EventBus != null:
		EventBus.petak_cells_changed.emit(petak_id, snapshot)


func _apply_role_footprint() -> void:
	if not use_role_footprint or role_def == null:
		return
	if not role_def.custom_petak_cells.is_empty():
		custom_local_cells = role_def.custom_petak_cells.duplicate()
	else:
		custom_local_cells = []
		grid_size = role_def.default_petak_size


func _rebuild_allowed_local() -> void:
	_allowed_local.clear()
	_allowed_local_set.clear()

	if not custom_local_cells.is_empty():
		for c: Vector2i in custom_local_cells:
			if not _allowed_local_set.has(c):
				_allowed_local_set[c] = true
				_allowed_local.append(c)
	else:
		for x in range(grid_size.x):
			for y in range(grid_size.y):
				var c := Vector2i(x, y)
				_allowed_local_set[c] = true
				_allowed_local.append(c)


func _rebuild_protected_local() -> void:
	_protected_local_set.clear()
	for c: Vector2i in protected_local_cells:
		_protected_local_set[c] = true


func _refresh_visuals() -> void:
	if title_label != null:
		var title_text := display_label
		if title_text.is_empty():
			if role_def != null and not role_def.display_name.is_empty():
				if not custom_local_cells.is_empty():
					title_text = "%s (%d slots)" % [role_def.display_name, _allowed_local.size()]
				else:
					title_text = "%s (%dx%d)" % [role_def.display_name, grid_size.x, grid_size.y]
			else:
				title_text = String(petak_id)
		title_label.text = title_text
		if _world3_dark_mode:
			title_label.add_theme_color_override("font_color", Color("#9D4EDD") if is_jammed else Color("#F4F1EA"))
			title_label.modulate = Color("#FFFFFF") if is_active else Color(0.96, 0.95, 0.92, 0.82)
			if is_jammed:
				title_label.text = title_text + " [JAMMED]"
		else:
			title_label.modulate = active_border_color if is_active else idle_border_color
	queue_redraw()


func _draw() -> void:
	if _allowed_local.is_empty():
		return

	var ts := float(tile_size)
	var fill_col := active_fill_color if is_active else idle_fill_color
	var border_col := active_border_color if is_active else idle_border_color
	var pad := border_width * 0.5

	for c: Vector2i in _allowed_local:
		var rect := Rect2(Vector2(c) * ts, Vector2(ts, ts))
		if _protected_local_set.has(c):
			draw_rect(rect, protected_fill_color, true)
			draw_line(rect.position + Vector2(4, 4), rect.end - Vector2(4, 4), protected_fill_color * 1.4, 1.5)
			draw_line(rect.position + Vector2(ts - 4, 4), rect.position + Vector2(4, ts - 4), protected_fill_color * 1.4, 1.5)
		else:
			draw_rect(rect, fill_col, true)
			var cell_grid_col: Color = Color(0.96, 0.95, 0.92, 0.32) if _world3_dark_mode else Color(0.12, 0.12, 0.15, 0.11)
			draw_rect(rect, cell_grid_col, false, 1.0)
			if is_jammed:
				draw_rect(rect, Color(0.03, 0.02, 0.05, 0.78), true)
				var sub: float = ts * 0.5
				var parity: int = (c.x + c.y) % 2
				var jam_col: Color = Color(0.62, 0.31, 0.87, 0.55) if parity == 0 else Color(0.08, 0.06, 0.12, 0.88)
				draw_rect(Rect2(rect.position, Vector2(sub, sub)), jam_col, true)
				draw_rect(Rect2(rect.position + Vector2(sub, sub), Vector2(sub, sub)), jam_col, true)
				draw_line(rect.position + Vector2(3.0, 3.0), rect.end - Vector2(3.0, 3.0), Color("#9D4EDD"), 1.2)
				draw_line(rect.position + Vector2(ts - 3.0, 3.0), rect.position + Vector2(3.0, ts - 3.0), Color("#9D4EDD"), 1.2)
			if _scar_local_set.has(c):
				var scar_col := Color(0.82, 0.14, 0.14, 0.85)
				draw_rect(rect.grow(-3.0), Color(0.82, 0.14, 0.14, 0.18), true)
				draw_rect(rect.grow(-3.0), scar_col, false, 1.5)
				draw_line(rect.position + Vector2(6, 6), rect.end - Vector2(6, 6), scar_col, 1.2)
				draw_line(rect.position + Vector2(ts - 6, 6), rect.position + Vector2(6, ts - 6), scar_col, 1.2)

	# Draw merged outer border along exposed cell edges (supports arbitrary/asymmetric shapes).
	for c: Vector2i in _allowed_local:
		var top_left := Vector2(c) * ts
		var top_right := top_left + Vector2(ts, 0.0)
		var bottom_left := top_left + Vector2(0.0, ts)
		var bottom_right := top_left + Vector2(ts, ts)

		if not _allowed_local_set.has(c + Vector2i.UP):
			draw_line(top_left + Vector2(-pad, 0.0), top_right + Vector2(pad, 0.0), border_col, border_width)
		if not _allowed_local_set.has(c + Vector2i.DOWN):
			draw_line(bottom_left + Vector2(-pad, 0.0), bottom_right + Vector2(pad, 0.0), border_col, border_width)
		if not _allowed_local_set.has(c + Vector2i.LEFT):
			draw_line(top_left + Vector2(0.0, -pad), bottom_left + Vector2(0.0, pad), border_col, border_width)
		if not _allowed_local_set.has(c + Vector2i.RIGHT):
			draw_line(top_right + Vector2(0.0, -pad), bottom_right + Vector2(0.0, pad), border_col, border_width)

	# Draw architectural corner L-brackets around bounding area when player stands inside this plot.
	if is_jammed:
		var jam_bounds: Rect2i = ShapeUtils.get_bounds(_allowed_local)
		if jam_bounds.size != Vector2i.ZERO:
			var center_px: Vector2 = (Vector2(jam_bounds.position) + Vector2(jam_bounds.size) * 0.5) * ts
			var bar_w: float = clampf(float(jam_bounds.size.x) * ts - 16.0, 56.0, 112.0)
			var bar_h: float = 8.0
			var bar_rect: Rect2 = Rect2(center_px - Vector2(bar_w * 0.5, bar_h * 0.5), Vector2(bar_w, bar_h))
			draw_rect(bar_rect, Color("#050508"), true)
			if purge_progress > 0.0:
				var fill_w: float = maxf(0.0, (bar_w - 4.0) * purge_progress)
				draw_rect(Rect2(bar_rect.position + Vector2(2.0, 2.0), Vector2(fill_w, bar_h - 4.0)), Color("#F4F1EA"), true)
			draw_rect(bar_rect, Color("#FFD166"), false, 1.5)

			var prompt_font: Font = ThemeDB.fallback_font
			if prompt_font != null:
				var prompt_text: String = "STAND INSIDE + HOLD [SHIFT] TO PURGE"
				var font_sz: int = 9
				var text_sz: Vector2 = prompt_font.get_string_size(prompt_text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, font_sz)
				var pill_rect: Rect2 = Rect2(
					Vector2(center_px.x - text_sz.x * 0.5 - 4.0, bar_rect.position.y - text_sz.y - 6.0),
					Vector2(text_sz.x + 8.0, text_sz.y + 4.0)
				)
				draw_rect(pill_rect, Color(0.02, 0.02, 0.03, 0.90), true)
				draw_rect(pill_rect, Color("#FFD166"), false, 1.0)
				draw_string(
					prompt_font,
					Vector2(center_px.x - text_sz.x * 0.5, pill_rect.end.y - 3.0),
					prompt_text,
					HORIZONTAL_ALIGNMENT_LEFT,
					-1.0,
					font_sz,
					Color("#FFD166")
				)

	if is_active:
		var bounds := ShapeUtils.get_bounds(_allowed_local)
		if bounds.size != Vector2i.ZERO:
			var b_rect := Rect2(Vector2(bounds.position) * ts, Vector2(bounds.size) * ts).grow(5.0)
			var arm := 7.0
			var bracket_col := active_border_color
			draw_line(b_rect.position, b_rect.position + Vector2(arm, 0.0), bracket_col, 2.0)
			draw_line(b_rect.position, b_rect.position + Vector2(0.0, arm), bracket_col, 2.0)
			var tr_p := Vector2(b_rect.end.x, b_rect.position.y)
			draw_line(tr_p, tr_p + Vector2(-arm, 0.0), bracket_col, 2.0)
			draw_line(tr_p, tr_p + Vector2(0.0, arm), bracket_col, 2.0)
			var bl_p := Vector2(b_rect.position.x, b_rect.end.y)
			draw_line(bl_p, bl_p + Vector2(arm, 0.0), bracket_col, 2.0)
			draw_line(bl_p, bl_p + Vector2(0.0, -arm), bracket_col, 2.0)
			draw_line(b_rect.end, b_rect.end + Vector2(-arm, 0.0), bracket_col, 2.0)
			draw_line(b_rect.end, b_rect.end + Vector2(0.0, -arm), bracket_col, 2.0)
