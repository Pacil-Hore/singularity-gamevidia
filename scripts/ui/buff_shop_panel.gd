class_name BuffShopView
extends PanelContainer
## Self-contained between-wave 3-card Buff Shop and overwrite confirmation handler.

signal purchase_requested(buff: BuffDef, confirmed_overwrite: bool)
signal shop_closed
## B-19: the player wants new offers for ink.
signal refresh_requested

@export var overwrite_panel_path: NodePath = NodePath("../BuffOverwritePanel")

@onready var skip_button: Button = $VBox/SkipButton

var _offers: Array[BuffDef] = []
var _card_nodes: Array[Dictionary] = []
var _overwrite_panel: PanelContainer
var _overwrite_slot: PatternSpriteSlot
var _overwrite_msg: Label
var _overwrite_confirm: Button
var _overwrite_cancel: Button
var _pending_overwrite_buff: BuffDef
var _refresh_button: Button
var _refresh_cost: int = 0


func _ready() -> void:
	visible = false
	_cache_cards()
	if skip_button != null:
		skip_button.pressed.connect(close_shop)
		_refresh_button = Button.new()
		_refresh_button.name = "RefreshButton"
		_refresh_button.focus_mode = Control.FOCUS_NONE
		_refresh_button.add_theme_font_size_override("font_size", 11)
		_refresh_button.pressed.connect(func() -> void: refresh_requested.emit())
		skip_button.get_parent().add_child(_refresh_button)
		skip_button.get_parent().move_child(_refresh_button, skip_button.get_index())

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

	for i in range(_card_nodes.size()):
		var card: Dictionary = _card_nodes[i]
		var panel := card["panel"] as PanelContainer
		if i >= _offers.size() or _offers[i] == null:
			panel.visible = false
			continue
		panel.visible = true
		var b: BuffDef = _offers[i]
		var name_lbl := card["name"] as Label
		var tag_lbl := card["tag"] as Label
		var pat_slot := card.get("pattern_slot") as PatternSpriteSlot
		var desc_lbl := card["desc"] as Label

		if b.category == BuffDef.Category.RUNE_UNLOCK:
			# B-20: show the rune's shape so the player knows what to draw after buying.
			name_lbl.visible = true
			name_lbl.text = b.display_name
			tag_lbl.text = "Rune Spell"
			var spell := DataRegistry.get_spell(b.spell_id) if DataRegistry != null else null
			var rdef := DataRegistry.get_pattern(spell.pattern_id) if spell != null else null
			if pat_slot != null:
				pat_slot.visible = true
				pat_slot.setup(rdef, 18.0)
				pat_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			desc_lbl.text = b.description
		elif b.category == BuffDef.Category.SUBPIXEL_PATTERN:
			name_lbl.visible = false
			tag_lbl.text = "Subpixel Buff"
			var pdef := DataRegistry.get_pattern(b.pattern_id) if DataRegistry != null else null
			if pat_slot != null:
				pat_slot.setup(pdef, 18.0)
				pat_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			if pat_slot != null:
				pat_slot.visible = true
			desc_lbl.text = b.get_shop_effects_summary()
		else:
			name_lbl.visible = true
			name_lbl.text = b.display_name
			if b.category == BuffDef.Category.PETAK_EXPANSION:
				tag_lbl.text = "Plot Expansion"
			elif b.category == BuffDef.Category.MULTI_WAVE and b.duration_waves > 0:
				tag_lbl.text = "Timed Buff (%dw)" % b.duration_waves
			else:
				tag_lbl.text = "Global Buff"
			if pat_slot != null:
				pat_slot.clear()
				pat_slot.visible = false
			desc_lbl.text = b.description

		_set_card_hint(card, b)
		var btn := card["buy"] as Button
		btn.text = "Buy (%d Ink)" % b.cost_ink
		btn.disabled = current_ink < b.cost_ink

	visible = true


func show_overwrite_confirm(new_buff: BuffDef, old_buff: BuffDef) -> void:
	if _overwrite_panel == null or new_buff == null:
		return
	_pending_overwrite_buff = new_buff
	if _overwrite_slot != null:
		var pdef := DataRegistry.get_pattern(new_buff.pattern_id) if DataRegistry != null else null
		_overwrite_slot.setup(pdef, 18.0)
		_overwrite_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_overwrite_msg.text = "Replace your current buff for this pattern (%d Ink)?" % new_buff.cost_ink
	visible = false
	_overwrite_panel.visible = true


func cancel_overwrite() -> void:
	_pending_overwrite_buff = null
	if _overwrite_panel != null:
		_overwrite_panel.visible = false
	visible = true


func close_shop() -> void:
	var was_open := is_any_open()
	visible = false
	if _overwrite_panel != null:
		_overwrite_panel.visible = false
	_pending_overwrite_buff = null
	if was_open:
		shop_closed.emit()


## B-19: shows the price of the next refresh.
func set_refresh_cost(cost: int, current_ink: int) -> void:
	_refresh_cost = cost
	if _refresh_button != null:
		_refresh_button.text = "Refresh Offers (%d Ink)" % cost
		_refresh_button.disabled = current_ink < cost


func refresh_affordability(current_ink: int) -> void:
	if not visible:
		return
	if _refresh_button != null:
		_refresh_button.disabled = current_ink < _refresh_cost
	for i in range(mini(_card_nodes.size(), _offers.size())):
		var b := _offers[i]
		if b != null:
			(_card_nodes[i]["buy"] as Button).disabled = current_ink < b.cost_ink


func _cache_cards() -> void:
	_card_nodes.clear()
	for i in range(3):
		var card_panel := get_node_or_null("VBox/CardsRow/Card%d" % i) as PanelContainer
		if card_panel == null:
			continue
		var buy_btn := card_panel.get_node("VBox/BuyButton") as Button
		var idx := i
		buy_btn.pressed.connect(func() -> void:
			if idx < _offers.size() and _offers[idx] != null:
				purchase_requested.emit(_offers[idx], false)
		)
		_card_nodes.append({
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


## L-09: one plain line under each card saying how that kind of buff works.
static func get_category_hint(b: BuffDef) -> String:
	match b.category:
		BuffDef.Category.SUBPIXEL_PATTERN:
			return "Works for any army whose drawing contains this shape."
		BuffDef.Category.PERMANENT:
			return "Works right away, until the stage ends."
		BuffDef.Category.MULTI_WAVE:
			return "Works right away for %d waves." % maxi(1, b.duration_waves)
		BuffDef.Category.PETAK_EXPANSION:
			return "Makes a plot bigger, so you can draw a larger army."
	return ""


func _set_card_hint(card: Dictionary, b: BuffDef) -> void:
	var hint := card.get("hint") as Label
	if hint == null:
		var buy := card["buy"] as Button
		hint = Label.new()
		hint.name = "HintLabel"
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_font_size_override("font_size", 8)
		hint.add_theme_color_override("font_color", Color(0.18, 0.24, 0.36, 1.0))
		buy.get_parent().add_child(hint)
		buy.get_parent().move_child(hint, buy.get_index())
		card["hint"] = hint
	hint.text = get_category_hint(b)
	hint.visible = not hint.text.is_empty()
