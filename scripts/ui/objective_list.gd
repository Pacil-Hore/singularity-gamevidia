class_name ObjectiveList
extends PanelContainer
## L-07: short checklist under the top-left HUD so the player always knows the
## next step, even after the tutorial dialogue is dismissed. Level decides the
## items each frame; this only redraws when they change.

const DONE_COLOR := Color(0.45, 0.45, 0.48, 1.0)
const TODO_COLOR := Color(0.08, 0.08, 0.1, 1.0)
const NOTE_COLOR := Color(0.18, 0.24, 0.36, 1.0)

var _vbox: VBoxContainer
var _last_key: String = ""
var _world2_theme: bool = false
var _world3_theme: bool = false


func set_world2_theme(enabled: bool) -> void:
	if _world2_theme == enabled:
		return
	_world2_theme = enabled
	_world3_theme = false
	_last_key = ""


func set_world3_theme(enabled: bool) -> void:
	if _world3_theme == enabled:
		return
	_world3_theme = enabled
	_world2_theme = false
	_last_key = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_vbox = VBoxContainer.new()
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_theme_constant_override("separation", 0)
	add_child(_vbox)
	visible = false


## items: Array of { "text": String, "done": bool } for a checkbox line, or
## { "text": String, "note": true } for a plain hint line. Empty hides the list.
func set_items(items: Array) -> void:
	var key := JSON.stringify(items)
	if key == _last_key:
		return
	_last_key = key
	for child in _vbox.get_children():
		child.queue_free()
	visible = not items.is_empty()
	for item: Dictionary in items:
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 9)
		var text: String = String(item.get("text", ""))
		var note_col: Color = NOTE_COLOR
		var done_col: Color = DONE_COLOR
		var todo_col: Color = TODO_COLOR
		if _world3_theme:
			note_col = Color("#C77DFF")
			done_col = Color(0.9569, 0.9451, 0.9176, 0.48)
			todo_col = Color("#F4F1EA")
		elif _world2_theme:
			note_col = Color("#FF4D6D")
			done_col = Color(0.9569, 0.9451, 0.9176, 0.52)
			todo_col = Color("#F4F1EA")
		if bool(item.get("note", false)):
			lbl.text = text
			lbl.add_theme_color_override("font_color", note_col)
		elif bool(item.get("done", false)):
			lbl.text = "[x] " + text
			lbl.add_theme_color_override("font_color", done_col)
		else:
			lbl.text = "[ ] " + text
			lbl.add_theme_color_override("font_color", todo_col)
		_vbox.add_child(lbl)
