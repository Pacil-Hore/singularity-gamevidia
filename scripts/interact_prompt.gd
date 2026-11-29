extends Node2D
## Floating "[E]" interaction badge displayed upright above the closest interactable entity.

@export var key_text: String = "E"
@export var box_color: Color = Color(0.05, 0.05, 0.06, 0.96)
@export var border_color: Color = Color(1.0, 1.0, 1.0, 0.9)
@export var text_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export_range(0.0, 6.0, 0.5, "suffix:px") var bob_amplitude: float = 2.0
@export_range(0.5, 10.0, 0.5) var bob_speed: float = 4.5

var _target: Node2D
var _panel: PanelContainer
var _bob_time: float = 0.0
var _pop_tween: Tween


func _ready() -> void:
	visible = false
	z_index = 20
	_build_badge()


func _process(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		if visible:
			visible = false
		return

	_bob_time += delta
	var anchor: Vector2 = _target.get_prompt_world_position()
	var bob_y := sin(_bob_time * bob_speed) * bob_amplitude
	global_position = anchor + Vector2(0.0, bob_y)


## Sets the current prompt target (or null to hide).
func set_target(target: Node2D) -> void:
	if target == _target:
		if target != null and not visible:
			visible = true
		return

	_target = target
	if _target == null:
		visible = false
		return

	_bob_time = 0.0
	global_position = _target.get_prompt_world_position()
	visible = true

	scale = Vector2(0.65, 0.65)
	if _pop_tween and _pop_tween.is_valid():
		_pop_tween.kill()
	_pop_tween = create_tween()
	_pop_tween.tween_property(self, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_badge() -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = box_color
	style.border_color = border_color
	style.set_border_width_all(1)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	_panel.add_theme_stylebox_override("panel", style)

	var label := Label.new()
	label.text = key_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", text_color)
	label.add_theme_font_size_override("font_size", 14)
	_panel.add_child(label)

	add_child(_panel)
	_panel.reset_size()
	_panel.position = -_panel.size * 0.5
