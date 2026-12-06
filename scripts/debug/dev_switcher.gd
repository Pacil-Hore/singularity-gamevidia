extends CanvasLayer

var _status_label: Label
var _status_badge: PanelContainer
var _world_buttons: Array[Button] = []
var _outro_button: Button
var _last_themed_world: int = -1


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

	var container: HBoxContainer = HBoxContainer.new()
	container.anchor_top = 1.0
	container.anchor_bottom = 1.0
	container.offset_left = 6.0
	container.offset_top = -26.0
	container.offset_right = 200.0
	container.offset_bottom = -6.0
	container.grow_vertical = Control.GROW_DIRECTION_BEGIN
	container.add_theme_constant_override("separation", 2)
	add_child(container)

	_status_badge = PanelContainer.new()
	var badge_style: StyleBoxFlat = StyleBoxFlat.new()
	badge_style.bg_color = Color("#111111")
	badge_style.border_color = Color("#C82841")
	badge_style.set_border_width_all(1)
	badge_style.content_margin_left = 4.0
	badge_style.content_margin_right = 4.0
	badge_style.content_margin_top = 1.0
	badge_style.content_margin_bottom = 1.0
	_status_badge.add_theme_stylebox_override("panel", badge_style)
	container.add_child(_status_badge)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 10)
	_status_label.add_theme_color_override("font_color", Color("#F4F1EA"))
	_status_badge.add_child(_status_label)

	var btn_normal: StyleBoxFlat = StyleBoxFlat.new()
	btn_normal.bg_color = Color("#111111")
	btn_normal.border_color = Color("#C82841")
	btn_normal.set_border_width_all(1)
	btn_normal.content_margin_left = 3.0
	btn_normal.content_margin_right = 3.0
	btn_normal.content_margin_top = 1.0
	btn_normal.content_margin_bottom = 1.0

	var btn_hover: StyleBoxFlat = btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color("#2A1217")
	btn_hover.border_color = Color("#FF4D6D")

	var btn_pressed: StyleBoxFlat = btn_normal.duplicate() as StyleBoxFlat
	btn_pressed.bg_color = Color("#C82841")
	btn_pressed.border_color = Color("#F4F1EA")

	for world_index: int in range(1, 4):
		var button: Button = Button.new()
		button.text = "W%d" % world_index
		button.custom_minimum_size = Vector2(24.0, 18.0)
		button.add_theme_font_size_override("font_size", 10)
		button.add_theme_stylebox_override("normal", btn_normal)
		button.add_theme_stylebox_override("hover", btn_hover)
		button.add_theme_stylebox_override("focus", btn_hover)
		button.add_theme_stylebox_override("pressed", btn_pressed)
		button.add_theme_color_override("font_color", Color("#F4F1EA"))
		button.add_theme_color_override("font_hover_color", Color("#F4F1EA"))
		button.add_theme_color_override("font_pressed_color", Color("#F4F1EA"))
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_switch_to_world.bind(world_index))
		container.add_child(button)
		_world_buttons.append(button)

	_outro_button = Button.new()
	_outro_button.text = "OUTRO"
	_outro_button.tooltip_text = "Preview the World 3 ending dialogue"
	_outro_button.custom_minimum_size = Vector2(42.0, 18.0)
	_outro_button.add_theme_font_size_override("font_size", 9)
	_outro_button.add_theme_stylebox_override("normal", btn_normal)
	_outro_button.add_theme_stylebox_override("hover", btn_hover)
	_outro_button.add_theme_stylebox_override("focus", btn_hover)
	_outro_button.add_theme_stylebox_override("pressed", btn_pressed)
	_outro_button.add_theme_color_override("font_color", Color("#F4F1EA"))
	_outro_button.add_theme_color_override("font_hover_color", Color("#F4F1EA"))
	_outro_button.add_theme_color_override("font_pressed_color", Color("#F4F1EA"))
	_outro_button.focus_mode = Control.FOCUS_NONE
	_outro_button.visible = true
	_outro_button.pressed.connect(_preview_world3_outro)
	container.add_child(_outro_button)


func _process(_delta: float) -> void:
	if RunState != null:
		var dev_tag: String = " [DEV]" if RunState.dev_starting_ink_override > 0 else ""
		_status_label.text = "W%d | Win:%d%s" % [RunState.current_world_index, RunState.win_count, dev_tag]
		if RunState.current_world_index != _last_themed_world:
			_last_themed_world = RunState.current_world_index
			_apply_world_palette(_last_themed_world)


func _apply_world_palette(world_index: int) -> void:
	var is_w3: bool = world_index == 3
	var badge_sb: StyleBoxFlat = StyleBoxFlat.new()
	badge_sb.bg_color = Color("#050508") if is_w3 else Color("#111111")
	badge_sb.border_color = Color("#F4F1EA") if is_w3 else Color("#C82841")
	badge_sb.set_border_width_all(1)
	badge_sb.content_margin_left = 4.0
	badge_sb.content_margin_right = 4.0
	badge_sb.content_margin_top = 1.0
	badge_sb.content_margin_bottom = 1.0
	if _status_badge != null:
		_status_badge.add_theme_stylebox_override("panel", badge_sb)
	if _status_label != null:
		_status_label.add_theme_color_override("font_color", Color("#F4F1EA"))

	var btn_normal: StyleBoxFlat = StyleBoxFlat.new()
	btn_normal.bg_color = Color("#0C0B10") if is_w3 else Color("#111111")
	btn_normal.border_color = Color("#F4F1EA") if is_w3 else Color("#C82841")
	btn_normal.set_border_width_all(1)
	btn_normal.content_margin_left = 3.0
	btn_normal.content_margin_right = 3.0
	btn_normal.content_margin_top = 1.0
	btn_normal.content_margin_bottom = 1.0

	var btn_hover: StyleBoxFlat = btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color("#1E1A2B") if is_w3 else Color("#2A1217")
	btn_hover.border_color = Color("#FFD166") if is_w3 else Color("#FF4D6D")

	var btn_pressed: StyleBoxFlat = btn_normal.duplicate() as StyleBoxFlat
	btn_pressed.bg_color = Color("#F4F1EA") if is_w3 else Color("#C82841")
	btn_pressed.border_color = Color("#F4F1EA")

	for btn: Button in _world_buttons:
		btn.add_theme_stylebox_override("normal", btn_normal)
		btn.add_theme_stylebox_override("hover", btn_hover)
		btn.add_theme_stylebox_override("focus", btn_hover)
		btn.add_theme_stylebox_override("pressed", btn_pressed)
	if _outro_button != null:
		_outro_button.add_theme_stylebox_override("normal", btn_normal)
		_outro_button.add_theme_stylebox_override("hover", btn_hover)
		_outro_button.add_theme_stylebox_override("focus", btn_hover)
		_outro_button.add_theme_stylebox_override("pressed", btn_pressed)


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event
		if key_event.keycode == KEY_F10 and key_event.pressed and not key_event.echo:
			visible = not visible
			get_viewport().set_input_as_handled()


func _switch_to_world(target_world: int) -> void:
	get_tree().paused = false
	RunState.current_world_index = target_world
	RunState.win_count = target_world - 1
	RunState.current_stage_index = 1
	RunState.dev_starting_ink_override = 75
	RunState.run_ink = 75
	get_tree().reload_current_scene()


func _preview_world3_outro() -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("dev_show_world3_outro"):
		scene.call("dev_show_world3_outro")
		return
	if _status_label != null:
		_status_label.text = "Load a W3 stage first"
