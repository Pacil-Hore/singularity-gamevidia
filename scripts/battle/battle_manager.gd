class_name BattleManager
extends Node
## Real-time wave & battle loop controller (B-01, B-02, B-07).
## Manages PREP -> BATTLE -> INTER_WAVE -> VICTORY / DEFEAT using StageDef waves.

enum Phase { PREP, BATTLE, INTER_WAVE, VICTORY, DEFEAT }

signal phase_changed(new_phase: Phase)
signal wave_updated(current_wave: int, total_waves: int)

const WORLD2_COUNT_MULTIPLIER: float = 1.4
const WORLD2_HP_MULTIPLIER: float = 1.25
const PHALANX_CLUSTER_INTERVAL: float = 0.35
const PHALANX_FOLLOWUP_DELAY: float = 1.2
const PINCER_PAIR_INTERVAL: float = 1.1

@export var enemy_scene: PackedScene = preload("res://scenes/entities/EnemyEntity.tscn")
@export var stage_def: StageDef = preload("res://data/stages/stage_01.tres")

var current_phase: Phase = Phase.PREP
var current_wave_idx: int = 0
var defeat_reason: String = "You fell in battle. Try reshaping your army!"
var sim_time_scale: float = 1.0
var armies_lost: int = 0
var pixels_eroded: int = 0
var gold_kills: int = 0

var _solid_layer: TileMapLayer
var _ink_manager: InkManager
var _buff_manager: BuffManager
var _player: Node2D
var _telegraph: EdgeTelegraph
var _spawn_parent: Node2D

var _pending_spawns: Array[Dictionary] = []
var _wave_elapsed: float = 0.0
var _pickup_spawn_timer: float = 6.0
var _active_enemies: Array[EnemyEntity] = []
var _arena_rect_world: Rect2 = Rect2(-576, -320, 1152, 640)
var _w3_speed_mult: float = 1.0
var _w3_attack_mult: float = 1.0
var _w3_hp_mult: float = 1.0
var _w3_arena_law: StringName = &""
var _colossus_def_cache: EnemyDef = null


func set_world3_wave_modifiers(speed_mult: float, attack_mult: float, hp_mult: float, arena_law: StringName) -> void:
	_w3_speed_mult = speed_mult
	_w3_attack_mult = attack_mult
	_w3_hp_mult = hp_mult
	_w3_arena_law = arena_law


func clear_world3_wave_modifiers() -> void:
	_w3_speed_mult = 1.0
	_w3_attack_mult = 1.0
	_w3_hp_mult = 1.0
	_w3_arena_law = &""


func setup(
	p_stage: StageDef,
	p_solid_layer: TileMapLayer,
	p_ink_manager: InkManager,
	p_player: Node2D,
	p_telegraph: EdgeTelegraph,
	p_spawn_parent: Node2D,
	p_buff_manager: BuffManager = null
) -> void:
	if p_stage != null:
		stage_def = p_stage
	_solid_layer = p_solid_layer
	_ink_manager = p_ink_manager
	_buff_manager = p_buff_manager
	_player = p_player
	_telegraph = p_telegraph
	_spawn_parent = p_spawn_parent

	_compute_arena_bounds()
	if _player != null and _player.has_signal("died"):
		if not _player.died.is_connected(_on_player_died):
			_player.died.connect(_on_player_died)

	current_wave_idx = 0
	armies_lost = 0
	pixels_eroded = 0
	gold_kills = 0
	_set_phase(Phase.PREP)
	_refresh_telegraphs()
	wave_updated.emit(1, get_total_waves())


func record_army_destroyed() -> void:
	armies_lost += 1


func record_pixel_eroded() -> void:
	pixels_eroded += 1


func get_current_wave_def() -> WaveDef:
	if stage_def == null or current_wave_idx < 0 or current_wave_idx >= stage_def.waves.size():
		return null
	return stage_def.waves[current_wave_idx]


func get_total_waves() -> int:
	return stage_def.waves.size() if stage_def != null else 0


func is_prep_or_inter_wave() -> bool:
	return current_phase == Phase.PREP or current_phase == Phase.INTER_WAVE


func start_next_wave() -> void:
	if not is_prep_or_inter_wave():
		return
	if stage_def == null or current_wave_idx >= stage_def.waves.size():
		return

	var wave: WaveDef = stage_def.waves[current_wave_idx]
	_build_spawn_queue(wave)
	if _pending_spawns.is_empty():
		return
	_wave_elapsed = 0.0
	_pickup_spawn_timer = 5.0
	if _telegraph != null:
		_telegraph.clear_telegraphs()

	_set_phase(Phase.BATTLE)
	_set_armies_battle_active(true)
	wave_updated.emit(current_wave_idx + 1, get_total_waves())
	if EventBus != null:
		EventBus.wave_started.emit(current_wave_idx + 1)


func _process(delta: float) -> void:
	if current_phase == Phase.PREP or current_phase == Phase.BATTLE or current_phase == Phase.INTER_WAVE:
		if _check_out_of_resources_defeat():
			return

	if current_phase != Phase.BATTLE:
		return

	_wave_elapsed += delta * sim_time_scale
	_pickup_spawn_timer -= delta * sim_time_scale
	if _pickup_spawn_timer <= 0.0:
		_pickup_spawn_timer = 9.0
		_try_spawn_zone_pickup()
	while not _pending_spawns.is_empty() and float(_pending_spawns[0]["time"]) <= _wave_elapsed:
		var item: Dictionary = _pending_spawns.pop_front()
		var item_colossus: bool = bool(item.get("colossus", false))
		_spawn_enemy(item["enemy_id"], item["pos"], bool(item["gold"]), item_colossus)

	if _w3_arena_law == &"gravity_well":
		_apply_gravity_well_pull(delta * sim_time_scale)

	# Clean dead references
	for i in range(_active_enemies.size() - 1, -1, -1):
		if not is_instance_valid(_active_enemies[i]):
			_active_enemies.remove_at(i)

	if _pending_spawns.is_empty() and _active_enemies.is_empty():
		_on_wave_cleared()


func _build_spawn_queue(wave: WaveDef) -> void:
	_pending_spawns.clear()
	if wave == null:
		return
	var world_index: int = _get_effective_world_index()
	if world_index == 1:
		for entry: WaveSpawnEntry in wave.entries:
			if entry == null:
				continue
			var entry_count: int = maxi(1, entry.count)
			for i: int in range(entry_count):
				var t: float = entry.delay_sec + float(i) * maxf(0.1, entry.interval_sec)
				var pos: Vector2 = _get_edge_spawn_pos(entry.spawn_edge, i, entry_count)
				var make_gold: bool = entry.force_gold and i == 0
				_pending_spawns.append({
					"time": t,
					"enemy_id": entry.enemy_id,
					"pos": pos,
					"gold": make_gold,
				})
		_pending_spawns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["time"]) < float(b["time"])
		)
		return

	var scaled_counts: Array[int] = _compute_scaled_entry_counts(wave.entries, WORLD2_COUNT_MULTIPLIER)
	if world_index == 2:
		_build_world2_formation_queue(wave.entries, scaled_counts)
		return

	for entry_idx: int in range(wave.entries.size()):
		var entry: WaveSpawnEntry = wave.entries[entry_idx]
		if entry == null:
			continue
		var entry_count: int = scaled_counts[entry_idx]
		for i: int in range(entry_count):
			var t: float = entry.delay_sec + float(i) * maxf(0.1, entry.interval_sec)
			var pos: Vector2 = _get_edge_spawn_pos(entry.spawn_edge, i, entry_count)
			var make_gold: bool = entry.force_gold and i == 0
			_pending_spawns.append({
				"time": t,
				"enemy_id": entry.enemy_id,
				"pos": pos,
				"gold": make_gold,
				"colossus": false,
			})
	if world_index == 3 and _should_spawn_colossus():
		var colossus_pos: Vector2 = Vector2(_arena_rect_world.end.x, _arena_rect_world.get_center().y)
		_pending_spawns.append({
			"time": 1.6,
			"enemy_id": &"singularity_colossus",
			"pos": colossus_pos,
			"gold": false,
			"colossus": true,
		})
	_pending_spawns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["time"]) < float(b["time"])
	)


func get_colossus_def_for_intel(world_index: int) -> EnemyDef:
	if world_index != 3 or not _should_spawn_colossus():
		return null
	return _get_colossus_def()


func _should_spawn_colossus() -> bool:
	if RunState == null or _get_effective_world_index() != 3:
		return false
	if RunState.current_stage_index == 2 and current_wave_idx == 2:
		return true
	if RunState.current_stage_index >= 3:
		return true
	return false


func _get_colossus_def() -> EnemyDef:
	if _colossus_def_cache != null:
		return _colossus_def_cache
	var cdef: EnemyDef = EnemyDef.new()
	cdef.id = &"singularity_colossus"
	cdef.display_name = "Singularity Colossus"
	cdef.max_hp = 210.0
	cdef.attack_damage = 14.0
	cdef.attack_interval = 1.5
	cdef.move_speed = 20.0
	cdef.attack_range_px = 38.0
	cdef.ink_reward = 10
	cdef.destroys_pixels = false
	cdef.is_gold_variant_allowed = false
	cdef.target_army_bias = 1.4
	cdef.visual_color = Color("#FF4D6D")
	var mask: Array[Vector2i] = []
	for mx: int in range(5):
		for my: int in range(5):
			mask.append(Vector2i(mx, my))
	cdef.pixel_mask = mask
	_colossus_def_cache = cdef
	return _colossus_def_cache


func _apply_gravity_well_pull(sim_dt: float) -> void:
	var center: Vector2 = _arena_rect_world.get_center()
	var pull_step: float = 18.0 * sim_dt
	for node: Node in get_tree().get_nodes_in_group("armies"):
		if node is ArmyEntity:
			var army: ArmyEntity = node as ArmyEntity
			if is_instance_valid(army) and army.is_deployed and not army.is_lassoed and army.current_hp > 0.0:
				var to_c: Vector2 = center - army.global_position
				if to_c.length() > 16.0:
					army.global_position += to_c.normalized() * pull_step
	for enemy: EnemyEntity in _active_enemies:
		if is_instance_valid(enemy) and enemy.current_hp > 0.0:
			var to_c: Vector2 = center - enemy.global_position
			if to_c.length() > 16.0:
				enemy.global_position += to_c.normalized() * pull_step


func _sync_colossus_jam_state() -> void:
	if _spawn_parent == null or not _spawn_parent.has_method("sync_colossus_plot_jam"):
		return
	var has_alive_colossus: bool = false
	for enemy: EnemyEntity in _active_enemies:
		if is_instance_valid(enemy) and enemy.is_colossus and enemy.current_hp > 0.0:
			has_alive_colossus = true
			break
	_spawn_parent.call("sync_colossus_plot_jam", has_alive_colossus)


func _on_colossus_fractured(colossus: EnemyEntity) -> void:
	if colossus == null or not is_instance_valid(colossus):
		return
	var top_y: float = lerpf(_arena_rect_world.position.y, _arena_rect_world.end.y, 0.22)
	var bottom_y: float = lerpf(_arena_rect_world.position.y, _arena_rect_world.end.y, 0.78)
	var spawn_x: float = clampf(colossus.global_position.x, _arena_rect_world.position.x + 32.0, _arena_rect_world.end.x)
	_spawn_enemy(&"line_runner", Vector2(spawn_x, top_y), false, false, 1.2)
	_spawn_enemy(&"line_runner", Vector2(spawn_x, bottom_y), false, false, 1.2)


func _get_effective_world_index() -> int:
	if stage_def != null and stage_def.is_tutorial:
		return 1
	if RunState != null:
		return RunState.current_world_index
	return 1


func _get_enemy_hp_multiplier() -> float:
	var world_index: int = _get_effective_world_index()
	if world_index >= 2:
		return WORLD2_HP_MULTIPLIER
	return 1.0


func _compute_scaled_entry_counts(entries: Array[WaveSpawnEntry], multiplier: float) -> Array[int]:
	return BattleManager.compute_scaled_entry_counts(entries, multiplier)


static func compute_scaled_entry_counts(entries: Array[WaveSpawnEntry], multiplier: float) -> Array[int]:
	var counts: Array[int] = []
	var valid_indices: Array[int] = []
	var base_total: int = 0
	for idx: int in range(entries.size()):
		var entry: WaveSpawnEntry = entries[idx]
		if entry == null:
			counts.append(0)
			continue
		var base_count: int = maxi(1, entry.count)
		counts.append(base_count)
		valid_indices.append(idx)
		base_total += base_count

	if valid_indices.is_empty() or multiplier <= 1.0:
		return counts

	var target_total: int = int(ceil(float(base_total) * multiplier))
	var extra_needed: int = maxi(0, target_total - base_total)
	var cursor: int = 0
	while extra_needed > 0:
		var target_idx: int = valid_indices[cursor % valid_indices.size()]
		counts[target_idx] = counts[target_idx] + 1
		extra_needed -= 1
		cursor += 1
	return counts


func _build_world2_formation_queue(entries: Array[WaveSpawnEntry], scaled_counts: Array[int]) -> void:
	var descriptors: Array[Dictionary] = []
	for entry_idx: int in range(entries.size()):
		var entry: WaveSpawnEntry = entries[entry_idx]
		if entry == null:
			continue
		var entry_count: int = scaled_counts[entry_idx]
		var edef: EnemyDef = DataRegistry.get_enemy(entry.enemy_id) if DataRegistry != null else null
		var enemy_hp: float = edef.max_hp if edef != null else 20.0
		var enemy_speed: float = edef.move_speed if edef != null else 42.0
		for i: int in range(entry_count):
			var make_gold: bool = entry.force_gold and i == 0
			descriptors.append({
				"enemy_id": entry.enemy_id,
				"gold": make_gold,
				"edge": entry.spawn_edge,
				"max_hp": enemy_hp,
				"move_speed": enemy_speed,
			})

	if descriptors.is_empty():
		return

	descriptors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var hp_a: float = float(a["max_hp"])
		var hp_b: float = float(b["max_hp"])
		if not is_equal_approx(hp_a, hp_b):
			return hp_a > hp_b
		return float(a["move_speed"]) < float(b["move_speed"])
	)

	var wave_number: int = current_wave_idx + 1
	if wave_number <= 2:
		_populate_phalanx_vanguard(descriptors)
	else:
		_populate_pincer_assault(descriptors)

	_pending_spawns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["time"]) < float(b["time"])
	)


func _populate_phalanx_vanguard(descriptors: Array[Dictionary]) -> void:
	var min_hp: float = INF
	var max_hp: float = -INF
	for desc: Dictionary in descriptors:
		var hp_val: float = float(desc["max_hp"])
		if hp_val < min_hp:
			min_hp = hp_val
		if hp_val > max_hp:
			max_hp = hp_val

	var vanguard: Array[Dictionary] = []
	var rushers: Array[Dictionary] = []
	if max_hp > min_hp + 0.01:
		var hp_threshold: float = (min_hp + max_hp) * 0.5
		for desc: Dictionary in descriptors:
			if float(desc["max_hp"]) >= hp_threshold:
				vanguard.append(desc)
			else:
				rushers.append(desc)
	else:
		var split_index: int = int(ceil(float(descriptors.size()) * 0.5))
		for idx: int in range(descriptors.size()):
			if idx < split_index:
				vanguard.append(descriptors[idx])
			else:
				rushers.append(descriptors[idx])

	var last_vanguard_time: float = 0.0
	for v_idx: int in range(vanguard.size()):
		var desc: Dictionary = vanguard[v_idx]
		var spawn_time: float = float(v_idx) * PHALANX_CLUSTER_INTERVAL
		last_vanguard_time = spawn_time
		var spawn_edge: WaveSpawnEntry.Edge = int(desc["edge"])
		var spawn_pos: Vector2 = _get_clustered_edge_spawn_pos(spawn_edge, v_idx, vanguard.size())
		_pending_spawns.append({
			"time": spawn_time,
			"enemy_id": desc["enemy_id"],
			"pos": spawn_pos,
			"gold": bool(desc["gold"]),
		})

	var rusher_base_time: float = last_vanguard_time + PHALANX_FOLLOWUP_DELAY if not vanguard.is_empty() else 0.0
	for r_idx: int in range(rushers.size()):
		var desc: Dictionary = rushers[r_idx]
		var spawn_time: float = rusher_base_time + float(r_idx) * PHALANX_CLUSTER_INTERVAL
		var spawn_edge: WaveSpawnEntry.Edge = int(desc["edge"])
		var spawn_pos: Vector2 = _get_edge_spawn_pos(spawn_edge, r_idx, rushers.size())
		_pending_spawns.append({
			"time": spawn_time,
			"enemy_id": desc["enemy_id"],
			"pos": spawn_pos,
			"gold": bool(desc["gold"]),
		})


func _populate_pincer_assault(descriptors: Array[Dictionary]) -> void:
	var top_y: float = lerpf(_arena_rect_world.position.y, _arena_rect_world.end.y, 0.22)
	var bottom_y: float = lerpf(_arena_rect_world.position.y, _arena_rect_world.end.y, 0.78)
	for idx: int in range(descriptors.size()):
		var desc: Dictionary = descriptors[idx]
		var pair_index: int = floori(float(idx) * 0.5)
		var is_upper_lane: bool = (idx % 2) == 0
		var spawn_time: float = float(pair_index) * PINCER_PAIR_INTERVAL
		var spawn_edge: WaveSpawnEntry.Edge = int(desc["edge"])
		var spawn_x: float = _arena_rect_world.position.x if spawn_edge == WaveSpawnEntry.Edge.LEFT else _arena_rect_world.end.x
		var spawn_y: float = top_y if is_upper_lane else bottom_y
		_pending_spawns.append({
			"time": spawn_time,
			"enemy_id": desc["enemy_id"],
			"pos": Vector2(spawn_x, spawn_y),
			"gold": bool(desc["gold"]),
		})


func _get_clustered_edge_spawn_pos(edge: WaveSpawnEntry.Edge, index: int, total: int) -> Vector2:
	var ratio: float = float(index + 1) / float(maxi(1, total) + 1)
	var t: float = lerpf(0.35, 0.65, ratio)
	match edge:
		WaveSpawnEntry.Edge.LEFT:
			return Vector2(_arena_rect_world.position.x, lerpf(_arena_rect_world.position.y, _arena_rect_world.end.y, t))
		WaveSpawnEntry.Edge.RIGHT:
			return Vector2(_arena_rect_world.end.x, lerpf(_arena_rect_world.position.y, _arena_rect_world.end.y, t))
		WaveSpawnEntry.Edge.TOP:
			return Vector2(lerpf(_arena_rect_world.position.x, _arena_rect_world.end.x, t), _arena_rect_world.position.y)
		_:
			return Vector2(lerpf(_arena_rect_world.position.x, _arena_rect_world.end.x, t), _arena_rect_world.end.y)


func _spawn_enemy(
	enemy_id: StringName,
	world_pos: Vector2,
	is_gold: bool,
	is_colossus: bool = false,
	extra_speed_mult: float = 1.0
) -> void:
	if enemy_scene == null or DataRegistry == null:
		return
	var edef: EnemyDef = _get_colossus_def() if is_colossus else DataRegistry.get_enemy(enemy_id)
	if edef == null:
		return

	var enemy: EnemyEntity = enemy_scene.instantiate() as EnemyEntity
	var parent_node: Node = _spawn_parent if _spawn_parent != null else get_parent()
	parent_node.add_child(enemy)
	enemy.global_position = world_pos
	enemy.time_scale_multiplier = sim_time_scale
	if _buff_manager != null:
		enemy.slow_ratio = _buff_manager.get_enemy_slow_ratio()
	var is_w3: bool = _get_effective_world_index() == 3
	var hp_mult: float = _get_enemy_hp_multiplier() * (_w3_hp_mult if is_w3 else 1.0)
	var spd_mult: float = (_w3_speed_mult if is_w3 else 1.0) * extra_speed_mult
	var atk_mult: float = _w3_attack_mult if is_w3 else 1.0
	var glass_mult: float = 1.5 if (is_w3 and _w3_arena_law == &"glass_singularity") else 1.0
	enemy.setup(edef, is_gold, hp_mult, spd_mult, atk_mult, glass_mult, is_colossus)
	enemy.died.connect(_on_enemy_died)
	if is_colossus:
		enemy.colossus_fractured.connect(_on_colossus_fractured)
	_active_enemies.append(enemy)
	if is_colossus:
		_sync_colossus_jam_state()


func _on_enemy_died(enemy: EnemyEntity, was_gold_bonus: bool) -> void:
	_active_enemies.erase(enemy)
	if enemy != null and enemy.is_colossus:
		_sync_colossus_jam_state()
	var is_boss := enemy != null and (enemy.is_colossus or (enemy.enemy_def != null and enemy.enemy_def.id == &"boss_core"))
	if was_gold_bonus:
		gold_kills += 1
	if is_boss:
		EventBus.sfx_requested.emit(&"boss_defeat")
	elif was_gold_bonus:
		EventBus.sfx_requested.emit(&"gold_kill")
	else:
		EventBus.sfx_requested.emit(&"enemy_death")
	if _ink_manager != null:
		var reward := enemy.get_ink_reward(was_gold_bonus)
		if reward > 0:
			_ink_manager.add(reward)
			if _spawn_parent != null:
				var msg := "+%d Ink (2x Gold!)" % reward if was_gold_bonus else "+%d Ink" % reward
				var col := Color(0.82, 0.58, 0.05, 1.0) if was_gold_bonus else Color(0.08, 0.35, 0.14, 1.0)
				FloatingText.spawn(_spawn_parent, enemy.global_position + Vector2(0.0, -18.0), msg, col)


func _on_wave_cleared() -> void:
	if current_phase != Phase.BATTLE:
		return
	_clear_zone_pickups()
	_set_armies_battle_active(false)
	clear_world3_wave_modifiers()
	_sync_colossus_jam_state()
	var wave: WaveDef = stage_def.waves[current_wave_idx] if (stage_def != null and current_wave_idx < stage_def.waves.size()) else null
	if _ink_manager != null and wave != null and wave.clear_ink_bonus > 0:
		_ink_manager.add(wave.clear_ink_bonus)
	if _buff_manager != null:
		_buff_manager.advance_wave()

	if EventBus != null:
		EventBus.wave_cleared.emit(current_wave_idx + 1)

	current_wave_idx += 1
	var total_waves: int = get_total_waves()
	if total_waves > 0 and current_wave_idx >= total_waves:
		_set_phase(Phase.VICTORY)
		if EventBus != null and stage_def != null:
			EventBus.stage_completed.emit(stage_def.id)
	else:
		_set_phase(Phase.INTER_WAVE)
		_refresh_telegraphs()
		wave_updated.emit(current_wave_idx + 1, total_waves)


func _on_player_died() -> void:
	trigger_defeat("You fell in battle. Try reshaping your army!")


func trigger_defeat(reason: String) -> void:
	if current_phase == Phase.VICTORY or current_phase == Phase.DEFEAT:
		return
	defeat_reason = reason
	_pending_spawns.clear()
	_clear_zone_pickups()
	_set_armies_battle_active(false)
	_set_phase(Phase.DEFEAT)
	if EventBus != null and stage_def != null:
		EventBus.stage_failed.emit(stage_def.id)


func _check_out_of_resources_defeat() -> bool:
	if _ink_manager == null:
		return false
	if _ink_manager.can_afford(_ink_manager.get_pixel_cost()):
		return false
	if _spawn_parent != null and _spawn_parent.has_method("get_uncommitted_spell_ink"):
		var held_spell_ink: int = int(_spawn_parent.call("get_uncommitted_spell_ink"))
		if held_spell_ink > 0:
			return false

	for node in get_tree().get_nodes_in_group("armies"):
		if node is ArmyEntity:
			var army := node as ArmyEntity
			if is_instance_valid(army) and not army.is_queued_for_deletion() and army.current_hp > 0.0:
				return false

	for node in get_tree().get_nodes_in_group("petak_plots"):
		if node is PetakPlot:
			var petak := node as PetakPlot
			if is_instance_valid(petak) and not petak.get_drawn_local_cells().is_empty():
				return false

	trigger_defeat("Out of ink and armies!")
	return true


func _set_armies_battle_active(active: bool) -> void:
	var glass_mult: float = 1.5 if (active and _get_effective_world_index() == 3 and _w3_arena_law == &"glass_singularity") else 1.0
	for node in get_tree().get_nodes_in_group("armies"):
		if node is ArmyEntity:
			var army: ArmyEntity = node as ArmyEntity
			army.battle_active = active
			army.time_scale_multiplier = sim_time_scale
			army.glass_damage_multiplier = glass_mult


## Sets the combat simulation speed multiplier (used for Draw-mode battle slowdown, B-09).
func set_battle_time_scale(scale: float) -> void:
	sim_time_scale = clampf(scale, 0.1, 2.0)
	for node in get_tree().get_nodes_in_group("armies"):
		if node is ArmyEntity:
			(node as ArmyEntity).time_scale_multiplier = sim_time_scale
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyEntity:
			(node as EnemyEntity).time_scale_multiplier = sim_time_scale


func _refresh_telegraphs() -> void:
	if _telegraph == null or stage_def == null or current_wave_idx >= stage_def.waves.size():
		return
	var wave: WaveDef = stage_def.waves[current_wave_idx]
	var markers: Array[Dictionary] = []
	for entry: WaveSpawnEntry in wave.entries:
		if entry == null:
			continue
		var pos := _get_edge_spawn_pos(entry.spawn_edge, 0, 1)
		markers.append({
			"pos": pos,
			"dir": _get_inward_dir(entry.spawn_edge),
			"gold": entry.force_gold,
		})
	_telegraph.set_telegraphs(markers)


func _compute_arena_bounds() -> void:
	if _solid_layer == null:
		return
	var used := _solid_layer.get_used_rect()
	if used.size == Vector2i.ZERO:
		return
	var inner := used.grow(-2)
	var ts := float(GameConfig.TILE_SIZE)
	var tl := _solid_layer.to_global(_solid_layer.map_to_local(inner.position) - Vector2(ts * 0.5, ts * 0.5))
	_arena_rect_world = Rect2(tl, Vector2(inner.size) * ts)


func _get_edge_spawn_pos(edge: WaveSpawnEntry.Edge, index: int, total: int) -> Vector2:
	var t := float(index + 1) / float(maxi(1, total) + 1)
	match edge:
		WaveSpawnEntry.Edge.LEFT:
			return Vector2(_arena_rect_world.position.x, lerpf(_arena_rect_world.position.y, _arena_rect_world.end.y, t))
		WaveSpawnEntry.Edge.RIGHT:
			return Vector2(_arena_rect_world.end.x, lerpf(_arena_rect_world.position.y, _arena_rect_world.end.y, t))
		WaveSpawnEntry.Edge.TOP:
			return Vector2(lerpf(_arena_rect_world.position.x, _arena_rect_world.end.x, t), _arena_rect_world.position.y)
		_:
			return Vector2(lerpf(_arena_rect_world.position.x, _arena_rect_world.end.x, t), _arena_rect_world.end.y)


func _get_inward_dir(edge: WaveSpawnEntry.Edge) -> Vector2:
	match edge:
		WaveSpawnEntry.Edge.LEFT:
			return Vector2.RIGHT
		WaveSpawnEntry.Edge.RIGHT:
			return Vector2.LEFT
		WaveSpawnEntry.Edge.TOP:
			return Vector2.DOWN
		_:
			return Vector2.UP


func _set_phase(new_phase: Phase) -> void:
	current_phase = new_phase
	phase_changed.emit(current_phase)
	if EventBus != null:
		EventBus.battle_phase_changed.emit(StringName(Phase.keys()[current_phase]))


func _try_spawn_zone_pickup() -> void:
	var zones := get_tree().get_nodes_in_group("neutral_zones")
	if zones.is_empty():
		return
	if get_tree().get_nodes_in_group("zone_pickups").size() >= 2:
		return
	var zone := zones[randi() % zones.size()] as NeutralZone
	if zone == null or not is_instance_valid(zone):
		return
	var rect := zone.get_world_rect().grow(-20.0)
	var pos := zone.global_position
	if rect.size.x > 0.0 and rect.size.y > 0.0:
		pos = Vector2(randf_range(rect.position.x, rect.end.x), randf_range(rect.position.y, rect.end.y))
	var pickup := ZonePickup.new()
	var parent_node := _spawn_parent if _spawn_parent != null else get_parent()
	parent_node.add_child(pickup)
	pickup.global_position = pos
	var ptype := ZonePickup.PickupType.values()[randi() % 3] as ZonePickup.PickupType
	pickup.setup(ptype, _player, _ink_manager)


func _clear_zone_pickups() -> void:
	for node in get_tree().get_nodes_in_group("zone_pickups"):
		if is_instance_valid(node):
			node.queue_free()
