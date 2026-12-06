class_name SpellCaster
extends Node
## Evaluates and casts data-driven SpellDefs from the active 5x5 Spell Zone during Battle (B-10, B-11).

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


func _process(delta: float) -> void:
	if _cooldowns.is_empty():
		return
	var changed := false
	var cd_done := false
	for sid: StringName in _cooldowns.keys():
		var rem: float = float(_cooldowns[sid]) - delta
		if rem <= 0.0:
			_cooldowns.erase(sid)
			cd_done = true
		else:
			_cooldowns[sid] = rem
		changed = true
	if cd_done and EventBus != null:
		EventBus.sfx_requested.emit(&"rune_ready")
	if changed:
		cooldowns_updated.emit(_cooldowns)


func get_cooldowns() -> Dictionary:
	return _cooldowns


func clear_barricades() -> void:
	for node in get_tree().get_nodes_in_group("barricades"):
		if is_instance_valid(node):
			node.queue_free()


func find_spell_for_pattern(pattern_id: StringName) -> SpellDef:
	if DataRegistry == null:
		return null
	for s: SpellDef in DataRegistry.spells.values():
		if s != null and s.pattern_id == pattern_id:
			return s
	return null


## Casts a recognized spell when the player confirms with [Enter] inside the Spell Zone.
## Ink was already paid per drawn pixel in the Spell Zone; casting consumes those pixels.
func try_cast_spell_from_zone(
	spell: SpellDef,
	matched_cells: Array[Vector2i],
	all_drawn_cells: Array[Vector2i]
) -> bool:
	if spell == null or all_drawn_cells.is_empty():
		return false
	var target_cells := matched_cells if not matched_cells.is_empty() else all_drawn_cells
	var center_world := _compute_world_center(target_cells)

	var cd_rem := float(_cooldowns.get(spell.id, 0.0))
	if cd_rem > 0.0:
		if EventBus != null:
			EventBus.sfx_requested.emit(&"error_denied")
		FloatingText.spawn(_spawn_parent, center_world + Vector2(0.0, -24.0), "%s CD: %.1fs" % [spell.display_name, cd_rem], Color(0.55, 0.25, 0.1, 1.0))
		return false

	if _consume_cells_cb.is_valid():
		_consume_cells_cb.call(all_drawn_cells)

	if spell.cooldown_sec > 0.0:
		_cooldowns[spell.id] = spell.cooldown_sec
		cooldowns_updated.emit(_cooldowns)

	_execute_spell(spell, center_world)
	spell_cast.emit(spell, center_world)
	if EventBus != null:
		EventBus.sfx_requested.emit(_sfx_for_spell(spell))
	return true


func _sfx_for_spell(spell: SpellDef) -> StringName:
	match spell.effect_type:
		SpellDef.EffectType.HEAL_ALLIES_AND_PLAYER:
			return &"spell_heal"
		SpellDef.EffectType.SPEED_BOOST:
			return &"spell_haste"
		SpellDef.EffectType.BARRICADE:
			return &"spell_wall"
		SpellDef.EffectType.SHOCKWAVE_BLAST:
			return &"spell_blast"
	return &"spell_cast"


func _execute_spell(spell: SpellDef, world_pos: Vector2) -> void:
	var fx := ArenaEffects.get_active(get_tree())
	if fx != null:
		fx.trigger_flash(0.24)
		fx.add_trauma(0.18)
	match spell.effect_type:
		SpellDef.EffectType.HEAL_ALLIES_AND_PLAYER:
			SpellPulseVFX.spawn(_spawn_parent, world_pos, spell.radius_px, spell.tint_color)
			if _player != null and _player.has_method("heal") and _player.global_position.distance_to(world_pos) <= spell.radius_px:
				_player.heal(spell.magnitude)
			for node in get_tree().get_nodes_in_group("armies"):
				if node is ArmyEntity:
					var army := node as ArmyEntity
					if army.is_deployed and army.global_position.distance_to(world_pos) <= spell.radius_px:
						army.heal(spell.magnitude)
						army.flash_spell_outline(spell.tint_color)
			FloatingText.spawn(_spawn_parent, world_pos + Vector2(0.0, -22.0), "+%d HP" % roundi(spell.magnitude), spell.tint_color.darkened(0.1))

		SpellDef.EffectType.SPEED_BOOST:
			SpellPulseVFX.spawn(_spawn_parent, world_pos, spell.radius_px, spell.tint_color)
			if _player != null and _player.has_method("apply_speed_boost") and _player.global_position.distance_to(world_pos) <= spell.radius_px:
				_player.apply_speed_boost(spell.magnitude, spell.duration_sec)
			for node in get_tree().get_nodes_in_group("armies"):
				if node is ArmyEntity:
					var army := node as ArmyEntity
					if army.is_deployed and army.global_position.distance_to(world_pos) <= spell.radius_px:
						army.apply_speed_boost(spell.magnitude, spell.duration_sec)
						army.flash_spell_outline(spell.tint_color)
			FloatingText.spawn(_spawn_parent, world_pos + Vector2(0.0, -22.0), "Haste!", spell.tint_color.darkened(0.25))

		SpellDef.EffectType.BARRICADE:
			if barricade_scene != null and _spawn_parent != null:
				var wall := barricade_scene.instantiate() as BarricadeEntity
				_spawn_parent.add_child(wall)
				wall.global_position = world_pos
				wall.setup(spell.magnitude, spell.duration_sec, Vector2(48.0, 48.0))
				FloatingText.spawn(_spawn_parent, world_pos + Vector2(0.0, -28.0), "Barricade!", Color(0.1, 0.1, 0.12, 1.0))

		SpellDef.EffectType.SHOCKWAVE_BLAST:
			var blast_col := spell.tint_color
			SpellPulseVFX.spawn(_spawn_parent, world_pos, spell.radius_px, blast_col)
			if fx != null:
				fx.add_trauma(0.36)
				fx.hit_stop(0.04, 0.08)
				fx.spawn_burst(world_pos, blast_col, 12)
			for node in get_tree().get_nodes_in_group("enemies"):
				if node is EnemyEntity:
					var enemy := node as EnemyEntity
					if is_instance_valid(enemy) and enemy.current_hp > 0.0 and enemy.global_position.distance_to(world_pos) <= spell.radius_px:
						var push_dir := (enemy.global_position - world_pos).normalized()
						if push_dir == Vector2.ZERO:
							push_dir = Vector2.RIGHT
						var enemy_pos: Vector2 = enemy.global_position
						enemy.apply_knockback(push_dir * 240.0)
						enemy.apply_stun(spell.duration_sec)
						enemy.take_damage(spell.magnitude)
						if (not is_instance_valid(enemy) or enemy.current_hp <= 0.0) and _spawn_parent != null and _spawn_parent.has_method("on_slam_or_rune_kill"):
							_spawn_parent.call("on_slam_or_rune_kill", enemy_pos)
			FloatingText.spawn(_spawn_parent, world_pos + Vector2(0.0, -24.0), "BLAST! -%d" % roundi(spell.magnitude), blast_col)


func _compute_world_center(cells: Array[Vector2i]) -> Vector2:
	if cells.is_empty() or _draw_layer == null:
		return _player.global_position if _player != null else Vector2.ZERO
	var bounds := ShapeUtils.get_bounds(cells)
	var ts := float(GameConfig.TILE_SIZE)
	var tl := _draw_layer.map_to_local(bounds.position) - Vector2(ts * 0.5, ts * 0.5)
	return _draw_layer.to_global(tl + Vector2(bounds.size) * ts * 0.5)
