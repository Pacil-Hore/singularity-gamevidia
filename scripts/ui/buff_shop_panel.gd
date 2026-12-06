class_name BuffShopView
extends PanelContainer
## Self-contained between-wave 3-card Buff Shop and overwrite confirmation handler.

signal purchase_requested(buff: BuffDef, confirmed_overwrite: bool)
signal shop_closed

@export var overwrite_panel_path: NodePath = NodePath("../BuffOverwritePanel")

@onready var title_label: Label = get_node_or_null("VBox/TitleLabel") as Label
@onready var skip_button: Button = $VBox/SkipButton

const WORLD2_TAUNTS: Array[String] = [
	"Go ahead, spend your Ink. You’re going to bleed it anyway.",
	"Taking handouts from a br0ken system? Desperate, aren’t you?",
	"Bigger shapes won’t s@ve you when both s1des collapse.",
]

const WORLD3_TAUNTS: Array[String] = [
	"ST0P BUYING!! YOU’RE CORRUPT1NG MY ARCH1TECTURE!!",
	"N0 MORE CRUTCHES!! I’LL ER@SE YOUR WHITE PIXELS!!",
	"THE VOID IS EAT1NG THE SHOP!! HURRY UP AND PER1SH ALREADY!!",
]

var _offers: Array[BuffDef] = []
var _card_nodes: Array[Dictionary] = []
var _overwrite_panel: PanelContainer
var _overwrite_slot: PatternSpriteSlot
var _overwrite_msg: Label
var _overwrite_confirm: Button
var _overwrite_cancel: Button
var _pending_overwrite_buff: BuffDef
var _world2_theme: bool = false
var _world3_theme: bool = false
var _taunt_label: Label = null
var _anim_t: float = 0.0
var _hovered_idx: int = -1
var _pop_y: Array[float] = [0.0, 0.0, 0.0]
var _pop_scale: Array[float] = [1.0, 1.0, 1.0]
var _pop_tween: Tween = null


func get_card_panels() -> Array[Control]:
	var out: Array[Control] = []
	for card: Dictionary in _card_nodes:
		var panel := card.get("panel") as Control
		if panel != null:
			out.append(panel)
	return out


func set_world3_theme(enabled: bool) -> void:
	_world3_theme = enabled
	_world2_theme = false
	if not _world3_theme:
		return
	if title_label != null:
		title_label.text = "SYST3M FR@CTURED // TAKE IT AND D1E"
	if skip_button != null:
		skip_button.text = "F@CE THE V0ID"
	if _overwrite_confirm != null:
		_overwrite_confirm.text = "SH@TTER"
	if _overwrite_cancel != null:
		_overwrite_cancel.text = "B@CK"
	if _taunt_label == null:
		var vbox_node: VBoxContainer = get_node_or_null("VBox") as VBoxContainer
		if vbox_node != null:
			_taunt_label = Label.new()
			_taunt_label.name = "World3TauntLabel"
			_taunt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_taunt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_taunt_label.add_theme_font_size_override("font_size", 10)
			_taunt_label.add_theme_color_override("font_color", Color("#FF4D6D"))
			_taunt_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
			_taunt_label.add_theme_constant_override("shadow_offset_x", 1)
			_taunt_label.add_theme_constant_override("shadow_offset_y", 1)
			vbox_node.add_child(_taunt_label)
			if title_label != null:
				vbox_node.move_child(_taunt_label, title_label.get_index() + 1)


func set_world2_theme(enabled: bool) -> void:
	_world2_theme = enabled
	if not _world2_theme:
		return
	if title_label != null:
		title_label.text = "W@ve Cl3ared - P1ck Your Crutch"
	if skip_button != null:
		skip_button.text = "Sk1p (If You D@re)"
	if _overwrite_confirm != null:
		_overwrite_confirm.text = "C0rrupt"
	if _overwrite_cancel != null:
		_overwrite_cancel.text = "B@ck"
	if _taunt_label == null:
		var vbox_node: VBoxContainer = get_node_or_null("VBox") as VBoxContainer
		if vbox_node != null:
			_taunt_label = Label.new()
			_taunt_label.name = "World2TauntLabel"
			_taunt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_taunt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_taunt_label.add_theme_font_size_override("font_size", 10)
			_taunt_label.add_theme_color_override("font_color", Color("#FF4D6D"))
			_taunt_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
			_taunt_label.add_theme_constant_override("shadow_offset_x", 1)
			_taunt_label.add_theme_constant_override("shadow_offset_y", 1)
			vbox_node.add_child(_taunt_label)
			if title_label != null:
				vbox_node.move_child(_taunt_label, title_label.get_index() + 1)


func _ready() -> void:
	visible = false
	_cache_cards()
	if skip_button != null:
		skip_button.pressed.connect(close_shop)

	_overwrite_panel = get_node_or_null(overwrite_panel_path) as PanelContainer
	if _overwrite_panel != null:
		_overwrite_panel.visible = false
		_overwrite_slot = _overwrite_panel.get_node_or_null("VBox/PatternSlot") as PatternSpriteSlot
		_overwrite_msg = _overwrite_panel.get_node("VBox/MessageLabel") as Label
		_overwrite_confirm = _overwrite_panel.get_node("VBox/Buttons/ConfirmButton") as Button
		_overwrite_cancel = _overwrite_panel.get_node("VBox/Buttons/CancelButton") as Button
		_overwrite_confirm.pressed.connect(_on_overwrite_confirmed)
		_overwrite_cancel.pressed.connect(cancel_overwrite)


func is_any_open() -> bool:
	return visible or (_overwrite_panel != null and _overwrite_panel.visible)


func is_overwrite_open() -> bool:
	return _overwrite_panel != null and _overwrite_panel.visible


func open_offers(offers: Array[BuffDef], current_ink: int) -> void:
	_offers = offers.duplicate()
	_pending_overwrite_buff = null
	if _overwrite_panel != null:
		_overwrite_panel.visible = false
	if _world3_theme and _taunt_label != null and not WORLD3_TAUNTS.is_empty():
		var w3_idx: int = randi() % WORLD3_TAUNTS.size()
		_taunt_label.text = WORLD3_TAUNTS[w3_idx]
		_taunt_label.visible = true
	elif _world2_theme and _taunt_label != null and not WORLD2_TAUNTS.is_empty():
		var taunt_idx: int = randi() % WORLD2_TAUNTS.size()
		_taunt_label.text = WORLD2_TAUNTS[taunt_idx]
		_taunt_label.visible = true

	for i: int in range(_card_nodes.size()):
		var card: Dictionary = _card_nodes[i]
		var panel: PanelContainer = card["panel"] as PanelContainer
		if i >= _offers.size() or _offers[i] == null:
			panel.visible = false
			continue
		panel.visible = true
		var b: BuffDef = _offers[i]
		var name_lbl: Label = card["name"] as Label
		var tag_lbl: Label = card["tag"] as Label
		var pat_slot: PatternSpriteSlot = card.get("pattern_slot") as PatternSpriteSlot
		var desc_lbl: Label = card["desc"] as Label

		if b.category == BuffDef.Category.SUBPIXEL_PATTERN:
			name_lbl.visible = false
			tag_lbl.text = "Subp1xel Hack" if _world2_theme else "Subpixel Buff"
			var pdef: PatternDef = DataRegistry.get_pattern(b.pattern_id) if DataRegistry != null else null
			if pat_slot != null:
				pat_slot.setup(pdef, 18.0)
				pat_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				if _world2_theme or _world3_theme:
					pat_slot.set_silhouette_color(Color("#F4F1EA"))
				else:
					pat_slot.clear_silhouette_color()
			desc_lbl.text = b.get_shop_effects_summary()
		else:
			name_lbl.visible = true
			name_lbl.text = b.display_name
			if b.category == BuffDef.Category.PETAK_EXPANSION:
				tag_lbl.text = "Pl0t Fractur3" if _world2_theme else "Plot Expansion"
			elif b.category == BuffDef.Category.MULTI_WAVE and b.duration_waves > 0:
				tag_lbl.text = ("T1med Gl1tch (%dw)" if _world2_theme else "Timed Buff (%dw)") % b.duration_waves
			else:
				tag_lbl.text = "Gl0bal C0rruption" if _world2_theme else "Global Buff"
			if pat_slot != null:
				pat_slot.clear()
				pat_slot.visible = false
			desc_lbl.text = b.description

		var btn: Button = card["buy"] as Button
		btn.text = ("St3al (%d Ink)" if _world2_theme else "Buy (%d Ink)") % b.cost_ink
		btn.disabled = current_ink < b.cost_ink

	visible = true
	_play_cards_pop_in()
	EventBus.sfx_requested.emit(&"shop_open")


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_t += delta
	var vp := get_viewport()
	if vp == null:
		return
	var vp_rect := vp.get_visible_rect()
	var vp_size := vp_rect.size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		vp_size = Vector2(480.0, 270.0)
	var mouse := vp.get_mouse_position()
	var vp_rel := ((mouse - vp_size * 0.5) / (vp_size * 0.5)).clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))

	var new_hovered := -1
	for i: int in range(_card_nodes.size()):
		var card: Dictionary = _card_nodes[i]
		var slot := card.get("slot") as Control
		var panel := card.get("panel") as PanelContainer
		if slot == null or panel == null or not slot.visible:
			continue
		if slot.get_global_rect().grow(2.0).has_point(mouse):
			new_hovered = i
			break

	if new_hovered != _hovered_idx:
		_hovered_idx = new_hovered
		if _hovered_idx != -1 and EventBus != null:
			EventBus.sfx_requested.emit(&"ui_hover")

	var smooth := 1.0 - exp(-14.0 * delta)
	var count := _card_nodes.size()
	for i: int in range(count):
		var card: Dictionary = _card_nodes[i]
		var slot := card.get("slot") as Control
		var panel := card.get("panel") as PanelContainer
		if slot == null or panel == null or not slot.visible:
			continue
		var sz := slot.size
		if sz.x <= 0.0 or sz.y <= 0.0:
			sz = panel.custom_minimum_size
		panel.size = sz
		panel.pivot_offset = sz * 0.5

		var offset_idx := float(i) - float(count - 1) * 0.5
		var fan_rot := offset_idx * deg_to_rad(2.6)
		var fan_y := absf(offset_idx) * 4.0
		var bob_y := sin(_anim_t * 2.2 + float(i) * 1.4) * 1.6
		var bob_rot := cos(_anim_t * 1.6 + float(i) * 1.1) * deg_to_rad(0.65)
		var parallax_x := vp_rel.x * 3.0
		var parallax_y := vp_rel.y * 2.0
		var parallax_rot := vp_rel.x * deg_to_rad(1.1)

		var hover_lift_y := 0.0
		var hover_push_x := 0.0
		var hover_rot := 0.0
		var hover_scale := 1.0
		if i == _hovered_idx:
			var slot_rect := slot.get_global_rect()
			var half := (slot_rect.size * 0.5).max(Vector2(1.0, 1.0))
			var local_rel := ((mouse - slot_rect.get_center()) / half).clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
			hover_lift_y = -10.0 + local_rel.y * 2.5
			hover_push_x = local_rel.x * 2.5
			hover_rot = local_rel.x * deg_to_rad(5.2)
			hover_scale = 1.09
			panel.z_index = 5
		else:
			panel.z_index = 0

		var pop_y := _pop_y[i] if i < _pop_y.size() else 0.0
		var pop_sc := _pop_scale[i] if i < _pop_scale.size() else 1.0
		var target_pos := Vector2(hover_push_x + parallax_x, fan_y + bob_y + parallax_y + hover_lift_y + pop_y)
		var target_rot := fan_rot + bob_rot + parallax_rot + hover_rot
		var target_scale := Vector2.ONE * (hover_scale * pop_sc)

		panel.position = panel.position.lerp(target_pos, smooth)
		panel.rotation = lerpf(panel.rotation, target_rot, smooth)
		panel.scale = panel.scale.lerp(target_scale, smooth)


func _play_cards_pop_in() -> void:
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	_hovered_idx = -1
	_pop_y = [68.0, 68.0, 68.0]
	_pop_scale = [0.28, 0.28, 0.28]
	_pop_tween = create_tween()
	_pop_tween.set_parallel(true)
	for i: int in range(_card_nodes.size()):
		var card: Dictionary = _card_nodes[i]
		var slot := card.get("slot") as Control
		var panel := card.get("panel") as PanelContainer
		if slot == null or panel == null or not slot.visible:
			continue
		var idx := i
		var delay := float(i) * 0.075
		panel.position = Vector2(0.0, _pop_y[idx])
		panel.scale = Vector2.ONE * _pop_scale[idx]
		panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_pop_tween.tween_method(func(v: float) -> void: _pop_y[idx] = v, 68.0, 0.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
		_pop_tween.tween_method(func(v: float) -> void: _pop_scale[idx] = v, 0.28, 1.0, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
		_pop_tween.tween_property(panel, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(delay)


func show_overwrite_confirm(new_buff: BuffDef, old_buff: BuffDef) -> void:
	if _overwrite_panel == null or new_buff == null:
		return
	_pending_overwrite_buff = new_buff
	if _overwrite_slot != null:
		var pdef: PatternDef = DataRegistry.get_pattern(new_buff.pattern_id) if DataRegistry != null else null
		_overwrite_slot.setup(pdef, 18.0)
		_overwrite_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if _world2_theme or _world3_theme:
			_overwrite_slot.set_silhouette_color(Color("#F4F1EA"))
		else:
			_overwrite_slot.clear_silhouette_color()
	var prompt_fmt: String = "Overwr1te your current p@ttern (%d Ink)?" if _world2_theme else "Replace your current buff for this pattern (%d Ink)?"
	_overwrite_msg.text = prompt_fmt % new_buff.cost_ink
	visible = false
	_overwrite_panel.visible = true
	EventBus.sfx_requested.emit(&"shop_overwrite")


func cancel_overwrite() -> void:
	_pending_overwrite_buff = null
	if _overwrite_panel != null:
		_overwrite_panel.visible = false
	visible = true
	_play_cards_pop_in()
	EventBus.sfx_requested.emit(&"shop_open")


func close_shop() -> void:
	var was_open := is_any_open()
	visible = false
	if _overwrite_panel != null:
		_overwrite_panel.visible = false
	_pending_overwrite_buff = null
	if was_open:
		EventBus.sfx_requested.emit(&"shop_close")
		shop_closed.emit()


func refresh_affordability(current_ink: int) -> void:
	if not visible:
		return
	for i in range(mini(_card_nodes.size(), _offers.size())):
		var b := _offers[i]
		if b != null:
			(_card_nodes[i]["buy"] as Button).disabled = current_ink < b.cost_ink


func _cache_cards() -> void:
	_card_nodes.clear()
	var cards_row := get_node_or_null("VBox/CardsRow") as HBoxContainer
	for i in range(3):
		var card_panel := get_node_or_null("VBox/CardsRow/Card%d" % i) as PanelContainer
		if card_panel == null:
			continue
		var slot := Control.new()
		slot.name = "CardSlot%d" % i
		slot.custom_minimum_size = card_panel.custom_minimum_size
		slot.mouse_filter = Control.MOUSE_FILTER_PASS
		if cards_row != null:
			var card_idx := card_panel.get_index()
			cards_row.add_child(slot)
			cards_row.move_child(slot, card_idx)
			cards_row.remove_child(card_panel)
			slot.add_child(card_panel)
		card_panel.mouse_filter = Control.MOUSE_FILTER_PASS
		card_panel.size = slot.custom_minimum_size
		card_panel.pivot_offset = card_panel.size * 0.5
		var buy_btn := card_panel.get_node("VBox/BuyButton") as Button
		var idx := i
		buy_btn.pressed.connect(func() -> void:
			if idx < _offers.size() and _offers[idx] != null:
				purchase_requested.emit(_offers[idx], false)
		)
		_card_nodes.append({
			"slot": slot,
			"panel": card_panel,
			"name": card_panel.get_node("VBox/NameLabel"),
			"tag": card_panel.get_node("VBox/TagLabel"),
			"pattern_slot": card_panel.get_node_or_null("VBox/PatternSlot"),
			"desc": card_panel.get_node("VBox/DescLabel"),
			"buy": buy_btn,
		})


func _on_overwrite_confirmed() -> void:
	var buff := _pending_overwrite_buff
	_pending_overwrite_buff = null
	if _overwrite_panel != null:
		_overwrite_panel.visible = false
	if buff != null:
		purchase_requested.emit(buff, true)
