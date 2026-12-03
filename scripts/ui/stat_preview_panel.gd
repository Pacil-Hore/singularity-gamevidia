class_name StatPreviewPanel
extends PanelContainer
## Self-contained UI panel displaying active petak stats, active subpixel pattern
## sprites, global buffs, and deployed army live inspection.

signal deploy_pressed

@onready var role_label: Label = $VBox/RoleLabel
@onready var recalled_warning_label: Label = $VBox/RecalledWarningLabel
@onready var stats_label: Label = $VBox/StatsLabel
@onready var subpixel_label: Label = $VBox/SubpixelLabel
@onready var subpixel_buffs_list: VBoxContainer = $VBox/SubpixelBuffsList
@onready var buff_effects_label: Label = $VBox/BuffEffectsLabel
@onready var deploy_hint_label: Label = $VBox/DeployHintLabel
@onready var deploy_button: Button = $VBox/DeployButton

var _pattern_pop_tween: Tween


func _ready() -> void:
	visible = false
	if deploy_button != null:
		deploy_button.pressed.connect(func() -> void: deploy_pressed.emit())


func show_petak(
	petak: PetakPlot,
	stats: Dictionary,
	active_subpixel_buffs: Array = [],
	already_deployed: bool = false,
	has_recalled_cells: bool = false,
	missing_host_warning: bool = false,
	active_buff_labels: PackedStringArray = PackedStringArray()
) -> void:
	if petak == null:
		visible = false
		return

	visible = true
	var title := petak.role_def.display_name if petak.role_def != null else String(petak.petak_id)
	if not petak.custom_local_cells.is_empty():
		role_label.text = "%s (%d slots)" % [title, petak.get_allowed_local_cells().size()]
	else:
		role_label.text = "%s (%dx%d)" % [title, petak.grid_size.x, petak.grid_size.y]

	if missing_host_warning:
		recalled_warning_label.text = "Deploy a host army first!"
		recalled_warning_label.visible = true
	elif petak.has_scar_cells():
		recalled_warning_label.text = "Scarred! Draw red tiles to repair (1 Ink)"
		recalled_warning_label.visible = true
	elif has_recalled_cells:
		recalled_warning_label.text = "Deployed pixels won't refund ink"
		recalled_warning_label.visible = true
	else:
		recalled_warning_label.visible = false

	var px := int(stats.get("pixel_count", 0))
	var hp := int(stats.get("max_hp", 0))
	var atk := int(stats.get("atk", 0))
	var spd := roundi(float(stats.get("speed", 0.0)))
	var dr := float(stats.get("damage_reduction", 0.0))
	var hp_str := str(hp)
	if px > 0 and petak.recalled_current_hp >= 0.0:
		var projected := ceili(petak.compute_redeploy_hp(px, float(hp), float(stats.get("hp_per_pixel", 10.0))))
		hp_str = "%d/%d" % [projected, hp]
	var arm_str := "  ARM: %d%%" % roundi(dr * 100.0) if dr > 0.005 else ""
	stats_label.text = "PX: %d   HP: %s\nATK: %d  SPD: %d%s" % [px, hp_str, atk, spd, arm_str]

	var rid := petak.role_def.id if petak.role_def != null else &""
	_apply_subpixel_buffs(active_subpixel_buffs, rid)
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
		deploy_hint_label.text = "Draw inside plot (1px = 1 Ink)"
		deploy_button.visible = false


func show_deployed_army(
	army: ArmyEntity,
	can_edit: bool,
	active_subpixel_buffs: Array = [],
	active_buff_labels: PackedStringArray = PackedStringArray()
) -> void:
	if army == null or not is_instance_valid(army):
		visible = false
		return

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
	_apply_buff_labels(active_buff_labels)
	deploy_hint_label.visible = true
	deploy_hint_label.text = "[L] Lasso  [T] Tether\n[E] Edit / Recycle" if can_edit else "[L] Lasso  [T] Tether\nFighting in wave..."
	deploy_button.visible = false


func pop_pattern_label() -> void:
	if not visible or not subpixel_buffs_list.visible:
		return
	_run_pattern_pop_tween()


func _apply_subpixel_buffs(subpixel_buffs: Array, role_id: StringName = &"") -> void:
	for child in subpixel_buffs_list.get_children():
		child.queue_free()

	if subpixel_buffs.is_empty():
		subpixel_label.text = "Subpixel buff: none"
		subpixel_label.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1, 1.0))
		subpixel_buffs_list.visible = false
		return

	subpixel_label.text = "Subpixel buff:"
	subpixel_label.add_theme_color_override("font_color", Color(0.1, 0.38, 0.15, 1.0))
	subpixel_buffs_list.visible = true

	for item in subpixel_buffs:
		var b := item as BuffDef
		if b == null:
			continue
		var callout := b.get_effect_callout_text(role_id)
		if callout.is_empty():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)

		var pdef := DataRegistry.get_pattern(b.pattern_id) if DataRegistry != null else null
		if pdef != null:
			var slot := PatternSpriteSlot.new()
			slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slot.setup(pdef, 12.0)
			row.add_child(slot)

		var lbl := Label.new()
		lbl.text = callout
		lbl.add_theme_color_override("font_color", Color(0.1, 0.38, 0.15, 1.0))
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		subpixel_buffs_list.add_child(row)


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
