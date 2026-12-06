class_name StatPreviewPanel
extends PanelContainer
## Self-contained UI panel displaying active petak stats, active subpixel pattern
## sprites, global buffs, and deployed army live inspection.

signal deploy_pressed
signal repair_scars_pressed
signal edit_army_pressed(army: ArmyEntity)
signal recycle_army_pressed(army: ArmyEntity)

@onready var vbox: VBoxContainer = $VBox
@onready var role_label: Label = $VBox/RoleLabel
@onready var recalled_warning_label: Label = $VBox/RecalledWarningLabel
@onready var stats_label: Label = $VBox/StatsLabel
@onready var subpixel_label: Label = $VBox/SubpixelLabel
@onready var subpixel_buffs_list: VBoxContainer = $VBox/SubpixelBuffsList
@onready var buff_effects_label: Label = $VBox/BuffEffectsLabel
@onready var deploy_hint_label: Label = $VBox/DeployHintLabel
@onready var deploy_button: Button = $VBox/DeployButton

var _pattern_pop_tween: Tween
var _near_miss_row: HBoxContainer
var _repair_button: Button
var _mirror_badge_label: Label
var _army_actions_box: VBoxContainer
var _edit_army_button: Button
var _recycle_army_button: Button
var _inspected_army: ArmyEntity
var _world2_theme: bool = false
var _world3_theme: bool = false


func set_world3_theme(enabled: bool) -> void:
	_world3_theme = enabled
	_world2_theme = false
	if not _world3_theme:
		return
	var dyn_buttons: Array[Button] = [_repair_button, _edit_army_button, _recycle_army_button, deploy_button]
	for btn: Button in dyn_buttons:
		if btn != null:
			_apply_world3_button_style(btn)
	if _mirror_badge_label != null:
		_mirror_badge_label.add_theme_color_override("font_color", Color("#C77DFF"))
	if _near_miss_row != null and _near_miss_row.get_child_count() > 0:
		var nm_lbl: Label = _near_miss_row.get_child(0) as Label
		if nm_lbl != null:
			nm_lbl.add_theme_color_override("font_color", Color("#FFD166"))


func _apply_world3_button_style(btn: Button) -> void:
	var normal_sb: StyleBoxFlat = StyleBoxFlat.new()
	normal_sb.bg_color = Color("#0C0B10")
	normal_sb.border_color = Color("#F4F1EA")
	normal_sb.set_border_width_all(1)
	normal_sb.content_margin_left = 6.0
	normal_sb.content_margin_right = 6.0
	normal_sb.content_margin_top = 3.0
	normal_sb.content_margin_bottom = 3.0

	var hover_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	hover_sb.bg_color = Color("#1E1A2B")
	hover_sb.border_color = Color("#FFD166")

	var pressed_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	pressed_sb.bg_color = Color("#050508")
	pressed_sb.border_color = Color("#F4F1EA")

	var disabled_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	disabled_sb.bg_color = Color("#08070B")
	disabled_sb.border_color = Color(0.9569, 0.9451, 0.9176, 0.30)

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_color_override("font_color", Color("#F4F1EA"))
	btn.add_theme_color_override("font_hover_color", Color("#F4F1EA"))
	btn.add_theme_color_override("font_focus_color", Color("#F4F1EA"))
	btn.add_theme_color_override("font_pressed_color", Color("#FFD166"))
	btn.add_theme_color_override("font_disabled_color", Color(0.9569, 0.9451, 0.9176, 0.42))


func set_world2_theme(enabled: bool) -> void:
	_world2_theme = enabled
	if not _world2_theme:
		return
	var dyn_buttons: Array[Button] = [_repair_button, _edit_army_button, _recycle_army_button, deploy_button]
	for btn: Button in dyn_buttons:
		if btn != null:
			_apply_world2_button_style(btn)
	if _mirror_badge_label != null:
		_mirror_badge_label.add_theme_color_override("font_color", Color("#FF4D6D"))
	if _near_miss_row != null and _near_miss_row.get_child_count() > 0:
		var nm_lbl: Label = _near_miss_row.get_child(0) as Label
		if nm_lbl != null:
			nm_lbl.add_theme_color_override("font_color", Color("#FF4D6D"))


func _apply_world2_button_style(btn: Button) -> void:
	var normal_sb: StyleBoxFlat = StyleBoxFlat.new()
	normal_sb.bg_color = Color("#261217")
	normal_sb.border_color = Color("#C82841")
	normal_sb.set_border_width_all(2)
	normal_sb.content_margin_left = 6.0
	normal_sb.content_margin_right = 6.0
	normal_sb.content_margin_top = 3.0
	normal_sb.content_margin_bottom = 3.0

	var hover_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	hover_sb.bg_color = Color("#471522")
	hover_sb.border_color = Color("#FF4D6D")

	var pressed_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	pressed_sb.bg_color = Color("#14090C")

	var disabled_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	disabled_sb.bg_color = Color("#181214")
	disabled_sb.border_color = Color(0.55, 0.22, 0.28, 0.55)

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_color_override("font_color", Color("#F4F1EA"))
	btn.add_theme_color_override("font_hover_color", Color("#F4F1EA"))
	btn.add_theme_color_override("font_focus_color", Color("#F4F1EA"))
	btn.add_theme_color_override("font_pressed_color", Color("#F4F1EA"))
	btn.add_theme_color_override("font_disabled_color", Color(0.9569, 0.9451, 0.9176, 0.42))


func _ready() -> void:
	visible = false
	if deploy_button != null:
		deploy_button.pressed.connect(func() -> void: deploy_pressed.emit())

	if vbox != null:
		_near_miss_row = HBoxContainer.new()
		_near_miss_row.visible = false
		_near_miss_row.add_theme_constant_override("separation", 4)
		var nm_lbl := Label.new()
		nm_lbl.text = "1px short:"
		nm_lbl.add_theme_color_override("font_color", Color(0.75, 0.45, 0.05, 1.0))
		nm_lbl.add_theme_font_size_override("font_size", 10)
		nm_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_near_miss_row.add_child(nm_lbl)
		vbox.add_child(_near_miss_row)
		vbox.move_child(_near_miss_row, subpixel_buffs_list.get_index() + 1)

		_mirror_badge_label = Label.new()
		_mirror_badge_label.visible = false
		_mirror_badge_label.text = "Mirror [M]: ON"
		_mirror_badge_label.add_theme_color_override("font_color", Color(0.18, 0.35, 0.65, 1.0))
		_mirror_badge_label.add_theme_font_size_override("font_size", 10)
		vbox.add_child(_mirror_badge_label)
		vbox.move_child(_mirror_badge_label, deploy_hint_label.get_index())

		_repair_button = Button.new()
		_repair_button.visible = false
		_repair_button.focus_mode = Control.FOCUS_NONE
		_repair_button.add_theme_font_size_override("font_size", 11)
		_repair_button.pressed.connect(func() -> void: repair_scars_pressed.emit())
		vbox.add_child(_repair_button)
		vbox.move_child(_repair_button, deploy_button.get_index())

		_army_actions_box = VBoxContainer.new()
		_army_actions_box.visible = false
		_army_actions_box.add_theme_constant_override("separation", 3)
		vbox.add_child(_army_actions_box)

		_edit_army_button = Button.new()
		_edit_army_button.focus_mode = Control.FOCUS_NONE
		_edit_army_button.text = "Edit in Plot"
		_edit_army_button.add_theme_font_size_override("font_size", 11)
		_edit_army_button.pressed.connect(func() -> void:
			if is_instance_valid(_inspected_army):
				edit_army_pressed.emit(_inspected_army)
		)
		_army_actions_box.add_child(_edit_army_button)

		_recycle_army_button = Button.new()
		_recycle_army_button.focus_mode = Control.FOCUS_NONE
		_recycle_army_button.text = "Recycle (+0 Ink)"
		_recycle_army_button.add_theme_font_size_override("font_size", 11)
		_recycle_army_button.pressed.connect(func() -> void:
			if is_instance_valid(_inspected_army):
				recycle_army_pressed.emit(_inspected_army)
		)
		_army_actions_box.add_child(_recycle_army_button)


func show_petak(
	petak: PetakPlot,
	stats: Dictionary,
	active_subpixel_buffs: Array = [],
	already_deployed: bool = false,
	has_recalled_cells: bool = false,
	missing_host_warning: bool = false,
	active_buff_labels: PackedStringArray = PackedStringArray(),
	near_miss_patterns: Array[PatternDef] = [],
	mirror_draw_on: bool = false,
	pixel_ink_cost: int = 1
) -> void:
	_inspected_army = null
	if _army_actions_box != null:
		_army_actions_box.visible = false
	if petak == null:
		visible = false
		return

	visible = true
	var title := petak.role_def.display_name if petak.role_def != null else String(petak.petak_id)
	if not petak.custom_local_cells.is_empty():
		role_label.text = "%s (%d slots)" % [title, petak.get_allowed_local_cells().size()]
	else:
		role_label.text = "%s (%dx%d)" % [title, petak.grid_size.x, petak.grid_size.y]

	var scar_count := petak.get_scar_local_cells().size() if petak.has_method("get_scar_local_cells") else 0
	if missing_host_warning:
		recalled_warning_label.text = "Needs an untethered host army!"
		recalled_warning_label.visible = true
	elif scar_count > 0:
		recalled_warning_label.text = "Scarred (%d px): draw red tiles to repair (1 Ink)" % scar_count
		recalled_warning_label.visible = true
	elif has_recalled_cells:
		recalled_warning_label.text = "Deployed pixels won't refund ink"
		recalled_warning_label.visible = true
	else:
		recalled_warning_label.visible = false

	if _repair_button != null:
		if not already_deployed and scar_count > 0:
			_repair_button.text = "Repair Scars (%d Ink)" % scar_count
			_repair_button.visible = true
		else:
			_repair_button.visible = false

	if _mirror_badge_label != null:
		_mirror_badge_label.visible = not already_deployed and mirror_draw_on

	var px := int(stats.get("pixel_count", 0))
	var hp := int(stats.get("max_hp", 0))
	var atk := int(stats.get("atk", 0))
	var spd := roundi(float(stats.get("speed", 0.0)))
	var dr := float(stats.get("damage_reduction", 0.0))
	var hp_str := str(hp)
	if px > 0 and petak.recalled_current_hp >= 0.0:
		var projected := ceili(petak.compute_redeploy_hp(px, float(hp), float(stats.get("hp_per_pixel", 10.0))))
		hp_str = "%d/%d" % [projected, hp]
	var ability := petak.role_def.special_ability_id if petak.role_def != null else &"edge_atk"
	var atk_str := str(atk) if (ability == &"edge_atk" or ability == &"") else "-"
	var arm_str := "  ARM: %d%%" % roundi(dr * 100.0) if dr > 0.005 else ""
	stats_label.text = "PX: %d   HP: %s\nATK: %s  SPD: %d%s" % [px, hp_str, atk_str, spd, arm_str]

	var rid := petak.role_def.id if petak.role_def != null else &""
	_apply_subpixel_buffs(active_subpixel_buffs, rid)
	_apply_near_miss_patterns(near_miss_patterns if not already_deployed else ([] as Array[PatternDef]))
	_apply_buff_labels(active_buff_labels)

	if already_deployed:
		deploy_hint_label.visible = true
		deploy_hint_label.text = "Army deployed! Press [E] near it to edit/recycle."
		deploy_button.visible = false
	elif px > 0:
		deploy_hint_label.visible = false
		deploy_button.text = "[Enter] to deploy"
		deploy_button.disabled = missing_host_warning
		deploy_button.visible = true
	else:
		deploy_hint_label.visible = true
		deploy_hint_label.text = "Draw inside plot (1px = %d Ink)" % maxi(1, pixel_ink_cost)
		deploy_button.visible = false
	call_deferred("_fit_to_content")


func show_deployed_army(
	army: ArmyEntity,
	can_edit: bool,
	active_subpixel_buffs: Array = [],
	active_buff_labels: PackedStringArray = PackedStringArray(),
	recycle_refund: int = 0
) -> void:
	if army == null or not is_instance_valid(army):
		_inspected_army = null
		if _army_actions_box != null:
			_army_actions_box.visible = false
		visible = false
		return

	_inspected_army = army
	visible = true
	var title := army.role_def.display_name if army.role_def != null else String(army.army_id)
	role_label.text = "%s (Deployed)" % title

	if army.is_orphaned_guardian():
		recalled_warning_label.text = "Orphaned: tether [T] to a host"
		recalled_warning_label.visible = true
	else:
		recalled_warning_label.visible = false

	var ability := army.role_def.special_ability_id if army.role_def != null else &"edge_atk"
	var atk_str := str(roundi(army.atk)) if (ability == &"edge_atk" or ability == &"") else "-"
	var arm_str := "  ARM: %d%%" % roundi(army.damage_reduction * 100.0) if army.damage_reduction > 0.005 else ""
	stats_label.text = "PX: %d   HP: %d/%d\nATK: %s  SPD: %d%s" % [
		army.get_pixel_count(),
		ceili(army.current_hp),
		roundi(army.max_hp),
		atk_str,
		roundi(army.move_speed),
		arm_str,
	]

	var rid := army.role_def.id if army.role_def != null else &""
	_apply_subpixel_buffs(active_subpixel_buffs, rid)
	_apply_near_miss_patterns([] as Array[PatternDef])
	if _repair_button != null:
		_repair_button.visible = false
	if _mirror_badge_label != null:
		_mirror_badge_label.visible = false
	_apply_buff_labels(active_buff_labels)
	deploy_hint_label.visible = true
	deploy_hint_label.text = "[L] Lasso  [T] Tether" if can_edit else "[L] Lasso  [T] Tether\nFighting in wave..."
	deploy_button.visible = false
	if _army_actions_box != null:
		_army_actions_box.visible = can_edit
	if _recycle_army_button != null:
		_recycle_army_button.text = "Recycle (+%d Ink)" % recycle_refund
	call_deferred("_fit_to_content")


func _fit_to_content() -> void:
	if not is_inside_tree() or not visible:
		return
	custom_minimum_size = Vector2(160.0, 0.0)
	offset_left = -168.0
	offset_right = -8.0
	offset_top = -8.0
	offset_bottom = -8.0
	reset_size()


func pop_pattern_label() -> void:
	if not visible or not subpixel_buffs_list.visible:
		return
	_run_pattern_pop_tween()


func _apply_subpixel_buffs(subpixel_buffs: Array, role_id: StringName = &"") -> void:
	for child in subpixel_buffs_list.get_children():
		subpixel_buffs_list.remove_child(child)
		child.queue_free()

	if subpixel_buffs.is_empty():
		subpixel_label.text = "Subpixel buff: none"
		var none_col: Color = Color("#F4F1EA") if (_world2_theme or _world3_theme) else Color(0.08, 0.08, 0.1, 1.0)
		subpixel_label.add_theme_color_override("font_color", none_col)
		subpixel_buffs_list.visible = false
		return

	subpixel_label.text = "Subpixel buff:"
	var active_col: Color = Color("#FFD166") if _world3_theme else (Color("#FF4D6D") if _world2_theme else Color(0.1, 0.38, 0.15, 1.0))
	subpixel_label.add_theme_color_override("font_color", active_col)
	subpixel_buffs_list.visible = true

	for item in subpixel_buffs:
		var b: BuffDef = item as BuffDef
		if b == null:
			continue
		var callout: String = b.get_effect_callout_text(role_id)
		if callout.is_empty():
			continue
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)

		var pdef: PatternDef = DataRegistry.get_pattern(b.pattern_id) if DataRegistry != null else null
		if pdef != null:
			var slot: PatternSpriteSlot = PatternSpriteSlot.new()
			slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slot.setup(pdef, 12.0)
			if _world2_theme or _world3_theme:
				slot.set_silhouette_color(Color("#F4F1EA"))
			row.add_child(slot)

		var lbl: Label = Label.new()
		lbl.text = callout
		var callout_col: Color = Color("#F4F1EA") if (_world2_theme or _world3_theme) else Color(0.1, 0.38, 0.15, 1.0)
		lbl.add_theme_color_override("font_color", callout_col)
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		subpixel_buffs_list.add_child(row)


func _apply_near_miss_patterns(patterns: Array[PatternDef]) -> void:
	if _near_miss_row == null:
		return
	for i in range(_near_miss_row.get_child_count() - 1, 0, -1):
		var child := _near_miss_row.get_child(i)
		_near_miss_row.remove_child(child)
		child.queue_free()
	if patterns.is_empty():
		_near_miss_row.visible = false
		return
	for pdef: PatternDef in patterns:
		if pdef == null:
			continue
		var slot := PatternSpriteSlot.new()
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.setup(pdef, 12.0)
		if _world2_theme or _world3_theme:
			slot.set_silhouette_color(Color("#F4F1EA"))
		_near_miss_row.add_child(slot)
	_near_miss_row.visible = _near_miss_row.get_child_count() > 1


func _apply_buff_labels(labels: PackedStringArray) -> void:
	if labels.is_empty():
		buff_effects_label.visible = false
	else:
		buff_effects_label.text = "Global: " + ", ".join(labels)
		buff_effects_label.visible = true


func _run_pattern_pop_tween() -> void:
	await get_tree().process_frame
	if not is_instance_valid(subpixel_label) or not visible or not subpixel_buffs_list.visible:
		return
	subpixel_label.pivot_offset = Vector2(0.0, subpixel_label.size.y * 0.5)
	subpixel_label.scale = Vector2(1.22, 1.22)
	if _pattern_pop_tween != null and _pattern_pop_tween.is_valid():
		_pattern_pop_tween.kill()
	_pattern_pop_tween = create_tween()
	_pattern_pop_tween.tween_property(subpixel_label, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
