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

var target_zoom: float = 0.6
var _player: Node2D
var _ambient_particles: CPUParticles2D
var _splotch_template: CPUParticles2D
var _haze_rect: ColorRect
var _burst_parent: Node
var _invert_tween: Tween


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
	if cam != null:
		var t := 1.0 - exp(-zoom_smooth_speed * delta)
		cam.zoom = cam.zoom.lerp(Vector2.ONE * target_zoom, t)
	_sync_haze_and_ambient()


func zoom_in() -> void:
	target_zoom = clampf(target_zoom * (1.0 + zoom_step), min_zoom, max_zoom)


func zoom_out() -> void:
	target_zoom = clampf(target_zoom / (1.0 + zoom_step), min_zoom, max_zoom)


func spawn_splotch(world_pos: Vector2) -> void:
	if _splotch_template == null or _burst_parent == null:
		return
	var burst := _splotch_template.duplicate() as CPUParticles2D
	burst.global_position = world_pos
	burst.one_shot = true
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
