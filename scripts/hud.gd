extends CanvasLayer
## Lightweight HUD coordinator delegating to scene-baked StatPreviewPanel,
## BuffShopView, army modals, pause menu, end screen, and dialogue box.

signal dialogue_opened
signal dialogue_closed
signal modal_opened
signal modal_closed
signal deploy_pressed
signal start_wave_pressed
signal retry_pressed
signal next_stage_pressed
signal title_screen_pressed
signal tutorial_stages_pressed
signal army_recall_requested(army: ArmyEntity)
signal army_recycle_confirmed(army: ArmyEntity)
signal buff_purchase_requested(buff: BuffDef, confirmed_overwrite: bool)
signal buff_shop_closed
signal cancel_spell_zone_requested
signal repair_scars_requested

var is_spell_zone_active: Callable

@export var label_prefix: String = "Mode: "
@export var mode_names: PackedStringArray = ["Walk", "Draw", "Erase"]
@export var ink_prefix: String = "Ink: "

@onready var mode_label: Label = $TopLeftBar/ModeBadge/ModeLabel
@onready var ink_label: Label = $TopLeftBar/InkBadge/InkLabel
@onready var hp_label: Label = $TopLeftBar/HPBadge/HPLabel
@onready var wave_label: Label = $TopCenterBar/WaveBadge/WaveLabel
@onready var start_wave_button: Button = $TopCenterBar/StartWaveButton

@onready var stat_preview_panel: StatPreviewPanel = $StatPreviewPanel
@onready var buff_shop_view: BuffShopView = $BuffShopPanel
@onready var wave_intel_panel: WaveIntelPanel = get_node_or_null("WaveIntelPanel") as WaveIntelPanel
@onready var active_buffs_badge: PanelContainer = get_node_or_null("ActiveBuffsBadge") as PanelContainer
@onready var active_buffs_label: Label = get_node_or_null("ActiveBuffsBadge/ActiveBuffsLabel") as Label

@onready var army_action_panel: PanelContainer = $ArmyActionPanel
@onready var army_action_title: Label = $ArmyActionPanel/VBox/TitleLabel
@onready var army_edit_button: Button = $ArmyActionPanel/VBox/EditButton
@onready var army_recycle_button: Button = $ArmyActionPanel/VBox/RecycleButton
@onready var army_cancel_button: Button = $ArmyActionPanel/VBox/CancelButton

@onready var recycle_confirm_panel: PanelContainer = $RecycleConfirmPanel
@onready var recycle_message_label: Label = $RecycleConfirmPanel/VBox/MessageLabel
@onready var recycle_confirm_button: Button = $RecycleConfirmPanel/VBox/Buttons/ConfirmButton
@onready var recycle_cancel_button: Button = $RecycleConfirmPanel/VBox/Buttons/CancelButton

@onready var end_screen_panel: PanelContainer = $EndScreenPanel
@onready var end_title_label: Label = $EndScreenPanel/VBox/TitleLabel
@onready var end_summary_label: Label = $EndScreenPanel/VBox/SummaryLabel
@onready var end_next_button: Button = $EndScreenPanel/VBox/NextStageButton
@onready var end_retry_button: Button = $EndScreenPanel/VBox/RetryButton
@onready var end_tutorial_stages_button: Button = $EndScreenPanel/VBox/TutorialStagesButton

@onready var spell_bar_panel: PanelContainer = $SpellBarPanel
@onready var spell_bar_label: Label = $SpellBarPanel/SpellBarLabel
@onready var pause_panel: PanelContainer = $PausePanel
@onready var pause_resume_button: Button = $PausePanel/VBox/ResumeButton
@onready var pause_restart_button: Button = $PausePanel/VBox/RestartButton
@onready var pause_title_button: Button = $PausePanel/VBox/TitleButton

@onready var _dialogue_panel: PanelContainer = $DialoguePanel
@onready var _speaker_label: Label = $DialoguePanel/VBox/SpeakerLabel
@onready var _body_label: Label = $DialoguePanel/VBox/BodyLabel

var _on_dialogue_closed: Callable
var _dialogue_queue: Array = []
var _selected_army: ArmyEntity
var _pending_refund: int = 0
var _tree_paused_before_dialogue: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dialogue_panel.visible = false
	army_action_panel.visible = false
	recycle_confirm_panel.visible = false
	end_screen_panel.visible = false
	spell_bar_panel.visible = false
	pause_panel.visible = false

	stat_preview_panel.deploy_pressed.connect(func() -> void: deploy_pressed.emit())
	if stat_preview_panel.has_signal("repair_scars_pressed"):
		stat_preview_panel.repair_scars_pressed.connect(func() -> void: repair_scars_requested.emit())
	buff_shop_view.purchase_requested.connect(func(b: BuffDef, ok: bool) -> void: buff_purchase_requested.emit(b, ok))
	buff_shop_view.shop_closed.connect(func() -> void:
		_sync_wave_intel_modal_visibility()
		modal_closed.emit()
		buff_shop_closed.emit()
	)

	start_wave_button.pressed.connect(func() -> void: start_wave_pressed.emit())
	end_next_button.pressed.connect(func() -> void: next_stage_pressed.emit())
	end_retry_button.pressed.connect(func() -> void: retry_pressed.emit())
	end_tutorial_stages_button.pressed.connect(func() -> void: tutorial_stages_pressed.emit())
	pause_resume_button.pressed.connect(toggle_pause)
	pause_restart_button.pressed.connect(func() -> void:
		set_paused(false)
		retry_pressed.emit()
	)
	pause_title_button.pressed.connect(func() -> void:
		set_paused(false)
		title_screen_pressed.emit()
	)
	army_edit_button.pressed.connect(_on_edit_pressed)
	army_recycle_button.pressed.connect(_on_recycle_pressed)
	army_cancel_button.pressed.connect(close_army_modals)
	recycle_confirm_button.pressed.connect(_on_recycle_confirmed_pressed)
	recycle_cancel_button.pressed.connect(close_army_modals)

	if EventBus != null:
		EventBus.ink_changed.connect(func(new_amount: int, _delta: int) -> void:
			set_ink(new_amount)
			buff_shop_view.refresh_affordability(new_amount)
		)
	get_viewport().size_changed.connect(func() -> void:
		if end_screen_panel.visible:
			call_deferred("_fit_end_screen_to_content")
	)
	_sync_wave_intel_modal_visibility()


func _input(event: InputEvent) -> void:
	if _dialogue_panel.visible:
		var mb := event as InputEventMouseButton
		var dismiss: bool = (
			event.is_action_pressed("draw_action")
			or event.is_action_pressed("ui_accept")
			or (mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT)
		)
		if dismiss:
			get_viewport().set_input_as_handled()
			_close_dialogue()
		return

	var key_event := event as InputEventKey
	if (
		key_event != null
		and key_event.pressed
		and not key_event.echo
		and key_event.physical_keycode == KEY_I
		and wave_intel_panel != null
		and wave_intel_panel.visible
		and not pause_panel.visible
		and not buff_shop_view.visible
		and not end_screen_panel.visible
		and not army_action_panel.visible
		and not recycle_confirm_panel.visible
	):
		wave_intel_panel.toggle_collapsed()
		get_viewport().set_input_as_handled()
		return

	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if army_action_panel.visible or recycle_confirm_panel.visible:
		close_army_modals()
	elif buff_shop_view.is_overwrite_open():
		buff_shop_view.cancel_overwrite()
	elif buff_shop_view.visible:
		close_buff_shop()
	elif is_spell_zone_active.is_valid() and is_spell_zone_active.call():
		cancel_spell_zone_requested.emit()
	elif not end_screen_panel.visible:
		toggle_pause()


func toggle_pause() -> void:
	set_paused(not pause_panel.visible)


func set_paused(paused: bool) -> void:
	pause_panel.visible = paused
	get_tree().paused = paused
	_sync_wave_intel_modal_visibility()


func set_mode(mode_index: int, is_slowed: bool = false) -> void:
	if mode_index >= 0 and mode_index < mode_names.size():
		mode_label.text = label_prefix + mode_names[mode_index] + (" (Slow)" if is_slowed else "")


func set_ink(amount: int) -> void:
	ink_label.text = ink_prefix + str(amount)


func set_player_hp(current_hp: float, max_hp: float) -> void:
	hp_label.text = "HP: %d/%d" % [ceili(current_hp), roundi(max_hp)]


func set_wave_ui(phase_name: String, current_wave: int, total_waves: int, can_start: bool) -> void:
	wave_label.text = "%s - Wave %d/%d" % [phase_name, current_wave, total_waves]
	start_wave_button.visible = can_start
	start_wave_button.text = "Start Wave %d" % current_wave


func update_wave_intel(wave_def: WaveDef, wave_num: int, total_waves: int, visible_now: bool) -> void:
	if wave_intel_panel != null:
		wave_intel_panel.update_wave(wave_def, wave_num, total_waves, visible_now)
	_sync_wave_intel_modal_visibility()


func _sync_wave_intel_modal_visibility() -> void:
	if wave_intel_panel == null:
		return
	var blocked: bool = (
		_dialogue_panel.visible
		or buff_shop_view.visible
		or end_screen_panel.visible
		or pause_panel.visible
		or army_action_panel.visible
		or recycle_confirm_panel.visible
	)
	wave_intel_panel.set_suppressed(blocked)


func set_active_buffs_summary(summary: String) -> void:
	if active_buffs_badge == null or active_buffs_label == null:
		return
	if summary.is_empty():
		active_buffs_badge.visible = false
	else:
		active_buffs_label.text = summary
		active_buffs_badge.visible = true


func set_battle_spells_visible(is_battle: bool, cooldowns: Dictionary = {}) -> void:
	spell_bar_panel.visible = is_battle
	if not is_battle:
		return
	var plus_cd := float(cooldowns.get(&"plus_heal", 0.0))
	var bolt_cd := float(cooldowns.get(&"bolt_speed", 0.0))
	var box_cd := float(cooldowns.get(&"box_barricade", 0.0))
	var s_plus := "+ Heal" if plus_cd <= 0.0 else "+ Heal(%.0fs)" % ceilf(plus_cd)
	var s_bolt := "Z Haste" if bolt_cd <= 0.0 else "Z Haste(%.0fs)" % ceilf(bolt_cd)
	var s_box := "[] Box" if box_cd <= 0.0 else "[] Box(%.0fs)" % ceilf(box_cd)
	spell_bar_label.text = "[P] Spell Zone: %s | %s | %s" % [s_plus, s_bolt, s_box]


func show_end_screen(victory: bool, summary: String, has_next_stage: bool = false, is_tutorial: bool = false) -> void:
	close_buff_shop()
	end_title_label.text = "Victory!" if victory else "Defeat"
	end_summary_label.text = summary
	end_next_button.visible = victory and has_next_stage
	end_tutorial_stages_button.visible = victory and is_tutorial
	if is_tutorial:
		end_retry_button.text = "Retry Tutorial"
	else:
		end_retry_button.text = "Play Again (Stage 1)" if (victory and not has_next_stage) else "Retry Stage"
	end_screen_panel.visible = true
	_sync_wave_intel_modal_visibility()
	call_deferred("_fit_end_screen_to_content")
	modal_opened.emit()


func _fit_end_screen_to_content() -> void:
	if not is_instance_valid(end_screen_panel) or not end_screen_panel.visible:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var available_size := (viewport_size - Vector2(24.0, 24.0)).max(Vector2(1.0, 1.0))
	var content_size := end_screen_panel.get_combined_minimum_size()
	content_size.x = clampf(maxf(content_size.x, 220.0), 1.0, available_size.x)
	content_size.y = clampf(content_size.y, 1.0, available_size.y)
	end_screen_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	end_screen_panel.size = content_size
	end_screen_panel.position = (viewport_size - content_size) * 0.5


func show_buff_shop(offers: Array[BuffDef], current_ink: int) -> void:
	buff_shop_view.open_offers(offers, current_ink)
	_sync_wave_intel_modal_visibility()
	modal_opened.emit()


func show_buff_overwrite_confirm(new_buff: BuffDef, old_buff: BuffDef) -> void:
	buff_shop_view.show_overwrite_confirm(new_buff, old_buff)


func close_buff_shop() -> void:
	buff_shop_view.close_shop()
	_sync_wave_intel_modal_visibility()


func update_stat_preview(
	petak: PetakPlot,
	stats: Dictionary,
	active_subpixel_buffs: Array = [],
	already_deployed: bool = false,
	has_recalled_cells: bool = false,
	missing_host_warning: bool = false,
	active_buff_labels: PackedStringArray = PackedStringArray(),
	near_miss_patterns: Array[PatternDef] = [],
	mirror_draw_on: bool = false
) -> void:
	stat_preview_panel.show_petak(
		petak, stats, active_subpixel_buffs,
		already_deployed, has_recalled_cells, missing_host_warning, active_buff_labels,
		near_miss_patterns, mirror_draw_on
	)


func show_deployed_army_preview(
	army: ArmyEntity,
	can_edit: bool,
	active_subpixel_buffs: Array = [],
	active_buff_labels: PackedStringArray = PackedStringArray()
) -> void:
	stat_preview_panel.show_deployed_army(army, can_edit, active_subpixel_buffs, active_buff_labels)


func pop_pattern_label() -> void:
	stat_preview_panel.pop_pattern_label()


func show_army_actions(army: ArmyEntity, recycle_refund: int) -> void:
	if army == null or not is_instance_valid(army):
		return
	_selected_army = army
	_pending_refund = recycle_refund
	var role_name := army.role_def.display_name if army.role_def != null else String(army.army_id)
	army_action_title.text = "%s (%d px)" % [role_name, army.get_pixel_count()]
	army_recycle_button.text = "Recycle (+%d Ink)" % recycle_refund
	recycle_confirm_panel.visible = false
	army_action_panel.visible = true
	_sync_wave_intel_modal_visibility()
	modal_opened.emit()


func close_army_modals() -> void:
	var was_open := army_action_panel.visible or recycle_confirm_panel.visible
	army_action_panel.visible = false
	recycle_confirm_panel.visible = false
	_selected_army = null
	_sync_wave_intel_modal_visibility()
	if was_open:
		modal_closed.emit()


func show_dialogue(speaker: String, text: String, on_closed: Callable = Callable()) -> void:
	_dialogue_queue.clear()
	_display_dialogue_line(speaker, text, on_closed)


## Displays multi-line scripted dialogue sequentially before resuming gameplay (N-03).
func show_dialogue_sequence(lines: Array, on_finished: Callable = Callable()) -> void:
	if lines.is_empty():
		if on_finished.is_valid():
			on_finished.call()
		return
	_dialogue_queue = lines.duplicate()
	var first: Dictionary = _dialogue_queue.pop_front()
	_display_dialogue_line(String(first.get("speaker", "")), String(first.get("text", "")), on_finished)


func _display_dialogue_line(speaker: String, text: String, on_closed: Callable) -> void:
	if not _dialogue_panel.visible:
		_tree_paused_before_dialogue = get_tree().paused
		get_tree().paused = true
	_on_dialogue_closed = on_closed
	_speaker_label.text = speaker
	_body_label.text = text
	_dialogue_panel.visible = true
	_sync_wave_intel_modal_visibility()
	dialogue_opened.emit()


func _on_edit_pressed() -> void:
	var army := _selected_army
	close_army_modals()
	if army != null and is_instance_valid(army):
		army_recall_requested.emit(army)


func _on_recycle_pressed() -> void:
	if _selected_army == null or not is_instance_valid(_selected_army):
		close_army_modals()
		return
	var role_name := _selected_army.role_def.display_name if _selected_army.role_def != null else String(_selected_army.army_id)
	var msg := "Recycle %s (%d px) for +%d Ink?" % [role_name, _selected_army.get_pixel_count(), _pending_refund]
	if _selected_army.tethered_partner != null and is_instance_valid(_selected_army.tethered_partner) and _selected_army.tethered_partner.is_guardian_role():
		msg += "\nWarning: Will orphan your Guardian!"
	recycle_message_label.text = msg
	army_action_panel.visible = false
	recycle_confirm_panel.visible = true


func _on_recycle_confirmed_pressed() -> void:
	var army := _selected_army
	close_army_modals()
	if army != null and is_instance_valid(army):
		army_recycle_confirmed.emit(army)


func _close_dialogue() -> void:
	if not _dialogue_panel.visible:
		return
	if not _dialogue_queue.is_empty():
		var next_line: Dictionary = _dialogue_queue.pop_front()
		_speaker_label.text = String(next_line.get("speaker", ""))
		_body_label.text = String(next_line.get("text", ""))
		return
	_dialogue_panel.visible = false
	_sync_wave_intel_modal_visibility()
	get_tree().paused = _tree_paused_before_dialogue
	var cb := _on_dialogue_closed
	_on_dialogue_closed = Callable()
	dialogue_closed.emit()
	if cb.is_valid():
		cb.call()
