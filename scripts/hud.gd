extends CanvasLayer
## Minimal HUD displaying the active player mode and entity dialogue box.
##
## What to edit in the Inspector (TestLevel.tscn -> HUD / ModeLabel):
## - HUD -> label_prefix, mode_names: Text shown for Walk / Draw / Erase.
## - ModeLabel -> Position, Theme Overrides (Font, Font Size, Colors), or Label Settings.

signal dialogue_opened
signal dialogue_closed

@export var label_prefix: String = "Mode: "
@export var mode_names: PackedStringArray = ["Walk", "Draw", "Erase"]

@onready var mode_label: Label = $ModeLabel

var _dialogue_panel: PanelContainer
var _speaker_label: Label
var _body_label: Label
var _on_dialogue_closed: Callable


func _ready() -> void:
	_build_dialogue_box()


func _input(event: InputEvent) -> void:
	if _dialogue_panel == null or not _dialogue_panel.visible:
		return

	var mb := event as InputEventMouseButton
	var dismiss: bool = (
		event.is_action_pressed("draw_action")
		or event.is_action_pressed("ui_accept")
		or (mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT)
	)
	if dismiss:
		get_viewport().set_input_as_handled()
		_close_dialogue()


func set_mode(mode_index: int) -> void:
	if mode_index >= 0 and mode_index < mode_names.size():
		mode_label.text = label_prefix + mode_names[mode_index]


## Displays a dialogue prompt and invokes on_closed when the player dismisses it.
func show_dialogue(speaker: String, text: String, on_closed: Callable = Callable()) -> void:
	_on_dialogue_closed = on_closed
	_speaker_label.text = speaker
	_body_label.text = text
	_dialogue_panel.visible = true
	dialogue_opened.emit()


func _close_dialogue() -> void:
	if _dialogue_panel == null or not _dialogue_panel.visible:
		return
	_dialogue_panel.visible = false
	var cb := _on_dialogue_closed
	_on_dialogue_closed = Callable()
	dialogue_closed.emit()
	if cb.is_valid():
		cb.call()


func _build_dialogue_box() -> void:
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.visible = false
	_dialogue_panel.anchor_left = 0.5
	_dialogue_panel.anchor_right = 0.5
	_dialogue_panel.anchor_top = 1.0
	_dialogue_panel.anchor_bottom = 1.0
	_dialogue_panel.offset_left = -140.0
	_dialogue_panel.offset_right = 140.0
	_dialogue_panel.offset_top = -74.0
	_dialogue_panel.offset_bottom = -14.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.97, 0.96, 0.93, 0.96)
	style.border_color = Color(0.08, 0.08, 0.1, 1.0)
	style.set_border_width_all(2)
	style.set_content_margin_all(8)
	_dialogue_panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_dialogue_panel.add_child(vbox)

	_speaker_label = Label.new()
	_speaker_label.add_theme_color_override("font_color", Color(0.15, 0.15, 0.18, 1.0))
	_speaker_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_speaker_label)

	_body_label = Label.new()
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_color_override("font_color", Color(0.05, 0.05, 0.06, 1.0))
	_body_label.add_theme_font_size_override("font_size", 14)
	vbox.add_child(_body_label)

	var hint_label := Label.new()
	hint_label.text = "[Space / Click]"
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_label.add_theme_color_override("font_color", Color(0.42, 0.42, 0.46, 1.0))
	hint_label.add_theme_font_size_override("font_size", 10)
	vbox.add_child(hint_label)

	add_child(_dialogue_panel)
