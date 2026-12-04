class_name ArmyEntity
extends CharacterBody2D
## Deployed pixel-built army unit (D-02, D-05, R-02).
## Bakes drawn cells into a crisp 1-bit sprite, plays pop/shake/shrink on deploy,
## and hovers in place until manipulated (Lasso/Tether) or engaged in battle.

signal deploy_finished(army: ArmyEntity)
signal damaged(army: ArmyEntity, amount: float)
signal destroyed(army: ArmyEntity)
signal interacted(army: ArmyEntity)
signal pixel_eroded(army: ArmyEntity, eroded_cell: Vector2i)

@export_group("Visuals & Pop")
@export_range(0.15, 2.0, 0.05) var target_scale: float = 0.50
@export_range(1.0, 1.5, 0.01) var pop_overshoot: float = 1.15
@export_range(0.05, 1.0, 0.05, "suffix:s") var pop_duration: float = 0.35
@export_range(0.0, 2.0, 0.05, "suffix:s") var shake_duration: float = 0.55
@export_range(0.0, 12.0, 0.5, "suffix:px") var shake_max_offset: float = 2.0
@export_range(0.0, 15.0, 0.5, "suffix:deg") var shake_max_tilt_deg: float = 3.0
@export_range(0.05, 1.0, 0.05, "suffix:s") var shrink_duration: float = 0.38

@export_group("Hover Float")
@export_range(0.0, 16.0, 0.5, "suffix:px") var hover_bob_amplitude: float = 3.5
@export_range(0.1, 10.0, 0.1) var hover_bob_speed: float = 2.6
@export_range(0.0, 20.0, 0.5, "suffix:deg") var hover_tilt_angle_deg: float = 5.0
@export_range(0.1, 10.0, 0.1) var hover_tilt_speed: float = 1.9

@export_group("Manipulation & Glide")
@export_range(1.0, 15.0, 0.5) var glide_friction: float = 3.8
@export_range(0.0, 1.0, 0.05) var wall_bounce_restitution: float = 0.55
@export_range(24.0, 128.0, 2.0, "suffix:px") var tether_rest_distance: float = 52.0
@export_range(1.0, 20.0, 0.5) var tether_spring_speed: float = 7.5

@export_group("Interaction")
@export_range(16.0, 128.0, 2.0, "suffix:px") var interact_range: float = 42.0

@onready var visual: Sprite2D = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hp_bar_back: ColorRect = $HPBarBack
@onready var hp_bar_fill: ColorRect = $HPBarFill
@onready var role_label: Label = $RoleLabel

var army_id: StringName = &""
var source_petak_id: StringName = &""
var role_def: RoleDef
var local_cells: Array[Vector2i] = []
var scar_cells: Array[Vector2i] = []
var active_patterns: Array[StringName] = []
var stats: Dictionary = {}
## Last buff modifiers applied (from BuffManager), reused when the shape changes (erosion).
var modifiers: Dictionary = {}

var max_hp: float = 10.0
var current_hp: float = 10.0
var atk: float = 1.0
var move_speed: float = 40.0
var damage_reduction: float = 0.0
var hitbox_scale: float = 1.0

var is_popping: bool = false
var is_deployed: bool = false
var is_lassoed: bool = false
var battle_active: bool = false
var time_scale_multiplier: float = 1.0

var glide_velocity: Vector2 = Vector2.ZERO
var tethered_partner: ArmyEntity = null
var arena_bounds: Rect2 = Rect2()
var solid_cell_check: Callable

var _hover_time: float = 0.0
var _attack_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _absorb_flash_timer: float = 0.0
var _heal_flash_timer: float = 0.0
var _heal_pulse_timer: float = 0.0
var _last_absorbed_target_pos: Vector2 = Vector2.ZERO
var _speed_boost_mult: float = 1.0
var _speed_boost_timer: float = 0.0
## Enemies already slammed during the current glide (instance_id -> true).
var _slam_hit_ids: Dictionary = {}
var _pop_tween: Tween
var _bounds_px: Vector2 = Vector2(32.0, 32.0)


func _ready() -> void:
	add_to_group("armies")
	_hover_time = randf() * TAU
	_update_hp_bar()


func _process(delta: float) -> void:
	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0 and visual != null:
			visual.modulate = Color.WHITE
	if _absorb_flash_timer > 0.0:
		_absorb_flash_timer = maxf(0.0, _absorb_flash_timer - delta)
		queue_redraw()
	if _heal_flash_timer > 0.0:
		_heal_flash_timer = maxf(0.0, _heal_flash_timer - delta)
		queue_redraw()
	if _speed_boost_timer > 0.0:
		_speed_boost_timer = maxf(0.0, _speed_boost_timer - delta)
		if _speed_boost_timer <= 0.0:
			_speed_boost_mult = 1.0
		queue_redraw()  # haste ring on/off
	if is_popping or not is_deployed:
		return
	_hover_time += delta
	visual.position.y = sin(_hover_time * hover_bob_speed) * hover_bob_amplitude
	visual.rotation = sin(_hover_time * hover_tilt_speed) * deg_to_rad(hover_tilt_angle_deg)
	if role_def != null and role_def.aura_radius_px > 0.0:
		queue_redraw()


func _draw() -> void:
	if not is_deployed or is_popping:
		return
	if _speed_boost_timer > 0.0:
		# Haste ring (B-10 Bolt / zone haste): sized to the drawn shape.
		var haste_r := clampf((_bounds_px.length() * target_scale) * 0.40, 14.0, 40.0)
		draw_arc(Vector2.ZERO, haste_r, 0.0, TAU, 24, Color(0.18, 0.45, 0.88, 0.78), 1.8)
	if role_def == null or role_def.aura_radius_px <= 0.0:
		return
	var r := role_def.aura_radius_px
	var is_guardian := is_guardian_role()
	var base_col := Color(0.18, 0.35, 0.65, 1.0) if is_guardian else Color(0.15, 0.55, 0.25, 1.0)
	var pulse_active := (_absorb_flash_timer > 0.0) if is_guardian else (_heal_flash_timer > 0.0)
	var fill_alpha := 0.14 if pulse_active else 0.05
	var ring_alpha := 0.88 if pulse_active else 0.42
	draw_circle(Vector2.ZERO, r, Color(base_col.r, base_col.g, base_col.b, fill_alpha))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(base_col.r, base_col.g, base_col.b, ring_alpha), 1.5, true)
	if is_guardian and _absorb_flash_timer > 0.0:
		draw_line(Vector2.ZERO, to_local(_last_absorbed_target_pos), Color(base_col.r, base_col.g, base_col.b, 0.85), 2.0, true)


func _physics_process(delta: float) -> void:
	if is_popping or not is_deployed or current_hp <= 0.0:
		velocity = Vector2.ZERO
		return

	# Air-hockey glide after Lasso release (M-01)
	if is_lassoed:
		_slam_hit_ids.clear()
	elif glide_velocity.length_squared() > 1.0:
		var prev_pos := global_position
		global_position += glide_velocity * delta
		_resolve_arena_bounds(prev_pos)
		_check_lasso_slam()
		glide_velocity *= exp(-glide_friction * delta)
		if glide_velocity.length_squared() <= 4.0:
			glide_velocity = Vector2.ZERO
			_slam_hit_ids.clear()
		velocity = Vector2.ZERO
		return
	else:
		_slam_hit_ids.clear()

	# Spring-follow tethered partner when stretched beyond rest distance (M-02, M-03)
	if not is_lassoed and tethered_partner != null and is_instance_valid(tethered_partner):
		var to_partner := tethered_partner.global_position - global_position
		var dist := to_partner.length()
		if dist > tether_rest_distance:
			var excess := dist - tether_rest_distance
			var pull_step := (to_partner / dist) * minf(excess, excess * tether_spring_speed * delta)
			var prev_pos := global_position
			global_position += pull_step
			_resolve_arena_bounds(prev_pos)

	if not battle_active or is_lassoed:
		velocity = Vector2.ZERO
		return

	var sim_dt := delta * time_scale_multiplier
	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - sim_dt)

	# Medic pulses 1 HP/pixel/sec to nearby allies and the player (R-05).
	var ability := role_def.special_ability_id if role_def != null else &"edge_atk"
	if ability == &"heal_aura":
		_heal_pulse_timer += sim_dt
		if _heal_pulse_timer >= 1.0:
			_heal_pulse_timer -= 1.0
			_perform_medic_heal_pulse()
		velocity = Vector2.ZERO
		return

	# Only offensive units (Striker / default) chase & strike enemies automatically.
	if ability != &"edge_atk" and ability != &"":
		return

	var target := _find_nearest_enemy()
	if target == null:
		velocity = Vector2.ZERO
		return

	var attack_range := 38.0
	var attack_interval := 0.85
	if DataRegistry != null and DataRegistry.balance != null:
		attack_range = DataRegistry.balance.army_base_attack_range_px
		attack_interval = DataRegistry.balance.army_base_attack_interval
	# Haste speeds up attacks by the same ratio as movement.
	if _speed_boost_timer > 0.0 and _speed_boost_mult > 1.0:
		attack_interval /= _speed_boost_mult

	var to_target := target.global_position - global_position
	var dist := to_target.length()
	if dist > attack_range:
		var prev_pos := global_position
		velocity = (to_target / maxf(dist, 0.001)) * move_speed * _speed_boost_mult * time_scale_multiplier
		move_and_slide()
		_resolve_arena_bounds(prev_pos)
	else:
		velocity = Vector2.ZERO
		if _attack_timer <= 0.0:
			_attack_timer = attack_interval
			target.take_damage(atk)


## Initializes this army from drawn petak cells, RoleDef, and StatCalculator output.
func setup(
	p_army_id: StringName,
	p_role: RoleDef,
	p_local_cells: Array[Vector2i],
	p_patterns: Array[StringName],
	p_stats: Dictionary,
	p_initial_hp: float = -1.0,
	p_scar_cells: Array[Vector2i] = [],
	p_modifiers: Dictionary = {}
) -> void:
	army_id = p_army_id
	modifiers = p_modifiers.duplicate()
	source_petak_id = p_army_id
	role_def = p_role
	local_cells = p_local_cells.duplicate()
	scar_cells = p_scar_cells.duplicate()
	active_patterns = p_patterns.duplicate()
	stats = p_stats.duplicate()

	max_hp = maxf(1.0, float(stats.get("max_hp", 10)))
	current_hp = clampf(p_initial_hp, 1.0, max_hp) if p_initial_hp >= 0.0 else max_hp
	atk = maxf(1.0, float(stats.get("atk", 1)))
	move_speed = float(stats.get("speed", 40.0))
	damage_reduction = float(stats.get("damage_reduction", 0.0))
	hitbox_scale = float(stats.get("hitbox_scale", 1.0))

	if is_node_ready():
		_apply_visuals_and_hitbox()


func play_deploy_pop() -> void:
	if not is_node_ready():
		return
	_apply_visuals_and_hitbox()

	is_popping = true
	is_deployed = false
	visual.position = Vector2.ZERO
	visual.rotation = 0.0
	visual.scale = Vector2.ONE

	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	_pop_tween = create_tween()
	_pop_tween.tween_property(visual, "scale", Vector2.ONE * pop_overshoot, pop_duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	if shake_duration > 0.0:
		_pop_tween.tween_method(_apply_pop_shake, 0.0, 1.0, shake_duration)
	_pop_tween.tween_callback(func() -> void:
		visual.position = Vector2.ZERO
		visual.rotation = 0.0
	)
	_pop_tween.tween_property(visual, "scale", Vector2.ONE * target_scale, shrink_duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_pop_tween.finished.connect(func() -> void:
		is_popping = false
		is_deployed = true
		_sync_collision_shape()
		_update_hp_bar()
		queue_redraw()
		deploy_finished.emit(self)
	)


func take_damage(amount: float, allow_guardian_absorb: bool = true) -> void:
	if amount <= 0.0 or current_hp <= 0.0:
		return
	var zone_mult := NeutralZone.get_damage_multiplier_at(get_tree(), global_position) if allow_guardian_absorb else 1.0
	var final_damage := amount * zone_mult * (1.0 - clampf(damage_reduction, 0.0, 0.5))
	if allow_guardian_absorb and not is_guardian_role():
		var guardian := find_nearest_guardian_in_range(get_tree(), global_position, self)
		if guardian != null:
			final_damage -= guardian.absorb_damage_for(global_position, final_damage)
	if final_damage <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - final_damage)
	if visual != null:
		visual.modulate = Color(0.9, 0.2, 0.2, 1.0)
		_hit_flash_timer = 0.12
	_update_hp_bar()
	damaged.emit(self, final_damage)
	if EventBus != null:
		EventBus.army_damaged.emit(army_id, roundi(final_damage))
	if current_hp <= 0.0:
		clear_tether()
		destroyed.emit(self)
		if EventBus != null:
			EventBus.army_destroyed.emit(army_id)
		queue_free()


func is_guardian_role() -> bool:
	return role_def != null and role_def.special_ability_id == &"absorb_aura"


func is_medic_role() -> bool:
	return role_def != null and role_def.special_ability_id == &"heal_aura"


func _perform_medic_heal_pulse() -> void:
	if role_def == null or role_def.aura_radius_px <= 0.0:
		return
	var heal_amount := float(maxi(1, local_cells.size())) * maxf(0.5, role_def.ability_rate)
	var radius := role_def.aura_radius_px
	var healed_any := false

	for node in get_tree().get_nodes_in_group("armies"):
		if not (node is ArmyEntity):
			continue
		var ally := node as ArmyEntity
		if not is_instance_valid(ally) or not ally.is_deployed or ally.current_hp <= 0.0 or ally.current_hp >= ally.max_hp:
			continue
		if global_position.distance_to(ally.global_position) <= radius:
			ally.heal(heal_amount)
			healed_any = true

	for node in get_tree().get_nodes_in_group("player"):
		if node is Node2D and node.has_method("heal"):
			var p := node as Node2D
			if p.get("current_hp") != null and p.get("max_hp") != null and float(p.get("current_hp")) < float(p.get("max_hp")):
				if global_position.distance_to(p.global_position) <= radius:
					p.heal(heal_amount)
					healed_any = true

	if healed_any:
		_heal_flash_timer = 0.25


static func has_medic_in_range(tree: SceneTree, world_pos: Vector2) -> bool:
	if tree == null:
		return false
	for node in tree.get_nodes_in_group("armies"):
		if not (node is ArmyEntity):
			continue
		var army := node as ArmyEntity
		if not is_instance_valid(army) or not army.is_deployed or army.current_hp <= 0.0:
			continue
		if army.is_medic_role() and army.role_def.aura_radius_px > 0.0:
			if army.global_position.distance_to(world_pos) <= army.role_def.aura_radius_px:
				return true
	return false


func is_orphaned_guardian() -> bool:
	return role_def != null and role_def.requires_tethered_host and (tethered_partner == null or not is_instance_valid(tethered_partner))


## Absorbs up to the Guardian cap ratio of an incoming hit for a nearby ally or the player (R-03).
func absorb_damage_for(target_world_pos: Vector2, incoming_amount: float) -> float:
	if not is_deployed or is_popping or current_hp <= 0.0 or incoming_amount <= 0.0:
		return 0.0
	var cap := 0.5
	if DataRegistry != null and DataRegistry.balance != null:
		cap = DataRegistry.balance.guardian_absorb_cap_ratio
	elif role_def != null and role_def.ability_rate > 0.0:
		cap = role_def.ability_rate
	var absorb := minf(incoming_amount * cap, current_hp)
	if absorb <= 0.0:
		return 0.0
	_last_absorbed_target_pos = target_world_pos
	_absorb_flash_timer = 0.22
	take_damage(absorb, false)
	return absorb


## Finds the nearest deployed Guardian whose aura_radius_px covers world_pos (Issue #3).
static func find_nearest_guardian_in_range(tree: SceneTree, world_pos: Vector2, exclude: Node = null) -> ArmyEntity:
	if tree == null:
		return null
	var best: ArmyEntity = null
	var best_dist := INF
	for node in tree.get_nodes_in_group("armies"):
		if not (node is ArmyEntity):
			continue
		var army := node as ArmyEntity
		if army == exclude or not is_instance_valid(army) or not army.is_deployed or army.current_hp <= 0.0:
			continue
		if not army.is_guardian_role() or army.role_def.aura_radius_px <= 0.0:
			continue
		var dist := army.global_position.distance_to(world_pos)
		if dist <= army.role_def.aura_radius_px and dist < best_dist:
			best_dist = dist
			best = army
	return best


func clear_tether() -> void:
	if tethered_partner != null and is_instance_valid(tethered_partner):
		var old_partner := tethered_partner
		tethered_partner = null
		if old_partner.tethered_partner == self:
			old_partner.tethered_partner = null
			old_partner.refresh_role_label()
		if EventBus != null:
			EventBus.armies_untethered.emit(army_id, old_partner.army_id)
	tethered_partner = null
	refresh_role_label()


func refresh_role_label() -> void:
	if role_label == null:
		return
	var role_short := role_def.display_name.left(1).to_upper() if role_def != null and not role_def.display_name.is_empty() else "A"
	if is_orphaned_guardian():
		role_label.text = "%s (%d) !" % [role_short, local_cells.size()]
		role_label.add_theme_color_override("font_color", Color(0.75, 0.2, 0.1, 1.0))
	else:
		role_label.text = "%s (%d)" % [role_short, local_cells.size()]
		role_label.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1, 1.0))


func clamp_inside_arena(prev_pos: Vector2) -> void:
	_resolve_arena_bounds(prev_pos)


func _resolve_arena_bounds(prev_pos: Vector2) -> void:
	if arena_bounds.size.x > 0.0 and arena_bounds.size.y > 0.0:
		var half := (_bounds_px * target_scale) * 0.5
		var min_x := arena_bounds.position.x + half.x
		var max_x := arena_bounds.end.x - half.x
		var min_y := arena_bounds.position.y + half.y
		var max_y := arena_bounds.end.y - half.y
		if min_x <= max_x:
			if global_position.x < min_x:
				global_position.x = min_x
				glide_velocity.x = absf(glide_velocity.x) * wall_bounce_restitution
			elif global_position.x > max_x:
				global_position.x = max_x
				glide_velocity.x = -absf(glide_velocity.x) * wall_bounce_restitution
		if min_y <= max_y:
			if global_position.y < min_y:
				global_position.y = min_y
				glide_velocity.y = absf(glide_velocity.y) * wall_bounce_restitution
			elif global_position.y > max_y:
				global_position.y = max_y
				glide_velocity.y = -absf(glide_velocity.y) * wall_bounce_restitution

	if solid_cell_check.is_valid() and solid_cell_check.call(global_position):
		global_position = prev_pos
		glide_velocity = -glide_velocity * wall_bounce_restitution


## Destroys one pixel (used by Eraser enemies) and triggers live pattern/buff recalculation.
func erode_one_pixel() -> void:
	if local_cells.size() <= 1:
		take_damage(current_hp)
		return
	var lost_cell: Vector2i = local_cells.pop_back()
	if not scar_cells.has(lost_cell):
		scar_cells.append(lost_cell)
	# Keep current buffs: recomputing without them would clamp HP to the unbuffed max,
	# and the follow-up reapply_modifiers() would then add the difference back as free HP.
	stats = StatCalculator.compute_stats(local_cells, role_def, null, modifiers)
	max_hp = maxf(1.0, float(stats.get("max_hp", 10)))
	current_hp = minf(current_hp, max_hp)
	atk = maxf(1.0, float(stats.get("atk", 1)))
	move_speed = float(stats.get("speed", 40.0))
	damage_reduction = float(stats.get("damage_reduction", 0.0))
	hitbox_scale = float(stats.get("hitbox_scale", 1.0))
	_apply_visuals_and_hitbox()
	if visual != null:
		visual.scale = Vector2.ONE * target_scale
		visual.modulate = Color(0.95, 0.22, 0.22, 1.0)
		_hit_flash_timer = 0.16
	if get_parent() != null:
		FloatingText.spawn(get_parent(), global_position + Vector2(0.0, -24.0), "Pixel Eroded!", Color(0.85, 0.14, 0.14, 1.0))
	pixel_eroded.emit(self, lost_cell)


## Updates stats on a live deployed army when buffs change between waves.
func reapply_modifiers(p_modifiers: Dictionary) -> void:
	var prev_max := maxf(1.0, max_hp)
	modifiers = p_modifiers.duplicate()
	stats = StatCalculator.compute_stats(local_cells, role_def, null, modifiers)
	max_hp = maxf(1.0, float(stats.get("max_hp", 10)))
	var gained := maxf(0.0, max_hp - prev_max)
	current_hp = minf(max_hp, current_hp + gained)
	atk = maxf(1.0, float(stats.get("atk", 1)))
	move_speed = float(stats.get("speed", 40.0))
	damage_reduction = float(stats.get("damage_reduction", 0.0))
	hitbox_scale = float(stats.get("hitbox_scale", 1.0))
	_sync_collision_shape()
	_update_hp_bar()


func _find_nearest_enemy() -> EnemyEntity:
	var best: EnemyEntity = null
	var best_dist := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		if not (node is EnemyEntity):
			continue
		var enemy := node as EnemyEntity
		if enemy.current_hp <= 0.0:
			continue
		var d := global_position.distance_to(enemy.global_position)
		if d < best_dist:
			best_dist = d
			best = enemy
	return best


func heal(amount: float) -> void:
	if amount <= 0.0 or current_hp <= 0.0:
		return
	current_hp = minf(max_hp, current_hp + amount)
	_update_hp_bar()


## Lasso slam (M-01): a fast-gliding army hits each enemy it passes once (damage + knockback).
func _check_lasso_slam() -> void:
	var bal: GameBalance = DataRegistry.balance if DataRegistry != null else null
	if bal == null or glide_velocity.length() <= bal.lasso_slam_min_speed:
		return
	var slam_dir := glide_velocity.normalized()
	var slam_dmg := maxf(bal.lasso_slam_min_damage, atk * bal.lasso_slam_atk_ratio)
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as EnemyEntity
		if enemy == null or not is_instance_valid(enemy) or enemy.current_hp <= 0.0:
			continue
		var iid := enemy.get_instance_id()
		if _slam_hit_ids.has(iid):
			continue
		if global_position.distance_to(enemy.global_position) > bal.lasso_slam_radius_px:
			continue
		_slam_hit_ids[iid] = true
		enemy.apply_knockback(slam_dir * bal.lasso_slam_knockback_speed)
		enemy.take_damage(slam_dmg)
		if get_parent() != null:
			FloatingText.spawn(get_parent(), enemy.global_position + Vector2(0.0, -26.0), "Slam! -%d" % roundi(slam_dmg), Color(0.12, 0.35, 0.72, 1.0))


func apply_speed_boost(bonus_ratio: float, duration_sec: float) -> void:
	_speed_boost_mult = maxf(_speed_boost_mult, 1.0 + bonus_ratio)
	_speed_boost_timer = maxf(_speed_boost_timer, duration_sec)


func get_pixel_count() -> int:
	return local_cells.size()


func get_live_stats() -> Dictionary:
	return {
		"pixel_count": local_cells.size(),
		"current_hp": current_hp,
		"max_hp": max_hp,
		"atk": atk,
		"speed": move_speed,
	}


func can_interact() -> bool:
	return is_deployed and not is_popping


func interact(_actor: Node = null) -> void:
	if can_interact():
		interacted.emit(self)


func get_interact_distance_to(world_pos: Vector2) -> float:
	var half := (_bounds_px * target_scale) * 0.5
	var local_p := to_local(world_pos)
	var clamped := Vector2(clampf(local_p.x, -half.x, half.x), clampf(local_p.y, -half.y, half.y))
	return local_p.distance_to(clamped)


func get_prompt_world_position() -> Vector2:
	var half_h := (_bounds_px.y * target_scale) * 0.5
	return global_position + Vector2(0.0, -half_h - 20.0)


func _apply_visuals_and_hitbox() -> void:
	var tex := _bake_shape_texture()
	visual.texture = tex
	if tex != null:
		_bounds_px = tex.get_size()
	else:
		_bounds_px = Vector2(32.0, 32.0)

	refresh_role_label()
	_sync_collision_shape()
	_update_hp_bar()


func _bake_shape_texture() -> Texture2D:
	if local_cells.is_empty():
		return null

	var bounds := ShapeUtils.get_bounds(local_cells)
	var ts := GameConfig.TILE_SIZE
	var img := Image.create_empty(bounds.size.x * ts, bounds.size.y * ts, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var fill_col := role_def.visual_tint if role_def != null else Color.BLACK
	for cell: Vector2i in local_cells:
		var rel := cell - bounds.position
		var px_rect := Rect2i(rel * ts, Vector2i(ts, ts))
		img.fill_rect(px_rect, fill_col)

	var scar_col := Color(0.85, 0.16, 0.16, 0.85)
	for sc: Vector2i in scar_cells:
		if not bounds.has_point(sc) or local_cells.has(sc):
			continue
		var s_rel := sc - bounds.position
		var s_pos := s_rel * ts
		img.fill_rect(Rect2i(s_pos.x + 2, s_pos.y + 2, ts - 4, 2), scar_col)
		img.fill_rect(Rect2i(s_pos.x + 2, s_pos.y + ts - 4, ts - 4, 2), scar_col)
		img.fill_rect(Rect2i(s_pos.x + 2, s_pos.y + 2, 2, ts - 4), scar_col)
		img.fill_rect(Rect2i(s_pos.x + ts - 4, s_pos.y + 2, 2, ts - 4), scar_col)

	return ImageTexture.create_from_image(img)


func _sync_collision_shape() -> void:
	if collision_shape == null:
		return
	var rect := RectangleShape2D.new()
	rect.size = (_bounds_px * target_scale * hitbox_scale).max(Vector2(10.0, 10.0))
	collision_shape.shape = rect


func _update_hp_bar() -> void:
	if hp_bar_back == null or hp_bar_fill == null:
		return
	var ratio := clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)
	var half_h := (_bounds_px.y * target_scale) * 0.5
	var bar_w := clampf(_bounds_px.x * target_scale, 22.0, 56.0)
	hp_bar_back.size = Vector2(bar_w, 4.0)
	hp_bar_back.position = Vector2(-bar_w * 0.5, -half_h - 10.0)
	hp_bar_fill.size = Vector2(maxf(0.0, (bar_w - 2.0) * ratio), 2.0)
	hp_bar_fill.position = hp_bar_back.position + Vector2(1.0, 1.0)
	if role_label != null:
		role_label.position = Vector2(-28.0, hp_bar_back.position.y - 13.0)


func _apply_pop_shake(progress: float) -> void:
	var intensity := progress * progress
	visual.scale = Vector2.ONE * lerpf(pop_overshoot, pop_overshoot + 0.04, intensity)
	var amp := shake_max_offset * intensity
	visual.position = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
	visual.rotation = deg_to_rad(randf_range(-shake_max_tilt_deg, shake_max_tilt_deg) * intensity)
