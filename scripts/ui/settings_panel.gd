class_name SettingsPanel
extends PanelContainer
## Reusable 1-bit pixel Settings modal (Master, Music, SFX, Display, Screen Shake)
## with persistent ConfigFile storage and World 1/2/3 theme support.

signal closed

const BAR_STEPS := 10
const PIP_W := 7.0
const PIP_H := 9.0
const PIP_GAP := 2.0

var _built: bool = false
var _world_index: int = 1
var _title_label: Label = null
var _label_nodes: Array[Label] = []
var _buttons: Array[Button] = []
var _display_row: HBoxContainer = null
var _display_btn: Button = null
var _shake_btn: Button = null
var _reset_btn: Button = null
var _back_btn: Button = null
var _vol_entries: Array[Dictionary] = []

var _fill_color: Color = Color(0.06, 0.06, 0.08, 1.0)
var _empty_color: Color = Color(0.06, 0.06, 0.08, 0.38)
var _last_tick_msec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(236.0, 0.0)
	visible = false
	_build_ui()


func open(world_index: int = 1) -> void:
	if not _built:
		_build_ui()
	apply_world_theme(world_index)
	refresh_values()
	visible = true


func refresh_values() -> void:
	for entry: Dictionary in _vol_entries:
		var val := _get_volume_value(StringName(entry["key"]))
		var steps := roundi(val * float(BAR_STEPS))
		var val_lbl := entry["val_lbl"] as Label
		if val_lbl != null:
			val_lbl.text = "OFF" if steps <= 0 else "%d%%" % (steps * 10)
		var bar := entry["bar"] as Control
		if bar != null:
			bar.queue_redraw()
	if _display_btn != null:
		_display_btn.text = "Fullscreen" if SettingsStore.fullscreen else "Windowed"
	if _shake_btn != null:
		_shake_btn.text = "On" if SettingsStore.screen_shake else "Off"


func apply_world_theme(world_index: int) -> void:
	_world_index = world_index
	if not _built:
		_build_ui()

	var panel_sb := StyleBoxFlat.new()
	panel_sb.content_margin_left = 12.0
	panel_sb.content_margin_right = 12.0
	panel_sb.content_margin_top = 10.0
	panel_sb.content_margin_bottom = 10.0

	var title_col := Color(0.05, 0.05, 0.06, 1.0)
	var text_col := Color(0.10, 0.10, 0.12, 1.0)
	if world_index == 2:
		panel_sb.bg_color = Color("#1A1114")
		panel_sb.border_color = Color("#C82841")
		panel_sb.set_border_width_all(2)
		panel_sb.shadow_color = Color(0.05, 0.02, 0.03, 0.95)
		panel_sb.shadow_size = 2
		panel_sb.shadow_offset = Vector2(3.0, 3.0)
		title_col = Color("#FF4D6D")
		text_col = Color("#F4F1EA")
		_fill_color = Color("#FF4D6D")
		_empty_color = Color(0.9569, 0.9451, 0.9176, 0.42)
	elif world_index == 3:
		panel_sb.bg_color = Color("#050508")
		panel_sb.border_color = Color("#F4F1EA")
		panel_sb.set_border_width_all(1)
		panel_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.95)
		panel_sb.shadow_size = 2
		panel_sb.shadow_offset = Vector2(3.0, 3.0)
		title_col = Color("#FFD166")
		text_col = Color("#F4F1EA")
		_fill_color = Color("#FFD166")
		_empty_color = Color(0.9569, 0.9451, 0.9176, 0.42)
	else:
		panel_sb.bg_color = Color(0.97, 0.955, 0.915, 0.98)
		panel_sb.border_color = Color(0.06, 0.06, 0.08, 1.0)
		panel_sb.set_border_width_all(2)
		panel_sb.shadow_color = Color(0.06, 0.06, 0.08, 0.9)
		panel_sb.shadow_size = 1
		panel_sb.shadow_offset = Vector2(3.0, 3.0)
		_fill_color = Color(0.06, 0.06, 0.08, 1.0)
		_empty_color = Color(0.06, 0.06, 0.08, 0.38)

	add_theme_stylebox_override("panel", panel_sb)
	if _title_label != null:
		_title_label.add_theme_color_override("font_color", title_col)
	for lbl: Label in _label_nodes:
		if is_instance_valid(lbl):
			lbl.add_theme_color_override("font_color", text_col)
	for btn: Button in _buttons:
		if is_instance_valid(btn):
			_style_button(btn, world_index)
	refresh_values()


func _build_ui() -> void:
	if _built:
		return
	_built = true

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "Settings"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(_title_label)

	vbox.add_child(_make_volume_row(&"master", "Master"))
	vbox.add_child(_make_volume_row(&"music", "Music"))
	vbox.add_child(_make_volume_row(&"sfx", "SFX"))

	if not OS.has_feature("web"):
		_display_row = HBoxContainer.new()
		_display_row.add_theme_constant_override("separation", 6)
		var disp_lbl := Label.new()
		disp_lbl.text = "Display"
		disp_lbl.custom_minimum_size = Vector2(74.0, 0.0)
		disp_lbl.add_theme_font_size_override("font_size", 11)
		_label_nodes.append(disp_lbl)
		_display_row.add_child(disp_lbl)

		_display_btn = Button.new()
		_display_btn.focus_mode = Control.FOCUS_NONE
		_display_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_display_btn.add_theme_font_size_override("font_size", 11)
		_display_btn.pressed.connect(func() -> void:
			SettingsStore.fullscreen = not SettingsStore.fullscreen
			SettingsStore.apply_display()
			SettingsStore.save()
			refresh_values()
			_play_click()
		)
		_hook_button_sfx(_display_btn)
		_buttons.append(_display_btn)
		_display_row.add_child(_display_btn)
		vbox.add_child(_display_row)

	var shake_row := HBoxContainer.new()
	shake_row.add_theme_constant_override("separation", 6)
	var shake_lbl := Label.new()
	shake_lbl.text = "Screen Shake"
	shake_lbl.custom_minimum_size = Vector2(74.0, 0.0)
	shake_lbl.add_theme_font_size_override("font_size", 11)
	_label_nodes.append(shake_lbl)
	shake_row.add_child(shake_lbl)

	_shake_btn = Button.new()
	_shake_btn.focus_mode = Control.FOCUS_NONE
	_shake_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shake_btn.add_theme_font_size_override("font_size", 11)
	_shake_btn.pressed.connect(func() -> void:
		SettingsStore.screen_shake = not SettingsStore.screen_shake
		SettingsStore.save()
		refresh_values()
		_play_click()
	)
	_hook_button_sfx(_shake_btn)
	_buttons.append(_shake_btn)
	shake_row.add_child(_shake_btn)
	vbox.add_child(shake_row)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 6)
	vbox.add_child(footer)

	_reset_btn = Button.new()
	_reset_btn.text = "Reset"
	_reset_btn.focus_mode = Control.FOCUS_NONE
	_reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reset_btn.add_theme_font_size_override("font_size", 11)
	_reset_btn.pressed.connect(func() -> void:
		SettingsStore.reset_defaults()
		refresh_values()
		_play_click()
	)
	_hook_button_sfx(_reset_btn)
	_buttons.append(_reset_btn)
	footer.add_child(_reset_btn)

	_back_btn = Button.new()
	_back_btn.text = "Back"
	_back_btn.focus_mode = Control.FOCUS_NONE
	_back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back_btn.add_theme_font_size_override("font_size", 11)
	_back_btn.pressed.connect(func() -> void:
		_play_click()
		closed.emit()
	)
	_hook_button_sfx(_back_btn)
	_buttons.append(_back_btn)
	footer.add_child(_back_btn)


func _make_volume_row(key: StringName, label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(58.0, 0.0)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	_label_nodes.append(lbl)
	row.add_child(lbl)

	var bar := Control.new()
	bar.custom_minimum_size = Vector2(float(BAR_STEPS) * (PIP_W + PIP_GAP), 14.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.add_child(bar)

	var val_lbl := Label.new()
	val_lbl.text = "100%"
	val_lbl.custom_minimum_size = Vector2(30.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val_lbl.add_theme_font_size_override("font_size", 10)
	_label_nodes.append(val_lbl)
	row.add_child(val_lbl)

	var entry := {
		"key": key,
		"bar": bar,
		"val_lbl": val_lbl,
		"dragging": false,
	}
	_vol_entries.append(entry)

	bar.draw.connect(func() -> void:
		_draw_volume_bar(bar, key)
	)
	bar.gui_input.connect(func(event: InputEvent) -> void:
		_on_volume_bar_input(event, entry)
	)
	return row


func _draw_volume_bar(bar: Control, key: StringName) -> void:
	var active_steps := roundi(_get_volume_value(key) * float(BAR_STEPS))
	var total_w := float(BAR_STEPS) * PIP_W + float(BAR_STEPS - 1) * PIP_GAP
	var start_x := maxf(0.0, (bar.size.x - total_w) * 0.5)
	var y := (bar.size.y - PIP_H) * 0.5
	for i in range(BAR_STEPS):
		var px := start_x + float(i) * (PIP_W + PIP_GAP)
		var rect := Rect2(Vector2(px, y), Vector2(PIP_W, PIP_H))
		if i < active_steps:
			bar.draw_rect(rect, _fill_color, true)
		else:
			bar.draw_rect(rect, _empty_color, false, 1.0)


func _on_volume_bar_input(event: InputEvent, entry: Dictionary) -> void:
	var bar := entry["bar"] as Control
	var key := StringName(entry["key"])
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			entry["dragging"] = true
			_apply_bar_pointer_x(bar, key, mb.position.x, true)
		else:
			entry["dragging"] = false
			SettingsStore.save()
		return
	var mm := event as InputEventMouseMotion
	if mm != null and bool(entry["dragging"]):
		_apply_bar_pointer_x(bar, key, mm.position.x, false)


func _apply_bar_pointer_x(bar: Control, key: StringName, local_x: float, force_sound: bool) -> void:
	var total_w := float(BAR_STEPS) * PIP_W + float(BAR_STEPS - 1) * PIP_GAP
	var start_x := maxf(0.0, (bar.size.x - total_w) * 0.5)
	var rel_x := local_x - start_x
	var next_step: int = 0
	if rel_x > 4.0:
		next_step = clampi(ceili(((rel_x - 4.0) / maxf(1.0, total_w - 4.0)) * float(BAR_STEPS)), 1, BAR_STEPS)
	var prev_step := roundi(_get_volume_value(key) * float(BAR_STEPS))
	_set_volume_value(key, float(next_step) / float(BAR_STEPS))
	SettingsStore.apply_audio()
	refresh_values()
	if force_sound or next_step != prev_step:
		var now := Time.get_ticks_msec()
		if force_sound or now - _last_tick_msec >= 55:
			_last_tick_msec = now
			_play_click()


func _get_volume_value(key: StringName) -> float:
	if key == &"master":
		return SettingsStore.master_volume
	if key == &"music":
		return SettingsStore.music_volume
	return SettingsStore.sfx_volume


func _set_volume_value(key: StringName, val: float) -> void:
	var clamped := clampf(val, 0.0, 1.0)
	if key == &"master":
		SettingsStore.master_volume = clamped
	elif key == &"music":
		SettingsStore.music_volume = clamped
	else:
		SettingsStore.sfx_volume = clamped


func _style_button(btn: Button, world_index: int) -> void:
	if world_index == 2:
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color("#261217")
		normal.border_color = Color("#C82841")
		normal.set_border_width_all(2)
		normal.content_margin_left = 6.0
		normal.content_margin_right = 6.0
		normal.content_margin_top = 3.0
		normal.content_margin_bottom = 3.0
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color("#471522")
		hover.border_color = Color("#FF4D6D")
		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = Color("#14090C")
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("focus", hover)
		btn.add_theme_stylebox_override("pressed", pressed)
		for ck in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			btn.add_theme_color_override(ck, Color("#F4F1EA"))
	elif world_index == 3:
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color("#0C0B10")
		normal.border_color = Color("#F4F1EA")
		normal.set_border_width_all(1)
		normal.content_margin_left = 6.0
		normal.content_margin_right = 6.0
		normal.content_margin_top = 3.0
		normal.content_margin_bottom = 3.0
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color("#1E1A2B")
		hover.border_color = Color("#FFD166")
		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = Color("#050508")
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("focus", hover)
		btn.add_theme_stylebox_override("pressed", pressed)
		btn.add_theme_color_override("font_color", Color("#F4F1EA"))
		btn.add_theme_color_override("font_hover_color", Color("#F4F1EA"))
		btn.add_theme_color_override("font_focus_color", Color("#F4F1EA"))
		btn.add_theme_color_override("font_pressed_color", Color("#FFD166"))
	else:
		for sb_key in ["normal", "hover", "focus", "pressed"]:
			btn.remove_theme_stylebox_override(sb_key)
		for ck in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			btn.remove_theme_color_override(ck)


func _hook_button_sfx(btn: Button) -> void:
	btn.mouse_entered.connect(func() -> void:
		if not btn.disabled and EventBus != null:
			EventBus.sfx_requested.emit(&"ui_hover")
	)


func _play_click() -> void:
	if EventBus != null:
		EventBus.sfx_requested.emit(&"ui_click")
