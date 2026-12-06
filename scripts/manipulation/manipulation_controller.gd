class_name ManipulationController
extends Node2D
## Handles Lasso (L), Tether (T), spring/rope physics, release glide, and
## dynamic rope/tether visual rendering (M-01, M-02, M-03, M-04).

signal recall_requested(army: ArmyEntity, petak: PetakPlot)

@export_group("Lasso (L)")
@export_range(32.0, 200.0, 4.0, "suffix:px") var grab_range: float = 88.0
@export_range(16.0, 96.0, 2.0, "suffix:px") var rope_rest_length: float = 42.0
@export_range(2.0, 25.0, 0.5) var rope_follow_speed: float = 11.0
@export_range(0.5, 2.5, 0.05) var release_velocity_scale: float = 1.4
@export_range(50.0, 600.0, 10.0, "suffix:px/s") var max_release_speed: float = 420.0
## How long the fastest recent drag speed is remembered for the fling, so
## releasing L just after the player stops still throws the army.
@export_range(0.0, 1.0, 0.05, "suffix:s") var release_memory_sec: float = 0.3
@export_range(0.0, 3.0, 0.05, "suffix:s") var lasso_cooldown_sec: float = 0.0

@export_group("Tether (T)")
@export_range(32.0, 200.0, 4.0, "suffix:px") var tether_range: float = 88.0

@export_group("Visuals")
@export var rope_color: Color = Color(0.06, 0.06, 0.08, 0.95)
@export var rope_width: float = 2.0
@export var tether_color: Color = Color(0.18, 0.35, 0.65, 0.9)
@export var tether_width: float = 2.0
@export var highlight_color: Color = Color(0.08, 0.08, 0.1, 0.45)
@export var pending_tether_color: Color = Color(0.18, 0.35, 0.65, 0.85)

var lassoed_army: ArmyEntity = null
var pending_tether_army: ArmyEntity = null

var _player: Node2D
var _army_manager: ArmyManager
var _petaks: Array[PetakPlot] = []
var _can_recall_to_petak: Callable

var _smoothed_velocity: Vector2 = Vector2.ZERO
var _fling_velocity: Vector2 = Vector2.ZERO
var _hovered_army: ArmyEntity = null
var _lasso_cooldown_remaining: float = 0.0
var _world3_hyper_lasso_active: bool = false


func set_hyper_lasso_active(active: bool) -> void:
	_world3_hyper_lasso_active = active


func setup(
	p_player: Node2D,
	p_army_manager: ArmyManager,
	p_petaks: Array[PetakPlot],
	p_can_recall_cb: Callable
) -> void:
	_player = p_player
	_army_manager = p_army_manager
	_petaks = p_petaks
	_can_recall_to_petak = p_can_recall_cb


func _process(delta: float) -> void:
	if _lasso_cooldown_remaining > 0.0:
		_lasso_cooldown_remaining = maxf(0.0, _lasso_cooldown_remaining - delta)
	if _player == null or _army_manager == null:
		return

	if not is_instance_valid(lassoed_army):
		lassoed_army = null
	if not is_instance_valid(pending_tether_army):
		pending_tether_army = null

	if lassoed_army != null and lassoed_army.is_deployed and lassoed_army.current_hp > 0.0:
		_update_lasso_drag(delta)
	elif lassoed_army != null:
		lassoed_army = null

	# While a tether waits for its 2nd army, highlight the army T would pick.
	_hovered_army = _army_manager.find_nearest_army(
		_player.global_position, maxf(grab_range, tether_range), _get_valid_pending_tether_army()
	)
	queue_redraw()


func _get_valid_pending_tether_army() -> ArmyEntity:
	# Never pass a stale Object reference to a typed ArmyEntity parameter.
	if not is_instance_valid(pending_tether_army):
		return null
	return pending_tether_army


func get_effective_lasso_cooldown() -> float:
	if lasso_cooldown_sec <= 0.0:
		return 0.0
	var world_index: int = 1
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.has_method("get_effective_world_index"):
		world_index = int(parent_node.call("get_effective_world_index"))
	elif RunState != null:
		world_index = RunState.current_world_index
	var cooldown_mult: float = 0.80 if world_index >= 2 else 1.0
	if _world3_hyper_lasso_active:
		cooldown_mult *= 0.50
	return lasso_cooldown_sec * cooldown_mult


func toggle_lasso() -> void:
	if _player == null or _army_manager == null:
		return

	if lassoed_army != null and is_instance_valid(lassoed_army):
		_release_lasso()
		return

	if _lasso_cooldown_remaining > 0.0:
		if EventBus != null:
			EventBus.sfx_requested.emit(&"error_denied")
		FloatingText.spawn(get_parent(), _player.global_position + Vector2(0.0, -24.0), "Lasso CD: %.1fs" % _lasso_cooldown_remaining, Color(0.45, 0.45, 0.5, 1.0))
		return

	var target: ArmyEntity = _army_manager.find_nearest_army(_player.global_position, grab_range)
	if target == null or not target.is_deployed:
		if EventBus != null:
			EventBus.sfx_requested.emit(&"error_denied")
		if _try_report_colossus_heavy_mass():
			return
		FloatingText.spawn(get_parent(), _player.global_position + Vector2(0.0, -24.0), "No army in Lasso range", Color(0.45, 0.45, 0.5, 1.0))
		return

	lassoed_army = target
	lassoed_army.is_lassoed = true
	lassoed_army.glide_velocity = Vector2.ZERO
	_smoothed_velocity = Vector2.ZERO
	_fling_velocity = Vector2.ZERO
	if EventBus != null:
		EventBus.army_lassoed.emit(lassoed_army.army_id)


func _try_report_colossus_heavy_mass() -> bool:
	if _player == null or get_tree() == null:
		return false
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyEntity:
			var enemy: EnemyEntity = node as EnemyEntity
			if is_instance_valid(enemy) and enemy.current_hp > 0.0 and enemy.is_colossus:
				if _player.global_position.distance_to(enemy.global_position) <= grab_range + 28.0:
					var fx: ArenaEffects = ArenaEffects.get_active(get_tree())
					if fx != null:
						fx.spawn_burst(enemy.global_position, Color("#9D4EDD"), 10)
					FloatingText.spawn(get_parent(), enemy.global_position + Vector2(0.0, -34.0), "HEAVY MASS", Color("#9D4EDD"))
					return true
	return false


func toggle_tether() -> void:
	if _player == null or _army_manager == null:
		return

	var valid_pending_tether_army := _get_valid_pending_tether_army()
	var has_pending := valid_pending_tether_army != null
	# While picking the 2nd army, skip the 1st so a second T press doesn't
	# land on the same army again.
	var target := _army_manager.find_nearest_army(
		_player.global_position, tether_range, valid_pending_tether_army if has_pending else null
	)
	if target == null or not target.is_deployed:
		if has_pending:
			FloatingText.spawn(get_parent(), _player.global_position + Vector2(0.0, -24.0), "Tether cancelled", Color(0.45, 0.45, 0.5, 1.0))
			pending_tether_army = null
		else:
			if EventBus != null:
				EventBus.sfx_requested.emit(&"error_denied")
			FloatingText.spawn(get_parent(), _player.global_position + Vector2(0.0, -24.0), "No army in Tether range", Color(0.45, 0.45, 0.5, 1.0))
		return

	# Pressing T on an already-tethered army unlinks it (M-02). While picking
	# the 2nd army, a tethered target is re-linked to the 1st instead.
	if not has_pending and target.tethered_partner != null and is_instance_valid(target.tethered_partner):
		target.clear_tether()
		pending_tether_army = null
		FloatingText.spawn(get_parent(), target.global_position + Vector2(0.0, -26.0), "Untethered", Color(0.18, 0.35, 0.65, 1.0))
		return

	if not has_pending:
		pending_tether_army = target
		FloatingText.spawn(get_parent(), target.global_position + Vector2(0.0, -26.0), "Tether: pick 2nd [T]", Color(0.18, 0.35, 0.65, 1.0))
		return

	# Link A <-> B cleanly (enforce max 1 Guardian per host / no Guardian-Guardian tether).
	var army_a := pending_tether_army
	var army_b := target
	pending_tether_army = null
	if army_a.is_guardian_role() and army_b.is_guardian_role():
		if EventBus != null:
			EventBus.sfx_requested.emit(&"error_denied")
		FloatingText.spawn(get_parent(), army_b.global_position + Vector2(0.0, -26.0), "Cannot tether two Guardians", Color(0.7, 0.15, 0.15, 1.0))
		return
	army_a.clear_tether()
	army_b.clear_tether()
	army_a.tethered_partner = army_b
	army_b.tethered_partner = army_a
	army_a.refresh_role_label()
	army_b.refresh_role_label()

	FloatingText.spawn(get_parent(), (army_a.global_position + army_b.global_position) * 0.5 + Vector2(0.0, -20.0), "Tethered!", Color(0.18, 0.35, 0.65, 1.0))
	if EventBus != null:
		EventBus.armies_tethered.emit(army_a.army_id, army_b.army_id)


func release_on_phase_change() -> void:
	pending_tether_army = null


func _update_lasso_drag(delta: float) -> void:
	var prev_pos := lassoed_army.global_position
	var to_army := prev_pos - _player.global_position
	var dist := to_army.length()

	var target_pos := prev_pos
	if dist > rope_rest_length:
		var dir := to_army / maxf(dist, 0.001)
		target_pos = _player.global_position + dir * rope_rest_length

	var t := 1.0 - exp(-rope_follow_speed * delta)
	var next_pos := prev_pos.lerp(target_pos, t)
	lassoed_army.global_position = next_pos
	lassoed_army.clamp_inside_arena(prev_pos)

	var inst_vel := (lassoed_army.global_position - prev_pos) / maxf(delta, 0.0001)
	_smoothed_velocity = _smoothed_velocity.lerp(inst_vel, 1.0 - exp(-12.0 * delta))
	# Peak-hold: keep the fastest recent velocity, fading over release_memory_sec.
	var keep := exp(-delta / maxf(release_memory_sec, 0.001))
	_fling_velocity *= keep
	if _smoothed_velocity.length() >= _fling_velocity.length():
		_fling_velocity = _smoothed_velocity


func _release_lasso() -> void:
	var army := lassoed_army
	lassoed_army = null
	army.is_lassoed = false

	# If released over its source petak during Prep/Inter-wave, snap back to grid for editing.
	if _can_recall_to_petak.is_valid() and _can_recall_to_petak.call():
		var petak := _find_petak_containing_world_pos(army.global_position, army.source_petak_id)
		if petak != null and petak.get_drawn_local_cells().is_empty():
			army.glide_velocity = Vector2.ZERO
			if EventBus != null:
				EventBus.army_released.emit(army.army_id)
			recall_requested.emit(army, petak)
			return

	var throw_mult: float = 1.4 if _world3_hyper_lasso_active else 1.0
	var release_vel: Vector2 = (_fling_velocity * release_velocity_scale * throw_mult).limit_length(max_release_speed * throw_mult)
	army.glide_velocity = release_vel
	_smoothed_velocity = Vector2.ZERO
	_fling_velocity = Vector2.ZERO
	_lasso_cooldown_remaining = get_effective_lasso_cooldown()
	if EventBus != null:
		EventBus.army_released.emit(army.army_id)


func _find_petak_containing_world_pos(world_pos: Vector2, preferred_id: StringName) -> PetakPlot:
	var ts := float(GameConfig.TILE_SIZE)
	for petak: PetakPlot in _petaks:
		if not is_instance_valid(petak) or petak.petak_id != preferred_id:
			continue
		var bounds := ShapeUtils.get_bounds(petak.get_allowed_local_cells())
		if bounds.size == Vector2i.ZERO:
			continue
		var world_rect := Rect2(
			petak.global_position + Vector2(bounds.position) * ts,
			Vector2(bounds.size) * ts
		)
		if world_rect.has_point(world_pos):
			return petak
	return null


func _draw() -> void:
	if _player == null or _army_manager == null:
		return

	# Draw Tether links (M-02, M-04)
	var drawn_pairs: Dictionary = {}
	for army: ArmyEntity in _army_manager.get_all_deployed_armies():
		if army.tethered_partner == null or not is_instance_valid(army.tethered_partner):
			continue
		var partner := army.tethered_partner
		var a_id := army.get_instance_id()
		var b_id := partner.get_instance_id()
		var pair_key := "%d_%d" % [mini(a_id, b_id), maxi(a_id, b_id)]
		if drawn_pairs.has(pair_key):
			continue
		drawn_pairs[pair_key] = true

		var p1 := to_local(army.global_position)
		var p2 := to_local(partner.global_position)
		draw_dashed_line(p1, p2, tether_color, tether_width, 5.0)
		var t_sec := float(Time.get_ticks_msec()) * 0.001
		var bead_a := 0.5 + 0.42 * sin(t_sec * 3.2)
		var bead_b := 0.5 - 0.42 * sin(t_sec * 3.2)
		draw_circle(p1.lerp(p2, bead_a), 3.2, tether_color)
		draw_circle(p1.lerp(p2, bead_b), 2.6, Color(0.96, 0.95, 0.91, 0.95))

	# Draw pending tether target ring
	if pending_tether_army != null and is_instance_valid(pending_tether_army):
		var c := to_local(pending_tether_army.global_position)
		draw_arc(c, 22.0, 0.0, TAU, 24, pending_tether_color, 2.0)

	# Draw focus highlight on nearest army in grab/tether range
	if _hovered_army != null and is_instance_valid(_hovered_army) and _hovered_army != lassoed_army:
		var hc := to_local(_hovered_army.global_position)
		draw_arc(hc, 20.0, 0.0, TAU, 24, highlight_color, 1.5)

	# Draw active Lasso rope (8-segment Bezier sag + shadow + grab loop, M-01, M-04)
	if lassoed_army != null and is_instance_valid(lassoed_army):
		var start := to_local(_player.global_position)
		var end_pt := to_local(lassoed_army.global_position)
		var dist := start.distance_to(end_pt)
		var slack := maxf(0.0, rope_rest_length - dist)
		var ctrl := (start + end_pt) * 0.5 + Vector2(0.0, slack * 0.48 + 4.0)
		var pts := PackedVector2Array()
		var shadow_pts := PackedVector2Array()
		const SEGS := 8
		for s in range(SEGS + 1):
			var u := float(s) / float(SEGS)
			var q := start.lerp(ctrl, u).lerp(ctrl.lerp(end_pt, u), u)
			pts.append(q)
			shadow_pts.append(q + Vector2(1.5, 2.0))
		draw_polyline(shadow_pts, Color(0.06, 0.06, 0.08, 0.22), rope_width + 1.0, true)
		draw_polyline(pts, rope_color, rope_width, true)
		draw_arc(end_pt, 14.0, 0.0, TAU, 24, Color(rope_color.r, rope_color.g, rope_color.b, 0.65), 1.6, true)
		draw_circle(end_pt, 3.5, rope_color)
