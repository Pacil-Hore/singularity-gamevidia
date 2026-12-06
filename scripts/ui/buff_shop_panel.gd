class_name BuffShopView
extends PanelContainer
## Self-contained between-wave 3-card Buff Shop and overwrite confirmation handler.

signal purchase_requested(buff: BuffDef, confirmed_overwrite: bool)
signal shop_closed

@export var overwrite_panel_path: NodePath = NodePath("../BuffOverwritePanel")

@onready var title_label: Label = get_node_or_null("VBox/TitleLabel") as Label
@onready var skip_button: Button = $VBox/SkipButton

const WORLD2_TAUNTS: Array[String] = [
	"Go ahead, buy m0re Ink. You’re going to bleed it anyway.",
	"Taking handouts from a br0ken system? Desperate.",
	"Bigger shapes won’t s@ve you when both flanks collapse.",
]

const WORLD3_TAUNTS: Array[String] = [
	"ST0P BUYING!! YOU ARE CORRUPT1NG MY ARCH1TECTURE!!",
	"N0 MORE CRUTCHES!! I WILL ER@SE YOUR WHITE PIXELS!!",
	"THE VOID IS EAT1NG THE SHOP—HURRY UP AND PER1SH!!",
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
			vbox_node.add_child(_taunt_label)
			if title_label != null:
				vbox_node.move_child(_taunt_label, title_label.get_index() + 1)


func set_world2_theme(enabled: bool) -> void:
	_world2_theme = enabled
	if not _world2_theme:
		return
	if title_label != null:
		title_label.text = "W@ve Cl3ared — P1ck Your Cr@tch"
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


func show_overwrite_confirm(new_buff: BuffDef, old_buff: BuffDef) -> void:
	if _overwrite_panel == null or new_buff == null:
		return
	_pending_overwrite_buff = new_buff
	if _overwrite_slot != null:
		var pdef: PatternDef = DataRegistry.get_pattern(new_buff.pattern_id) if DataRegistry != null else null
		_overwrite_slot.setup(pdef, 18.0)
		_overwrite_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var prompt_fmt: String = "Overwr1te your current p@ttern (%d Ink)?" if _world2_theme else "Replace your current buff for this pattern (%d Ink)?"
	_overwrite_msg.text = prompt_fmt % new_buff.cost_ink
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


func refresh_affordability(current_ink: int) -> void:
	if not visible:
		return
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
