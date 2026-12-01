class_name FloatingText
extends Node2D
## Lightweight floating world-space popup label for buff triggers and warnings.

var _label: Label


static func spawn(parent: Node, world_pos: Vector2, text: String, color: Color = Color(0.05, 0.05, 0.06, 1.0)) -> void:
	if parent == null or text.is_empty():
		return
	var node := FloatingText.new()
	node.global_position = world_pos
	node.z_index = 30
	parent.add_child(node)
	node._setup(text, color)


func _setup(text: String, color: Color) -> void:
	_label = Label.new()
	_label.text = text
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0, 0.95))
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_font_size_override("font_size", 12)
	add_child(_label)
	_label.reset_size()
	_label.position = Vector2(-_label.size.x * 0.5, -_label.size.y * 0.5)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position", position + Vector2(0.0, -22.0), 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 0.95).set_delay(0.25)
	tween.finished.connect(queue_free)
