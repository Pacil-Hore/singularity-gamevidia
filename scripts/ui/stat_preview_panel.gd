class_name StatPreviewPanel
extends PanelContainer
## Self-contained UI panel displaying active petak stats, patterns, buffs,
## near-miss hint, and deployed army live inspection.

signal deploy_pressed

@onready var role_label: Label = $VBox/RoleLabel
@onready var recalled_warning_label: Label = $VBox/RecalledWarningLabel
@onready var stats_label: Label = $VBox/StatsLabel
@onready var patterns_label: Label = $VBox/PatternsLabel
@onready var buff_effects_label: Label = $VBox/BuffEffectsLabel
@onready var near_miss_label: Label = $VBox/NearMissLabel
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
	found_patterns: Array[StringName],
	near_misses: Dictionary,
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
	elif has_recalled_cells:
		recalled_warning_label.text = "Deployed pixels won't refund ink"
		recalled_warning_label.visible = true
	else:
		recalled_warning_label.visible = false

	var px := int(stats.get("pixel_count", 0))
	var hp := int(stats.get("max_hp", 0))
	var atk := int(stats.get("atk", 0))
	var spd := roundi(float(stats.get("speed", 0.0)))
	stats_label.text = "PX: %d   HP: %d\nATK: %d  SPD: %d" % [px, hp, atk, spd]

	_apply_patterns_text(found_patterns)
	_apply_buff_labels(active_buff_labels)

	if near_misses.is_empty():
		near_miss_label.visible = false
	else:
		near_miss_label.text = "1px short! (check blink)"
		near_miss_label.visible = true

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
	stats_label.text = "PX: %d   HP: %d/%d\nATK: %s  SPD: %d" % [
		army.get_pixel_count(),
		ceili(army.current_hp),
		roundi(army.max_hp),
		atk_str,
		roundi(army.move_speed),
	]

	_apply_patterns_text(army.active_patterns)
	_apply_buff_labels(active_buff_labels)
	near_miss_label.visible = false
	deploy_hint_label.visible = true
	deploy_hint_label.text = "[L] Lasso  [T] Tether\n[E] Edit / Recycle" if can_edit else "[L] Lasso  [T] Tether\nFighting in wave..."
	deploy_button.visible = false


func pop_pattern_label() -> void:
	if not visible:
		return
	_run_pattern_pop_tween()


func _apply_patterns_text(pattern_ids: Array[StringName]) -> void:
	if pattern_ids.is_empty():
		patterns_label.text = "Patterns: none"
		patterns_label.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1, 1.0))
		return
	var names: PackedStringArray = []
	for pid: StringName in pattern_ids:
		var pdef := DataRegistry.get_pattern(pid) if DataRegistry != null else null
		names.append(pdef.display_name if pdef != null and not pdef.display_name.is_empty() else String(pid))
	patterns_label.text = "Patterns: " + ", ".join(names)
	patterns_label.add_theme_color_override("font_color", Color(0.1, 0.38, 0.15, 1.0))


func _apply_buff_labels(labels: PackedStringArray) -> void:
	if labels.is_empty():
		buff_effects_label.visible = false
	else:
		buff_effects_label.text = "Buffs: " + ", ".join(labels)
		buff_effects_label.visible = true


func _run_pattern_pop_tween() -> void:
	await get_tree().process_frame
	if not is_instance_valid(patterns_label) or not visible or patterns_label.text == "Patterns: none":
		return
	patterns_label.pivot_offset = Vector2(0.0, patterns_label.size.y * 0.5)
	patterns_label.scale = Vector2(1.28, 1.28)
	if _pattern_pop_tween != null and _pattern_pop_tween.is_valid():
		_pattern_pop_tween.kill()
	_pattern_pop_tween = create_tween()
	_pattern_pop_tween.tween_property(patterns_label, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
