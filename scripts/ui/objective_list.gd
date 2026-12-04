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
		var text := String(item.get("text", ""))
		if bool(item.get("note", false)):
			lbl.text = text
			lbl.add_theme_color_override("font_color", NOTE_COLOR)
		elif bool(item.get("done", false)):
			lbl.text = "[x] " + text
			lbl.add_theme_color_override("font_color", DONE_COLOR)
		else:
			lbl.text = "[ ] " + text
			lbl.add_theme_color_override("font_color", TODO_COLOR)
		_vbox.add_child(lbl)
