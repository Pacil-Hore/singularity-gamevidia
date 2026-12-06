extends CanvasLayer

var _status_label: Label


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

	var container: HBoxContainer = HBoxContainer.new()
	container.anchor_top = 1.0
	container.anchor_bottom = 1.0
	container.offset_left = 6.0
	container.offset_top = -26.0
	container.offset_right = 152.0
	container.offset_bottom = -6.0
	container.grow_vertical = Control.GROW_DIRECTION_BEGIN
	container.add_theme_constant_override("separation", 2)
	add_child(container)

	var status_badge: PanelContainer = PanelContainer.new()
	var badge_style: StyleBoxFlat = StyleBoxFlat.new()
	badge_style.bg_color = Color("#111111")
	badge_style.border_color = Color("#C82841")
	badge_style.set_border_width_all(1)
	badge_style.content_margin_left = 4.0
	badge_style.content_margin_right = 4.0
	badge_style.content_margin_top = 1.0
	badge_style.content_margin_bottom = 1.0
	status_badge.add_theme_stylebox_override("panel", badge_style)
	container.add_child(status_badge)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 10)
	_status_label.add_theme_color_override("font_color", Color("#F4F1EA"))
	status_badge.add_child(_status_label)

	for world_index: int in range(1, 4):
		var button: Button = Button.new()
		button.text = "W%d" % world_index
		button.custom_minimum_size = Vector2(24.0, 18.0)
		button.add_theme_font_size_override("font_size", 10)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_switch_to_world.bind(world_index))
		container.add_child(button)


func _process(_delta: float) -> void:
	if RunState != null:
		var dev_tag: String = " [DEV]" if RunState.dev_starting_ink_override > 0 else ""
		_status_label.text = "W%d | Win:%d%s" % [RunState.current_world_index, RunState.win_count, dev_tag]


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
