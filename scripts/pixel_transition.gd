extends CanvasLayer
## Shared pixel wipe used for every full scene transition.

const WIPE_DURATION := 0.34

var _overlay: ColorRect
var _busy := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	layer = 100
	_rng.randomize()
	_overlay = ColorRect.new()
	_overlay.name = "PixelWipe"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.visible = false
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/pixel_transition.gdshader") as Shader
	_overlay.material = material
	add_child(_overlay)


func change_scene_to_file(scene_path: String) -> Error:
	if _busy or scene_path.is_empty():
		return ERR_BUSY if _busy else ERR_INVALID_PARAMETER
	_busy = true
	var mat := _overlay.material as ShaderMaterial
	mat.set_shader_parameter("transition_seed", _rng.randf_range(0.0, 10000.0))
	await _wipe(true)
	var error := get_tree().change_scene_to_file(scene_path)
	if error == OK:
		await get_tree().process_frame
	await _wipe(false)
	_busy = false
	return error


func reload_current_scene() -> Error:
	if get_tree().current_scene == null:
		return ERR_UNCONFIGURED
	return await change_scene_to_file(get_tree().current_scene.scene_file_path)


func _wipe(cover: bool) -> void:
	_overlay.visible = true
	var mat := _overlay.material as ShaderMaterial
	mat.set_shader_parameter("covering", cover)
	mat.set_shader_parameter("progress", 0.0)
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_method(
		_set_transition_progress.bind(mat),
		0.0,
		1.0,
		WIPE_DURATION
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	if not cover:
		_overlay.visible = false


func _set_transition_progress(value: float, material: ShaderMaterial) -> void:
	material.set_shader_parameter("progress", value)
