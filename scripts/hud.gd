extends CanvasLayer
## Lightweight HUD coordinator delegating to scene-baked StatPreviewPanel,
## BuffShopView, army modals, pause menu, end screen, and dialogue box.

signal dialogue_opened
signal dialogue_closed
signal modal_opened
signal modal_closed
signal pause_state_changed(is_paused: bool)
signal deploy_pressed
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
signal mode_selected(mode_index: int)
signal roulette_completed(roll: int, law_id: StringName, is_jackpot: bool)

var is_spell_zone_active: Callable

@export var ink_prefix: String = "Ink: "

@onready var mode_switcher: ModeSwitcher = $TopLeftBar/ModeSwitcher
@onready var ink_badge: PanelContainer = $TopRightBar/InkBadge
@onready var ink_label: Label = $TopRightBar/InkBadge/InkLabel
@onready var hp_badge: PanelContainer = $TopRightBar/HPBadge
@onready var hp_heart_icon: TextureRect = $TopRightBar/HPBadge/HBox/HeartIcon
@onready var hp_label: Label = $TopRightBar/HPBadge/HBox/HPLabel
@onready var wave_label: Label = $TopCenterBar/WaveBadge/WaveBannerContent/WaveLabel
@onready var wave_badge: PanelContainer = $TopCenterBar/WaveBadge
@onready var wave_progress_bar: ProgressBar = $TopCenterBar/WaveBadge/WaveBannerContent/WaveProgressBar
@onready var world_label: Label = $TopCenterBar/WorldLabel

@onready var stat_preview_panel: StatPreviewPanel = $StatPreviewPanel
@onready var buff_shop_view: BuffShopView = $BuffShopPanel
@onready var wave_intel_panel: WaveIntelPanel = get_node_or_null("WaveIntelPanel") as WaveIntelPanel
@onready var active_buffs_badge: PanelContainer = get_node_or_null("TopLeftBar/ActiveBuffsBadge") as PanelContainer
@onready var active_buffs_label: Label = get_node_or_null("TopLeftBar/ActiveBuffsBadge/ActiveBuffsLabel") as Label

@onready var recycle_confirm_panel: PanelContainer = $RecycleConfirmPanel
@onready var recycle_message_label: Label = $RecycleConfirmPanel/VBox/MessageLabel
@onready var recycle_confirm_button: Button = $RecycleConfirmPanel/VBox/Buttons/ConfirmButton
@onready var recycle_cancel_button: Button = $RecycleConfirmPanel/VBox/Buttons/CancelButton

@onready var end_screen_panel: PanelContainer = $EndScreenPanel
@onready var end_title_label: Label = $EndScreenPanel/VBox/TitleLabel
@onready var end_subtitle_label: Label = $EndScreenPanel/VBox/SubtitleLabel
@onready var end_summary_label: Label = $EndScreenPanel/VBox/SummaryLabel
@onready var end_next_button: Button = $EndScreenPanel/VBox/NextStageButton
@onready var end_retry_button: Button = $EndScreenPanel/VBox/RetryButton
@onready var end_tutorial_stages_button: Button = $EndScreenPanel/VBox/TutorialStagesButton

@onready var rune_bar_panel: RuneBarPanel = get_node_or_null("SpellBarPanel") as RuneBarPanel
@onready var pause_panel: PanelContainer = $PausePanel
@onready var pause_resume_button: Button = $PausePanel/VBox/ResumeButton
@onready var pause_restart_button: Button = $PausePanel/VBox/RestartButton
@onready var pause_title_button: Button = $PausePanel/VBox/TitleButton

@onready var _dialogue_panel: PanelContainer = $DialoguePanel
@onready var _speaker_label: Label = $DialoguePanel/VBox/SpeakerLabel
@onready var _body_label: Label = $DialoguePanel/VBox/BodyLabel
@onready var _dialogue_hint_label: Label = $DialoguePanel/VBox/HintLabel

var _on_dialogue_closed: Callable
var _dialogue_queue: Array = []
@export_range(10.0, 120.0, 1.0) var dialogue_chars_per_second: float = 42.0
var _dialogue_char_accumulator: float = 0.0
var _selected_army: ArmyEntity
var _pending_refund: int = 0
var _inspected_refund: int = 0
var _is_battle_spells_active: bool = false
var _world2_prep_jitter_enabled: bool = false
var _world2_prep_jitter_active: bool = false
var _world2_prep_jitter_countdown: float = 0.0
var _world2_prep_jitter_remaining: float = 0.0
var _world2_wave_label_base_position: Vector2 = Vector2.ZERO
var _is_world2_theme: bool = false
var _active_world_theme: int = 1
var _world3_mosaic_overlay: Control = null
var _world3_mosaic_timer: float = 0.0
var _world3_mosaic_seed: int = 1
var _roulette_panel: PanelContainer = null
var _roulette_roll_label: Label = null
var _roulette_stats_label: Label = null
var _roulette_law_label: Label = null
var _roulette_jackpot_label: Label = null
var _roulette_prompt_label: Label = null
var _roulette_lever_canvas: Control = null
var _roulette_state: int = 0
var _roulette_timer: float = 0.0
var _roulette_cycle_accum: float = 0.0
var _roulette_lever_progress: float = 0.0
var _roulette_target_roll: int = 5
var _roulette_target_law: StringName = &""
var _roulette_stage_index: int = 1
var _roulette_base_pos: Vector2 = Vector2.ZERO
var _roulette_badge: PanelContainer = null
var _roulette_badge_label: Label = null
var _wave_clear_overlay: Control = null
var _wave_clear_dim: ColorRect = null
var _wave_clear_band: Control = null
var _wave_clear_strip: ColorRect = null
var _wave_clear_top_line: ColorRect = null
var _wave_clear_bot_line: ColorRect = null
var _wave_clear_text_wrap: Control = null
var _wave_clear_title: Label = null
var _wave_clear_tween: Tween = null
var _wave_clear_transition_active: bool = false
var objective_list: ObjectiveList

const WORLD2_PANEL_BG: Color = Color("#1A1114")
const WORLD2_CRIMSON: Color = Color("#C82841")
const WORLD2_TEXT: Color = Color("#F4F1EA")
const WORLD2_HIGHLIGHT: Color = Color("#FF4D6D")

const WORLD3_PANEL_BG: Color = Color("#050508")
const WORLD3_GOLD: Color = Color("#FFD166")
const WORLD3_PURPLE: Color = Color("#9D4EDD")
const WORLD3_LIGHT_PURPLE: Color = Color("#C77DFF")
const WORLD3_CRIMSON: Color = Color("#FF4D6D")
const WORLD3_TEXT: Color = Color("#F4F1EA")
const WORLD3_BTN_BG: Color = Color("#0C0B10")
const WORLD3_BTN_HOVER: Color = Color("#1E1A2B")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dialogue_panel.visible = false
	recycle_confirm_panel.visible = false
	end_screen_panel.visible = false
	if rune_bar_panel != null:
		rune_bar_panel.visible = false
	pause_panel.visible = false

	stat_preview_panel.deploy_pressed.connect(func() -> void: deploy_pressed.emit())
	if stat_preview_panel.has_signal("repair_scars_pressed"):
		stat_preview_panel.repair_scars_pressed.connect(func() -> void: repair_scars_requested.emit())
	stat_preview_panel.edit_army_pressed.connect(func(army: ArmyEntity) -> void:
		if army != null and is_instance_valid(army):
			army_recall_requested.emit(army)
	)
	stat_preview_panel.recycle_army_pressed.connect(func(army: ArmyEntity) -> void:
		show_recycle_confirm(army, _inspected_refund)
	)
	buff_shop_view.purchase_requested.connect(func(b: BuffDef, ok: bool) -> void: buff_purchase_requested.emit(b, ok))
	buff_shop_view.shop_closed.connect(func() -> void:
		_fade_out_shop_dim()
		_sync_wave_intel_modal_visibility()
		modal_closed.emit()
		buff_shop_closed.emit()
	)

	_build_objective_list()
	if hp_heart_icon != null:
		hp_heart_icon.texture = _build_heart_texture()
	if mode_switcher != null:
		mode_switcher.mode_selected.connect(func(mode_index: int) -> void: mode_selected.emit(mode_index))
		mode_switcher.slider_resized.connect(_sync_top_badge_heights)
		call_deferred("_sync_top_badge_heights")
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
	_connect_ui_button_clicks(self)
	_sync_wave_intel_modal_visibility()


func _process(delta: float) -> void:
	_update_world2_prep_jitter(delta)
	_update_roulette_modal(delta)
	if _active_world_theme == 3 and _world3_mosaic_overlay != null:
		_world3_mosaic_timer += delta
		if _world3_mosaic_timer >= 0.30:
			_world3_mosaic_timer = 0.0
			_world3_mosaic_seed += 1
			_world3_mosaic_overlay.queue_redraw()
	if not _dialogue_panel.visible or not _dialogue_is_typing():
		return
	_dialogue_char_accumulator += delta * dialogue_chars_per_second
	var chars_to_reveal := int(_dialogue_char_accumulator)
	if chars_to_reveal <= 0:
		return
	_dialogue_char_accumulator -= float(chars_to_reveal)
	var prev_chars: int = maxi(0, _body_label.visible_characters)
	var next_chars: int = mini(
		prev_chars + chars_to_reveal,
		_body_label.get_total_character_count()
	)
	_body_label.visible_characters = next_chars
	var body_text: String = _body_label.text
	for ci in range(prev_chars, mini(next_chars, body_text.length())):
		var ch: String = body_text.substr(ci, 1)
		if ch != " " and ch != "\n" and ch != "\t":
			EventBus.sfx_requested.emit(&"text_blip")
			break
	if not _dialogue_is_typing():
		_dialogue_hint_label.text = "[Space / Click]"


func _input(event: InputEvent) -> void:
	if _roulette_panel != null and _roulette_panel.visible:
		if _roulette_state == 1:
			var rmb: InputEventMouseButton = event as InputEventMouseButton
			var pull_pressed: bool = (
				event.is_action_pressed("draw_action")
				or event.is_action_pressed("ui_accept")
				or event.is_action_pressed("deploy")
				or (rmb != null and rmb.pressed and rmb.button_index == MOUSE_BUTTON_LEFT)
			)
			if pull_pressed:
				get_viewport().set_input_as_handled()
				_start_roulette_spin()
		else:
			if event is InputEventKey or event is InputEventMouseButton:
				get_viewport().set_input_as_handled()
		return

	if _dialogue_panel.visible:
		var mb := event as InputEventMouseButton
		var dismiss: bool = (
			event.is_action_pressed("draw_action")
			or event.is_action_pressed("ui_accept")
			or (mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT)
		)
		if dismiss:
			get_viewport().set_input_as_handled()
			if _dialogue_is_typing():
				_reveal_dialogue_line()
				return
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
		and not recycle_confirm_panel.visible
	):
		wave_intel_panel.toggle_collapsed()
		get_viewport().set_input_as_handled()
		return

	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if recycle_confirm_panel.visible:
		close_army_modals()
	elif _wave_clear_transition_active:
		return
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
	pause_state_changed.emit(paused)
	_sync_wave_intel_modal_visibility()


func set_mode(mode_index: int, is_slowed: bool = false) -> void:
	if mode_switcher != null:
		mode_switcher.set_mode(mode_index, is_slowed)


## L-07: checklist under the top-left HUD, same badge style.
func _build_objective_list() -> void:
	var top_left_bar := get_node_or_null("TopLeftBar") as Control
	if top_left_bar == null:
		return
	objective_list = ObjectiveList.new()
	if active_buffs_badge != null:
		objective_list.add_theme_stylebox_override("panel", active_buffs_badge.get_theme_stylebox("panel"))
	elif ink_badge != null:
		objective_list.add_theme_stylebox_override("panel", ink_badge.get_theme_stylebox("panel"))
	top_left_bar.add_child(objective_list)
	if mode_switcher != null and mode_switcher.get_parent() == top_left_bar:
		top_left_bar.move_child(objective_list, mode_switcher.get_index() + 1)


func set_objectives(items: Array) -> void:
	if objective_list != null:
		objective_list.set_items(items)


func set_ink(amount: int) -> void:
	ink_label.text = ink_prefix + str(amount)


func set_player_hp(current_hp: float, max_hp: float) -> void:
	hp_label.text = "%d/%d" % [ceili(current_hp), roundi(max_hp)]


func _sync_top_badge_heights() -> void:
	if mode_switcher == null:
		return
	var target_height := mode_switcher.get_slider_panel_height()
	if target_height <= 0.0:
		return
	if hp_badge != null:
		hp_badge.custom_minimum_size.y = target_height
	if ink_badge != null:
		ink_badge.custom_minimum_size.y = target_height


func _build_heart_texture() -> ImageTexture:
	const HEART_ROWS: PackedStringArray = [
		".XX.XX.",
		"XXXXXXX",
		"XXXXXXX",
		".XXXXX.",
		"..XXX..",
		"...X...",
	]
	var w := HEART_ROWS[0].length()
	var h := HEART_ROWS.size()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var col := Color(0.65, 0.12, 0.12, 1.0)
	for y in range(h):
		for x in range(w):
			if HEART_ROWS[y][x] == "X":
				img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func set_wave_ui(
	phase_name: String,
	current_wave: int,
	total_waves: int,
	can_start: bool,
	world_index: int = 1,
	stage_index: int = 1,
	stage_count: int = 3
) -> void:
	if wave_label == null:
		return
	if world_index == 2:
		if can_start:
			wave_label.text = "St@ge %d/%d — Pr3p W@ve %d/%d  |  H0ld [Ent3r]" % [stage_index, stage_count, current_wave, total_waves]
		else:
			if phase_name == "Battle":
				wave_label.text = "St@ge %d/%d — W@ve %d/%d // SURV1VE" % [stage_index, stage_count, current_wave, total_waves]
			else:
				wave_label.text = "St@ge %d/%d — %s W@ve %d/%d" % [stage_index, stage_count, phase_name, current_wave, total_waves]
			reset_wave_start_hold()
		_set_world2_prep_jitter(can_start)
		return
	if world_index == 3:
		if can_start:
			wave_label.text = "ST@GE %d/%d — PR3P W@VE %d/%d  |  H0LD [ENT3R]" % [stage_index, stage_count, current_wave, total_waves]
		else:
			if phase_name == "Battle":
				wave_label.text = "ST@GE %d/%d — W@VE %d/%d // COLL@PSE" % [stage_index, stage_count, current_wave, total_waves]
			else:
				wave_label.text = "ST@GE %d/%d — %s W@VE %d/%d" % [stage_index, stage_count, phase_name.to_upper(), current_wave, total_waves]
			reset_wave_start_hold()
		_set_world2_prep_jitter(false)
		return
	var banner_prefix: String = "Stage %d/%d — " % [stage_index, stage_count]
	if can_start:
		wave_label.text = "%sPrep Wave %d/%d  |  Hold [Enter]" % [banner_prefix, current_wave, total_waves]
	else:
		var phase_text: String = "Wave" if phase_name == "Battle" else "%s Wave" % phase_name
		wave_label.text = "%s%s %d/%d" % [banner_prefix, phase_text, current_wave, total_waves]
		reset_wave_start_hold()
	_set_world2_prep_jitter(false)


func _set_world2_prep_jitter(enabled: bool) -> void:
	if enabled and not _world2_prep_jitter_enabled:
		_world2_prep_jitter_countdown = randf_range(1.5, 3.0)
	elif not enabled and _world2_prep_jitter_enabled and _world2_prep_jitter_active:
		if wave_label != null:
			wave_label.position = _world2_wave_label_base_position
		_world2_prep_jitter_active = false
	_world2_prep_jitter_enabled = enabled


func _update_world2_prep_jitter(delta: float) -> void:
	if not _world2_prep_jitter_enabled or wave_label == null:
		return
	if _world2_prep_jitter_active:
		_world2_prep_jitter_remaining -= delta
		if _world2_prep_jitter_remaining <= 0.0:
			wave_label.position = _world2_wave_label_base_position
			_world2_prep_jitter_active = false
			_world2_prep_jitter_countdown = randf_range(1.5, 3.0)
			return
		var horizontal_offset: float = -1.0 if randf() < 0.5 else 1.0
		wave_label.position.x = _world2_wave_label_base_position.x + horizontal_offset
		return

	_world2_prep_jitter_countdown -= delta
	if _world2_prep_jitter_countdown <= 0.0:
		_world2_prep_jitter_active = true
		_world2_prep_jitter_remaining = 0.12
		_world2_wave_label_base_position = wave_label.position
		var initial_horizontal_offset: float = -1.0 if randf() < 0.5 else 1.0
		wave_label.position.x = _world2_wave_label_base_position.x + initial_horizontal_offset


func set_wave_start_hold_progress(ratio: float) -> void:
	var progress: float = clampf(ratio, 0.0, 1.0)
	wave_progress_bar.value = progress
	if _active_world_theme == 3:
		wave_label.add_theme_color_override(
			"font_color",
			Color("#050508") if progress > 0.0 else WORLD3_TEXT
		)
		return
	if _is_world2_theme:
		wave_label.add_theme_color_override("font_color", WORLD2_TEXT)
		return
	wave_label.add_theme_color_override(
		"font_color",
		Color(0.9569, 0.9451, 0.9176, 1.0) if progress > 0.0 else Color(0.067, 0.067, 0.067, 1.0)
	)


func reset_wave_start_hold() -> void:
	set_wave_start_hold_progress(0.0)


func is_blocking_modal_open() -> bool:
	var roulette_open: bool = _roulette_panel != null and _roulette_panel.visible
	return (
		_wave_clear_transition_active
		or roulette_open
		or _dialogue_panel.visible
		or buff_shop_view.is_any_open()
		or pause_panel.visible
		or end_screen_panel.visible
		or recycle_confirm_panel.visible
	)


func is_wave_clear_transition_active() -> bool:
	return _wave_clear_transition_active


func update_wave_intel(wave_def: WaveDef, wave_num: int, total_waves: int, visible_now: bool) -> void:
	if wave_intel_panel != null:
		wave_intel_panel.update_wave(wave_def, wave_num, total_waves, visible_now)
	_sync_wave_intel_modal_visibility()


func _sync_wave_intel_modal_visibility() -> void:
	var roulette_open: bool = _roulette_panel != null and _roulette_panel.visible
	var blocked: bool = (
		_wave_clear_transition_active
		or roulette_open
		or _dialogue_panel.visible
		or buff_shop_view.is_any_open()
		or end_screen_panel.visible
		or pause_panel.visible
		or recycle_confirm_panel.visible
	)
	if wave_intel_panel != null:
		wave_intel_panel.set_suppressed(blocked)
	if rune_bar_panel != null:
		rune_bar_panel.visible = _is_battle_spells_active and not blocked


func set_active_buffs_summary(summary: String) -> void:
	if active_buffs_badge == null or active_buffs_label == null:
		return
	if summary.is_empty():
		active_buffs_badge.visible = false
	else:
		active_buffs_label.text = summary
		active_buffs_badge.visible = true


func set_battle_spells_visible(is_battle: bool, cooldowns: Dictionary = {}, recognized_spell_id: StringName = &"") -> void:
	_is_battle_spells_active = is_battle
	if rune_bar_panel != null:
		rune_bar_panel.update_state(is_battle, cooldowns, recognized_spell_id)
	_sync_wave_intel_modal_visibility()


func set_world_header(world_index: int) -> void:
	if world_label != null:
		if world_index == 2:
			world_label.text = "W0RLD 2 // D1ST0RT10N"
		elif world_index == 3:
			world_label.text = "W0RLD 3 // S1NGULAR1TY"
		else:
			world_label.text = "World %d" % world_index


func apply_world_theme(world_index: int) -> void:
	_active_world_theme = world_index
	if world_index == 3:
		_apply_world3_theme()
		return
	if world_index != 2:
		return
	_is_world2_theme = true
	var badge_sb: StyleBoxFlat = _make_world2_panel_style(6.0, 2.0)
	var banner_sb: StyleBoxFlat = _make_world2_panel_style(4.0, 2.0)
	if ink_badge != null:
		ink_badge.add_theme_stylebox_override("panel", badge_sb)
	if hp_badge != null:
		hp_badge.add_theme_stylebox_override("panel", badge_sb)
	if active_buffs_badge != null:
		active_buffs_badge.add_theme_stylebox_override("panel", badge_sb)
	if objective_list != null:
		objective_list.add_theme_stylebox_override("panel", badge_sb)
		objective_list.set_world2_theme(true)
	if wave_badge != null:
		wave_badge.add_theme_stylebox_override("panel", banner_sb)
	if wave_progress_bar != null:
		var fill_sb: StyleBoxFlat = StyleBoxFlat.new()
		fill_sb.bg_color = WORLD2_CRIMSON
		wave_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	if ink_label != null:
		ink_label.add_theme_color_override("font_color", WORLD2_TEXT)
	if hp_label != null:
		hp_label.add_theme_color_override("font_color", WORLD2_HIGHLIGHT)
	if active_buffs_label != null:
		active_buffs_label.add_theme_color_override("font_color", WORLD2_HIGHLIGHT)
	if world_label != null:
		world_label.add_theme_color_override("font_color", WORLD2_HIGHLIGHT)
		world_label.add_theme_color_override("font_shadow_color", Color("#111111"))
		world_label.add_theme_constant_override("shadow_offset_x", 1)
		world_label.add_theme_constant_override("shadow_offset_y", 1)
	if wave_label != null:
		wave_label.add_theme_color_override("font_color", WORLD2_TEXT)
	if mode_switcher != null:
		mode_switcher.set_world2_theme(true)
	call_deferred("_sync_top_badge_heights")
	if wave_intel_panel != null:
		wave_intel_panel.set_world2_theme(true)

	var overwrite_panel: Node = get_node_or_null("BuffOverwritePanel")
	var modal_roots: Array[Node] = [
		buff_shop_view,
		overwrite_panel,
		recycle_confirm_panel,
		stat_preview_panel,
		end_screen_panel,
		_dialogue_panel,
		pause_panel,
	]
	for root_node: Node in modal_roots:
		if root_node != null:
			_apply_world2_theme_recursive(root_node)

	if stat_preview_panel != null:
		stat_preview_panel.set_world2_theme(true)
	if buff_shop_view != null:
		buff_shop_view.set_world2_theme(true)
	if rune_bar_panel != null:
		rune_bar_panel.set_world2_theme(true)

	var pause_title: Label = get_node_or_null("PausePanel/VBox/TitleLabel") as Label
	if pause_title != null:
		pause_title.text = "FR0ZEN // PAUS3D"
	if pause_resume_button != null:
		pause_resume_button.text = "Resum3"
	if pause_restart_button != null:
		pause_restart_button.text = "R3start St@ge"
	if pause_title_button != null:
		pause_title_button.text = "Ab@ndon to Title"


func _apply_world2_theme_recursive(node: Node) -> void:
	if (node is PanelContainer or node is Panel) and node != buff_shop_view:
		var ctrl: Control = node as Control
		var is_card: bool = node.name.begins_with("Card")
		var pad_h: float = 5.0 if is_card else 7.0
		var pad_v: float = 4.0 if is_card else 5.0
		ctrl.add_theme_stylebox_override("panel", _make_world2_panel_style(pad_h, pad_v))
	elif node is Button:
		_apply_world2_button_style(node as Button)
	elif node is Label:
		var lbl: Label = node as Label
		var is_header: bool = (
			lbl.name == "TitleLabel"
			or lbl.name == "SpeakerLabel"
			or lbl.name == "NameLabel"
			or lbl.name == "RoleLabel"
			or lbl.name == "SubtitleLabel"
		)
		lbl.add_theme_color_override("font_color", WORLD2_HIGHLIGHT if is_header else WORLD2_TEXT)

	for child: Node in node.get_children():
		_apply_world2_theme_recursive(child)


func _apply_world2_button_style(btn: Button) -> void:
	var normal_sb: StyleBoxFlat = StyleBoxFlat.new()
	normal_sb.bg_color = Color("#261217")
	normal_sb.border_color = WORLD2_CRIMSON
	normal_sb.set_border_width_all(2)
	normal_sb.content_margin_left = 6.0
	normal_sb.content_margin_right = 6.0
	normal_sb.content_margin_top = 3.0
	normal_sb.content_margin_bottom = 3.0

	var hover_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	hover_sb.bg_color = Color("#471522")
	hover_sb.border_color = WORLD2_HIGHLIGHT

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
	btn.add_theme_color_override("font_color", WORLD2_TEXT)
	btn.add_theme_color_override("font_hover_color", WORLD2_TEXT)
	btn.add_theme_color_override("font_focus_color", WORLD2_TEXT)
	btn.add_theme_color_override("font_pressed_color", WORLD2_TEXT)
	btn.add_theme_color_override("font_disabled_color", Color(0.9569, 0.9451, 0.9176, 0.42))


func _make_world2_panel_style(pad_h: float, pad_v: float) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.bg_color = WORLD2_PANEL_BG
	sb.border_color = WORLD2_CRIMSON
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0.05, 0.02, 0.03, 0.92)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(2.0, 2.0)
	return sb


func _apply_world3_theme() -> void:
	_is_world2_theme = false
	var badge_sb: StyleBoxFlat = _make_world3_panel_style(6.0, 2.0)
	var banner_sb: StyleBoxFlat = _make_world3_panel_style(4.0, 2.0)
	if ink_badge != null:
		ink_badge.add_theme_stylebox_override("panel", badge_sb)
	if hp_badge != null:
		hp_badge.add_theme_stylebox_override("panel", badge_sb)
	if active_buffs_badge != null:
		active_buffs_badge.add_theme_stylebox_override("panel", badge_sb)
	if objective_list != null:
		objective_list.add_theme_stylebox_override("panel", badge_sb)
		objective_list.set_world3_theme(true)
	if wave_badge != null:
		wave_badge.add_theme_stylebox_override("panel", banner_sb)
	if wave_progress_bar != null:
		var fill_sb: StyleBoxFlat = StyleBoxFlat.new()
		fill_sb.bg_color = WORLD3_TEXT
		wave_progress_bar.add_theme_stylebox_override("fill", fill_sb)
	if ink_label != null:
		ink_label.add_theme_color_override("font_color", WORLD3_TEXT)
	if hp_label != null:
		hp_label.add_theme_color_override("font_color", WORLD3_CRIMSON)
	if active_buffs_label != null:
		active_buffs_label.add_theme_color_override("font_color", WORLD3_GOLD)
	if world_label != null:
		world_label.add_theme_color_override("font_color", WORLD3_GOLD)
		world_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
		world_label.add_theme_constant_override("shadow_offset_x", 1)
		world_label.add_theme_constant_override("shadow_offset_y", 1)
	if wave_label != null:
		wave_label.add_theme_color_override("font_color", WORLD3_TEXT)
	if mode_switcher != null:
		mode_switcher.set_world3_theme(true)
	call_deferred("_sync_top_badge_heights")
	if wave_intel_panel != null:
		wave_intel_panel.set_world3_theme(true)

	var overwrite_panel: Node = get_node_or_null("BuffOverwritePanel")
	var modal_roots: Array[Node] = [
		buff_shop_view,
		overwrite_panel,
		recycle_confirm_panel,
		stat_preview_panel,
		end_screen_panel,
		_dialogue_panel,
		pause_panel,
	]
	for root_node: Node in modal_roots:
		if root_node != null:
			_apply_world3_theme_recursive(root_node)

	if stat_preview_panel != null:
		stat_preview_panel.set_world3_theme(true)
	if buff_shop_view != null:
		buff_shop_view.set_world3_theme(true)
	if rune_bar_panel != null:
		rune_bar_panel.set_world3_theme(true)

	var pause_title: Label = get_node_or_null("PausePanel/VBox/TitleLabel") as Label
	if pause_title != null:
		pause_title.text = "S1NGULAR1TY FR0ZEN"

	if _world3_mosaic_overlay == null:
		_world3_mosaic_overlay = Control.new()
		_world3_mosaic_overlay.name = "World3MosaicOverlay"
		_world3_mosaic_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_world3_mosaic_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_world3_mosaic_overlay)
		_world3_mosaic_overlay.draw.connect(_draw_world3_hud_mosaic)


func _draw_world3_hud_mosaic() -> void:
	if _world3_mosaic_overlay == null:
		return
	var targets: Array[Control] = [
		ink_badge,
		hp_badge,
		wave_badge,
		objective_list,
		wave_intel_panel,
		stat_preview_panel,
		end_screen_panel,
		_dialogue_panel,
		pause_panel,
	]
	if buff_shop_view != null:
		targets.append_array(buff_shop_view.get_card_panels())
	var colors: Array[Color] = [Color("#050508"), Color("#1A1922"), Color("#3A3845")]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4099 + _world3_mosaic_seed * 23
	for panel: Control in targets:
		if panel == null or not panel.is_visible_in_tree():
			continue
		var r: Rect2 = panel.get_global_rect()
		if r.size.x <= 8.0 or r.size.y <= 8.0:
			continue
		var block_count: int = 8 if r.size.x >= 160.0 else 4
		for i: int in range(block_count):
			var sz: float = 8.0 if (i % 3) == 0 else 4.0
			var edge: int = i % 4
			var px: float = 0.0
			var py: float = 0.0
			if edge == 0:
				px = rng.randf_range(r.position.x - 1.0, r.end.x - sz + 1.0)
				py = r.position.y - sz * 0.5
			elif edge == 1:
				px = rng.randf_range(r.position.x - 1.0, r.end.x - sz + 1.0)
				py = r.end.y - sz * 0.5
			elif edge == 2:
				px = r.position.x - sz * 0.5
				py = rng.randf_range(r.position.y - 1.0, r.end.y - sz + 1.0)
			else:
				px = r.end.x - sz * 0.5
				py = rng.randf_range(r.position.y - 1.0, r.end.y - sz + 1.0)
			var col: Color = colors[rng.randi() % colors.size()]
			_world3_mosaic_overlay.draw_rect(Rect2(Vector2(px, py), Vector2(sz, sz)), col, true)


func _apply_world3_theme_recursive(node: Node) -> void:
	if (node is PanelContainer or node is Panel) and node != buff_shop_view:
		var ctrl: Control = node as Control
		var is_card: bool = node.name.begins_with("Card")
		var pad_h: float = 5.0 if is_card else 7.0
		var pad_v: float = 4.0 if is_card else 5.0
		ctrl.add_theme_stylebox_override("panel", _make_world3_panel_style(pad_h, pad_v))
	elif node is Button:
		_apply_world3_button_style(node as Button)
	elif node is Label:
		var lbl: Label = node as Label
		var is_header: bool = (
			lbl.name == "TitleLabel"
			or lbl.name == "SpeakerLabel"
			or lbl.name == "NameLabel"
			or lbl.name == "RoleLabel"
			or lbl.name == "SubtitleLabel"
		)
		if is_header:
			lbl.add_theme_color_override("font_color", WORLD3_GOLD)
		else:
			lbl.add_theme_color_override("font_color", WORLD3_TEXT)

	for child: Node in node.get_children():
		_apply_world3_theme_recursive(child)


func _apply_world3_button_style(btn: Button) -> void:
	var normal_sb: StyleBoxFlat = StyleBoxFlat.new()
	normal_sb.bg_color = WORLD3_BTN_BG
	normal_sb.border_color = WORLD3_TEXT
	normal_sb.set_border_width_all(1)
	normal_sb.content_margin_left = 6.0
	normal_sb.content_margin_right = 6.0
	normal_sb.content_margin_top = 3.0
	normal_sb.content_margin_bottom = 3.0

	var hover_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	hover_sb.bg_color = WORLD3_BTN_HOVER
	hover_sb.border_color = WORLD3_GOLD

	var pressed_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	pressed_sb.bg_color = Color("#050508")
	pressed_sb.border_color = WORLD3_TEXT

	var disabled_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
	disabled_sb.bg_color = Color("#08070B")
	disabled_sb.border_color = Color(0.9569, 0.9451, 0.9176, 0.30)

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("focus", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_color_override("font_color", WORLD3_TEXT)
	btn.add_theme_color_override("font_hover_color", WORLD3_TEXT)
	btn.add_theme_color_override("font_focus_color", WORLD3_TEXT)
	btn.add_theme_color_override("font_pressed_color", WORLD3_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color(0.9569, 0.9451, 0.9176, 0.42))


func _make_world3_panel_style(pad_h: float, pad_v: float) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.bg_color = WORLD3_PANEL_BG
	sb.border_color = WORLD3_TEXT
	sb.set_border_width_all(1)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.9)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(2.0, 2.0)
	return sb


func open_world3_roulette(target_roll: int, target_law: StringName, stage_index: int) -> void:
	if _roulette_panel == null:
		_build_roulette_modal()
	_roulette_target_roll = clampi(target_roll, 1, 10)
	_roulette_target_law = target_law
	_roulette_stage_index = stage_index
	_roulette_state = 1
	_roulette_timer = 0.0
	_roulette_cycle_accum = 0.0
	_roulette_lever_progress = 0.0

	var title_lbl: Label = _roulette_panel.get_node_or_null("HBox/LeftCol/TitleLabel") as Label
	if title_lbl != null:
		if stage_index == 2:
			title_lbl.text = "DU@L ROULETTE // STAT + LAW"
		elif stage_index >= 3:
			title_lbl.text = "CH@OS ROULETTE // BIMODAL D10"
		else:
			title_lbl.text = "S1NGULAR1TY ROULETTE // D10"
	_roulette_roll_label.text = "[ ? ]"
	_roulette_stats_label.text = "SPD: ???   ATK: ???   HP: ???"
	_roulette_law_label.visible = (stage_index == 2)
	_roulette_law_label.text = "ARENA LAW: [ ??? ]"
	_roulette_jackpot_label.visible = false
	_roulette_prompt_label.text = "PULL THE LEVER [SPACE / ENTER / CLICK]"
	_roulette_prompt_label.visible = true
	if _roulette_lever_canvas != null:
		_roulette_lever_canvas.queue_redraw()

	_roulette_panel.visible = true
	_center_roulette_panel()
	_sync_wave_intel_modal_visibility()
	modal_opened.emit()


func set_roulette_badge(text: String) -> void:
	if text.is_empty():
		if _roulette_badge != null:
			_roulette_badge.visible = false
		return
	if _roulette_badge == null:
		var top_center: VBoxContainer = get_node_or_null("TopCenterBar") as VBoxContainer
		if top_center == null:
			return
		_roulette_badge = PanelContainer.new()
		_roulette_badge.name = "RouletteBadge"
		_roulette_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_roulette_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_roulette_badge.add_theme_stylebox_override("panel", _make_world3_panel_style(6.0, 1.0))
		_roulette_badge_label = Label.new()
		_roulette_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_roulette_badge_label.add_theme_font_size_override("font_size", 9)
		_roulette_badge_label.add_theme_color_override("font_color", WORLD3_GOLD)
		_roulette_badge.add_child(_roulette_badge_label)
		top_center.add_child(_roulette_badge)
	_roulette_badge_label.text = text
	_roulette_badge.visible = true


func _build_roulette_modal() -> void:
	_roulette_panel = PanelContainer.new()
	_roulette_panel.name = "SingularityRoulettePanel"
	_roulette_panel.visible = false
	_roulette_panel.custom_minimum_size = Vector2(286.0, 126.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#050508")
	sb.border_color = Color("#F4F1EA")
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.95)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(4.0, 4.0)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	_roulette_panel.add_theme_stylebox_override("panel", sb)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.name = "HBox"
	hbox.add_theme_constant_override("separation", 10)
	_roulette_panel.add_child(hbox)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.name = "LeftCol"
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 3)
	hbox.add_child(left_col)

	var title_lbl: Label = Label.new()
	title_lbl.name = "TitleLabel"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 11)
	title_lbl.add_theme_color_override("font_color", WORLD3_GOLD)
	left_col.add_child(title_lbl)

	_roulette_roll_label = Label.new()
	_roulette_roll_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roulette_roll_label.add_theme_font_size_override("font_size", 24)
	_roulette_roll_label.add_theme_color_override("font_color", WORLD3_TEXT)
	left_col.add_child(_roulette_roll_label)

	_roulette_stats_label = Label.new()
	_roulette_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roulette_stats_label.add_theme_font_size_override("font_size", 10)
	_roulette_stats_label.add_theme_color_override("font_color", WORLD3_TEXT)
	left_col.add_child(_roulette_stats_label)

	_roulette_law_label = Label.new()
	_roulette_law_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roulette_law_label.add_theme_font_size_override("font_size", 10)
	_roulette_law_label.add_theme_color_override("font_color", WORLD3_LIGHT_PURPLE)
	left_col.add_child(_roulette_law_label)

	_roulette_jackpot_label = Label.new()
	_roulette_jackpot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roulette_jackpot_label.add_theme_font_size_override("font_size", 10)
	_roulette_jackpot_label.add_theme_color_override("font_color", WORLD3_GOLD)
	_roulette_jackpot_label.text = "OVERLOAD JACKPOT: +4 INK"
	_roulette_jackpot_label.visible = false
	left_col.add_child(_roulette_jackpot_label)

	_roulette_prompt_label = Label.new()
	_roulette_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roulette_prompt_label.add_theme_font_size_override("font_size", 9)
	_roulette_prompt_label.add_theme_color_override("font_color", WORLD3_CRIMSON)
	left_col.add_child(_roulette_prompt_label)

	_roulette_lever_canvas = Control.new()
	_roulette_lever_canvas.name = "LeverCanvas"
	_roulette_lever_canvas.custom_minimum_size = Vector2(36.0, 96.0)
	_roulette_lever_canvas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_roulette_lever_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roulette_lever_canvas.draw.connect(_draw_roulette_lever)
	hbox.add_child(_roulette_lever_canvas)

	add_child(_roulette_panel)


func _center_roulette_panel() -> void:
	if _roulette_panel == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var sz: Vector2 = _roulette_panel.get_combined_minimum_size()
	sz.x = maxf(sz.x, 286.0)
	_roulette_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_roulette_panel.size = sz
	_roulette_base_pos = (vp - sz) * 0.5
	_roulette_panel.position = _roulette_base_pos


func _start_roulette_spin() -> void:
	_roulette_state = 2
	_roulette_timer = 0.0
	_roulette_cycle_accum = 0.0
	_roulette_prompt_label.text = "SPINNING..."
	if EventBus != null:
		EventBus.sfx_requested.emit(&"deploy")


func _update_roulette_modal(delta: float) -> void:
	if _roulette_panel == null or not _roulette_panel.visible:
		return
	if _roulette_state == 2:
		_roulette_timer += delta
		var progress: float = clampf(_roulette_timer / 1.1, 0.0, 1.0)
		_roulette_lever_progress = clampf(_roulette_timer / 0.42, 0.0, 1.0)
		if _roulette_lever_canvas != null:
			_roulette_lever_canvas.queue_redraw()

		var amp: float = lerpf(7.0, 4.0, progress)
		_roulette_panel.position = _roulette_base_pos + Vector2(randf_range(-amp, amp), randf_range(-amp, amp))

		_roulette_cycle_accum += delta
		if _roulette_cycle_accum >= 0.06:
			_roulette_cycle_accum = 0.0
			var fake_roll: int = randi_range(1, 10)
			_roulette_roll_label.text = "[ %d ]" % fake_roll
			if _roulette_stage_index == 2:
				var preview_laws: Array[String] = ["GRAVITY WELL", "HYPER-LASSO", "GLASS SINGULARITY"]
				_roulette_law_label.text = "ARENA LAW: %s" % preview_laws[randi() % preview_laws.size()]

		if _roulette_timer >= 1.1:
			_lock_roulette_result()
	elif _roulette_state == 3:
		_roulette_timer += delta
		if _roulette_timer >= 0.9:
			_roulette_state = 0
			_roulette_panel.visible = false
			_roulette_panel.position = _roulette_base_pos
			_sync_wave_intel_modal_visibility()
			modal_closed.emit()
			var is_jp: bool = _roulette_target_roll <= 2 or _roulette_target_roll >= 9
			roulette_completed.emit(_roulette_target_roll, _roulette_target_law, is_jp)


func _lock_roulette_result() -> void:
	_roulette_state = 3
	_roulette_timer = 0.0
	_roulette_lever_progress = 1.0
	_roulette_panel.position = _roulette_base_pos
	if _roulette_lever_canvas != null:
		_roulette_lever_canvas.queue_redraw()

	var t: float = float(_roulette_target_roll - 1) / 9.0
	var spd_m: float = 0.55 + 1.85 * pow(t, 1.25)
	var atk_m: float = 0.65 + 1.95 * pow(1.0 - t, 1.25)
	var hp_m: float = 1.45 - 0.65 * t
	var is_jackpot: bool = _roulette_target_roll <= 2 or _roulette_target_roll >= 9
	_roulette_roll_label.text = "[ %d ]" % _roulette_target_roll
	_roulette_roll_label.add_theme_color_override("font_color", WORLD3_GOLD if is_jackpot else WORLD3_TEXT)
	_roulette_stats_label.text = "%.2fx SPD  |  %.2fx ATK  |  %.2fx HP" % [spd_m, atk_m, hp_m]
	if _roulette_stage_index == 2:
		_roulette_law_label.text = "ARENA LAW: %s" % _format_arena_law_name(_roulette_target_law)
	_roulette_jackpot_label.visible = is_jackpot
	_roulette_prompt_label.text = "LOCKED."


func _format_arena_law_name(law_id: StringName) -> String:
	if law_id == &"gravity_well":
		return "GRAVITY WELL"
	if law_id == &"hyper_lasso":
		return "HYPER-LASSO"
	if law_id == &"glass_singularity":
		return "GLASS SINGULARITY"
	return "NONE"


func _draw_roulette_lever() -> void:
	if _roulette_lever_canvas == null:
		return
	var sz: Vector2 = _roulette_lever_canvas.size
	var cx: float = sz.x * 0.5
	var track_rect: Rect2 = Rect2(Vector2(cx - 5.0, 12.0), Vector2(10.0, sz.y - 24.0))
	_roulette_lever_canvas.draw_rect(track_rect, Color("#1A1922"), true)
	_roulette_lever_canvas.draw_rect(track_rect, WORLD3_TEXT, false, 1.5)

	var top_y: float = 18.0
	var bot_y: float = sz.y - 18.0
	var knob_y: float = lerpf(top_y, bot_y, _roulette_lever_progress)
	var pivot: Vector2 = Vector2(cx, sz.y * 0.5)
	_roulette_lever_canvas.draw_line(pivot, Vector2(cx, knob_y), WORLD3_TEXT, 3.0)
	var knob_col: Color = WORLD3_GOLD if _roulette_lever_progress > 0.5 else WORLD3_CRIMSON
	_roulette_lever_canvas.draw_circle(Vector2(cx, knob_y), 9.0, knob_col)
	_roulette_lever_canvas.draw_arc(Vector2(cx, knob_y), 9.0, 0.0, TAU, 24, WORLD3_TEXT, 1.5, true)


func show_end_screen(
	victory: bool,
	summary: String,
	has_next_stage: bool = false,
	is_tutorial: bool = false,
	true_victory: bool = false
) -> void:
	close_buff_shop()
	if _active_world_theme == 3 and not is_tutorial:
		if victory:
			end_title_label.text = "TRUE VICTORY // CYCLE BROKEN" if true_victory else "V0ID BR3ACHED"
		else:
			end_title_label.text = "C0NSUMED BY V0ID"
	elif _is_world2_theme and not is_tutorial:
		if victory:
			var is_world2_clear: bool = (not has_next_stage) or (RunState != null and RunState.current_stage_index >= 3)
			end_title_label.text = "W0RLD 2 SH@TTERED!" if is_world2_clear else "L@yer Br3ached"
		else:
			end_title_label.text = "ER@SED"
	else:
		end_title_label.text = "TRUE VICTORY!" if true_victory else ("Victory!" if victory else "Defeat")
	end_subtitle_label.visible = false
	end_summary_label.text = summary
	end_next_button.visible = victory and (has_next_stage or true_victory)
	end_tutorial_stages_button.visible = victory and is_tutorial
	end_tutorial_stages_button.text = "Back to Title"
	if RunState != null and victory and not is_tutorial:
		if RunState.current_stage_index >= 3 and RunState.current_world_index < 3:
			if _is_world2_theme:
				end_next_button.text = "D3scend Further (Win +1)"
				end_subtitle_label.text = "W0RLD 2 SH@TTERED!"
			else:
				end_next_button.text = "Return to Menu (Win +1)"
				end_subtitle_label.text = "World %d Cleared!" % RunState.current_world_index
			end_subtitle_label.visible = true
		elif true_victory:
			end_next_button.text = "Begin Anew (Reset Cycle)" if _active_world_theme == 3 else "Return to Title"
			if _active_world_theme == 3:
				end_subtitle_label.text = "The Architect has gone silent. The canvas is yours."
				end_subtitle_label.visible = true
		elif _active_world_theme == 3:
			end_next_button.text = "Next St@ge"
	if is_tutorial:
		end_retry_button.text = "Retry Tutorial"
		end_retry_button.visible = true
	elif _active_world_theme == 3 and true_victory:
		end_retry_button.visible = false
	elif _active_world_theme == 3:
		end_retry_button.text = "Retry St@ge"
		end_retry_button.visible = true
	elif _is_world2_theme:
		end_retry_button.text = "Try Ag@in"
		end_retry_button.visible = true
	else:
		end_retry_button.text = "Retry Stage"
		end_retry_button.visible = true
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
	_cancel_wave_clear_transition()
	_ensure_wave_clear_overlay()
	_wave_clear_overlay.visible = true
	_wave_clear_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_clear_band.visible = false
	_wave_clear_dim.color = Color(0.02, 0.02, 0.04, 0.42)
	buff_shop_view.open_offers(offers, current_ink)
	_sync_wave_intel_modal_visibility()
	modal_opened.emit()


func show_wave_clear_then_shop(offers: Array[BuffDef], current_ink: int) -> void:
	_cancel_wave_clear_transition()
	_ensure_wave_clear_overlay()
	_wave_clear_transition_active = true
	_sync_wave_intel_modal_visibility()
	modal_opened.emit()

	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(480.0, 270.0)
	var band_h := 52.0
	var band_y := (vp.y - band_h) * 0.5

	_wave_clear_overlay.visible = true
	_wave_clear_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_wave_clear_band.visible = true
	_wave_clear_dim.color = Color(0.02, 0.02, 0.04, 0.0)
	_wave_clear_band.position = Vector2(0.0, band_y)
	_wave_clear_band.size = Vector2(vp.x, band_h)
	_wave_clear_strip.position = Vector2.ZERO
	_wave_clear_strip.size = Vector2(vp.x, band_h)
	_wave_clear_strip.pivot_offset = Vector2(vp.x * 0.5, band_h * 0.5)
	_wave_clear_strip.scale = Vector2(1.0, 0.0)

	_apply_wave_clear_theme()

	_wave_clear_top_line.position = Vector2(0.0, 0.0)
	_wave_clear_top_line.size = Vector2(0.0, 2.0)
	_wave_clear_bot_line.position = Vector2(vp.x, band_h - 2.0)
	_wave_clear_bot_line.size = Vector2(0.0, 2.0)

	_wave_clear_text_wrap.size = Vector2(vp.x, band_h)
	_wave_clear_text_wrap.position = Vector2(-vp.x * 0.65, 0.0)
	_wave_clear_text_wrap.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_wave_clear_text_wrap.pivot_offset = Vector2(vp.x * 0.5, band_h * 0.5)
	_wave_clear_text_wrap.scale = Vector2(1.08, 0.94)

	_wave_clear_tween = create_tween()
	# 1) Darken backdrop + snap open banner band & wipe accent lines
	_wave_clear_tween.set_parallel(true)
	_wave_clear_tween.tween_property(_wave_clear_dim, "color:a", 0.58, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_wave_clear_tween.tween_property(_wave_clear_strip, "scale:y", 1.0, 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_wave_clear_tween.tween_property(_wave_clear_top_line, "size:x", vp.x, 0.30).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_wave_clear_tween.tween_property(_wave_clear_bot_line, "position:x", 0.0, 0.30).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_wave_clear_tween.tween_property(_wave_clear_bot_line, "size:x", vp.x, 0.30).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	# 2) Slide "WAVE CLEARED" in from left with snappy overshoot settle
	_wave_clear_tween.tween_property(_wave_clear_text_wrap, "position:x", -4.0, 0.30).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_wave_clear_tween.tween_property(_wave_clear_text_wrap, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_wave_clear_tween.tween_property(_wave_clear_text_wrap, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# 3) Hold with subtle CapCut-style kinetic drift
	_wave_clear_tween.set_parallel(false)
	_wave_clear_tween.tween_property(_wave_clear_text_wrap, "position:x", 4.0, 0.80).set_trans(Tween.TRANS_LINEAR)
	_wave_clear_tween.tween_callback(func() -> void:
		_play_wave_clear_exit(offers, current_ink, vp, band_h)
	)


func _play_wave_clear_exit(offers: Array[BuffDef], current_ink: int, vp: Vector2, _band_h: float) -> void:
	if not _wave_clear_transition_active:
		return
	_wave_clear_tween = create_tween()
	_wave_clear_tween.set_parallel(true)
	_wave_clear_tween.tween_property(_wave_clear_text_wrap, "position:x", vp.x * 0.65, 0.20).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_wave_clear_tween.tween_property(_wave_clear_text_wrap, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_wave_clear_tween.tween_property(_wave_clear_strip, "scale:y", 0.0, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN).set_delay(0.02)
	_wave_clear_tween.tween_property(_wave_clear_top_line, "position:x", vp.x, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN).set_delay(0.02)
	_wave_clear_tween.tween_property(_wave_clear_bot_line, "size:x", 0.0, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN).set_delay(0.02)
	_wave_clear_tween.tween_property(_wave_clear_dim, "color:a", 0.42, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(0.02)

	_wave_clear_tween.set_parallel(false)
	_wave_clear_tween.tween_callback(func() -> void:
		_wave_clear_transition_active = false
		if _wave_clear_overlay != null:
			_wave_clear_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _wave_clear_band != null:
			_wave_clear_band.visible = false
		var latest_ink: int = current_ink
		if get_parent() != null and get_parent().get("ink_manager") != null:
			latest_ink = int(get_parent().get("ink_manager").get("ink"))
		buff_shop_view.open_offers(offers, latest_ink)
		_sync_wave_intel_modal_visibility()
	)


func _ensure_wave_clear_overlay() -> void:
	if _wave_clear_overlay != null:
		return
	_wave_clear_overlay = Control.new()
	_wave_clear_overlay.name = "WaveClearOverlay"
	_wave_clear_overlay.visible = false
	_wave_clear_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wave_clear_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_wave_clear_overlay)
	if buff_shop_view != null:
		move_child(_wave_clear_overlay, buff_shop_view.get_index())

	_wave_clear_dim = ColorRect.new()
	_wave_clear_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wave_clear_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_clear_overlay.add_child(_wave_clear_dim)

	_wave_clear_band = Control.new()
	_wave_clear_band.clip_contents = true
	_wave_clear_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_clear_overlay.add_child(_wave_clear_band)

	_wave_clear_strip = ColorRect.new()
	_wave_clear_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_clear_band.add_child(_wave_clear_strip)

	_wave_clear_top_line = ColorRect.new()
	_wave_clear_top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_clear_band.add_child(_wave_clear_top_line)

	_wave_clear_bot_line = ColorRect.new()
	_wave_clear_bot_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_clear_band.add_child(_wave_clear_bot_line)

	_wave_clear_text_wrap = Control.new()
	_wave_clear_text_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_clear_band.add_child(_wave_clear_text_wrap)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 0)
	_wave_clear_text_wrap.add_child(vbox)

	_wave_clear_title = Label.new()
	_wave_clear_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_clear_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wave_clear_title.add_theme_font_size_override("font_size", 26)
	_wave_clear_title.add_theme_constant_override("shadow_offset_x", 2)
	_wave_clear_title.add_theme_constant_override("shadow_offset_y", 2)
	_wave_clear_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_wave_clear_title)


func _apply_wave_clear_theme() -> void:
	if _active_world_theme == 3:
		_wave_clear_strip.color = Color(0.02, 0.02, 0.03, 0.94)
		_wave_clear_top_line.color = WORLD3_GOLD
		_wave_clear_bot_line.color = WORLD3_GOLD
		_wave_clear_title.text = "W@VE COLL@PSED"
		_wave_clear_title.add_theme_color_override("font_color", WORLD3_GOLD)
		_wave_clear_title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	elif _is_world2_theme:
		_wave_clear_strip.color = Color(0.10, 0.067, 0.078, 0.94)
		_wave_clear_top_line.color = WORLD2_HIGHLIGHT
		_wave_clear_bot_line.color = WORLD2_HIGHLIGHT
		_wave_clear_title.text = "W@VE CL3ARED"
		_wave_clear_title.add_theme_color_override("font_color", WORLD2_TEXT)
		_wave_clear_title.add_theme_color_override("font_shadow_color", Color("#470E1A"))
	else:
		_wave_clear_strip.color = Color(0.06, 0.06, 0.08, 0.90)
		_wave_clear_top_line.color = Color(0.97, 0.955, 0.915, 0.95)
		_wave_clear_bot_line.color = Color(0.97, 0.955, 0.915, 0.95)
		_wave_clear_title.text = "WAVE CLEARED"
		_wave_clear_title.add_theme_color_override("font_color", Color(0.97, 0.955, 0.915, 1.0))
		_wave_clear_title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))


func _fade_out_shop_dim() -> void:
	if _wave_clear_overlay == null or not _wave_clear_overlay.visible:
		return
	if _wave_clear_tween != null and _wave_clear_tween.is_valid():
		_wave_clear_tween.kill()
	_wave_clear_transition_active = false
	if _wave_clear_band != null:
		_wave_clear_band.visible = false
	_wave_clear_tween = create_tween()
	_wave_clear_tween.tween_property(_wave_clear_dim, "color:a", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_wave_clear_tween.tween_callback(func() -> void:
		if _wave_clear_overlay != null:
			_wave_clear_overlay.visible = false
	)


func _cancel_wave_clear_transition() -> void:
	if _wave_clear_tween != null and _wave_clear_tween.is_valid():
		_wave_clear_tween.kill()
	_wave_clear_tween = null
	_wave_clear_transition_active = false
	if _wave_clear_overlay != null:
		_wave_clear_overlay.visible = false
	if buff_shop_view != null:
		buff_shop_view.scale = Vector2.ONE


func show_buff_overwrite_confirm(new_buff: BuffDef, old_buff: BuffDef) -> void:
	buff_shop_view.show_overwrite_confirm(new_buff, old_buff)


func close_buff_shop() -> void:
	_fade_out_shop_dim()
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
	active_buff_labels: PackedStringArray = PackedStringArray(),
	recycle_refund: int = 0
) -> void:
	_inspected_refund = recycle_refund
	stat_preview_panel.show_deployed_army(army, can_edit, active_subpixel_buffs, active_buff_labels, recycle_refund)


func pop_pattern_label() -> void:
	stat_preview_panel.pop_pattern_label()


func show_recycle_confirm(army: ArmyEntity, recycle_refund: int) -> void:
	if army == null or not is_instance_valid(army):
		return
	_selected_army = army
	_pending_refund = recycle_refund
	var role_name := army.role_def.display_name if army.role_def != null else String(army.army_id)
	var msg := "Recycle %s (%d px) for +%d Ink?" % [role_name, army.get_pixel_count(), _pending_refund]
	if army.tethered_partner != null and is_instance_valid(army.tethered_partner) and army.tethered_partner.is_guardian_role():
		msg += "\nWarning: Will orphan your Guardian!"
	recycle_message_label.text = msg
	recycle_confirm_panel.visible = true
	_sync_wave_intel_modal_visibility()
	modal_opened.emit()


func close_army_modals() -> void:
	var was_open := recycle_confirm_panel.visible
	recycle_confirm_panel.visible = false
	_selected_army = null
	_sync_wave_intel_modal_visibility()
	if was_open:
		modal_closed.emit()


func show_dialogue(speaker: String, text: String, on_closed: Callable = Callable()) -> void:
	_dialogue_queue.clear()
	_display_dialogue_line(speaker, text, on_closed)


## Displays multi-line scripted dialogue sequentially without pausing gameplay.
func show_dialogue_sequence(lines: Array, on_finished: Callable = Callable()) -> void:
	if lines.is_empty():
		if on_finished.is_valid():
			on_finished.call()
		return
	_dialogue_queue = lines.duplicate()
	var first: Dictionary = _dialogue_queue.pop_front()
	_display_dialogue_line(String(first.get("speaker", "")), String(first.get("text", "")), on_finished)


func _display_dialogue_line(speaker: String, text: String, on_closed: Callable) -> void:
	var was_visible := _dialogue_panel.visible
	_on_dialogue_closed = on_closed
	_speaker_label.text = speaker
	_body_label.text = text
	_body_label.visible_characters = 0
	_dialogue_char_accumulator = 0.0
	_dialogue_hint_label.text = "[Space / Click] Skip"
	_dialogue_panel.visible = true
	_sync_wave_intel_modal_visibility()
	EventBus.sfx_requested.emit(&"dialogue_sfx")
	if not was_visible:
		dialogue_opened.emit()


func _on_recycle_confirmed_pressed() -> void:
	var army := _selected_army
	close_army_modals()
	if army != null and is_instance_valid(army):
		army_recycle_confirmed.emit(army)


func _close_dialogue() -> void:
	if not _dialogue_panel.visible:
		return
	EventBus.sfx_requested.emit(&"dialogue_sfx")
	if not _dialogue_queue.is_empty():
		var next_line: Dictionary = _dialogue_queue.pop_front()
		_speaker_label.text = String(next_line.get("speaker", ""))
		_set_dialogue_line_text(String(next_line.get("text", "")))
		return
	_dialogue_panel.visible = false
	_sync_wave_intel_modal_visibility()
	var cb := _on_dialogue_closed
	_on_dialogue_closed = Callable()
	dialogue_closed.emit()
	if cb.is_valid():
		cb.call()


func _dialogue_is_typing() -> bool:
	return _body_label.visible_characters < _body_label.get_total_character_count()


func _reveal_dialogue_line() -> void:
	_body_label.visible_characters = _body_label.get_total_character_count()
	_dialogue_char_accumulator = 0.0
	_dialogue_hint_label.text = "[Space / Click]"


func _set_dialogue_line_text(text: String) -> void:
	_body_label.text = text
	_body_label.visible_characters = 0
	_dialogue_char_accumulator = 0.0
	_dialogue_hint_label.text = "[Space / Click] Skip"


func _connect_ui_button_clicks(node: Node) -> void:
	var overwrite_panel := get_node_or_null("BuffOverwritePanel")
	for child in node.get_children():
		if child is BaseButton:
			var btn := child as BaseButton
			var hover_cb := _on_ui_button_hovered.bind(btn)
			if not btn.mouse_entered.is_connected(hover_cb):
				btn.mouse_entered.connect(hover_cb)
			if not _is_custom_click_branch(child, overwrite_panel):
				if not btn.pressed.is_connected(_on_ui_button_pressed):
					btn.pressed.connect(_on_ui_button_pressed)
		if _is_custom_click_branch(child, overwrite_panel):
			_connect_hover_only(child)
		else:
			_connect_ui_button_clicks(child)


func _is_custom_click_branch(node: Node, overwrite_panel: Node) -> bool:
	return node == buff_shop_view or node == overwrite_panel or node == wave_intel_panel


func _connect_hover_only(node: Node) -> void:
	for child in node.get_children():
		if child is BaseButton:
			var btn := child as BaseButton
			var hover_cb := _on_ui_button_hovered.bind(btn)
			if not btn.mouse_entered.is_connected(hover_cb):
				btn.mouse_entered.connect(hover_cb)
		_connect_hover_only(child)


func _on_ui_button_pressed() -> void:
	EventBus.sfx_requested.emit(&"ui_click")


func _on_ui_button_hovered(btn: BaseButton) -> void:
	if btn != null and not btn.disabled:
		EventBus.sfx_requested.emit(&"ui_hover")
