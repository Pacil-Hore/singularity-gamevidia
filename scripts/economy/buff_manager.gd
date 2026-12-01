class_name BuffManager
extends Node
## Manages purchased subpixel and global buffs, petak compatibility filtering,
## overwrite detection, and additive capped modifier calculation (E-02..E-06, E-09).

signal buffs_changed

## Key: "%s::%s" % [role_id, pattern_id] -> BuffDef
var subpixel_buffs: Dictionary = {}
## Global permanent/multi-wave BuffDefs -> { "buff": BuffDef, "remaining_waves": int }
var global_buffs: Array[Dictionary] = []


static func _slot_key(role_id: StringName, pattern_id: StringName) -> String:
	return "%s::%s" % [String(role_id), String(pattern_id)]


func get_existing_subpixel_buff(buff: BuffDef) -> BuffDef:
	if buff == null or buff.category != BuffDef.Category.SUBPIXEL_PATTERN:
		return null
	var key := _slot_key(buff.target_role_id, buff.pattern_id)
	return subpixel_buffs.get(key) as BuffDef


func will_overwrite(buff: BuffDef) -> bool:
	var existing := get_existing_subpixel_buff(buff)
	return existing != null and existing.id != buff.id


func apply_buff(buff: BuffDef) -> void:
	if buff == null:
		return
	if buff.category == BuffDef.Category.SUBPIXEL_PATTERN:
		var key := _slot_key(buff.target_role_id, buff.pattern_id)
		subpixel_buffs[key] = buff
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
func roll_offers(petaks: Array[PetakPlot], count: int = 3) -> Array[BuffDef]:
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
	return chosen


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
			if buff.target_role_id != &"" and petak.role_def.id != buff.target_role_id:
				continue
			if PatternDetector.pattern_fits_footprint(pattern, petak.get_allowed_local_cells()):
				return true
		return false
	if buff.stat_target == BuffDef.StatTarget.ENEMY_SLOW:
		var max_slow := DataRegistry.balance.max_enemy_slow_ratio if DataRegistry != null and DataRegistry.balance != null else 0.30
		if get_enemy_slow_ratio() >= max_slow:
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
	var mods := {
		"hp_per_pixel": 0.0,
		"atk_flat": 0,
		"atk_mult": 0.0,
		"speed_mult": 0.0,
		"damage_reduction": 0.0,
		"active_labels": PackedStringArray(),
	}
	var applied_buffs: Array[BuffDef] = []

	for pid: StringName in found_patterns:
		var b := subpixel_buffs.get(_slot_key(role_id, pid)) as BuffDef
		if b != null:
			applied_buffs.append(b)

	for entry: Dictionary in global_buffs:
		var gb := entry.get("buff") as BuffDef
		if gb != null and (gb.target_role_id == &"" or gb.target_role_id == role_id):
			applied_buffs.append(gb)

	for b: BuffDef in applied_buffs:
		match b.stat_target:
			BuffDef.StatTarget.HP_PER_PIXEL:
				mods["hp_per_pixel"] = float(mods["hp_per_pixel"]) + b.value
				mods["active_labels"].append("%s (+%d HP/px)" % [b.display_name, roundi(b.value)])
			BuffDef.StatTarget.ATK_FLAT:
				mods["atk_flat"] = int(mods["atk_flat"]) + roundi(b.value)
				mods["active_labels"].append("%s (+%d ATK)" % [b.display_name, roundi(b.value)])
			BuffDef.StatTarget.ATK_MULT:
				mods["atk_mult"] = float(mods["atk_mult"]) + b.value
				mods["active_labels"].append("%s (+%d%% ATK)" % [b.display_name, roundi(b.value * 100.0)])
			BuffDef.StatTarget.SPEED_MULT:
				mods["speed_mult"] = float(mods["speed_mult"]) + b.value
				mods["active_labels"].append("%s (+%d%% SPD)" % [b.display_name, roundi(b.value * 100.0)])
			BuffDef.StatTarget.DAMAGE_REDUCTION:
				var cap := b.hard_cap if b.hard_cap > 0.0 else (DataRegistry.balance.max_damage_reduction_ratio if DataRegistry != null and DataRegistry.balance != null else 0.50)
				mods["damage_reduction"] = minf(cap, float(mods["damage_reduction"]) + b.value)
				mods["active_labels"].append("%s (-%d%% DMG)" % [b.display_name, roundi(b.value * 100.0)])

	return mods


func get_enemy_slow_ratio() -> float:
	var cap := DataRegistry.balance.max_enemy_slow_ratio if DataRegistry != null and DataRegistry.balance != null else 0.30
	var total := 0.0
	for entry: Dictionary in global_buffs:
		var b := entry.get("buff") as BuffDef
		if b != null and b.stat_target == BuffDef.StatTarget.ENEMY_SLOW:
			total += b.value
	return minf(cap, total)
