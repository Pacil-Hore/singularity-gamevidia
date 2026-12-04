class_name BuffManager
extends Node
## Manages purchased subpixel and global buffs, petak compatibility filtering,
## overwrite detection, and additive capped modifier calculation (E-02..E-06, E-09).

signal buffs_changed
signal petak_expansion_applied(add_cols: int, add_rows: int)

## Key: pattern_id (StringName) -> BuffDef (one unified subpixel buff per pattern;
## different patterns stack per role so each role can have multiple subpixel buffs).
var subpixel_buffs: Dictionary = {}
## Global permanent/multi-wave BuffDefs -> { "buff": BuffDef, "remaining_waves": int }
var global_buffs: Array[Dictionary] = []
var _petak_expansions_bought: int = 0


func get_existing_subpixel_buff(buff: BuffDef) -> BuffDef:
	if buff == null or buff.category != BuffDef.Category.SUBPIXEL_PATTERN:
		return null
	return subpixel_buffs.get(buff.pattern_id) as BuffDef


func will_overwrite(buff: BuffDef) -> bool:
	var existing := get_existing_subpixel_buff(buff)
	return existing != null and existing.id != buff.id


func apply_buff(buff: BuffDef) -> void:
	if buff == null:
		return
	if buff.category == BuffDef.Category.SUBPIXEL_PATTERN:
		subpixel_buffs[buff.pattern_id] = buff
	elif buff.category == BuffDef.Category.RUNE_UNLOCK:
		if RunState != null and buff.spell_id != &"" and not RunState.unlocked_runes.has(buff.spell_id):
			RunState.unlocked_runes.append(buff.spell_id)
	elif buff.category == BuffDef.Category.PETAK_EXPANSION:
		_petak_expansions_bought += 1
		var cols := maxi(0, roundi(buff.value)) if buff.stat_target == BuffDef.StatTarget.PETAK_COL else 0
		var rows := maxi(0, roundi(buff.value)) if buff.stat_target == BuffDef.StatTarget.PETAK_ROW else 0
		if cols == 0 and rows == 0:
			cols = 1
		petak_expansion_applied.emit(cols, rows)
	else:
		global_buffs.append({
			"buff": buff,
			"remaining_waves": buff.duration_waves,
		})
	buffs_changed.emit()


## Validates cost and overwrite confirmation before purchasing.
## Returns &"ok", &"needs_confirm", or &"cannot_afford".
func try_purchase(buff: BuffDef, ink_manager: InkManager, confirmed_overwrite: bool) -> StringName:
	if buff == null or ink_manager == null or not ink_manager.can_afford(buff.cost_ink):
		return &"cannot_afford"
	if will_overwrite(buff) and not confirmed_overwrite:
		return &"needs_confirm"
	if not ink_manager.spend(buff.cost_ink):
		return &"cannot_afford"
	apply_buff(buff)
	EventBus.sfx_requested.emit(&"shop_buy")
	return &"ok"


func advance_wave() -> void:
	var removed := false
	for i in range(global_buffs.size() - 1, -1, -1):
		var entry: Dictionary = global_buffs[i]
		var rem: int = int(entry.get("remaining_waves", 0))
		if rem > 0:
			rem -= 1
			if rem <= 0:
				global_buffs.remove_at(i)
				removed = true
			else:
				entry["remaining_waves"] = rem
	if removed:
		buffs_changed.emit()


## Rolls up to `count` randomized buffs compatible with the stage's petaks (E-02, E-05, E-13).
func roll_offers(petaks: Array[PetakPlot], count: int = 3, require_pattern_buff: bool = false) -> Array[BuffDef]:
	if DataRegistry == null:
		return []
	var pool: Array[BuffDef] = []
	for b: BuffDef in DataRegistry.get_all_buffs():
		if _is_buff_compatible(b, petaks):
			pool.append(b)

	var chosen: Array[BuffDef] = []
	while chosen.size() < count and not pool.is_empty():
		var idx := _pick_weighted_index(pool)
		chosen.append(pool[idx])
		pool.remove_at(idx)

	if require_pattern_buff and not chosen.is_empty() and not chosen.any(_is_pattern_buff):
		var pattern_pool: Array[BuffDef] = []
		for b: BuffDef in pool:
			if _is_pattern_buff(b):
				pattern_pool.append(b)
		if not pattern_pool.is_empty():
			chosen[chosen.size() - 1] = pattern_pool[_pick_weighted_index(pattern_pool)]
	return chosen


func _is_pattern_buff(buff: BuffDef) -> bool:
	return buff != null and buff.pattern_id != &""


func _is_buff_compatible(buff: BuffDef, petaks: Array[PetakPlot]) -> bool:
	if buff == null:
		return false
	if buff.category == BuffDef.Category.SUBPIXEL_PATTERN:
		var existing := get_existing_subpixel_buff(buff)
		if existing != null and existing.id == buff.id:
			return false
		var pattern := DataRegistry.get_pattern(buff.pattern_id) if DataRegistry != null else null
		if pattern == null:
			return false
		for petak: PetakPlot in petaks:
			if not is_instance_valid(petak) or petak.role_def == null:
				continue
			if buff.get_effect_for_role(petak.role_def.id).is_empty():
				continue
			if PatternDetector.pattern_fits_footprint(pattern, petak.get_allowed_local_cells()):
				return true
		return false
	if buff.category == BuffDef.Category.PETAK_EXPANSION:
		return _petak_expansions_bought < 2 and not petaks.is_empty()
	if buff.category == BuffDef.Category.RUNE_UNLOCK:
		return _is_rune_for_sale(buff.spell_id)
	if buff.stat_target == BuffDef.StatTarget.ENEMY_SLOW:
		var max_slow := DataRegistry.balance.max_enemy_slow_ratio if DataRegistry != null and DataRegistry.balance != null else 0.30
		if get_enemy_slow_ratio() >= max_slow:
			return false
	return true


## B-20: a rune is offered only while the player can't use it yet.
## Granted runes come from the active stage (set by Level).
var granted_runes: Array[StringName] = []


func _is_rune_for_sale(spell_id: StringName) -> bool:
	if spell_id == &"" or DataRegistry == null or DataRegistry.get_spell(spell_id) == null:
		return false
	if granted_runes.has(spell_id):
		return false
	return RunState == null or not RunState.unlocked_runes.has(spell_id)


func _pick_weighted_index(pool: Array[BuffDef]) -> int:
	var total := 0.0
	for b: BuffDef in pool:
		total += maxf(0.05, b.rarity_weight)
	var roll := randf() * total
	var acc := 0.0
	for i in range(pool.size()):
		acc += maxf(0.05, pool[i].rarity_weight)
		if roll <= acc:
			return i
	return pool.size() - 1


## Computes additive capped stat modifiers for a role + active patterns (E-03, E-06).
func get_modifiers_for_army(role_id: StringName, found_patterns: Array[StringName]) -> Dictionary:
	var active_subpixel_buffs: Array[BuffDef] = []
	var mods := {
		"hp_per_pixel": 0.0,
		"atk_flat": 0,
		"atk_mult": 0.0,
		"speed_mult": 0.0,
		"damage_reduction": 0.0,
		"hitbox_shrink": 0.0,
		"active_subpixel_buffs": active_subpixel_buffs,
		"active_labels": PackedStringArray(),
	}

	for pid: StringName in found_patterns:
		var b := subpixel_buffs.get(pid) as BuffDef
		if b == null:
			continue
		var eff := b.get_effect_for_role(role_id)
		if eff.is_empty():
			continue
		active_subpixel_buffs.append(b)
		_accumulate_effect(mods, int(eff["stat_target"]), float(eff["value"]), float(eff["hard_cap"]))

	for entry: Dictionary in global_buffs:
		var gb := entry.get("buff") as BuffDef
		if gb == null:
			continue
		var eff := gb.get_effect_for_role(role_id)
		if eff.is_empty():
			continue
		_accumulate_effect(mods, int(eff["stat_target"]), float(eff["value"]), float(eff["hard_cap"]))
		var rem: int = int(entry.get("remaining_waves", 0))
		var wave_tag := " (%dw)" % rem if rem > 0 else ""
		mods["active_labels"].append("%s (%s)%s" % [gb.display_name, gb.get_short_effect_text(role_id), wave_tag])

	return mods


func get_active_global_hud_summary() -> String:
	if global_buffs.is_empty():
		return ""
	var parts: PackedStringArray = []
	for entry: Dictionary in global_buffs:
		var gb := entry.get("buff") as BuffDef
		if gb == null:
			continue
		var rem: int = int(entry.get("remaining_waves", 0))
		var wave_tag := " (%dw)" % rem if rem > 0 else ""
		parts.append("%s%s" % [gb.get_short_effect_text(gb.target_role_id), wave_tag])
	return "Buffs: " + ", ".join(parts) if not parts.is_empty() else ""


func _accumulate_effect(mods: Dictionary, stat_target: int, val: float, hard_cap: float) -> void:
	match stat_target:
		BuffDef.StatTarget.HP_PER_PIXEL:
			mods["hp_per_pixel"] = float(mods["hp_per_pixel"]) + val
		BuffDef.StatTarget.ATK_FLAT:
			mods["atk_flat"] = int(mods["atk_flat"]) + roundi(val)
		BuffDef.StatTarget.ATK_MULT:
			mods["atk_mult"] = float(mods["atk_mult"]) + val
		BuffDef.StatTarget.SPEED_MULT:
			mods["speed_mult"] = float(mods["speed_mult"]) + val
		BuffDef.StatTarget.DAMAGE_REDUCTION:
			var cap := hard_cap if hard_cap > 0.0 else (DataRegistry.balance.max_damage_reduction_ratio if DataRegistry != null and DataRegistry.balance != null else 0.50)
			mods["damage_reduction"] = minf(cap, float(mods["damage_reduction"]) + val)
		BuffDef.StatTarget.HITBOX_SHRINK:
			var h_cap := hard_cap if hard_cap > 0.0 else 0.30
			mods["hitbox_shrink"] = minf(h_cap, float(mods["hitbox_shrink"]) + val)


func get_enemy_slow_ratio() -> float:
	var cap := DataRegistry.balance.max_enemy_slow_ratio if DataRegistry != null and DataRegistry.balance != null else 0.30
	var total := 0.0
	for entry: Dictionary in global_buffs:
		var b := entry.get("buff") as BuffDef
		if b != null and b.stat_target == BuffDef.StatTarget.ENEMY_SLOW:
			total += b.value
	return minf(cap, total)
