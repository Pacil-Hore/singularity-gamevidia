extends Node2D
## Main level controller managing tile rules, drawing/erasing, splotch particles,
## screen haze, ambient particles, grid dots toggle, mode switching, and smooth zoom.
##
## What to edit in the Inspector (TestLevel.tscn):
## - Drawing Rules group: starting_mode, draw_on_move, drawn_tiles_walkable, draw_source_id, draw_atlas_coords.
## - Grid group: show_grid_dots (also toggled in-game via the toggle_grid Input Map action, default G).
## - Zoom group: min_zoom, max_zoom, default_zoom, zoom_step, zoom_smooth_speed.
## - Background -> Color: Solid paper background color.
## - GridLayer/GridDots -> Material -> Shader Parameters: dot_color, dot_size, tile_size, background_color.
## - HazeLayer/HazeRect -> Material -> Shader Parameters: distortion, wave_scale, wave_speed, grain.
## - DrawLayer / SolidLayer / StencilLayer -> Modulate: Layer colors and stencil transparency.
## - SplotchParticles / AmbientParticles: Color, amount, lifetime, velocity, and scale curves.
## - SolidLayer / StencilLayer: Paint border, obstacles, and stencil shapes directly in the 2D TileMap editor.

enum Mode { WALK, DRAW, ERASE }

const StencilEntityScript := preload("res://scripts/stencil_entity.gd")
const InteractPromptScript := preload("res://scripts/interact_prompt.gd")

@export_group("Drawing Rules")
@export var starting_mode: Mode = Mode.WALK
@export var draw_on_move: bool = true
@export var drawn_tiles_walkable: bool = true
@export var draw_source_id: int = 0
@export var draw_atlas_coords: Vector2i = Vector2i.ZERO

@export_group("Grid")
@export var show_grid_dots: bool = true:
	set(value):
		show_grid_dots = value
		if is_node_ready() and grid_layer:
			grid_layer.visible = show_grid_dots

@export_group("Zoom")
@export_range(0.15, 4.0, 0.05) var min_zoom: float = 0.25
@export_range(0.25, 4.0, 0.05) var max_zoom: float = 2.0
@export_range(0.15, 4.0, 0.05) var default_zoom: float = 0.6
@export_range(0.02, 1.0, 0.01) var zoom_step: float = 0.15
@export_range(0.5, 30.0, 0.5) var zoom_smooth_speed: float = 5.0

@onready var draw_layer: TileMapLayer = $DrawLayer
@onready var error_overlay: Node2D = $ErrorOverlay
@onready var solid_layer: TileMapLayer = $SolidLayer
@onready var stencil_layer: TileMapLayer = $StencilLayer
@onready var splotch_particles: CPUParticles2D = $SplotchParticles
@onready var player: Node2D = $Player
@onready var ambient_particles: CPUParticles2D = $AmbientParticles
@onready var haze_rect: ColorRect = $HazeLayer/HazeRect
@onready var grid_layer: CanvasLayer = $GridLayer
@onready var grid_dots: ColorRect = $GridLayer/GridDots
@onready var hud: CanvasLayer = $HUD

var current_mode: Mode = Mode.WALK
var target_zoom: float = 1.0
var _default_wander_bounds: Rect2 = Rect2()
var _interact_prompt: Node2D
var _current_interact_target: Node2D


func _ready() -> void:
	var root := get_tree().root
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

	if grid_dots.material is ShaderMaterial:
		(grid_dots.material as ShaderMaterial).set_shader_parameter("tile_size", float(GameConfig.TILE_SIZE))
	grid_layer.visible = show_grid_dots

	var start_cell := draw_layer.local_to_map(player.position)
	player.walk_check = can_walk
	player.black_tile_check = is_drawn_tile
	player.snap_to_cell(start_cell)
	player.stepped_onto.connect(_on_player_stepped_onto)
	player.action_requested.connect(_on_player_action_requested)

	if hud:
		if hud.has_signal("dialogue_opened"):
			hud.dialogue_opened.connect(func() -> void: player.controls_locked = true)
		if hud.has_signal("dialogue_closed"):
			hud.dialogue_closed.connect(func() -> void: player.set_deferred("controls_locked", false))

	_default_wander_bounds = _compute_default_wander_bounds()
	for node in get_tree().get_nodes_in_group("stencil_entities"):
		if is_instance_of(node, StencilEntityScript):
			node.rebuild_grid_data(draw_layer)
			if hud and hud.has_method("show_dialogue"):
				node.dialogue_requested.connect(hud.show_dialogue)

	_set_mode(starting_mode)

	target_zoom = clampf(default_zoom, min_zoom, max_zoom)
	if player.camera:
		player.camera.zoom = Vector2.ONE * target_zoom

	_sync_ambient_particles()
	_evaluate_stencils()

	_interact_prompt = get_node_or_null("InteractPrompt") as Node2D
	if _interact_prompt == null:
		_interact_prompt = InteractPromptScript.new()
		_interact_prompt.name = "InteractPrompt"
		add_child(_interact_prompt)


func _process(delta: float) -> void:
	if player.camera:
		var t := 1.0 - exp(-zoom_smooth_speed * delta)
		player.camera.zoom = player.camera.zoom.lerp(Vector2.ONE * target_zoom, t)
	_sync_ambient_particles()
	_update_interact_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not player.controls_locked:
		if _current_interact_target != null and is_instance_valid(_current_interact_target):
			target_zoom = clampf(default_zoom, min_zoom, max_zoom)
			_current_interact_target.interact(player)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("mode_walk"):
		_set_mode(Mode.WALK)
	elif event.is_action_pressed("mode_draw"):
		_set_mode(Mode.DRAW)
	elif event.is_action_pressed("mode_erase"):
		_set_mode(Mode.ERASE)
	elif event.is_action_pressed("toggle_grid"):
		show_grid_dots = not show_grid_dots
	elif event.is_action_pressed("zoom_in"):
		target_zoom = clampf(target_zoom * (1.0 + zoom_step), min_zoom, max_zoom)
	elif event.is_action_pressed("zoom_out"):
		target_zoom = clampf(target_zoom / (1.0 + zoom_step), min_zoom, max_zoom)


## Returns true if the player can step onto this grid cell.
func can_walk(cell: Vector2i) -> bool:
	if solid_layer.get_cell_source_id(cell) != -1:
		return false
	if draw_layer.get_cell_source_id(cell) != -1:
		return drawn_tiles_walkable
	return true


## Returns true if a tile can be drawn at this grid cell.
func can_draw(cell: Vector2i) -> bool:
	if solid_layer.get_cell_source_id(cell) != -1:
		return false
	return draw_layer.get_cell_source_id(cell) == -1


## Returns true if a drawn tile exists at this grid cell.
func is_drawn_tile(cell: Vector2i) -> bool:
	return draw_layer.get_cell_source_id(cell) != -1


## Returns true if a drawn tile at this grid cell can be erased.
func can_erase(cell: Vector2i) -> bool:
	if solid_layer.get_cell_source_id(cell) != -1:
		return false
	return draw_layer.get_cell_source_id(cell) != -1


func _on_player_stepped_onto(cell: Vector2i) -> void:
	if draw_on_move:
		_apply_mode_to_cell(cell)


func _on_player_action_requested(cell: Vector2i) -> void:
	_apply_mode_to_cell(cell)


func _apply_mode_to_cell(cell: Vector2i) -> void:
	var changed := false
	match current_mode:
		Mode.DRAW:
			if can_draw(cell):
				draw_layer.set_cell(cell, draw_source_id, draw_atlas_coords)
				player.trigger_draw_kick()
				player.refresh_tile_visual()
				_spawn_splotch(cell)
				changed = true
		Mode.ERASE:
			if can_erase(cell):
				draw_layer.erase_cell(cell)
				player.trigger_draw_kick()
				player.refresh_tile_visual()
				changed = true
	if changed:
		_evaluate_stencils()


func _spawn_splotch(cell: Vector2i) -> void:
	_spawn_splotch_at_world(draw_layer.to_global(draw_layer.map_to_local(cell)))


func _spawn_splotch_at_world(world_pos: Vector2) -> void:
	var burst := splotch_particles.duplicate() as CPUParticles2D
	burst.global_position = world_pos
	burst.one_shot = true
	add_child(burst)
	burst.finished.connect(burst.queue_free)
	burst.emitting = true


func _compute_default_wander_bounds() -> Rect2:
	var used := solid_layer.get_used_rect()
	if used.size == Vector2i.ZERO:
		return Rect2()
	var inner := used.grow(-1)
	if inner.size.x <= 0 or inner.size.y <= 0:
		inner = used
	var ts := float(GameConfig.TILE_SIZE)
	var tl_local := draw_layer.map_to_local(inner.position) - Vector2(ts * 0.5, ts * 0.5)
	return Rect2(draw_layer.to_global(tl_local), Vector2(inner.size) * ts)


func _evaluate_stencils() -> void:
	var dormant_entities: Array = []
	var all_dormant_cells: Dictionary = {}

	for node in get_tree().get_nodes_in_group("stencil_entities"):
		if is_instance_of(node, StencilEntityScript):
			if node.is_dormant() and not node.world_cells.is_empty():
				dormant_entities.append(node)
				for c: Vector2i in node.world_cells:
					all_dormant_cells[c] = node

	var all_wrong_cells: Array[Vector2i] = []
	var popped_any := false

	for entity in dormant_entities:
		var wrong_for_entity: Array[Vector2i] = []
		var filled_count := 0

		for c: Vector2i in entity.world_cells:
			if is_drawn_tile(c):
				filled_count += 1

		for x in range(entity.check_bounds.position.x, entity.check_bounds.end.x):
			for y in range(entity.check_bounds.position.y, entity.check_bounds.end.y):
				var c := Vector2i(x, y)
				if not is_drawn_tile(c):
					continue
				if entity.cell_set.has(c):
					continue
				if solid_layer.get_cell_source_id(c) != -1:
					continue
				if all_dormant_cells.has(c) and all_dormant_cells[c] != entity:
					continue
				wrong_for_entity.append(c)

		if filled_count == entity.world_cells.size() and wrong_for_entity.is_empty():
			for c: Vector2i in entity.world_cells:
				draw_layer.erase_cell(c)
			player.refresh_tile_visual()
			_spawn_splotch_at_world(entity.world_center)
			entity.pop_out(_default_wander_bounds)
			popped_any = true
		elif not wrong_for_entity.is_empty():
			all_wrong_cells.append_array(wrong_for_entity)

	if popped_any:
		_evaluate_stencils()
		return

	if error_overlay and error_overlay.has_method("set_wrong_cells"):
		error_overlay.set_wrong_cells(all_wrong_cells, draw_layer)


func _update_interact_prompt() -> void:
	_current_interact_target = _find_best_interact_target()
	if _interact_prompt and _interact_prompt.has_method("set_target"):
		_interact_prompt.set_target(_current_interact_target)


func _find_best_interact_target() -> Node2D:
	if player == null or player.controls_locked:
		return null

	var best_target: Node2D = null
	var best_dist: float = INF
	for node in get_tree().get_nodes_in_group("stencil_entities"):
		if not is_instance_of(node, StencilEntityScript):
			continue
		if not node.can_interact():
			continue
		var dist: float = node.get_interact_distance_to(player.global_position)
		if dist <= node.interact_range and dist < best_dist:
			best_dist = dist
			best_target = node
	return best_target


func _sync_ambient_particles() -> void:
	var cam := player.camera as Camera2D
	if cam == null:
		return

	var cam_center: Vector2 = cam.get_screen_center_position()
	var view_world_size: Vector2 = get_viewport_rect().size / cam.zoom
	ambient_particles.global_position = cam_center
	ambient_particles.emission_rect_extents = view_world_size * 0.5 + Vector2(64.0, 64.0)

	if haze_rect.material is ShaderMaterial:
		var mat := haze_rect.material as ShaderMaterial
		mat.set_shader_parameter("world_view_size", view_world_size)
		mat.set_shader_parameter("camera_pos", cam_center)


func _set_mode(new_mode: Mode) -> void:
	current_mode = new_mode
	if hud.has_method("set_mode"):
		hud.set_mode(current_mode)
	if current_mode == Mode.DRAW or current_mode == Mode.ERASE:
		_apply_mode_to_cell(player.grid_cell)
