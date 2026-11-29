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
@export_range(1.0, 30.0, 0.5) var zoom_smooth_speed: float = 12.0

@onready var draw_layer: TileMapLayer = $DrawLayer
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

	_set_mode(starting_mode)

	target_zoom = clampf(default_zoom, min_zoom, max_zoom)
	if player.camera:
		player.camera.zoom = Vector2.ONE * target_zoom

	_sync_ambient_particles()


func _process(delta: float) -> void:
	if player.camera:
		var t := 1.0 - exp(-zoom_smooth_speed * delta)
		player.camera.zoom = player.camera.zoom.lerp(Vector2.ONE * target_zoom, t)
	_sync_ambient_particles()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mode_walk"):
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
	match current_mode:
		Mode.DRAW:
			if can_draw(cell):
				draw_layer.set_cell(cell, draw_source_id, draw_atlas_coords)
				player.trigger_draw_kick()
				player.refresh_tile_visual()
				_spawn_splotch(cell)
		Mode.ERASE:
			if can_erase(cell):
				draw_layer.erase_cell(cell)
				player.trigger_draw_kick()
				player.refresh_tile_visual()


func _spawn_splotch(cell: Vector2i) -> void:
	var burst := splotch_particles.duplicate() as CPUParticles2D
	burst.position = draw_layer.map_to_local(cell)
	burst.one_shot = true
	add_child(burst)
	burst.finished.connect(burst.queue_free)
	burst.emitting = true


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
