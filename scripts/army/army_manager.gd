class_name ArmyManager
extends Node
## Owns deployed ArmyEntity instances, handling Deploy (D-05), Recall/Edit,
## Recycle (D-07), and stage-to-stage blueprint persistence (D-06).

signal army_deployed(army: ArmyEntity)
signal army_recalled(army_id: StringName)
signal army_recycled(army_id: StringName, ink_refunded: int)

@export var army_scene: PackedScene = preload("res://scenes/entities/ArmyEntity.tscn")
@export var deploy_container_path: NodePath

var _deployed_by_id: Dictionary = {} # StringName -> ArmyEntity
var arena_bounds: Rect2 = Rect2()
var solid_cell_check: Callable


func has_deployed_army(army_id: StringName) -> bool:
	var existing := _deployed_by_id.get(army_id) as ArmyEntity
	return existing != null and is_instance_valid(existing)


func get_deployed_army(army_id: StringName) -> ArmyEntity:
	var existing := _deployed_by_id.get(army_id) as ArmyEntity
	return existing if existing != null and is_instance_valid(existing) else null


func get_all_deployed_armies() -> Array[ArmyEntity]:
	var out: Array[ArmyEntity] = []
	for key: StringName in _deployed_by_id.keys():
		var army := _deployed_by_id[key] as ArmyEntity
		if army != null and is_instance_valid(army):
			out.append(army)
	return out


func has_host_army_for_guardian() -> bool:
	for army: ArmyEntity in get_all_deployed_armies():
		if army.current_hp > 0.0 and (army.role_def == null or not army.role_def.requires_tethered_host):
			return true
	return false


func find_untethered_host(near_pos: Vector2) -> ArmyEntity:
	var best: ArmyEntity = null
	var best_dist := INF
	for army: ArmyEntity in get_all_deployed_armies():
		if army.current_hp <= 0.0:
			continue
		if army.role_def != null and army.role_def.requires_tethered_host:
			continue
		if army.tethered_partner != null and is_instance_valid(army.tethered_partner):
			continue
		var d := army.global_position.distance_to(near_pos)
		if d < best_dist:
			best_dist = d
			best = army
	return best


## Converts drawn cells inside petak into a deployed ArmyEntity (D-02, D-05).
func deploy_from_petak(
	petak: PetakPlot,
	draw_layer: TileMapLayer,
	pattern_detector: PatternDetector = null,
	modifiers: Dictionary = {}
) -> ArmyEntity:
	if petak == null or army_scene == null:
		return null
	if has_deployed_army(petak.petak_id):
		return null

	var local_cells := petak.get_drawn_local_cells()
	if local_cells.is_empty():
		return null

	var world_cells := petak.get_drawn_world_cells()
	var spawn_world := _compute_shape_world_center(world_cells, draw_layer, petak.get_world_center())

	var stats := StatCalculator.compute_stats(local_cells, petak.role_def, null, modifiers)
	var found_patterns: Array[StringName] = []
	if pattern_detector != null:
		found_patterns = pattern_detector.get_found_patterns(petak.petak_id)

	if draw_layer != null:
		for wc: Vector2i in world_cells:
			draw_layer.erase_cell(wc)
	petak.clear_drawn_cells()

	var army := army_scene.instantiate() as ArmyEntity
	var parent_node := get_node_or_null(deploy_container_path) if not deploy_container_path.is_empty() else get_parent()
	if parent_node == null:
		parent_node = get_tree().current_scene
	parent_node.add_child(army)
	army.global_position = spawn_world
	army.arena_bounds = arena_bounds
	army.solid_cell_check = solid_cell_check
	army.setup(petak.petak_id, petak.role_def, local_cells, found_patterns, stats)
	army.destroyed.connect(func(_destroyed_army: ArmyEntity) -> void:
		_deployed_by_id.erase(petak.petak_id)
	)
	_deployed_by_id[petak.petak_id] = army

	if RunState != null:
		var role_id := petak.role_def.id if petak.role_def != null else &""
		RunState.save_army_blueprint(petak.petak_id, role_id, local_cells, true)

	army.play_deploy_pop()
	army_deployed.emit(army)
	if EventBus != null:
		EventBus.army_deployed.emit(petak.petak_id)
	return army


## Returns a deployed army back onto its petak grid so the player can edit it.
func recall_army_to_petak(
	army: ArmyEntity,
	petak: PetakPlot,
	draw_layer: TileMapLayer,
	draw_source_id: int = 0,
	draw_atlas_coords: Vector2i = Vector2i.ZERO
) -> bool:
	if army == null or not is_instance_valid(army) or petak == null:
		return false
	if not petak.get_drawn_local_cells().is_empty():
		return false

	var saved_cells: Array[Vector2i] = army.local_cells.duplicate()
	army.clear_tether()
	_deployed_by_id.erase(army.army_id)
	army.queue_free()

	if draw_layer != null:
		for local_c: Vector2i in saved_cells:
			var world_c := petak.origin_cell + local_c
			if petak.contains_world_cell(world_c) and not petak.is_protected_world_cell(world_c):
				draw_layer.set_cell(world_c, draw_source_id, draw_atlas_coords)

	petak.load_recalled_local_cells(saved_cells)
	if RunState != null:
		var role_id := petak.role_def.id if petak.role_def != null else &""
		RunState.save_army_blueprint(petak.petak_id, role_id, saved_cells, false)

	army_recalled.emit(petak.petak_id)
	if EventBus != null:
		EventBus.army_recalled.emit(petak.petak_id)
	return true


## Destroys a deployed army, clears its blueprint, and refunds floor(pixels / 2) ink (D-07).
func recycle_army(army: ArmyEntity, ink_manager: InkManager) -> int:
	if army == null or not is_instance_valid(army):
		return 0

	var aid := army.army_id
	var refund := ink_manager.get_recycle_refund(army.get_pixel_count()) if ink_manager != null else floori(float(army.get_pixel_count()) * 0.5)
	army.clear_tether()
	_deployed_by_id.erase(aid)
	army.queue_free()

	if RunState != null:
		RunState.remove_army_blueprint(aid)
	if ink_manager != null and refund > 0:
		ink_manager.add(refund)

	army_recycled.emit(aid, refund)
	if EventBus != null:
		EventBus.army_recycled.emit(aid, refund)
	return refund


## Restores any saved blueprints from RunState onto matching petaks at stage start (D-06).
func restore_saved_blueprints_to_petaks(
	petaks: Array[PetakPlot],
	draw_layer: TileMapLayer,
	draw_source_id: int = 0,
	draw_atlas_coords: Vector2i = Vector2i.ZERO
) -> void:
	if RunState == null or RunState.saved_armies.is_empty():
		return
	for petak: PetakPlot in petaks:
		var bp: Dictionary = RunState.get_army_blueprint(petak.petak_id)
		if bp.is_empty():
			continue
		var cells: Array[Vector2i] = []
		cells.assign(bp.get("local_cells", []))
		if cells.is_empty():
			continue
		if draw_layer != null:
			for local_c: Vector2i in cells:
				var world_c := petak.origin_cell + local_c
				if petak.contains_world_cell(world_c) and not petak.is_protected_world_cell(world_c):
					draw_layer.set_cell(world_c, draw_source_id, draw_atlas_coords)
		petak.load_recalled_local_cells(cells)


func find_nearest_army(world_pos: Vector2, max_dist: float = INF) -> ArmyEntity:
	var best: ArmyEntity = null
	var best_dist := max_dist
	for army: ArmyEntity in get_all_deployed_armies():
		if army.is_popping:
			continue
		var d := army.get_interact_distance_to(world_pos)
		if d <= best_dist:
			best_dist = d
			best = army
	return best


func _compute_shape_world_center(world_cells: Array[Vector2i], draw_layer: TileMapLayer, fallback: Vector2) -> Vector2:
	if world_cells.is_empty() or draw_layer == null:
		return fallback
	var bounds := ShapeUtils.get_bounds(world_cells)
	var ts := float(GameConfig.TILE_SIZE)
	var tl := draw_layer.map_to_local(bounds.position) - Vector2(ts * 0.5, ts * 0.5)
	var center_local := tl + Vector2(bounds.size) * ts * 0.5
	return draw_layer.to_global(center_local)
