class_name BattleManager
extends Node
## Real-time wave & battle loop controller (B-01, B-02, B-07).
## Manages PREP -> BATTLE -> INTER_WAVE -> VICTORY / DEFEAT using StageDef waves.

enum Phase { PREP, BATTLE, INTER_WAVE, VICTORY, DEFEAT }

signal phase_changed(new_phase: Phase)
signal wave_updated(current_wave: int, total_waves: int)
## B-18: ink ran out. stuck = no ink, no army and no drawn pixels left, so the
## stage is lost once the player has read why; otherwise the game only pauses.
signal out_of_ink(stuck: bool)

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
var _ink_warned_this_wave: bool = false
var _awaiting_stuck_defeat: bool = false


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
	_wave_elapsed = 0.0
	_pickup_spawn_timer = 5.0
	_ink_warned_this_wave = false
	if _telegraph != null:
		_telegraph.clear_telegraphs()

	_set_phase(Phase.BATTLE)
	_set_armies_battle_active(true)
	wave_updated.emit(current_wave_idx + 1, get_total_waves())
	if EventBus != null:
		EventBus.wave_started.emit(current_wave_idx + 1)


func _process(delta: float) -> void:
	if current_phase == Phase.PREP or current_phase == Phase.BATTLE or current_phase == Phase.INTER_WAVE:
		if _check_out_of_ink():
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
		_spawn_enemy(item["enemy_id"], item["pos"], item["gold"])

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
	for entry: WaveSpawnEntry in wave.entries:
		if entry == null:
			continue
		for i in range(maxi(1, entry.count)):
			var t := entry.delay_sec + float(i) * maxf(0.1, entry.interval_sec)
			var pos := _get_edge_spawn_pos(entry.spawn_edge, i, entry.count)
			var make_gold := entry.force_gold and i == 0
			_pending_spawns.append({
				"time": t,
				"enemy_id": entry.enemy_id,
				"pos": pos,
				"gold": make_gold,
			})
	_pending_spawns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["time"]) < float(b["time"])
	)


func _spawn_enemy(enemy_id: StringName, world_pos: Vector2, is_gold: bool) -> void:
	if enemy_scene == null or DataRegistry == null:
		return
	var edef := DataRegistry.get_enemy(enemy_id)
	if edef == null:
		return

	var enemy := enemy_scene.instantiate() as EnemyEntity
	var parent_node := _spawn_parent if _spawn_parent != null else get_parent()
	parent_node.add_child(enemy)
	enemy.global_position = world_pos
	enemy.time_scale_multiplier = sim_time_scale
	if _buff_manager != null:
		enemy.slow_ratio = _buff_manager.get_enemy_slow_ratio()
	var hp_mult := stage_def.enemy_hp_mult if stage_def != null else 1.0
	var atk_mult := stage_def.enemy_atk_mult if stage_def != null else 1.0
	enemy.setup(edef, is_gold, hp_mult, atk_mult)
	enemy.died.connect(_on_enemy_died)
	_active_enemies.append(enemy)


func _on_enemy_died(enemy: EnemyEntity, was_gold_bonus: bool) -> void:
	_active_enemies.erase(enemy)
	if was_gold_bonus:
		gold_kills += 1
		EventBus.sfx_requested.emit(&"gold_kill")
	if _ink_manager != null:
		var reward := enemy.get_ink_reward(was_gold_bonus)
		if reward > 0:
			_ink_manager.add(reward)
			if _spawn_parent != null:
				var msg := "+%d Ink (2x Gold!)" % reward if was_gold_bonus else "+%d Ink" % reward
				var col := Color(0.82, 0.58, 0.05, 1.0) if was_gold_bonus else Color(0.08, 0.35, 0.14, 1.0)
				FloatingText.spawn(_spawn_parent, enemy.global_position + Vector2(0.0, -18.0), msg, col)


func _on_wave_cleared() -> void:
	_clear_zone_pickups()
	_set_armies_battle_active(false)
	var wave := stage_def.waves[current_wave_idx]
	if _ink_manager != null and wave != null and wave.clear_ink_bonus > 0:
		_ink_manager.add(wave.clear_ink_bonus)
	if _buff_manager != null:
		_buff_manager.advance_wave()

	if EventBus != null:
		EventBus.wave_cleared.emit(current_wave_idx + 1)

	current_wave_idx += 1
	if current_wave_idx >= get_total_waves():
		_set_phase(Phase.VICTORY)
		if EventBus != null and stage_def != null:
			EventBus.stage_completed.emit(stage_def.id)
	else:
		_set_phase(Phase.INTER_WAVE)
		_refresh_telegraphs()
		wave_updated.emit(current_wave_idx + 1, get_total_waves())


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


## B-18: instead of losing on the spot, tell the player (the HUD pauses the
## game). Running dry mid-wave pauses once per wave; being fully stuck pauses,
## then the level calls trigger_defeat after the message is read.
func _check_out_of_ink() -> bool:
	if _ink_manager == null or _awaiting_stuck_defeat:
		return false
	if _ink_manager.can_afford(_ink_manager.get_pixel_cost()):
		return false
	if _has_no_forces_left():
		_awaiting_stuck_defeat = true
		if out_of_ink.get_connections().is_empty():
			trigger_defeat("Out of ink and armies!")
		else:
			out_of_ink.emit(true)
		return true
	if current_phase == Phase.BATTLE and not _ink_warned_this_wave:
		_ink_warned_this_wave = true
		out_of_ink.emit(false)
	return false


func _has_no_forces_left() -> bool:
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
	return true


func _set_armies_battle_active(active: bool) -> void:
	for node in get_tree().get_nodes_in_group("armies"):
		if node is ArmyEntity:
			var army := node as ArmyEntity
			army.battle_active = active
			army.time_scale_multiplier = sim_time_scale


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
	if new_phase == Phase.VICTORY or new_phase == Phase.DEFEAT:
		_freeze_battlefield()
	phase_changed.emit(current_phase)
	if EventBus != null:
		EventBus.battle_phase_changed.emit(StringName(Phase.keys()[current_phase]))


## B-18: once the stage is won or lost, nothing on the field acts any more.
## Before this, enemies kept chasing and hitting the player behind the end
## screen (e.g. after losing to "Out of ink and armies!").
func _freeze_battlefield() -> void:
	_pending_spawns.clear()
	for group: StringName in [&"enemies", &"armies", &"barricades", &"zone_pickups"]:
		for node in get_tree().get_nodes_in_group(group):
			if is_instance_valid(node):
				node.process_mode = Node.PROCESS_MODE_DISABLED
	if _player != null and is_instance_valid(_player):
		_player.process_mode = Node.PROCESS_MODE_DISABLED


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
