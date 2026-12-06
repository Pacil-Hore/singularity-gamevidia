extends Node2D
## Grid-based player controller with directional jello spring physics, walking particles,
## and middle-mouse camera panning with smooth whoosh-back on move.
##
## What to edit in the Inspector (Player.tscn):
## - Body -> Modulate: Color of the player square (default black).
## - WalkParticles: Amount, lifetime, color, velocity, and spread of step dust.
## - Camera2D: Camera limits or offset if desired (smoothing stays off, snapped to pixels).
## - Movement group: step_time, repeat_delay, repeat_rate, diagonal_chord_window.
## - Camera group: camera_damping_enabled, camera_follow_speed, snap_camera_to_pixels,
##   pan_sensitivity, pan_return_speed, max_pan_distance.
## - Jello Spring group: stiffness, damping, move_kick, stop_kick, bump_kick, draw_kick,
##   accel_lag, stop_overshoot, lean_skew, max_scale_deviation, max_offset_px.

signal stepped_onto(cell: Vector2i)
signal action_requested(cell: Vector2i)
signal hp_changed(current_hp: float, max_hp: float)
signal died

const DIR_ACTIONS := {
	"move_up": Vector2i.UP,
	"move_down": Vector2i.DOWN,
	"move_left": Vector2i.LEFT,
	"move_right": Vector2i.RIGHT,
}

@export_group("Movement")
@export_range(0.02, 0.5, 0.01, "suffix:s") var step_time: float = 0.1
@export_range(0.05, 1.0, 0.01, "suffix:s") var repeat_delay: float = 0.22
@export_range(0.02, 0.5, 0.01, "suffix:s") var repeat_rate: float = 0.10
@export_range(0.0, 0.12, 0.005, "suffix:s") var diagonal_chord_window: float = 0.045

@export_group("Camera")
@export var camera_damping_enabled: bool = true
@export_range(1.0, 40.0, 0.5) var camera_follow_speed: float = 10.0
@export var snap_camera_to_pixels: bool = false
@export_range(0.2, 3.0, 0.05) var pan_sensitivity: float = 1.0
@export_range(2.0, 30.0, 0.5) var pan_return_speed: float = 14.0
@export_range(0.0, 4000.0, 20.0, "suffix:px") var max_pan_distance: float = 900.0

@export_group("Jello Spring")
@export_range(50.0, 1200.0, 10.0) var stiffness: float = 380.0
@export_range(1.0, 60.0, 0.5) var damping: float = 14.0
@export_range(0.0, 0.5, 0.01) var move_kick: float = 0.28
@export_range(0.0, 0.5, 0.01) var stop_kick: float = 0.24
@export_range(0.0, 0.5, 0.01) var bump_kick: float = 0.18
@export_range(0.0, 0.5, 0.01) var draw_kick: float = 0.22
@export_range(0.0, 16.0, 0.2, "suffix:px") var accel_lag: float = 5.5
@export_range(0.0, 16.0, 0.2, "suffix:px") var stop_overshoot: float = 4.5
@export_range(0.0, 0.5, 0.01) var lean_skew: float = 0.12
@export_range(0.05, 0.45, 0.01) var max_scale_deviation: float = 0.35
@export_range(0.0, 16.0, 0.2, "suffix:px") var max_offset_px: float = 9.0

@onready var body: Sprite2D = $Body
@onready var camera: Camera2D = $Camera2D
@onready var walk_particles: CPUParticles2D = $WalkParticles

## Assigned by the level script to query whether a grid cell is walkable.
var walk_check: Callable
## Assigned by the level script to query whether a grid cell is filled black.
var black_tile_check: Callable

var grid_cell: Vector2i = Vector2i.ZERO
var prev_grid_cell: Vector2i = Vector2i.ZERO
var is_moving: bool = false
var last_move_dir: Vector2i = Vector2i.ZERO
var step_start_pos: Vector2 = Vector2.ZERO
var step_target_pos: Vector2 = Vector2.ZERO
var step_elapsed: float = 0.0

var buffered_dir: Vector2i = Vector2i.ZERO
var chord_timer: float = 0.0
var chord_dir: Vector2i = Vector2i.ZERO
var repeat_timer: float = 0.0
var auto_bump_timer: float = 0.0
var walk_emit_timer: float = 0.0

var camera_follow_pos: Vector2 = Vector2.ZERO
var pan_offset: Vector2 = Vector2.ZERO
var is_panning: bool = false
var is_returning_pan: bool = false

var body_scale: Vector2 = Vector2.ONE
var scale_velocity: Vector2 = Vector2.ZERO
var body_offset: Vector2 = Vector2.ZERO
var offset_velocity: Vector2 = Vector2.ZERO
var controls_locked: bool = false

var max_hp: float = 100.0
var current_hp: float = 100.0
var _hit_flash_timer: float = 0.0
var _speed_boost_mult: float = 1.0
var _speed_boost_timer: float = 0.0
var _is_overlapping_army: bool = false
var _world3_inverted: bool = false
var _held_horiz: Array[String] = []
var _held_vert: Array[String] = []


func set_world3_inverted(enabled: bool) -> void:
	_world3_inverted = enabled
	var base_col: Color = Color("#F4F1EA") if _world3_inverted else Color.BLACK
	if body != null:
		body.modulate = base_col
	if walk_particles != null:
		walk_particles.color = base_col


func _ready() -> void:
	add_to_group("player")
	if DataRegistry != null and DataRegistry.balance != null:
		max_hp = float(DataRegistry.balance.player_max_hp)
	current_hp = max_hp
	hp_changed.emit(current_hp, max_hp)
	camera_follow_pos = global_position
	_update_camera(0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_pan"):
		is_panning = true
		is_returning_pan = false
	elif event.is_action_released("camera_pan"):
		is_panning = false
	elif is_panning and event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		pan_offset -= (motion.relative * pan_sensitivity) / camera.zoom
		if max_pan_distance > 0.0 and pan_offset.length() > max_pan_distance:
			pan_offset = pan_offset.limit_length(max_pan_distance)


func _process(delta: float) -> void:
	if is_panning and not Input.is_action_pressed("camera_pan"):
		is_panning = false

	if not controls_locked:
		_update_held_axes()
		_gather_input(delta)
	else:
		_held_horiz.clear()
		_held_vert.clear()
	_update_step(delta)
	if not controls_locked:
		_handle_held_movement()
	_update_walk_particles(delta)
	_update_spring(delta)
	_update_camera(delta)
	_update_visibility_over_army()
	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0 and body != null:
			body.modulate = Color("#F4F1EA") if _world3_inverted else Color.BLACK
	if _speed_boost_timer > 0.0:
		_speed_boost_timer -= delta
		if _speed_boost_timer <= 0.0:
			_speed_boost_mult = 1.0


## Places the player squarely on a grid cell without animation.
func snap_to_cell(cell: Vector2i) -> void:
	grid_cell = cell
	prev_grid_cell = cell
	position = cell_to_world(cell)
	step_start_pos = position
	step_target_pos = position
	step_elapsed = 0.0
	is_moving = false
	buffered_dir = Vector2i.ZERO
	chord_timer = 0.0
	chord_dir = Vector2i.ZERO
	walk_emit_timer = 0.0
	walk_particles.emitting = false
	pan_offset = Vector2.ZERO
	is_panning = false
	is_returning_pan = false
	camera_follow_pos = global_position
	refresh_tile_visual()
	_update_camera(0.0)


## Updates the character's white outline based on whether it is on a black drawn tile.
func refresh_tile_visual() -> void:
	if not (body.material is ShaderMaterial):
		return
	var on_black := false
	if black_tile_check.is_valid():
		on_black = black_tile_check.call(grid_cell) or (is_moving and black_tile_check.call(prev_grid_cell))
	(body.material as ShaderMaterial).set_shader_parameter("outline_active", on_black or _is_overlapping_army)


func _update_visibility_over_army() -> void:
	var overlapping := false
	for node: Node in get_tree().get_nodes_in_group("armies"):
		if not is_instance_valid(node) or not (node is ArmyEntity):
			continue
		var army := node as ArmyEntity
		if army.is_deployed and not army.is_popping and army.get_interact_distance_to(global_position) <= 0.5:
			overlapping = true
			break

	if overlapping == _is_overlapping_army:
		return
	_is_overlapping_army = overlapping
	# Armies render above the player; lift only the player sprite while standing on one.
	body.z_index = 6 if overlapping else 0
	refresh_tile_visual()


## Converts a grid coordinate to the world pixel center of that tile.
func cell_to_world(cell: Vector2i) -> Vector2:
	var ts := float(GameConfig.TILE_SIZE)
	return Vector2(cell) * ts + Vector2(ts * 0.5, ts * 0.5)


## Triggers a squash-and-stretch pulse when drawing or erasing a tile.
func trigger_draw_kick() -> void:
	_apply_scale_kick(Vector2(1.0, -1.0), draw_kick)


## Applies damage to the player character (B-03). Player never loses pixels.
func take_damage(amount: float) -> void:
	if amount <= 0.0 or current_hp <= 0.0:
		return
	var zone_mult := NeutralZone.get_damage_multiplier_at(get_tree(), global_position)
	var incoming := amount * zone_mult
	var final_damage := incoming
	var guardian := ArmyEntity.find_nearest_guardian_in_range(get_tree(), global_position, self)
	if guardian != null:
		final_damage -= guardian.absorb_damage_for(global_position, incoming)
	if final_damage <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - final_damage)
	EventBus.sfx_requested.emit(&"player_hit")
	if body != null:
		body.modulate = Color(0.85, 0.2, 0.2, 1.0)
		_hit_flash_timer = 0.14
	_apply_scale_kick(Vector2(-1.0, 1.0), bump_kick)
	var fx := ArenaEffects.get_active(get_tree())
	if fx != null:
		fx.add_trauma(0.35)
	hp_changed.emit(current_hp, max_hp)
	if current_hp <= 0.0:
		controls_locked = true
		died.emit()


func heal(amount: float) -> void:
	if amount <= 0.0 or current_hp <= 0.0:
		return
	current_hp = minf(max_hp, current_hp + amount)
	hp_changed.emit(current_hp, max_hp)


func reset_hp() -> void:
	if DataRegistry != null and DataRegistry.balance != null:
		max_hp = float(DataRegistry.balance.player_max_hp)
	current_hp = max_hp
	if body != null:
		body.modulate = Color("#F4F1EA") if _world3_inverted else Color.BLACK
	hp_changed.emit(current_hp, max_hp)


func apply_speed_boost(bonus_ratio: float, duration_sec: float) -> void:
	_speed_boost_mult = maxf(_speed_boost_mult, 1.0 + bonus_ratio)
	_speed_boost_timer = maxf(_speed_boost_timer, duration_sec)


func _update_held_axes() -> void:
	_update_axis_stack(_held_horiz, "move_left", "move_right")
	_update_axis_stack(_held_vert, "move_up", "move_down")


func _update_axis_stack(stack: Array[String], neg_action: String, pos_action: String) -> void:
	for action_name: String in [neg_action, pos_action]:
		if not Input.is_action_pressed(action_name):
			stack.erase(action_name)
		elif Input.is_action_just_pressed(action_name):
			stack.erase(action_name)
			stack.append(action_name)
		elif not stack.has(action_name):
			stack.append(action_name)


func _get_held_dir() -> Vector2i:
	var x: int = (DIR_ACTIONS[_held_horiz[-1]] as Vector2i).x if not _held_horiz.is_empty() else 0
	var y: int = (DIR_ACTIONS[_held_vert[-1]] as Vector2i).y if not _held_vert.is_empty() else 0
	return Vector2i(x, y)


func _gather_input(delta: float) -> void:
	var any_just_pressed := false
	var just_dir := Vector2i.ZERO

	for action_name: String in DIR_ACTIONS:
		if Input.is_action_just_pressed(action_name):
			any_just_pressed = true
			var d: Vector2i = DIR_ACTIONS[action_name]
			if d.x != 0:
				just_dir.x = d.x
			if d.y != 0:
				just_dir.y = d.y

	var held_dir := _get_held_dir()

	if any_just_pressed and just_dir != Vector2i.ZERO:
		_start_pan_return()
		repeat_timer = repeat_delay
		auto_bump_timer = 0.0
		if is_moving:
			if just_dir.x != 0:
				buffered_dir.x = just_dir.x
			if just_dir.y != 0:
				buffered_dir.y = just_dir.y
		elif held_dir.x != 0 and held_dir.y != 0:
			chord_timer = 0.0
			chord_dir = Vector2i.ZERO
			_try_step(held_dir)
		elif chord_timer > 0.0:
			if just_dir.x != 0:
				chord_dir.x = just_dir.x
			if just_dir.y != 0:
				chord_dir.y = just_dir.y
			if chord_dir.x != 0 and chord_dir.y != 0:
				var diag := chord_dir
				chord_timer = 0.0
				chord_dir = Vector2i.ZERO
				_try_step(diag)
		elif diagonal_chord_window <= 0.0:
			_try_step(just_dir)
		else:
			chord_timer = diagonal_chord_window
			chord_dir = just_dir

	if chord_timer > 0.0:
		chord_timer -= delta
		if chord_timer <= 0.0:
			var pending_dir := chord_dir
			chord_timer = 0.0
			chord_dir = Vector2i.ZERO
			if not is_moving and pending_dir != Vector2i.ZERO:
				_try_step(pending_dir)

	if Input.is_action_just_pressed("draw_action") or Input.is_action_just_pressed("erase_action"):
		action_requested.emit(grid_cell)

	if auto_bump_timer > 0.0:
		auto_bump_timer = maxf(0.0, auto_bump_timer - delta)

	if held_dir != Vector2i.ZERO and not Input.is_action_pressed("auto_walk"):
		repeat_timer -= delta


func _handle_held_movement() -> void:
	var held_dir := _get_held_dir()
	if is_moving or chord_timer > 0.0 or held_dir == Vector2i.ZERO:
		return

	if Input.is_action_pressed("auto_walk"):
		if auto_bump_timer <= 0.0:
			if not _try_step(held_dir):
				auto_bump_timer = repeat_rate
	elif repeat_timer <= 0.0:
		repeat_timer = repeat_rate
		_try_step(held_dir)


func _try_step(dir: Vector2i) -> bool:
	_start_pan_return()

	var target_cell := grid_cell + dir
	var walkable := true
	if walk_check.is_valid():
		walkable = walk_check.call(target_cell)

	if not walkable:
		_trigger_bump_kick(dir)
		return false

	prev_grid_cell = grid_cell
	grid_cell = target_cell
	last_move_dir = dir
	step_start_pos = position
	step_target_pos = cell_to_world(target_cell)
	step_elapsed = 0.0
	is_moving = true

	walk_particles.direction = -Vector2(dir).normalized()
	walk_particles.emitting = true
	walk_emit_timer = step_time

	_trigger_move_kick(dir)
	EventBus.sfx_requested.emit(&"player_step")
	stepped_onto.emit(target_cell)
	refresh_tile_visual()
	return true


func _update_step(delta: float) -> void:
	if not is_moving:
		return

	step_elapsed += delta * _speed_boost_mult
	var t := clampf(step_elapsed / maxf(step_time, 0.001), 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - t, 2.5)
	position = step_start_pos.lerp(step_target_pos, eased)

	if t >= 1.0:
		is_moving = false
		prev_grid_cell = grid_cell
		position = step_target_pos
		var held_dir := _get_held_dir()

		if buffered_dir != Vector2i.ZERO:
			var next_dir := buffered_dir
			buffered_dir = Vector2i.ZERO
			_try_step(next_dir)
		elif held_dir != Vector2i.ZERO and (Input.is_action_pressed("auto_walk") or repeat_timer <= 0.0):
			if not Input.is_action_pressed("auto_walk"):
				repeat_timer = repeat_rate
			if Input.is_action_pressed("auto_walk") and auto_bump_timer > 0.0:
				_trigger_stop_kick(last_move_dir)
			elif not _try_step(held_dir):
				auto_bump_timer = repeat_rate
		else:
			_trigger_stop_kick(last_move_dir)

		refresh_tile_visual()


func _update_walk_particles(delta: float) -> void:
	if walk_emit_timer > 0.0:
		walk_emit_timer -= delta
		if walk_emit_timer <= 0.0:
			walk_particles.emitting = false


func _trigger_move_kick(dir: Vector2i) -> void:
	# Stretch along the travel axis while inertia pulls the body slightly behind the step direction.
	_apply_scale_kick(_scale_axis_for_dir(dir), move_kick)
	_apply_offset_kick(-Vector2(dir).normalized(), accel_lag)


func _trigger_stop_kick(dir: Vector2i) -> void:
	# Momentum carries the jello slightly forward on stop while squashing along the travel axis.
	if dir == Vector2i.ZERO:
		return
	_apply_scale_kick(-_scale_axis_for_dir(dir), stop_kick)
	_apply_offset_kick(Vector2(dir).normalized(), stop_overshoot)


func _trigger_bump_kick(dir: Vector2i) -> void:
	# Compress along the impact axis and nudge briefly into the wall.
	_apply_scale_kick(-_scale_axis_for_dir(dir), bump_kick)
	_apply_offset_kick(Vector2(dir).normalized(), stop_overshoot * 0.65)


func _scale_axis_for_dir(dir: Vector2i) -> Vector2:
	if dir.x != 0 and dir.y != 0:
		return Vector2(0.55, 0.55)
	return Vector2(1.0, -1.0) if dir.x != 0 else Vector2(-1.0, 1.0)


func _apply_scale_kick(axis: Vector2, strength: float) -> void:
	var omega := sqrt(maxf(stiffness, 1.0))
	scale_velocity += axis * (strength * omega * 1.25)


func _apply_offset_kick(dir: Vector2, pixels: float) -> void:
	var omega := sqrt(maxf(stiffness, 1.0))
	offset_velocity += dir * (pixels * omega * 1.25)


func _update_spring(delta: float) -> void:
	var dt := minf(delta, 0.05)

	var scale_disp := body_scale - Vector2.ONE
	var scale_accel := -stiffness * scale_disp - damping * scale_velocity
	scale_velocity += scale_accel * dt
	body_scale += scale_velocity * dt
	body_scale.x = clampf(body_scale.x, 1.0 - max_scale_deviation, 1.0 + max_scale_deviation)
	body_scale.y = clampf(body_scale.y, 1.0 - max_scale_deviation, 1.0 + max_scale_deviation)

	var offset_accel := -stiffness * body_offset - damping * offset_velocity
	offset_velocity += offset_accel * dt
	body_offset += offset_velocity * dt
	body_offset.x = clampf(body_offset.x, -max_offset_px, max_offset_px)
	body_offset.y = clampf(body_offset.y, -max_offset_px, max_offset_px)

	body.scale = body_scale
	body.position = body_offset
	body.skew = clampf(body_offset.x * lean_skew, -0.35, 0.35)


func _start_pan_return() -> void:
	if not is_panning and pan_offset != Vector2.ZERO:
		is_returning_pan = true


func _update_camera(delta: float) -> void:
	if camera_damping_enabled and delta > 0.0:
		var follow_t := 1.0 - exp(-camera_follow_speed * delta)
		camera_follow_pos = camera_follow_pos.lerp(global_position, follow_t)
		if camera_follow_pos.distance_to(global_position) < 0.05:
			camera_follow_pos = global_position
	else:
		camera_follow_pos = global_position

	if is_returning_pan and not is_panning:
		var pan_t := 1.0 - exp(-pan_return_speed * delta)
		pan_offset = pan_offset.lerp(Vector2.ZERO, pan_t)
		if pan_offset.length() < 0.15:
			pan_offset = Vector2.ZERO
			is_returning_pan = false

	var target_cam_pos := camera_follow_pos + pan_offset
	if snap_camera_to_pixels:
		camera.global_position = target_cam_pos.round()
	else:
		camera.global_position = target_cam_pos
