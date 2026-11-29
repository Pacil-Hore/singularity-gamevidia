class_name StencilEntity
extends Node2D
## Base class for self-contained stencil objects placed on the world grid.
##
## Starts DORMANT displaying its StencilMap tiles. Once the player draws its
## exact footprint without errors, it pops out, shrinks to target_scale, and
## transitions into WANDER, FLOAT (hoverboard idle), or SCRIPTED behavior.

signal popped(entity: Node2D)
signal state_changed(new_state: State)
signal arrived
signal interacted(actor: Node)
signal dialogue_requested(speaker: String, text: String, on_finished: Callable)

enum State { DORMANT, POPPING, WANDER, FLOAT, SCRIPTED }

@export_group("Identity & Visuals")
@export var entity_id: String = ""
@export var custom_texture: Texture2D
@export var fit_custom_texture_to_bounds: bool = true
@export var visual_color: Color = Color.BLACK
@export_range(0.05, 2.0, 0.05) var target_scale: float = 0.35
@export var z_index_when_active: int = 5

@export_group("Pop Animation")
@export_range(1.0, 1.5, 0.01) var pop_overshoot: float = 1.1
@export_range(0.05, 2.0, 0.05, "suffix:s") var pop_duration: float = 0.5
@export var pop_transition: Tween.TransitionType = Tween.TRANS_EXPO
@export var pop_ease: Tween.EaseType = Tween.EASE_OUT
@export var pop_curve: Curve
@export_range(0.0, 6.0, 0.05, "suffix:s") var shake_duration: float = 1.2
@export_range(0.0, 0.4, 0.01) var shake_extra_scale: float = 0.03
@export var shake_scale_curve: Curve
@export_range(0.0, 20.0, 0.5, "suffix:px") var shake_max_offset: float = 2.0
@export_range(0.0, 20.0, 0.5, "suffix:deg") var shake_max_tilt_deg: float = 2.0
@export_range(0.05, 2.0, 0.05, "suffix:s") var shrink_duration: float = 0.5
@export var shrink_transition: Tween.TransitionType = Tween.TRANS_EXPO
@export var shrink_ease: Tween.EaseType = Tween.EASE_OUT
@export var shrink_curve: Curve

@export_group("Wander")
@export var default_state_on_pop: State = State.WANDER
@export_range(0.0, 400.0, 2.0, "suffix:px/s") var wander_speed: float = 22.0
@export_range(0.5, 20.0, 0.25, "suffix:s") var wander_interval_min: float = 4.0
@export_range(0.5, 30.0, 0.25, "suffix:s") var wander_interval_max: float = 8.5
@export_range(0.0, 20.0, 0.2) var turn_smoothness: float = 1.4
@export_range(0.0, 90.0, 1.0, "suffix:deg") var drift_angle_deg: float = 28.0
@export_range(0.05, 3.0, 0.05) var drift_frequency: float = 0.55
@export_range(0.0, 0.8, 0.05) var drift_speed_variation: float = 0.3
@export var angular_speed_range: Vector2 = Vector2(-0.4, 0.4)
@export var wander_bounds: Rect2 = Rect2()

@export_group("Float (Hoverboard)")
@export_range(0.0, 24.0, 0.5, "suffix:px") var hover_bob_amplitude: float = 5.0
@export_range(0.1, 10.0, 0.1) var hover_bob_speed: float = 2.6
@export_range(0.0, 30.0, 0.5, "suffix:deg") var hover_tilt_angle_deg: float = 6.0
@export_range(0.1, 10.0, 0.1) var hover_tilt_speed: float = 1.9
@export_range(0.5, 20.0, 0.5) var upright_return_speed: float = 6.0
@export_range(1.0, 20.0, 0.5) var float_stop_damping: float = 8.0

@export_group("Scripted")
@export var scripted_hover: bool = false

@export_group("Interaction")
@export var interactable: bool = true
@export_range(8.0, 128.0, 2.0, "suffix:px") var interact_range: float = 36.0
@export var hover_on_interact: bool = true
@export var dialogue_speaker: String = ""
@export_multiline var dialogue_text: String = "test"

@onready var stencil_map: TileMapLayer = $StencilMap
@onready var visual: Sprite2D = $Visual
@onready var interact_area: Area2D = $InteractArea
@onready var interact_shape: CollisionShape2D = $InteractArea/CollisionShape2D

var state: State = State.DORMANT
var world_cells: Array[Vector2i] = []
var cell_set: Dictionary = {}
var bounds: Rect2i = Rect2i()
var check_bounds: Rect2i = Rect2i()
var world_center: Vector2 = Vector2.ZERO

var velocity: Vector2 = Vector2.ZERO
var desired_dir: Vector2 = Vector2.RIGHT
var angular_velocity: float = 0.0
var wander_timer: float = 0.0
var hover_time: float = 0.0
var _drift_time: float = 0.0

var _base_visual_scale: Vector2 = Vector2.ONE
var _active_tween: Tween
var _has_move_target: bool = false
var _move_target: Vector2 = Vector2.ZERO
var _move_speed: float = 80.0
var _hover_while_scripted: bool = false
var _enter_float_on_arrive: bool = true


func _ready() -> void:
	add_to_group("stencil_entities")
	_drift_time = randf() * 100.0

	var ts := float(GameConfig.TILE_SIZE)
	position = (position / ts).round() * ts

	stencil_map.visible = true
	visual.visible = false
	visual.centered = true
	interact_area.monitoring = false
	interact_area.monitorable = false
	interact_shape.disabled = true


func _process(delta: float) -> void:
	match state:
		State.WANDER:
			_process_wander(delta)
		State.FLOAT:
			_process_float(delta)
		State.SCRIPTED:
			_process_scripted(delta)


## Caches world-space grid cells and bounding boxes relative to the level's DrawLayer.
func rebuild_grid_data(reference_layer: TileMapLayer) -> void:
	world_cells.clear()
	cell_set.clear()

	var local_cells := stencil_map.get_used_cells()
	if local_cells.is_empty():
		bounds = Rect2i()
		check_bounds = Rect2i()
		world_center = global_position
		return

	var min_c := Vector2i(2147483647, 2147483647)
	var max_c := Vector2i(-2147483648, -2147483648)

	for local_cell: Vector2i in local_cells:
		var cell_global := stencil_map.to_global(stencil_map.map_to_local(local_cell))
		var world_cell := reference_layer.local_to_map(reference_layer.to_local(cell_global))
		if not cell_set.has(world_cell):
			cell_set[world_cell] = true
			world_cells.append(world_cell)
		min_c = min_c.min(world_cell)
		max_c = max_c.max(world_cell)

	bounds = Rect2i(min_c, (max_c - min_c) + Vector2i.ONE)
	check_bounds = bounds.grow(1)

	var ts := float(GameConfig.TILE_SIZE)
	var top_left_center := reference_layer.map_to_local(bounds.position)
	var top_left_corner := top_left_center - Vector2(ts * 0.5, ts * 0.5)
	var center_local := top_left_corner + Vector2(bounds.size) * ts * 0.5
	world_center = reference_layer.to_global(center_local)


## Returns true if this entity is still waiting to be drawn.
func is_dormant() -> bool:
	return state == State.DORMANT


## Transitions from DORMANT -> POPPING -> active state, animating from 1:1 size down to target_scale.
func pop_out(fallback_bounds: Rect2 = Rect2()) -> void:
	if state != State.DORMANT:
		return

	_set_state(State.POPPING)
	if wander_bounds.size == Vector2.ZERO and fallback_bounds.size != Vector2.ZERO:
		wander_bounds = fallback_bounds

	_prepare_visual()

	global_position = world_center
	z_index = z_index_when_active
	stencil_map.visible = false
	stencil_map.clear()

	visual.position = Vector2.ZERO
	visual.rotation = 0.0
	visual.scale = _base_visual_scale
	visual.visible = true

	var end_scale := _base_visual_scale * target_scale
	var peak_scale := _base_visual_scale * pop_overshoot
	var shake_end_mult := pop_overshoot + (shake_extra_scale if shake_duration > 0.0 else 0.0)

	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = create_tween()
	# 1. Scale up using custom Curve or Inspector Transition/Ease.
	if pop_curve != null:
		_active_tween.tween_method(
			func(p: float) -> void:
				visual.scale = _base_visual_scale * lerpf(1.0, pop_overshoot, pop_curve.sample_baked(p)),
			0.0, 1.0, pop_duration
		)
	else:
		_active_tween.tween_property(visual, "scale", peak_scale, pop_duration).set_trans(pop_transition).set_ease(pop_ease)
	# 2. Shake with increasing intensity while swelling slightly.
	if shake_duration > 0.0:
		_active_tween.tween_method(_apply_pop_shake, 0.0, 1.0, shake_duration)
	# 3. Clear shake and shrink using custom Curve or Inspector Transition/Ease.
	_active_tween.tween_callback(_reset_visual_shake)
	if shrink_curve != null:
		_active_tween.tween_method(
			func(p: float) -> void:
				visual.scale = _base_visual_scale * lerpf(shake_end_mult, target_scale, shrink_curve.sample_baked(p)),
			0.0, 1.0, shrink_duration
		)
	else:
		_active_tween.tween_property(visual, "scale", end_scale, shrink_duration).set_trans(shrink_transition).set_ease(shrink_ease)
	_active_tween.finished.connect(_finish_pop)


## Switches into unoccupied WANDER state (drifts, bounces, changes direction, spins).
func start_wander(allow_from_pop: bool = false) -> void:
	if state == State.DORMANT or (state == State.POPPING and not allow_from_pop):
		return
	_has_move_target = false
	_pick_new_wander_heading()
	if velocity == Vector2.ZERO:
		velocity = desired_dir * wander_speed
	_set_state(State.WANDER)


## Switches into hoverboard FLOAT state (smoothly settles upright, bobs and sways in place).
func start_float(allow_from_pop: bool = false) -> void:
	if state == State.DORMANT or (state == State.POPPING and not allow_from_pop):
		return
	_has_move_target = false
	_set_state(State.FLOAT)


## Commands the entity to move to a world position in SCRIPTED state.
func move_to(target_pos: Vector2, speed: float = -1.0, hover_while_moving: bool = true, enter_float_on_arrive: bool = true) -> void:
	if state == State.DORMANT or state == State.POPPING:
		return
	_move_target = target_pos
	_move_speed = speed if speed > 0.0 else maxf(wander_speed, 60.0)
	_has_move_target = true
	_hover_while_scripted = hover_while_moving
	_enter_float_on_arrive = enter_float_on_arrive
	_set_state(State.SCRIPTED)


## Updates the area this entity is constrained to while wandering.
func set_wander_bounds(new_bounds: Rect2) -> void:
	wander_bounds = new_bounds


## Returns true if this entity can currently be interacted with.
func can_interact() -> bool:
	return interactable and state != State.DORMANT and state != State.POPPING


## Returns the shortest distance in world pixels from world_pos to this entity's scaled bounds.
func get_interact_distance_to(world_pos: Vector2) -> float:
	var local_p := to_local(world_pos)
	var half := _get_scaled_half_extents()
	var clamped := Vector2(clampf(local_p.x, -half.x, half.x), clampf(local_p.y, -half.y, half.y))
	return local_p.distance_to(clamped)


## Returns a world position just above the entity's rotated visual bounds for UI prompts.
func get_prompt_world_position() -> Vector2:
	var half := _get_scaled_half_extents()
	var world_half_h := absf(half.x * sin(rotation)) + absf(half.y * cos(rotation))
	return global_position + Vector2(0.0, -world_half_h - 14.0)


## Triggers interaction behavior (callable by player or trigger code later).
func interact(actor: Node = null) -> void:
	if not can_interact():
		return
	interacted.emit(actor)
	_on_interacted(actor)


## Override in subclasses for custom behavior right after the pop-shrink finishes.
func _on_popped() -> void:
	pass


## Override in subclasses for custom interaction responses.
func _on_interacted(_actor: Node) -> void:
	if dialogue_text.is_empty():
		return

	var prev_state := state
	if prev_state == State.WANDER and hover_on_interact:
		start_float()
	elif prev_state == State.SCRIPTED and hover_on_interact and scripted_hover:
		start_float()

	var speaker: String = dialogue_speaker if not dialogue_speaker.is_empty() else (entity_id.capitalize() if not entity_id.is_empty() else String(name))
	dialogue_requested.emit(speaker, dialogue_text, func() -> void:
		if prev_state == State.WANDER and state == State.FLOAT:
			start_wander()
		elif prev_state == State.SCRIPTED and state == State.FLOAT:
			_hover_while_scripted = scripted_hover
			_set_state(State.SCRIPTED)
	)


## Override in subclasses for custom per-frame SCRIPTED behavior.
func _on_scripted_process(_delta: float) -> void:
	pass


func _finish_pop() -> void:
	_reset_visual_shake()
	_sync_interact_shape()
	interact_area.monitoring = true
	interact_area.monitorable = true
	interact_shape.disabled = false

	match default_state_on_pop:
		State.FLOAT:
			start_float(true)
		State.SCRIPTED:
			_hover_while_scripted = scripted_hover
			_set_state(State.SCRIPTED)
		_:
			start_wander(true)

	_on_popped()
	popped.emit(self)


func _apply_pop_shake(progress: float) -> void:
	var intensity := progress * progress
	var scale_t := shake_scale_curve.sample_baked(progress) if shake_scale_curve != null else intensity
	var current_scale := lerpf(pop_overshoot, pop_overshoot + shake_extra_scale, scale_t)
	visual.scale = _base_visual_scale * current_scale
	var amp := shake_max_offset * intensity
	visual.position = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
	visual.rotation = deg_to_rad(randf_range(-shake_max_tilt_deg, shake_max_tilt_deg) * intensity)


func _reset_visual_shake() -> void:
	visual.position = Vector2.ZERO
	visual.rotation = 0.0


func _set_state(new_state: State) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(new_state)


func _prepare_visual() -> void:
	var ts := float(GameConfig.TILE_SIZE)
	var target_world_size := Vector2(bounds.size) * ts

	if custom_texture != null:
		visual.texture = custom_texture
		var tex_size := custom_texture.get_size()
		if fit_custom_texture_to_bounds and tex_size.x > 0.0 and tex_size.y > 0.0 and target_world_size != Vector2.ZERO:
			_base_visual_scale = target_world_size / tex_size
		else:
			_base_visual_scale = Vector2.ONE
	else:
		visual.texture = _bake_stencil_texture()
		_base_visual_scale = Vector2.ONE


func _bake_stencil_texture() -> Texture2D:
	if world_cells.is_empty() or bounds.size == Vector2i.ZERO:
		return null

	var ts := GameConfig.TILE_SIZE
	var img := Image.create_empty(bounds.size.x * ts, bounds.size.y * ts, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	for cell: Vector2i in world_cells:
		var rel := cell - bounds.position
		img.fill_rect(Rect2i(rel * ts, Vector2i(ts, ts)), visual_color)

	return ImageTexture.create_from_image(img)


func _sync_interact_shape() -> void:
	if visual.texture == null:
		return
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = visual.texture.get_size() * visual.scale
	interact_shape.shape = rect_shape


func _pick_new_wander_heading() -> void:
	var angle := randf_range(0.0, TAU)
	desired_dir = Vector2.from_angle(angle)
	var lo := minf(wander_interval_min, wander_interval_max)
	var hi := maxf(wander_interval_min, wander_interval_max)
	wander_timer = randf_range(lo, hi)
	var a_lo := minf(angular_speed_range.x, angular_speed_range.y)
	var a_hi := maxf(angular_speed_range.x, angular_speed_range.y)
	angular_velocity = randf_range(a_lo, a_hi)


func _get_scaled_half_extents() -> Vector2:
	if visual.texture == null:
		return Vector2.ONE * (float(GameConfig.TILE_SIZE) * 0.5)
	return visual.texture.get_size() * visual.scale * 0.5


func _process_wander(delta: float) -> void:
	# Smoothly settle visual bob offset back to zero when wandering.
	if visual.position != Vector2.ZERO:
		visual.position = visual.position.lerp(Vector2.ZERO, 1.0 - exp(-upright_return_speed * delta))

	wander_timer -= delta
	if wander_timer <= 0.0:
		_pick_new_wander_heading()

	_drift_time += delta
	var drift_wave := sin(_drift_time * drift_frequency) + 0.5 * sin(_drift_time * drift_frequency * 1.73 + 1.3)
	var drift_angle := (drift_wave / 1.5) * deg_to_rad(drift_angle_deg)
	var speed_mult := 1.0 + sin(_drift_time * drift_frequency * 0.83 + 2.1) * drift_speed_variation
	var target_vel := desired_dir.rotated(drift_angle) * (wander_speed * speed_mult)
	if turn_smoothness <= 0.0:
		velocity = target_vel
	else:
		var t := 1.0 - exp(-turn_smoothness * delta)
		velocity = velocity.lerp(target_vel, t)

	position += velocity * delta
	rotation += angular_velocity * delta

	if wander_bounds.size.x > 0.0 and wander_bounds.size.y > 0.0:
		var half := _get_scaled_half_extents()
		var min_x := wander_bounds.position.x + half.x
		var max_x := wander_bounds.end.x - half.x
		var min_y := wander_bounds.position.y + half.y
		var max_y := wander_bounds.end.y - half.y

		if min_x <= max_x:
			if position.x < min_x:
				position.x = min_x
				velocity.x = absf(velocity.x)
				desired_dir.x = absf(desired_dir.x)
				angular_velocity = -angular_velocity
			elif position.x > max_x:
				position.x = max_x
				velocity.x = -absf(velocity.x)
				desired_dir.x = -absf(desired_dir.x)
				angular_velocity = -angular_velocity

		if min_y <= max_y:
			if position.y < min_y:
				position.y = min_y
				velocity.y = absf(velocity.y)
				desired_dir.y = absf(desired_dir.y)
				angular_velocity = -angular_velocity
			elif position.y > max_y:
				position.y = max_y
				velocity.y = -absf(velocity.y)
				desired_dir.y = -absf(desired_dir.y)
				angular_velocity = -angular_velocity


func _process_float(delta: float) -> void:
	if velocity != Vector2.ZERO:
		var damp := 1.0 - exp(-float_stop_damping * delta)
		velocity = velocity.lerp(Vector2.ZERO, damp)
		if velocity.length_squared() < 0.25:
			velocity = Vector2.ZERO
		position += velocity * delta

	_apply_hoverboard_motion(delta, 0.0)


func _process_scripted(delta: float) -> void:
	var tilt_bias := 0.0
	if _has_move_target:
		var to_target := _move_target - position
		var dist := to_target.length()
		var step := _move_speed * delta
		if dist <= maxf(step, 1.5):
			position = _move_target
			velocity = Vector2.ZERO
			_has_move_target = false
			arrived.emit()
			if _enter_float_on_arrive and state == State.SCRIPTED:
				start_float()
		else:
			velocity = (to_target / dist) * _move_speed
			position += velocity * delta
			tilt_bias = clampf(velocity.x / maxf(_move_speed, 1.0), -1.0, 1.0) * deg_to_rad(hover_tilt_angle_deg)

	if _hover_while_scripted:
		_apply_hoverboard_motion(delta, tilt_bias)
	else:
		visual.position = visual.position.lerp(Vector2.ZERO, 1.0 - exp(-upright_return_speed * delta))
		rotation = lerp_angle(rotation, 0.0, 1.0 - exp(-upright_return_speed * delta))

	_on_scripted_process(delta)


func _apply_hoverboard_motion(delta: float, tilt_bias_rad: float) -> void:
	hover_time += delta
	var target_bob_y := sin(hover_time * hover_bob_speed) * hover_bob_amplitude
	var bob_t := 1.0 - exp(-upright_return_speed * delta)
	visual.position.y = lerpf(visual.position.y, target_bob_y, bob_t)
	visual.position.x = lerpf(visual.position.x, 0.0, bob_t)

	var sway_rad := sin(hover_time * hover_tilt_speed) * deg_to_rad(hover_tilt_angle_deg) + tilt_bias_rad
	var rot_t := 1.0 - exp(-upright_return_speed * delta)
	rotation = lerp_angle(rotation, sway_rad, rot_t)
	angular_velocity = 0.0
