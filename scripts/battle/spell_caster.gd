class_name SpellCaster
extends Node
## Evaluates detected terrain rune patterns during Battle and casts data-driven SpellDefs (B-10, B-11).

signal spell_cast(spell: SpellDef, world_pos: Vector2)
signal cooldowns_updated(cooldowns: Dictionary)

@export var barricade_scene: PackedScene = preload("res://scenes/entities/BarricadeEntity.tscn")

var _rune_detector: PatternDetector
var _ink_manager: InkManager
var _draw_layer: TileMapLayer
var _player: Node2D
var _spawn_parent: Node2D
var _consume_cells_cb: Callable

var _cooldowns: Dictionary = {} # StringName (spell.id) -> float remaining


func setup(
	p_detector: PatternDetector,
	p_ink: InkManager,
	p_draw_layer: TileMapLayer,
	p_player: Node2D,
	p_spawn_parent: Node2D,
	p_consume_cb: Callable
) -> void:
	_rune_detector = p_detector
	_ink_manager = p_ink
	_draw_layer = p_draw_layer
	_player = p_player
	_spawn_parent = p_spawn_parent
	_consume_cells_cb = p_consume_cb

	if _rune_detector != null and not _rune_detector.scan_completed.is_connected(_on_rune_scan_completed):
		_rune_detector.scan_completed.connect(_on_rune_scan_completed)


func _process(delta: float) -> void:
	if _cooldowns.is_empty():
		return
	var changed := false
	for sid: StringName in _cooldowns.keys():
		var rem: float = float(_cooldowns[sid]) - delta
		if rem <= 0.0:
			_cooldowns.erase(sid)
		else:
			_cooldowns[sid] = rem
		changed = true
	if changed:
		cooldowns_updated.emit(_cooldowns)


func get_cooldowns() -> Dictionary:
	return _cooldowns


func clear_barricades() -> void:
	for node in get_tree().get_nodes_in_group("barricades"):
		if is_instance_valid(node):
			node.queue_free()


func _on_rune_scan_completed(source_id: StringName, found_ids: Array[StringName], matched_cells: Dictionary) -> void:
	if source_id != &"terrain" or found_ids.is_empty():
		return
	for pid: StringName in found_ids:
		var spell := _find_spell_for_pattern(pid)
		if spell == null:
			continue
		var cells: Array[Vector2i] = []
		cells.assign(matched_cells.get(pid, []))
		if _try_cast_spell(spell, cells):
			break


func _find_spell_for_pattern(pattern_id: StringName) -> SpellDef:
	if DataRegistry == null:
		return null
	for s: SpellDef in DataRegistry.spells.values():
		if s != null and s.pattern_id == pattern_id:
			return s
	return null


func _try_cast_spell(spell: SpellDef, cells: Array[Vector2i]) -> bool:
	if spell == null or cells.is_empty():
		return false
	var center_world := _compute_world_center(cells)

	var cd_rem := float(_cooldowns.get(spell.id, 0.0))
	if cd_rem > 0.0:
		FloatingText.spawn(_spawn_parent, center_world + Vector2(0.0, -24.0), "%s CD: %.1fs" % [spell.display_name, cd_rem], Color(0.55, 0.25, 0.1, 1.0))
		return false

	if _ink_manager != null and not _ink_manager.spend(spell.cost_ink):
		FloatingText.spawn(_spawn_parent, center_world + Vector2(0.0, -24.0), "Need %d Ink!" % spell.cost_ink, Color(0.75, 0.15, 0.15, 1.0))
		return false

	if _consume_cells_cb.is_valid():
		_consume_cells_cb.call(cells)

	if spell.cooldown_sec > 0.0:
		_cooldowns[spell.id] = spell.cooldown_sec
		cooldowns_updated.emit(_cooldowns)

	_execute_spell(spell, center_world)
	spell_cast.emit(spell, center_world)
	return true


func _execute_spell(spell: SpellDef, world_pos: Vector2) -> void:
	match spell.effect_type:
		SpellDef.EffectType.HEAL_ALLIES_AND_PLAYER:
			SpellPulseVFX.spawn(_spawn_parent, world_pos, spell.radius_px, Color(0.12, 0.68, 0.28, 1.0))
			if _player != null and _player.has_method("heal") and _player.global_position.distance_to(world_pos) <= spell.radius_px:
				_player.heal(spell.magnitude)
			for node in get_tree().get_nodes_in_group("armies"):
				if node is ArmyEntity:
					var army := node as ArmyEntity
					if army.is_deployed and army.global_position.distance_to(world_pos) <= spell.radius_px:
						army.heal(spell.magnitude)
			FloatingText.spawn(_spawn_parent, world_pos + Vector2(0.0, -22.0), "+%d HP" % roundi(spell.magnitude), Color(0.1, 0.55, 0.2, 1.0))

		SpellDef.EffectType.SPEED_BOOST:
			SpellPulseVFX.spawn(_spawn_parent, world_pos, spell.radius_px, Color(0.18, 0.45, 0.85, 1.0))
			if _player != null and _player.has_method("apply_speed_boost") and _player.global_position.distance_to(world_pos) <= spell.radius_px:
				_player.apply_speed_boost(spell.magnitude, spell.duration_sec)
			for node in get_tree().get_nodes_in_group("armies"):
				if node is ArmyEntity:
					var army := node as ArmyEntity
					if army.is_deployed and army.global_position.distance_to(world_pos) <= spell.radius_px:
						army.apply_speed_boost(spell.magnitude, spell.duration_sec)
			FloatingText.spawn(_spawn_parent, world_pos + Vector2(0.0, -22.0), "Haste!", Color(0.18, 0.42, 0.82, 1.0))

		SpellDef.EffectType.BARRICADE:
			if barricade_scene != null and _spawn_parent != null:
				var wall := barricade_scene.instantiate() as BarricadeEntity
				_spawn_parent.add_child(wall)
				wall.global_position = world_pos
				wall.setup(spell.magnitude, spell.duration_sec, Vector2(48.0, 48.0))
				FloatingText.spawn(_spawn_parent, world_pos + Vector2(0.0, -28.0), "Barricade!", Color(0.1, 0.1, 0.12, 1.0))


func _compute_world_center(cells: Array[Vector2i]) -> Vector2:
	if cells.is_empty() or _draw_layer == null:
		return _player.global_position if _player != null else Vector2.ZERO
	var bounds := ShapeUtils.get_bounds(cells)
	var ts := float(GameConfig.TILE_SIZE)
	var tl := _draw_layer.map_to_local(bounds.position) - Vector2(ts * 0.5, ts * 0.5)
	return _draw_layer.to_global(tl + Vector2(bounds.size) * ts * 0.5)
