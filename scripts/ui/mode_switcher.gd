class_name ModeSwitcher
extends VBoxContainer
## 3-option segmented mode toggle ("Walk | Draw | Erase") with an animated
## highlight slider, mouse click support, and [key] badges underneath.

signal mode_selected(mode_index: int)
signal slider_resized

const MODE_NAMES: PackedStringArray = ["Walk", "Draw", "Erase"]
const ACTIVE_TEXT_COLOR := Color(0.97, 0.955, 0.915, 1.0)
const INACTIVE_TEXT_COLOR := Color(0.14, 0.14, 0.17, 1.0)
const HOVER_TEXT_COLOR := Color(0.02, 0.02, 0.04, 1.0)
const HINT_TEXT_COLOR := Color(0.12, 0.12, 0.15, 1.0)

var _slider_panel: PanelContainer
var _track_layer: Control
var _highlight: Panel
var _buttons_margin: MarginContainer
var _buttons_row: HBoxContainer
var _hints_row: HBoxContainer
var _buttons: Array[Button] = []
var _hint_slots: Array[CenterContainer] = []
var _hint_text_labels: Array[Label] = []
var _dividers: Array[ColorRect] = []

var _current_mode: int = 0
var _has_initial_mode: bool = false
var _has_laid_out: bool = false
var _built: bool = false
var _slide_tween: Tween
var _world2_theme: bool = false
var _world3_theme: bool = false


func set_world2_theme(enabled: bool) -> void:
	_world2_theme = enabled
	_world3_theme = false
	if not _built:
		_build_ui()
	if _slider_panel != null:
		_slider_panel.add_theme_stylebox_override("panel", _make_slider_panel_style())
	if _highlight != null:
		_highlight.add_theme_stylebox_override("panel", _make_highlight_style())
	_update_button_colors()
	_update_theme_accents()


func set_world3_theme(enabled: bool) -> void:
	_world3_theme = enabled
	_world2_theme = false
	if not _built:
		_build_ui()
	if _slider_panel != null:
		_slider_panel.add_theme_stylebox_override("panel", _make_slider_panel_style())
	if _highlight != null:
		_highlight.add_theme_stylebox_override("panel", _make_highlight_style())
	_update_button_colors()
	_update_theme_accents()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_theme_constant_override("separation", 1)
	_build_ui()
	set_mode(_current_mode, false)


func _build_ui() -> void:
	if _built:
		return
	_built = true
	for child in get_children():
		child.queue_free()
	_buttons.clear()
	_hint_slots.clear()
	_hint_text_labels.clear()
	_dividers.clear()

	_slider_panel = PanelContainer.new()
	_slider_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slider_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_slider_panel.add_theme_stylebox_override("panel", _make_slider_panel_style())
	_slider_panel.resized.connect(func() -> void: slider_resized.emit())
	add_child(_slider_panel)

	_track_layer = Control.new()
	_track_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track_layer.clip_contents = true
	_track_layer.resized.connect(_on_buttons_sorted)
	_slider_panel.add_child(_track_layer)

	_highlight = Panel.new()
	_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight.add_theme_stylebox_override("panel", _make_highlight_style())
	_track_layer.add_child(_highlight)

	_buttons_margin = MarginContainer.new()
	_buttons_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons_margin.add_theme_constant_override("margin_left", 1)
	_buttons_margin.add_theme_constant_override("margin_right", 1)
	_buttons_margin.add_theme_constant_override("margin_top", 2)
	_buttons_margin.add_theme_constant_override("margin_bottom", 2)
	_slider_panel.add_child(_buttons_margin)

	_buttons_row = HBoxContainer.new()
	_buttons_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buttons_row.add_theme_constant_override("separation", 0)
	_buttons_row.sort_children.connect(_on_buttons_sorted)
	_buttons_margin.add_child(_buttons_row)

	var empty_style := StyleBoxEmpty.new()
	for i in range(MODE_NAMES.size()):
		if i > 0:
			var sep := ColorRect.new()
			sep.custom_minimum_size = Vector2(1, 12)
			sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sep.color = Color(0.06, 0.06, 0.08, 0.25)
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_buttons_row.add_child(sep)
			_dividers.append(sep)

		var btn := Button.new()
		btn.text = MODE_NAMES[i]
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(34, 12)
		btn.add_theme_font_size_override("font_size", 11)
		btn.add_theme_stylebox_override("normal", empty_style)
		btn.add_theme_stylebox_override("hover", empty_style)
		btn.add_theme_stylebox_override("pressed", empty_style)
		btn.add_theme_stylebox_override("focus", empty_style)
		btn.add_theme_stylebox_override("disabled", empty_style)
		var mode_idx := i
		btn.pressed.connect(func() -> void: mode_selected.emit(mode_idx))
		_buttons_row.add_child(btn)
		_buttons.append(btn)

	var hints_margin := MarginContainer.new()
	hints_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hints_margin.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hints_margin.add_theme_constant_override("margin_left", 1)
	hints_margin.add_theme_constant_override("margin_right", 1)
	hints_margin.add_theme_constant_override("margin_top", 0)
	hints_margin.add_theme_constant_override("margin_bottom", 0)
	add_child(hints_margin)

	_hints_row = HBoxContainer.new()
	_hints_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hints_row.add_theme_constant_override("separation", 0)
	hints_margin.add_child(_hints_row)

	var hint_specs: Array[Array] = [
		[{"key": "1"}],
		[{"key": "2"}, {"text": "or"}, {"key": "Space"}],
		[{"key": "3"}, {"text": "or"}, {"key": "Shift"}],
	]

	for i in range(hint_specs.size()):
		if i > 0:
			var spacer := Control.new()
			spacer.custom_minimum_size = Vector2(1, 0)
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_hints_row.add_child(spacer)

		var slot := CenterContainer.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_hints_row.add_child(slot)

		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 1)
		slot.add_child(line)

		for part: Dictionary in hint_specs[i]:
			if part.has("key"):
				line.add_child(_make_keycap(String(part["key"])))
			elif part.has("text"):
				var lbl := Label.new()
				lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				lbl.text = String(part["text"])
				lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				lbl.add_theme_font_size_override("font_size", 8)
				lbl.add_theme_color_override("font_color", HINT_TEXT_COLOR)
				line.add_child(lbl)
				_hint_text_labels.append(lbl)

		_hint_slots.append(slot)

	_sync_column_widths()


func _sync_column_widths() -> void:
	var col_w: float = 34.0
	for slot in _hint_slots:
		col_w = maxf(col_w, slot.get_combined_minimum_size().x + 1.0)
	for btn in _buttons:
		btn.custom_minimum_size.x = col_w
	for slot in _hint_slots:
		slot.custom_minimum_size.x = col_w


func set_slider_min_height(target_height: float) -> void:
	if not _built:
		_build_ui()
	if _slider_panel != null and target_height > 0.0:
		_slider_panel.custom_minimum_size.y = target_height


func get_slider_panel_height() -> float:
	if not _built:
		_build_ui()
	if _slider_panel == null:
		return 0.0
	return _slider_panel.size.y if _slider_panel.size.y > 0.0 else _slider_panel.get_combined_minimum_size().y


func set_mode(mode_index: int, _is_slowed: bool = false) -> void:
	if not _built:
		_build_ui()
	if mode_index < 0 or mode_index >= _buttons.size():
		return
	var changed := not _has_initial_mode or mode_index != _current_mode
	_current_mode = mode_index
	_has_initial_mode = true
	_update_button_colors()
	if changed:
		_move_highlight(not _has_laid_out)


func _update_button_colors() -> void:
	var inactive_col: Color = INACTIVE_TEXT_COLOR
	var hover_col: Color = HOVER_TEXT_COLOR
	var active_col: Color = ACTIVE_TEXT_COLOR
	if _world3_theme:
		inactive_col = Color("#F4F1EA")
		hover_col = Color("#FFD166")
		active_col = Color("#08070C")
	elif _world2_theme:
		inactive_col = Color("#F4F1EA")
		hover_col = Color("#FF4D6D")
	for i: int in range(_buttons.size()):
		var btn: Button = _buttons[i]
		var is_active: bool = (i == _current_mode)
		var color: Color = active_col if is_active else inactive_col
		var hover_color: Color = active_col if is_active else hover_col
		btn.add_theme_color_override("font_color", color)
		btn.add_theme_color_override("font_focus_color", color)
		btn.add_theme_color_override("font_hover_color", hover_color)
		btn.add_theme_color_override("font_hover_pressed_color", active_col)
		btn.add_theme_color_override("font_pressed_color", active_col)


func _update_theme_accents() -> void:
	var is_dark: bool = _world2_theme or _world3_theme
	var hint_col: Color = Color("#F4F1EA") if is_dark else HINT_TEXT_COLOR
	var div_col: Color = Color(0.9569, 0.9451, 0.9176, 0.30) if is_dark else Color(0.06, 0.06, 0.08, 0.25)
	for lbl: Label in _hint_text_labels:
		if is_instance_valid(lbl):
			lbl.add_theme_color_override("font_color", hint_col)
			if is_dark:
				lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
				lbl.add_theme_constant_override("shadow_offset_x", 1)
				lbl.add_theme_constant_override("shadow_offset_y", 1)
			else:
				lbl.remove_theme_color_override("font_shadow_color")
				lbl.remove_theme_constant_override("shadow_offset_x")
				lbl.remove_theme_constant_override("shadow_offset_y")
	for sep: ColorRect in _dividers:
		if is_instance_valid(sep):
			sep.color = div_col


func _on_buttons_sorted() -> void:
	if _current_mode < 0 or _current_mode >= _buttons.size():
		return
	var target := _buttons[_current_mode]
	if target.size.x <= 0.0 or target.size.y <= 0.0 or _track_layer == null or _track_layer.size.y <= 0.0:
		return
	if not _has_laid_out:
		_has_laid_out = true
		_snap_highlight_to(_current_mode)
	elif _slide_tween == null or not _slide_tween.is_valid() or not _slide_tween.is_running():
		_snap_highlight_to(_current_mode)


func _move_highlight(instant: bool) -> void:
	if _highlight == null or _current_mode < 0 or _current_mode >= _buttons.size():
		return
	var target := _buttons[_current_mode]
	if target.size.x <= 0.0 or target.size.y <= 0.0 or _track_layer == null or _track_layer.size.y <= 0.0:
		return
	if instant:
		_snap_highlight_to(_current_mode)
		return
	var rect := _get_highlight_rect(_current_mode)
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
	_slide_tween = create_tween().set_parallel(true)
	_slide_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(_highlight, "position", rect.position, 0.12)
	_slide_tween.tween_property(_highlight, "size", rect.size, 0.12)


func _snap_highlight_to(mode_index: int) -> void:
	if _highlight == null or mode_index < 0 or mode_index >= _buttons.size():
		return
	var rect := _get_highlight_rect(mode_index)
	_highlight.position = rect.position
	_highlight.size = rect.size


func _get_highlight_rect(mode_index: int) -> Rect2:
	var target := _buttons[mode_index]
	var row_x := (_buttons_margin.position.x if _buttons_margin != null else 0.0) + (_buttons_row.position.x if _buttons_row != null else 0.0)
	var track_w := _track_layer.size.x if _track_layer != null else target.size.x
	var track_h := _track_layer.size.y if _track_layer != null else target.size.y
	var x := 0.0 if mode_index == 0 else row_x + target.position.x
	var right := track_w if mode_index == _buttons.size() - 1 else row_x + target.position.x + target.size.x
	return Rect2(Vector2(x, 0.0), Vector2(maxf(0.0, right - x), track_h))


func _make_slider_panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	if _world3_theme:
		style.bg_color = Color("#050508")
		style.border_color = Color("#F4F1EA")
		style.set_border_width_all(1)
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.9)
		style.shadow_size = 1
		style.shadow_offset = Vector2(2.0, 2.0)
	elif _world2_theme:
		style.bg_color = Color("#1A1114")
		style.border_color = Color("#C82841")
		style.set_border_width_all(2)
		style.shadow_color = Color("#080406")
		style.shadow_size = 1
		style.shadow_offset = Vector2(2.0, 2.0)
	else:
		style.bg_color = Color(0.97, 0.955, 0.915, 0.95)
		style.border_color = Color(0.06, 0.06, 0.08, 0.95)
		style.set_border_width_all(1)
		style.shadow_color = Color(0.06, 0.06, 0.08, 0.78)
		style.shadow_size = 1
		style.shadow_offset = Vector2(1, 1)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style


func _make_highlight_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	if _world3_theme:
		style.bg_color = Color("#F4F1EA")
	elif _world2_theme:
		style.bg_color = Color("#C82841")
	else:
		style.bg_color = Color(0.06, 0.06, 0.08, 1.0)
	return style


static func make_keycap(key_text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.06, 0.96)
	style.content_margin_left = 2.0
	style.content_margin_right = 2.0
	style.content_margin_top = 1.0
	style.content_margin_bottom = 1.0
	panel.add_theme_stylebox_override("panel", style)
	panel.draw.connect(func() -> void:
		panel.draw_rect(
			Rect2(Vector2(0.3, 0.3), panel.size - Vector2(0.6, 0.6)),
			Color(1.0, 1.0, 1.0, 0.9),
			false,
			0.6
		)
	)

	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = key_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	label.add_theme_font_size_override("font_size", 8)
	panel.add_child(label)
	return panel


func _make_keycap(key_text: String) -> PanelContainer:
	return ModeSwitcher.make_keycap(key_text)
