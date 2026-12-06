class_name BuffManager
extends Node
## Manages purchased subpixel and global buffs, petak compatibility filtering,
## overwrite detection, and additive capped modifier calculation (E-02..E-06, E-09).

signal buffs_changed
signal petak_expansion_applied(add_cols: int, add_rows: int)

const WORLD2_BUFF_FRACTAL_SPLIT: StringName = &"fractal_split"
const WORLD2_BUFF_OVERCLOCKED_GEOMETRY: StringName = &"overclocked_geometry"
const WORLD2_BUFF_SLAM_VAMPIRISM: StringName = &"slam_vampirism"

## Key: pattern_id (StringName) -> BuffDef (one unified subpixel buff per pattern;
## different patterns stack per role so each role can have multiple subpixel buffs).
var subpixel_buffs: Dictionary = {}
## Global permanent/multi-wave BuffDefs -> { "buff": BuffDef, "remaining_waves": int }
var global_buffs: Array[Dictionary] = []
var _petak_expansions_bought: int = 0
var _world2_special_buffs: Array[BuffDef] = []


func is_world2_special_buff(buff_id: StringName) -> bool:
	return (
		buff_id == WORLD2_BUFF_FRACTAL_SPLIT
		or buff_id == WORLD2_BUFF_OVERCLOCKED_GEOMETRY
		or buff_id == WORLD2_BUFF_SLAM_VAMPIRISM
	)


func has_special_buff(buff_id: StringName) -> bool:
	for entry: Dictionary in global_buffs:
		var gb: BuffDef = entry.get("buff") as BuffDef
		if gb != null and gb.id == buff_id:
			return true
	return false


func _get_effective_world_index() -> int:
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.has_method("get_effective_world_index"):
		return int(parent_node.call("get_effective_world_index"))
	if RunState != null:
		return RunState.current_world_index
	return 1


func _get_world2_special_buffs() -> Array[BuffDef]:
	if not _world2_special_buffs.is_empty():
		return _world2_special_buffs

	var fractal: BuffDef = BuffDef.new()
	fractal.id = WORLD2_BUFF_FRACTAL_SPLIT
	fractal.display_name = "Fractal Split"
	fractal.description = "Every 4 pixels lost on an army fires 2 ink shards at nearby enemies."
	fractal.category = BuffDef.Category.PERMANENT
	fractal.cost_ink = 6
	fractal.duration_waves = 0
	fractal.rarity_weight = 1.6

	var overclocked: BuffDef = BuffDef.new()
	overclocked.id = WORLD2_BUFF_OVERCLOCKED_GEOMETRY
	overclocked.display_name = "Overclocked Geometry"
	overclocked.description = "Doubles (2x) all subpixel pattern bonuses (2x2, Line3, T-Shape) and enlarges armies +20%."
	overclocked.category = BuffDef.Category.PERMANENT
	overclocked.cost_ink = 7
	overclocked.duration_waves = 0
	overclocked.rarity_weight = 1.6

	var vampirism: BuffDef = BuffDef.new()
	vampirism.id = WORLD2_BUFF_SLAM_VAMPIRISM
	vampirism.display_name = "Slam Vampirism"
	vampirism.description = "Kills with Lasso Slam or Battle Runes restore +2 Ink and heal 1 damaged pixel."
	vampirism.category = BuffDef.Category.PERMANENT
	vampirism.cost_ink = 6
	vampirism.duration_waves = 0
	vampirism.rarity_weight = 1.6

	_world2_special_buffs = [fractal, overclocked, vampirism]
	return _world2_special_buffs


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
	var candidates: Array[BuffDef] = DataRegistry.get_all_buffs()
	if _get_effective_world_index() >= 2:
		for special_buff: BuffDef in _get_world2_special_buffs():
			candidates.append(special_buff)
	for b: BuffDef in candidates:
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
	if is_world2_special_buff(buff.id):
		return _get_effective_world_index() >= 2 and not has_special_buff(buff.id)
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
	if buff.stat_target == BuffDef.StatTarget.ENEMY_SLOW:
		var max_slow := DataRegistry.balance.max_enemy_slow_ratio if DataRegistry != null and DataRegistry.balance != null else 0.30
		if get_enemy_slow_ratio() >= max_slow:
			return false
	if buff.stat_target == BuffDef.StatTarget.HITBOX_SHRINK:
		var max_shrink := buff.hard_cap if buff.hard_cap > 0.0 else 0.30
		if get_hitbox_shrink_ratio() >= max_shrink:
			return false
	return true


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
	var has_overclocked: bool = has_special_buff(WORLD2_BUFF_OVERCLOCKED_GEOMETRY)
	var pattern_mult: float = 2.0 if has_overclocked else 1.0
	var mods: Dictionary = {
		"hp_per_pixel": 0.0,
		"atk_flat": 0,
		"atk_mult": 0.0,
		"speed_mult": 0.0,
		"damage_reduction": 0.0,
		"hitbox_shrink": 0.0,
		"army_scale_mult": 1.20 if has_overclocked else 1.0,
		"fractal_split_active": has_special_buff(WORLD2_BUFF_FRACTAL_SPLIT),
		"slam_vampirism_active": has_special_buff(WORLD2_BUFF_SLAM_VAMPIRISM),
		"active_subpixel_buffs": active_subpixel_buffs,
		"active_labels": PackedStringArray(),
	}

	for pid: StringName in found_patterns:
		var b: BuffDef = subpixel_buffs.get(pid) as BuffDef
		if b == null:
			continue
		var eff: Dictionary = b.get_effect_for_role(role_id)
		if eff.is_empty():
			continue
		active_subpixel_buffs.append(b)
		var scaled_value: float = float(eff["value"]) * pattern_mult
		_accumulate_effect(mods, int(eff["stat_target"]), scaled_value, float(eff["hard_cap"]))

	for entry: Dictionary in global_buffs:
		var gb: BuffDef = entry.get("buff") as BuffDef
		if gb == null:
			continue
		if is_world2_special_buff(gb.id):
			mods["active_labels"].append(gb.display_name)
			continue
		var eff: Dictionary = gb.get_effect_for_role(role_id)
		if eff.is_empty():
			continue
		_accumulate_effect(mods, int(eff["stat_target"]), float(eff["value"]), float(eff["hard_cap"]))
		var rem: int = int(entry.get("remaining_waves", 0))
		var wave_tag: String = " (%dw)" % rem if rem > 0 else ""
		mods["active_labels"].append("%s (%s)%s" % [gb.display_name, gb.get_short_effect_text(role_id), wave_tag])

	return mods


func get_active_global_hud_summary() -> String:
	if global_buffs.is_empty():
		return ""
	var parts: PackedStringArray = []
	for entry: Dictionary in global_buffs:
		var gb: BuffDef = entry.get("buff") as BuffDef
		if gb == null:
			continue
		if is_world2_special_buff(gb.id):
			parts.append(gb.display_name)
			continue
		var rem: int = int(entry.get("remaining_waves", 0))
		var wave_tag: String = " (%dw)" % rem if rem > 0 else ""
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


func get_hitbox_shrink_ratio() -> float:
	var cap := 0.30
	var total := 0.0
	for entry: Dictionary in global_buffs:
		var b := entry.get("buff") as BuffDef
		if b != null and b.stat_target == BuffDef.StatTarget.HITBOX_SHRINK:
			if b.hard_cap > 0.0:
				cap = b.hard_cap
			total += b.value
	return minf(cap, total)
