class_name PatternDetector
extends Node
## Pure geometry pattern scanner (C-06).
## Scans drawn grid cells against PatternDef masks and emits signals only.
## Never references roles, buffs, enemies, spells, stages, or story.

signal pattern_found(army_id: StringName, pattern_id: StringName)
signal pattern_near_miss(army_id: StringName, pattern_id: StringName, missing_cells: Array[Vector2i])
signal scan_completed(army_id: StringName, found_ids: Array[StringName], matched_cells_by_pattern: Dictionary)

## Optional explicit pattern list editable in the Inspector.
@export var patterns: Array[PatternDef] = []
## Only scans patterns matching this group tag (leave empty to scan all).
@export var group_filter: StringName = &"subpixel"
## When true, merges in all PatternDef assets discovered by DataRegistry.
@export var auto_load_from_registry: bool = true
## Automatically connects to PetakPlot nodes in the scene tree.
@export var auto_connect_petaks: bool = true
## Scans each connected component independently (useful for freehand terrain runes).
@export var scan_by_component: bool = false
## When true, checks and emits 1-pixel near-miss signals.
@export var detect_near_misses: bool = true
## When true, scans all candidate placements of each pattern to report overlap counts.
@export var detect_multiple_matches: bool = false

var _found_by_army: Dictionary = {} # StringName -> Array[StringName]
var _matched_cells_by_army: Dictionary = {} # StringName -> Dictionary (pattern_id -> Array[Vector2i])
var _match_counts_by_army: Dictionary = {} # StringName -> Dictionary (pattern_id -> int)
var _near_misses_by_army: Dictionary = {} # StringName -> Dictionary (pattern_id -> Array[Vector2i])
var _connected_petaks: Dictionary = {} # int (instance_id) -> true


func _ready() -> void:
	if auto_connect_petaks:
		call_deferred("connect_scene_petaks")


## Connects to all PetakPlot nodes currently in the "petak_plots" group.
func connect_scene_petaks() -> void:
	for node in get_tree().get_nodes_in_group("petak_plots"):
		if node is PetakPlot:
			connect_petak(node as PetakPlot)


## Connects a single PetakPlot so edits automatically trigger a scan.
func connect_petak(petak: PetakPlot) -> void:
	if petak == null:
		return
	var iid := petak.get_instance_id()
	if _connected_petaks.has(iid):
		return
	_connected_petaks[iid] = true
	petak.cells_changed.connect(func(petak_id: StringName, local_cells: Array[Vector2i]) -> void:
		scan_cells(petak_id, local_cells, petak.get_allowed_local_cells())
	)


## Limits scanning to the specified PatternDef IDs loaded from DataRegistry.
## Passing an empty array disables pattern scanning until patterns are tracked.
func set_tracked_pattern_ids(ids: Array[StringName]) -> void:
	auto_load_from_registry = false
	patterns.clear()
	_found_by_army.clear()
	_matched_cells_by_army.clear()
	_match_counts_by_army.clear()
	_near_misses_by_army.clear()
	if DataRegistry == null:
		return
	for pid: StringName in ids:
		var p := DataRegistry.get_pattern(pid)
		if p != null and (group_filter == &"" or p.pattern_group == group_filter):
			patterns.append(p)


## Scans drawn cells against all configured PatternDefs and emits pattern_found / pattern_near_miss.
## Returns an Array[StringName] of matched pattern IDs.
func scan_cells(army_id: StringName, drawn_cells: Array[Vector2i], allowed_cells: Array[Vector2i] = []) -> Array[StringName]:
	if get_active_patterns().is_empty():
		_found_by_army[army_id] = ([] as Array[StringName])
		_matched_cells_by_army[army_id] = {}
		_match_counts_by_army[army_id] = {}
		_near_misses_by_army[army_id] = {}
		return []
	if scan_by_component:
		return _scan_components(army_id, drawn_cells, allowed_cells)
	return _scan_cell_group(army_id, drawn_cells, allowed_cells)


func _scan_components(army_id: StringName, drawn_cells: Array[Vector2i], allowed_cells: Array[Vector2i]) -> Array[StringName]:
	var components := ShapeUtils.get_connected_components(drawn_cells, true)
	var all_found: Array[StringName] = []
	var combined_matched: Dictionary = {}
	var combined_near: Dictionary = {}

	for comp_untyped in components:
		var comp: Array[Vector2i] = []
		comp.assign(comp_untyped)
		var res := _scan_cell_group(army_id, comp, allowed_cells, false)
		for pid: StringName in res:
			if not all_found.has(pid):
				all_found.append(pid)
		var comp_matched: Dictionary = _matched_cells_by_army.get(army_id, {})
		for pid: StringName in comp_matched.keys():
			combined_matched[pid] = comp_matched[pid]
		var comp_near: Dictionary = _near_misses_by_army.get(army_id, {})
		for pid: StringName in comp_near.keys():
			combined_near[pid] = comp_near[pid]

	_found_by_army[army_id] = all_found
	_matched_cells_by_army[army_id] = combined_matched
	_near_misses_by_army[army_id] = combined_near
	scan_completed.emit(army_id, all_found, combined_matched)
	return all_found


func _scan_cell_group(
	army_id: StringName,
	drawn_cells: Array[Vector2i],
	allowed_cells: Array[Vector2i],
	emit_completed: bool = true
) -> Array[StringName]:
	var drawn_set: Dictionary = {}
	for c: Vector2i in drawn_cells:
		drawn_set[c] = true

	var allowed_set: Dictionary = {}
	for c: Vector2i in allowed_cells:
		allowed_set[c] = true

	var found_ids: Array[StringName] = []
	var matched_map: Dictionary = {}
	var match_count_map: Dictionary = {}
	var near_miss_map: Dictionary = {}

	for pattern: PatternDef in get_active_patterns():
		var result := _match_pattern(pattern, drawn_cells, drawn_set, allowed_set)
		if result["matched"]:
			found_ids.append(pattern.id)
			matched_map[pattern.id] = result["matched_cells"]
			match_count_map[pattern.id] = int(result.get("match_count", 1))
			pattern_found.emit(army_id, pattern.id)
			if EventBus != null:
				EventBus.pattern_found.emit(army_id, pattern.id)
		elif detect_near_misses and not (result["missing_cells"] as Array).is_empty():
			var missing: Array[Vector2i] = []
			missing.assign(result["missing_cells"])
			near_miss_map[pattern.id] = missing
			pattern_near_miss.emit(army_id, pattern.id, missing)
			if EventBus != null:
				EventBus.pattern_near_miss.emit(army_id, pattern.id, missing)

	_found_by_army[army_id] = found_ids
	_matched_cells_by_army[army_id] = matched_map
	_match_counts_by_army[army_id] = match_count_map
	_near_misses_by_army[army_id] = near_miss_map
	if emit_completed:
		scan_completed.emit(army_id, found_ids, matched_map)
	return found_ids


func get_found_patterns(army_id: StringName) -> Array[StringName]:
	if not _found_by_army.has(army_id):
		return []
	var out: Array[StringName] = []
	for pid: StringName in _found_by_army[army_id]:
		out.append(pid)
	return out


func get_matched_cells(army_id: StringName) -> Dictionary:
	return _matched_cells_by_army.get(army_id, {})


func get_total_match_count(army_id: StringName) -> int:
	var counts: Dictionary = _match_counts_by_army.get(army_id, {})
	var total := 0
	for pid: StringName in counts.keys():
		total += int(counts[pid])
	return total


func get_near_misses(army_id: StringName) -> Dictionary:
	return _near_misses_by_army.get(army_id, {})


## Returns true if at least one valid variant of pattern physically fits inside allowed_cells (E-05 helper).
static func pattern_fits_footprint(pattern: PatternDef, allowed_cells: Array[Vector2i]) -> bool:
	if pattern == null or allowed_cells.is_empty():
		return false

	var allowed_set: Dictionary = {}
	for c: Vector2i in allowed_cells:
		allowed_set[c] = true

	var variants := pattern.get_normalized_variants()
	for variant_untyped in variants:
		var variant: Array[Vector2i] = variant_untyped
		if variant.is_empty():
			continue
		var anchor := variant[0]
		for target_cell: Vector2i in allowed_cells:
			var offset := target_cell - anchor
			var fits := true
			for mc: Vector2i in variant:
				if not allowed_set.has(mc + offset):
					fits = false
					break
			if fits:
				return true
	return false


func get_active_patterns() -> Array[PatternDef]:
	var merged: Array[PatternDef] = []
	var seen: Dictionary = {}

	for p: PatternDef in patterns:
		if p != null and p.id != &"" and not seen.has(p.id):
			if group_filter == &"" or p.pattern_group == group_filter:
				seen[p.id] = true
				merged.append(p)

	if auto_load_from_registry and DataRegistry != null:
		for p: PatternDef in DataRegistry.get_all_patterns():
			if p != null and p.id != &"" and not seen.has(p.id):
				if group_filter == &"" or p.pattern_group == group_filter:
					seen[p.id] = true
					merged.append(p)

	return merged


func _match_pattern(
	pattern: PatternDef,
	drawn_cells: Array[Vector2i],
	drawn_set: Dictionary,
	allowed_set: Dictionary
) -> Dictionary:
	var empty_cells: Array[Vector2i] = []
	if pattern == null or drawn_cells.is_empty():
		return {"matched": false, "matched_cells": empty_cells, "missing_cells": empty_cells}

	var variants := pattern.get_normalized_variants()
	var best_missing: Array[Vector2i] = []
	var combined_hits: Array[Vector2i] = []
	var combined_hit_set: Dictionary = {}
	var match_count := 0

	for variant_untyped in variants:
		var variant: Array[Vector2i] = variant_untyped
		if variant.is_empty():
			continue

		var exact_size_ok := pattern.allow_extra_pixels or drawn_cells.size() == variant.size()
		var near_miss_size_ok := detect_near_misses and (pattern.allow_extra_pixels or drawn_cells.size() == variant.size() - 1)
		if not exact_size_ok and not near_miss_size_ok:
			continue

		var candidate_offsets: Dictionary = {}
		for dc: Vector2i in drawn_cells:
			for mc: Vector2i in variant:
				candidate_offsets[dc - mc] = true

		for offset: Vector2i in candidate_offsets.keys():
			var hit_cells: Array[Vector2i] = []
			var missing: Array[Vector2i] = []
			for mc: Vector2i in variant:
				var world_mc := mc + offset
				if drawn_set.has(world_mc):
					hit_cells.append(world_mc)
				else:
					missing.append(world_mc)
					if missing.size() > 1:
						break

			if missing.is_empty() and exact_size_ok:
				match_count += 1
				if not detect_multiple_matches:
					return {"matched": true, "matched_cells": hit_cells, "match_count": 1, "missing_cells": empty_cells}
				for hc: Vector2i in hit_cells:
					if not combined_hit_set.has(hc):
						combined_hit_set[hc] = true
						combined_hits.append(hc)
			elif missing.size() == 1 and near_miss_size_ok and best_missing.is_empty():
				var missing_cell := missing[0]
				if allowed_set.is_empty() or allowed_set.has(missing_cell):
					best_missing = missing

	if match_count > 0:
		return {"matched": true, "matched_cells": combined_hits, "match_count": match_count, "missing_cells": empty_cells}
	return {"matched": false, "matched_cells": empty_cells, "match_count": 0, "missing_cells": best_missing}
