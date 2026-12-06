class_name FloatingText
extends Node2D
## Lightweight floating world-space popup label (with optional editable pattern Sprite2D)
## for buff triggers, proximity callouts, and warnings.

var _container: HBoxContainer
var _label: Label


static func spawn(
	parent: Node,
	world_pos: Vector2,
	text: String,
	color: Color = Color(0.05, 0.05, 0.06, 1.0),
	pattern_def: PatternDef = null
) -> void:
	if parent == null or (text.is_empty() and pattern_def == null):
		return
	var node := FloatingText.new()
	node.global_position = world_pos
	node.z_index = 30
	parent.add_child(node)
	node._setup(text, color, pattern_def)


func _setup(text: String, color: Color, pattern_def: PatternDef = null) -> void:
	var is_dark_world: bool = RunState != null and RunState.current_world_index >= 2
	_container = HBoxContainer.new()
	_container.alignment = BoxContainer.ALIGNMENT_CENTER
	_container.add_theme_constant_override("separation", 4)
	add_child(_container)

	if pattern_def != null:
		var slot := PatternSpriteSlot.new()
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.setup(pattern_def, 12.0)
		if is_dark_world:
			slot.set_silhouette_color(Color("#F4F1EA"))
		_container.add_child(slot)

	var text_col := Color("#F4F1EA") if (is_dark_world and color.get_luminance() < 0.25) else color
	var outline_col := Color(0.03, 0.03, 0.05, 0.95) if is_dark_world else Color(1.0, 1.0, 1.0, 0.95)

	_label = Label.new()
	_label.text = text
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_color", text_col)
	_label.add_theme_color_override("font_outline_color", outline_col)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_font_size_override("font_size", 11)
	_container.add_child(_label)

	_container.reset_size()
	var total_size := _container.get_combined_minimum_size()
	_container.position = Vector2(-total_size.x * 0.5, -total_size.y * 0.5)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "position", position + Vector2(0.0, -22.0), 1.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 1.15).set_delay(0.35)
	tween.finished.connect(queue_free)
