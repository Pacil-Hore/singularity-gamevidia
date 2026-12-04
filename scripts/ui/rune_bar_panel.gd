class_name RuneBarPanel
extends PanelContainer
## Visual Battle Rune Bar displaying exact pixel-art rune shapes,
## live Ready / Cooldown status, and active match highlight.
## Cards come from every SpellDef in DataRegistry, sorted by SpellDef.bar_order,
## so a new spell .tres shows up here with no code change.

var _cards: Dictionary = {} # StringName (spell_id) -> Dictionary
var _hint_label: Label
var _built: bool = false


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func _build_ui() -> void:
	if _built:
		return
	_built = true
	for child in get_children():
		child.queue_free()

	var root_vbox := VBoxContainer.new()
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_theme_constant_override("separation", 3)
	add_child(root_vbox)

	_hint_label = Label.new()
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 9)
	_hint_label.add_theme_color_override("font_color", Color(0.18, 0.24, 0.36, 1.0))
	_hint_label.text = "[P/RMB] Rune Grid  ->  Draw or Click  ->  [Enter] Cast"
	root_vbox.add_child(_hint_label)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	root_vbox.add_child(row)

	for spell: SpellDef in _get_ordered_spells():
		var spell_id := spell.id
		var pdef := DataRegistry.get_pattern(spell.pattern_id) if DataRegistry != null else null

		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.custom_minimum_size = Vector2(54, 0)
		var style := _make_card_style(false, false)
		card.add_theme_stylebox_override("panel", style)
		row.add_child(card)

		var cv := HBoxContainer.new()
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)

		var slot := PatternSpriteSlot.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if pdef != null:
			slot.setup(pdef, 12.0)
		cv.add_child(slot)

		var tv := VBoxContainer.new()
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_theme_constant_override("separation", 0)
		cv.add_child(tv)

		var name_lbl := Label.new()
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.text = spell.short_name if not spell.short_name.is_empty() else spell.display_name
		name_lbl.add_theme_font_size_override("font_size", 9)
		name_lbl.add_theme_color_override("font_color", Color(0.06, 0.06, 0.08, 1.0))
		tv.add_child(name_lbl)

		var cd_lbl := Label.new()
		cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_lbl.text = "Ready"
		cd_lbl.add_theme_font_size_override("font_size", 8)
		cd_lbl.add_theme_color_override("font_color", Color(0.08, 0.48, 0.18, 1.0))
		tv.add_child(cd_lbl)

		_cards[spell_id] = {
			"card": card,
			"cd_lbl": cd_lbl,
			"name_lbl": name_lbl,
		}


func _get_ordered_spells() -> Array[SpellDef]:
	var out: Array[SpellDef] = []
	if DataRegistry == null:
		return out
	for s: SpellDef in DataRegistry.spells.values():
		if s != null and s.id != &"":
			out.append(s)
	out.sort_custom(func(a: SpellDef, b: SpellDef) -> bool:
		if a.bar_order != b.bar_order:
			return a.bar_order < b.bar_order
		return String(a.id) < String(b.id)
	)
	return out


func update_state(is_battle: bool, cooldowns: Dictionary = {}, recognized_spell_id: StringName = &"") -> void:
	if not _built:
		_build_ui()
	visible = is_battle
	if not is_battle:
		return

	for spell_id: StringName in _cards.keys():
		var entry: Dictionary = _cards[spell_id]
		var card := entry["card"] as PanelContainer
		var cd_lbl := entry["cd_lbl"] as Label
		var name_lbl := entry["name_lbl"] as Label
		var rem := float(cooldowns.get(spell_id, 0.0))
		var is_matched := recognized_spell_id == spell_id
		var on_cd := rem > 0.0

		card.add_theme_stylebox_override("panel", _make_card_style(is_matched, on_cd))
		if on_cd:
			cd_lbl.text = "%.0fs" % ceilf(rem)
			cd_lbl.add_theme_color_override("font_color", Color(0.55, 0.28, 0.22, 1.0))
			name_lbl.add_theme_color_override("font_color", Color(0.38, 0.38, 0.42, 1.0))
		elif is_matched:
			cd_lbl.text = "MATCH!"
			cd_lbl.add_theme_color_override("font_color", Color(0.06, 0.48, 0.14, 1.0))
			name_lbl.add_theme_color_override("font_color", Color(0.05, 0.32, 0.09, 1.0))
		else:
			cd_lbl.text = "Ready"
			cd_lbl.add_theme_color_override("font_color", Color(0.08, 0.48, 0.18, 1.0))
			name_lbl.add_theme_color_override("font_color", Color(0.06, 0.06, 0.08, 1.0))


func _make_card_style(is_matched: bool, on_cd: bool) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.content_margin_left = 4.0
	st.content_margin_right = 4.0
	st.content_margin_top = 2.0
	st.content_margin_bottom = 2.0
	st.border_width_left = 2 if is_matched else 1
	st.border_width_right = 2 if is_matched else 1
	st.border_width_top = 2 if is_matched else 1
	st.border_width_bottom = 2 if is_matched else 1
	if is_matched:
		st.bg_color = Color(0.84, 0.96, 0.86, 0.98)
		st.border_color = Color(0.08, 0.56, 0.18, 1.0)
	elif on_cd:
		st.bg_color = Color(0.90, 0.89, 0.85, 0.85)
		st.border_color = Color(0.42, 0.42, 0.44, 0.7)
	else:
		st.bg_color = Color(0.97, 0.96, 0.92, 0.98)
		st.border_color = Color(0.08, 0.08, 0.1, 0.95)
	return st
