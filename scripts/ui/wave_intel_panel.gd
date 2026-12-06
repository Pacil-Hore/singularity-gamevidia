class_name WaveIntelPanel
extends PanelContainer
## Displays incoming wave enemy shapes, counts, gold indicators, and counter hints during Prep/Inter-wave (L-05).

@onready var title_label: Label = $VBox/HeaderRow/TitleLabel
@onready var toggle_button: Button = $VBox/HeaderRow/ToggleButton
@onready var entries_box: VBoxContainer = $VBox/EntriesBox

var _has_data: bool = false
var _suppressed: bool = false
var _collapsed: bool = false
var _world2_theme: bool = false
var _world3_theme: bool = false


func set_world3_theme(enabled: bool) -> void:
	_world3_theme = enabled
	_world2_theme = false
	if _world3_theme:
		var panel_sb: StyleBoxFlat = StyleBoxFlat.new()
		panel_sb.content_margin_left = 7.0
		panel_sb.content_margin_top = 5.0
		panel_sb.content_margin_right = 7.0
		panel_sb.content_margin_bottom = 5.0
		panel_sb.bg_color = Color("#050508")
		panel_sb.border_color = Color("#F4F1EA")
		panel_sb.set_border_width_all(1)
		panel_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.9)
		panel_sb.shadow_size = 1
		panel_sb.shadow_offset = Vector2(2.0, 2.0)
		add_theme_stylebox_override("panel", panel_sb)
		if title_label != null:
			title_label.add_theme_color_override("font_color", Color("#F4F1EA"))
		if toggle_button != null:
			toggle_button.add_theme_color_override("font_color", Color("#F4F1EA"))
			toggle_button.add_theme_color_override("font_hover_color", Color("#FFD166"))


func set_world2_theme(enabled: bool) -> void:
	_world2_theme = enabled
	if _world2_theme:
		var panel_sb: StyleBoxFlat = StyleBoxFlat.new()
		panel_sb.content_margin_left = 7.0
		panel_sb.content_margin_top = 5.0
		panel_sb.content_margin_right = 7.0
		panel_sb.content_margin_bottom = 5.0
		panel_sb.bg_color = Color("#1A1114")
		panel_sb.border_color = Color("#C82841")
		panel_sb.set_border_width_all(2)
		panel_sb.shadow_color = Color("#080406")
		panel_sb.shadow_size = 1
		panel_sb.shadow_offset = Vector2(2.0, 2.0)
		add_theme_stylebox_override("panel", panel_sb)
		if title_label != null:
			title_label.add_theme_color_override("font_color", Color("#FF4D6D"))
		if toggle_button != null:
			toggle_button.add_theme_color_override("font_color", Color("#F4F1EA"))
			toggle_button.add_theme_color_override("font_hover_color", Color("#FF4D6D"))


func _ready() -> void:
	visible = false
	if toggle_button != null:
		toggle_button.pressed.connect(toggle_collapsed)


func toggle_collapsed() -> void:
	set_collapsed(not _collapsed)
	EventBus.sfx_requested.emit(&"wave_intel_toggle")


func set_collapsed(collapsed: bool) -> void:
	_collapsed = collapsed
	_apply_state()


func set_suppressed(suppressed: bool) -> void:
	_suppressed = suppressed
	_apply_state()


func _apply_state() -> void:
	visible = _has_data and not _suppressed
	if entries_box != null:
		entries_box.visible = not _collapsed
	if toggle_button != null:
		toggle_button.text = "+" if _collapsed else "x"
		toggle_button.tooltip_text = "Show next wave [I]" if _collapsed else "Minimize [I]"
	if visible:
		call_deferred("_fit_to_content")


func _fit_to_content() -> void:
	if not is_inside_tree() or not visible:
		return
	var target_w: float = 126.0 if _collapsed else 174.0
	custom_minimum_size = Vector2(target_w, 0.0)
	offset_left = 8.0
	offset_right = 8.0 + target_w
	offset_bottom = -8.0
	offset_top = -8.0
	reset_size()


func update_wave(
	wave_def: WaveDef,
	wave_num: int,
	total_waves: int,
	visible_now: bool,
	world_index: int = 1,
	colossus_def: EnemyDef = null
) -> void:
	if not visible_now or wave_def == null or DataRegistry == null:
		_has_data = false
		_apply_state()
		return

	for child in entries_box.get_children():
		child.queue_free()

	var mult: float = BattleManager.WORLD2_COUNT_MULTIPLIER if world_index >= 2 else 1.0
	var scaled_counts: Array[int] = BattleManager.compute_scaled_entry_counts(wave_def.entries, mult)

	var counts_by_id: Dictionary = {}
	var gold_by_id: Dictionary = {}
	var ordered_ids: Array[StringName] = []
	for idx: int in range(wave_def.entries.size()):
		var entry: WaveSpawnEntry = wave_def.entries[idx]
		if entry == null or entry.enemy_id == &"":
			continue
		if not counts_by_id.has(entry.enemy_id):
			counts_by_id[entry.enemy_id] = 0
			gold_by_id[entry.enemy_id] = false
			ordered_ids.append(entry.enemy_id)
		counts_by_id[entry.enemy_id] = int(counts_by_id[entry.enemy_id]) + scaled_counts[idx]
		if entry.force_gold:
			gold_by_id[entry.enemy_id] = true

	if ordered_ids.is_empty() and colossus_def == null:
		_has_data = false
		_apply_state()
		return

	title_label.text = "Next Wave (%d/%d)" % [wave_num, maxi(1, total_waves)]
	for eid: StringName in ordered_ids:
		var edef := DataRegistry.get_enemy(eid)
		if edef == null:
			continue
		entries_box.add_child(_build_enemy_row(edef, int(counts_by_id[eid]), bool(gold_by_id[eid])))

	if colossus_def != null:
		if colossus_def.counter_hint.is_empty():
			colossus_def.counter_hint = "Jams plots — stand inside + hold [Shift] to purge"
		entries_box.add_child(_build_enemy_row(colossus_def, 1, false))

	_has_data = true
	_apply_state()


func _build_enemy_row(edef: EnemyDef, count: int, has_gold: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)

	var icon := TextureRect.new()
	icon.texture = _bake_thumbnail(edef, has_gold)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.custom_minimum_size = Vector2(18, 18)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)

	var text_col := VBoxContainer.new()
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 1)

	var head: Label = Label.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.text = "%s x%d%s" % [edef.display_name, count, "  *Gold 2x" if has_gold else ""]
	head.add_theme_font_size_override("font_size", 10)
	var is_dark: bool = _world2_theme or _world3_theme
	var default_head_col: Color = Color("#F4F1EA") if is_dark else Color(0.08, 0.08, 0.1, 1.0)
	var gold_head_col: Color = Color("#FFD166") if _world3_theme else (Color(0.98, 0.80, 0.22, 1.0) if _world2_theme else Color(0.68, 0.48, 0.04, 1.0))
	head.add_theme_color_override("font_color", gold_head_col if has_gold else default_head_col)
	text_col.add_child(head)

	if not edef.counter_hint.is_empty():
		var hint: Label = Label.new()
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint.custom_minimum_size = Vector2(126.0, 0.0)
		hint.text = edef.counter_hint
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_font_size_override("font_size", 9)
		var hint_col: Color = Color(0.9569, 0.9451, 0.9176, 0.72) if is_dark else Color(0.28, 0.28, 0.32, 1.0)
		hint.add_theme_color_override("font_color", hint_col)
		text_col.add_child(hint)

	row.add_child(text_col)
	return row


func _bake_thumbnail(edef: EnemyDef, has_gold: bool) -> Texture2D:
	var cells: Array[Vector2i] = edef.pixel_mask
	if cells.is_empty():
		cells = [Vector2i.ZERO]
	var bounds := ShapeUtils.get_bounds(cells)
	var px_size := 4
	var pad := 1 if has_gold else 0
	var w := maxi(4, bounds.size.x * px_size + pad * 2)
	var h := maxi(4, bounds.size.y * px_size + pad * 2)
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	if has_gold:
		var gold := Color(0.95, 0.78, 0.12, 1.0)
		for c: Vector2i in cells:
			var rel := c - bounds.position
			img.fill_rect(Rect2i(rel * px_size, Vector2i(px_size + 2, px_size + 2)), gold)

	for c: Vector2i in cells:
		var rel := c - bounds.position
		img.fill_rect(Rect2i(rel * px_size + Vector2i(pad, pad), Vector2i(px_size, px_size)), edef.visual_color)

	return ImageTexture.create_from_image(img)
