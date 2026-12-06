class_name ArenaEffects
extends Node
## Manages camera zoom smoothing, screen haze shader uniforms,
## ambient speck bounds, and one-shot ink splotch bursts.

@export_group("Zoom")
@export_range(0.15, 4.0, 0.05) var min_zoom: float = 0.25
@export_range(0.25, 4.0, 0.05) var max_zoom: float = 2.0
@export_range(0.15, 4.0, 0.05) var default_zoom: float = 0.6
@export_range(0.02, 1.0, 0.01) var zoom_step: float = 0.15
@export_range(0.5, 30.0, 0.5) var zoom_smooth_speed: float = 5.0

@export_group("Game Feel")
@export_range(0.2, 5.0, 0.1) var shake_decay: float = 1.6
@export var max_shake_offset: Vector2 = Vector2(9.0, 6.0)
@export_range(0.0, 1.0, 0.05) var shake_strength: float = 1.0

var target_zoom: float = 0.6
var _player: Node2D
var _ambient_particles: CPUParticles2D
var _splotch_template: CPUParticles2D
var _haze_rect: ColorRect
var _burst_parent: Node
var _trauma: float = 0.0
var _shake_t: float = 0.0
var _hit_stop_id: int = 0
var _target_slowmo: float = 0.0
var _current_slowmo: float = 0.0
var _flash_amount: float = 0.0
var _invert_tween: Tween


func _ready() -> void:
	add_to_group("arena_effects")


func _exit_tree() -> void:
	Engine.time_scale = 1.0


static func get_active(tree: SceneTree) -> ArenaEffects:
	if tree == null:
		return null
	return tree.get_first_node_in_group("arena_effects") as ArenaEffects


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func set_slowmo_visual(active: bool) -> void:
	_target_slowmo = 1.0 if active else 0.0


func trigger_flash(amount: float = 0.35) -> void:
	_flash_amount = clampf(maxf(_flash_amount, amount), 0.0, 1.0)


func hit_stop(duration: float = 0.04, slow: float = 0.08) -> void:
	if duration <= 0.0 or get_tree() == null:
		return
	_hit_stop_id += 1
	var my_id := _hit_stop_id
	Engine.time_scale = clampf(slow, 0.01, 1.0)
	await get_tree().create_timer(duration, true, false, true).timeout
	if is_inside_tree() and my_id == _hit_stop_id:
		Engine.time_scale = 1.0


func play_palette_inversion(duration: float = 0.85) -> void:
	if _haze_rect == null or not (_haze_rect.material is ShaderMaterial):
		return
	var mat := _haze_rect.material as ShaderMaterial
	mat.set_shader_parameter("invert_amount", 1.0)
	if _invert_tween != null and _invert_tween.is_valid():
		_invert_tween.kill()
	_invert_tween = create_tween()
	_invert_tween.tween_property(mat, "shader_parameter/invert_amount", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func setup(
	p_player: Node2D,
	p_ambient: CPUParticles2D,
	p_splotch: CPUParticles2D,
	p_haze: ColorRect,
	p_burst_parent: Node
) -> void:
	_player = p_player
	_ambient_particles = p_ambient
	_splotch_template = p_splotch
	_haze_rect = p_haze
	_burst_parent = p_burst_parent

	target_zoom = clampf(default_zoom, min_zoom, max_zoom)
	var cam := _get_camera()
	if cam != null:
		cam.zoom = Vector2.ONE * target_zoom
	_sync_haze_and_ambient()


func _process(delta: float) -> void:
	var cam := _get_camera()
	var real_dt := delta / maxf(Engine.time_scale, 0.0001)
	if cam != null:
		var t := 1.0 - exp(-zoom_smooth_speed * real_dt)
		cam.zoom = cam.zoom.lerp(Vector2.ONE * target_zoom, t)
		if _trauma > 0.0:
			_trauma = maxf(0.0, _trauma - shake_decay * real_dt)
			var shake := _trauma * _trauma * shake_strength * (1.0 if SettingsStore.screen_shake else 0.0)
			_shake_t += real_dt * 30.0
			cam.offset = Vector2(
				max_shake_offset.x * shake * sin(_shake_t * 1.7),
				max_shake_offset.y * shake * sin(_shake_t * 2.3)
			)
			if _trauma <= 0.0:
				cam.offset = Vector2.ZERO
		elif cam.offset != Vector2.ZERO:
			cam.offset = Vector2.ZERO
	_current_slowmo = lerpf(_current_slowmo, _target_slowmo, 1.0 - exp(-10.0 * real_dt))
	if _flash_amount > 0.0:
		_flash_amount = maxf(0.0, _flash_amount - 2.8 * real_dt)
	_sync_haze_and_ambient()


func zoom_in() -> void:
	target_zoom = clampf(target_zoom * (1.0 + zoom_step), min_zoom, max_zoom)


func zoom_out() -> void:
	target_zoom = clampf(target_zoom / (1.0 + zoom_step), min_zoom, max_zoom)


func spawn_splotch(world_pos: Vector2) -> void:
	spawn_burst(world_pos, Color.WHITE, -1)


func spawn_burst(world_pos: Vector2, tint: Color = Color.BLACK, amount_override: int = 8) -> void:
	if _splotch_template == null or _burst_parent == null:
		return
	var burst := _splotch_template.duplicate() as CPUParticles2D
	burst.global_position = world_pos
	burst.one_shot = true
	if amount_override > 0:
		burst.amount = amount_override
	if tint != Color.WHITE:
		burst.modulate = tint
	_burst_parent.add_child(burst)
	burst.finished.connect(burst.queue_free)
	burst.emitting = true


func _get_camera() -> Camera2D:
	if _player == null:
		return null
	return _player.get("camera") as Camera2D


func _sync_haze_and_ambient() -> void:
	var cam := _get_camera()
	if cam == null:
		return
	var cam_center := cam.get_screen_center_position()
	var view_world_size := get_viewport().get_visible_rect().size / cam.zoom
	if _ambient_particles != null:
		_ambient_particles.global_position = cam_center
		_ambient_particles.emission_rect_extents = view_world_size * 0.5 + Vector2(64.0, 64.0)
	if _haze_rect != null and _haze_rect.material is ShaderMaterial:
		var mat := _haze_rect.material as ShaderMaterial
		mat.set_shader_parameter("world_view_size", view_world_size)
		mat.set_shader_parameter("camera_pos", cam_center)
		mat.set_shader_parameter("slowmo_mix", _current_slowmo)
		mat.set_shader_parameter("flash_amount", _flash_amount)
