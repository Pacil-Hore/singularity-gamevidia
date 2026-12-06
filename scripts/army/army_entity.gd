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

const WORLD2_OVERCHARGE_MULT: float = 1.15
const FRACTAL_PIXELS_PER_BURST: int = 4
const FRACTAL_SHARD_COUNT: int = 2
const FRACTAL_SHARD_DAMAGE: float = 12.0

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
var glass_damage_multiplier: float = 1.0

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
var _spell_outline_color: Color = Color.WHITE
var _spell_outline_timer: float = 0.0
var _spell_outline_duration: float = 0.0
var _pop_tween: Tween
var _bounds_px: Vector2 = Vector2(32.0, 32.0)
var _lunge_offset: Vector2 = Vector2.ZERO
var _slam_hit_ids: Dictionary = {}
var _face_overlay: Node2D
var _face_anchor_local: Vector2 = Vector2.ZERO
var _look_dir: Vector2 = Vector2.RIGHT
var _visual_scale_multiplier: float = 1.0
var _fractal_pixels_lost: int = 0


func _ready() -> void:
	add_to_group("armies")
	_hover_time = randf() * TAU
	if visual != null:
		_face_overlay = Node2D.new()
		_face_overlay.z_index = 1
		visual.add_child(_face_overlay)
		_face_overlay.draw.connect(_draw_face_overlay)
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
	if _spell_outline_timer > 0.0:
		_spell_outline_timer = maxf(0.0, _spell_outline_timer - delta)
	if is_popping or not is_deployed:
		return
	_hover_time += delta
	_lunge_offset = _lunge_offset.lerp(Vector2.ZERO, 1.0 - exp(-18.0 * delta))
	if visual != null:
		var eff_scale: float = _get_effective_target_scale()
		visual.position = Vector2(0.0, sin(_hover_time * hover_bob_speed) * hover_bob_amplitude) + _lunge_offset
		visual.rotation = sin(_hover_time * hover_tilt_speed) * deg_to_rad(hover_tilt_angle_deg)
		visual.scale = visual.scale.lerp(Vector2.ONE * eff_scale, 1.0 - exp(-14.0 * delta))
	if _face_overlay != null:
		_face_overlay.queue_redraw()
	queue_redraw()


func _draw() -> void:
	if is_deployed and not is_popping:
		var bob_y := visual.position.y if visual != null else 0.0
		var half_h := (_bounds_px.y * target_scale) * 0.5
		var shadow_w := clampf((_bounds_px.x * target_scale) * 0.48 - bob_y * 0.35, 6.0, 36.0)
		var shadow_center := Vector2(0.0, half_h + 4.0)
		draw_set_transform(shadow_center, 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, shadow_w, Color(0.06, 0.06, 0.08, 0.16))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if not is_deployed or is_popping:
		return
	if _speed_boost_timer > 0.0:
		var haste_r := clampf((_bounds_px.length() * target_scale) * 0.40, 14.0, 40.0)
		var bal: GameBalance = DataRegistry.balance if DataRegistry.balance != null else GameBalance.new()
		var haste_col := bal.haste_color
		haste_col.a = 0.85
		draw_arc(Vector2.ZERO, haste_r, 0.0, TAU, 24, haste_col, 1.8)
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
		_move_medic_toward_ally()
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
	if _speed_boost_timer > 0.0 and _speed_boost_mult > 1.0:
		attack_interval /= _speed_boost_mult

	var to_target := target.global_position - global_position
	var dist := to_target.length()
	if dist > 0.001:
		_look_dir = to_target / dist
	var effective_range := attack_range
	if dist > effective_range:
		var prev_pos := global_position
		velocity = (to_target / maxf(dist, 0.001)) * move_speed * _speed_boost_mult * time_scale_multiplier
		move_and_slide()
		_resolve_arena_bounds(prev_pos)
	else:
		velocity = Vector2.ZERO
		if _attack_timer <= 0.0:
			_attack_timer = attack_interval
			var dir := to_target / maxf(dist, 0.001)
			_play_attack_lunge(dir)
			CombatSlashVFX.spawn(get_parent(), target.global_position, dir, Color(0.08, 0.08, 0.1, 0.92), 15.0)
			if role_def != null and role_def.id == &"striker":
				EventBus.sfx_requested.emit(&"striker_attack")
			target.take_damage(atk * glass_damage_multiplier)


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

	var world_mult: float = _get_world_power_multiplier()
	_visual_scale_multiplier = maxf(0.5, float(modifiers.get("army_scale_mult", 1.0)))
	var base_max_hp: float = maxf(1.0, float(stats.get("max_hp", 10)))
	max_hp = maxf(1.0, base_max_hp * world_mult)
	if p_initial_hp < 0.0 or is_equal_approx(p_initial_hp, base_max_hp):
		current_hp = max_hp
	else:
		current_hp = clampf(p_initial_hp, 1.0, max_hp)
	atk = maxf(1.0, float(stats.get("atk", 1)) * world_mult)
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
	var end_scale: float = _get_effective_target_scale()
	_pop_tween.tween_property(visual, "scale", Vector2.ONE * end_scale, shrink_duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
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
	var zone_mult: float = NeutralZone.get_damage_multiplier_at(get_tree(), global_position) if allow_guardian_absorb else 1.0
	var final_damage: float = amount * glass_damage_multiplier * zone_mult * (1.0 - clampf(damage_reduction, 0.0, 0.5))
	if allow_guardian_absorb and not is_guardian_role():
		var guardian := find_nearest_guardian_in_range(get_tree(), global_position, self)
		if guardian != null:
			final_damage -= guardian.absorb_damage_for(global_position, final_damage)
	if final_damage <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - final_damage)
	if visual != null:
		visual.modulate = Color(0.9, 0.2, 0.2, 1.0)
		visual.scale = Vector2(1.22, 0.78) * target_scale
		_hit_flash_timer = 0.12
	_update_hp_bar()
	var dmg_i := maxi(1, roundi(final_damage))
	if get_parent() != null:
		FloatingText.spawn(get_parent(), global_position + Vector2(randf_range(-8.0, 8.0), -18.0), "-%d" % dmg_i, Color(0.72, 0.12, 0.12, 1.0))
	damaged.emit(self, final_damage)
	if EventBus != null:
		EventBus.army_damaged.emit(army_id, dmg_i)
	if current_hp <= 0.0:
		var fx := ArenaEffects.get_active(get_tree())
		if fx != null:
			fx.add_trauma(0.45)
			fx.spawn_burst(global_position, Color(0.08, 0.08, 0.1, 1.0), 10)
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
			if EventBus != null:
				EventBus.sfx_requested_unthrottled.emit(&"medic_heal")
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


## R-07: a Medic keeps its heal aura on someone. It follows its tether partner;
## untethered, the most hurt army (the nearest one if none is hurt); with no
## other army, the player.
func _move_medic_toward_ally() -> void:
	var target := _find_medic_follow_target()
	if target == null:
		velocity = Vector2.ZERO
		return
	var follow_dist := 36.0
	if DataRegistry != null and DataRegistry.balance != null:
		follow_dist = DataRegistry.balance.medic_follow_distance_px
	var to_target := target.global_position - global_position
	var dist := to_target.length()
	if dist <= follow_dist:
		velocity = Vector2.ZERO
		return
	_look_dir = to_target / dist
	var prev_pos := global_position
	velocity = _look_dir * move_speed * _speed_boost_mult * time_scale_multiplier
	move_and_slide()
	_resolve_arena_bounds(prev_pos)


func _find_medic_follow_target() -> Node2D:
	if tethered_partner != null and is_instance_valid(tethered_partner) and tethered_partner.current_hp > 0.0:
		return tethered_partner
	var hurt: ArmyEntity = null
	var hurt_ratio := 1.0
	var nearest: ArmyEntity = null
	var nearest_dist := INF
	for node in get_tree().get_nodes_in_group("armies"):
		var ally := node as ArmyEntity
		if ally == null or ally == self or not is_instance_valid(ally) or not ally.is_deployed or ally.current_hp <= 0.0 or ally.is_medic_role():
			continue
		var ratio := ally.current_hp / maxf(1.0, ally.max_hp)
		if ratio < hurt_ratio:
			hurt_ratio = ratio
			hurt = ally
		var d := global_position.distance_to(ally.global_position)
		if d < nearest_dist:
			nearest_dist = d
			nearest = ally
	if hurt != null:
		return hurt
	if nearest != null:
		return nearest
	for node in get_tree().get_nodes_in_group("player"):
		if node is Node2D:
			return node as Node2D
	return null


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
	EventBus.sfx_requested.emit(&"guardian_absorb")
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
	var role_short: String = role_def.display_name.left(1).to_upper() if role_def != null and not role_def.display_name.is_empty() else "A"
	if is_orphaned_guardian():
		role_label.text = "%s (%d) !" % [role_short, local_cells.size()]
		role_label.add_theme_color_override("font_color", Color("#FF4D6D") if _is_world3_void_mode() else Color(0.75, 0.2, 0.1, 1.0))
	else:
		role_label.text = "%s (%d)" % [role_short, local_cells.size()]
		role_label.add_theme_color_override("font_color", Color("#F4F1EA") if _is_world3_void_mode() else Color(0.08, 0.08, 0.1, 1.0))


func clamp_inside_arena(prev_pos: Vector2) -> void:
	_resolve_arena_bounds(prev_pos)


func _resolve_arena_bounds(prev_pos: Vector2) -> void:
	if arena_bounds.size.x > 0.0 and arena_bounds.size.y > 0.0:
		var eff_scale: float = _get_effective_target_scale()
		var half: Vector2 = (_bounds_px * eff_scale) * 0.5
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
## D-09: with `hit_from` (the attacker's world position) the pixel facing the
## attacker is removed; without it, the last drawn pixel is (old behavior).
func erode_one_pixel(hit_from: Vector2 = Vector2.INF) -> void:
	if local_cells.size() <= 1:
		take_damage(current_hp)
		return
	var lost_idx := local_cells.size() - 1
	if hit_from != Vector2.INF:
		lost_idx = _cell_index_nearest(hit_from)
	var lost_cell: Vector2i = local_cells[lost_idx]
	local_cells.remove_at(lost_idx)
	if not scar_cells.has(lost_cell):
		scar_cells.append(lost_cell)
	# Keep current buffs: recomputing without them would clamp HP to the unbuffed max,
	# and the follow-up reapply_modifiers() would then add the difference back as free HP.
	var world_mult: float = _get_world_power_multiplier()
	_visual_scale_multiplier = maxf(0.5, float(modifiers.get("army_scale_mult", 1.0)))
	stats = StatCalculator.compute_stats(local_cells, role_def, null, modifiers)
	max_hp = maxf(1.0, float(stats.get("max_hp", 10)) * world_mult)
	current_hp = minf(current_hp, max_hp)
	atk = maxf(1.0, float(stats.get("atk", 1)) * world_mult)
	move_speed = float(stats.get("speed", 40.0))
	damage_reduction = float(stats.get("damage_reduction", 0.0))
	hitbox_scale = float(stats.get("hitbox_scale", 1.0))
	_apply_visuals_and_hitbox()
	if visual != null:
		visual.scale = Vector2.ONE * _get_effective_target_scale()
		visual.modulate = Color(0.95, 0.22, 0.22, 1.0)
		_hit_flash_timer = 0.16
	if get_parent() != null:
		FloatingText.spawn(get_parent(), global_position + Vector2(0.0, -24.0), "Pixel Eroded!", Color(0.85, 0.14, 0.14, 1.0))
	if bool(modifiers.get("fractal_split_active", false)):
		_fractal_pixels_lost += 1
		while _fractal_pixels_lost >= FRACTAL_PIXELS_PER_BURST:
			_fractal_pixels_lost -= FRACTAL_PIXELS_PER_BURST
			_fire_fractal_ink_shards(FRACTAL_SHARD_COUNT, FRACTAL_SHARD_DAMAGE)
	pixel_eroded.emit(self, lost_cell)


## Index of the cell whose on-screen center is closest to `world_pos`.
## Mirrors _bake_shape_texture: the sprite is centered on the army and
## drawn at target_scale, one tile per cell (hover bob/tilt ignored).
func _cell_index_nearest(world_pos: Vector2) -> int:
	var bounds := ShapeUtils.get_bounds(local_cells)
	var ts := float(GameConfig.TILE_SIZE) * target_scale
	var half := Vector2(bounds.size) * ts * 0.5
	var target := world_pos - global_position
	var best := local_cells.size() - 1
	var best_d := INF
	for i in local_cells.size():
		var rel := Vector2(local_cells[i] - bounds.position) + Vector2(0.5, 0.5)
		var d := (rel * ts - half).distance_squared_to(target)
		if d < best_d:
			best_d = d
			best = i
	return best


func _play_attack_lunge(dir: Vector2) -> void:
	if dir == Vector2.ZERO:
		return
	_lunge_offset = dir * 9.0
	if visual != null:
		visual.scale = Vector2(1.16, 0.86) * target_scale


## Lasso slam (M-01): a fast-gliding army hits each enemy it passes once. Tuning lives in GameBalance.
func _check_lasso_slam() -> void:
	var bal: GameBalance = DataRegistry.balance if DataRegistry != null else null
	if bal == null or glide_velocity.length() <= bal.lasso_slam_min_speed:
		return
	var slam_dir: Vector2 = glide_velocity.normalized()
	var slam_dmg: float = maxf(bal.lasso_slam_min_damage, atk * bal.lasso_slam_atk_ratio) * glass_damage_multiplier
	for node in get_tree().get_nodes_in_group("enemies"):
		if not (node is EnemyEntity):
			continue
		var enemy := node as EnemyEntity
		if not is_instance_valid(enemy) or enemy.current_hp <= 0.0:
			continue
		var iid := enemy.get_instance_id()
		if _slam_hit_ids.has(iid):
			continue
		if global_position.distance_to(enemy.global_position) <= bal.lasso_slam_radius_px:
			_slam_hit_ids[iid] = true
			if enemy.has_method("apply_knockback"):
				enemy.apply_knockback(slam_dir * bal.lasso_slam_knockback_speed)
			else:
				enemy.global_position += slam_dir * 18.0
			var enemy_pos: Vector2 = enemy.global_position
			enemy.take_damage(slam_dmg)
			if not is_instance_valid(enemy) or enemy.current_hp <= 0.0:
				var scene_root: Node = get_tree().current_scene if get_tree() != null else null
				if scene_root != null and scene_root.has_method("on_slam_or_rune_kill"):
					scene_root.call("on_slam_or_rune_kill", enemy_pos)
			if get_parent() != null:
				FloatingText.spawn(get_parent(), enemy_pos + Vector2(0.0, -26.0), "Slam! -%d" % roundi(slam_dmg), Color(0.12, 0.35, 0.72, 1.0))
			var fx: ArenaEffects = ArenaEffects.get_active(get_tree())
			if fx != null:
				fx.add_trauma(0.28)
				fx.spawn_burst(enemy_pos, Color(0.12, 0.35, 0.72, 1.0), 8)


## Updates stats on a live deployed army when buffs change between waves.
func reapply_modifiers(p_modifiers: Dictionary) -> void:
	var prev_max: float = maxf(1.0, max_hp)
	var world_mult: float = _get_world_power_multiplier()
	modifiers = p_modifiers.duplicate()
	_visual_scale_multiplier = maxf(0.5, float(modifiers.get("army_scale_mult", 1.0)))
	stats = StatCalculator.compute_stats(local_cells, role_def, null, modifiers)
	max_hp = maxf(1.0, float(stats.get("max_hp", 10)) * world_mult)
	var gained: float = maxf(0.0, max_hp - prev_max)
	current_hp = minf(max_hp, current_hp + gained)
	atk = maxf(1.0, float(stats.get("atk", 1)) * world_mult)
	move_speed = float(stats.get("speed", 40.0))
	damage_reduction = float(stats.get("damage_reduction", 0.0))
	hitbox_scale = float(stats.get("hitbox_scale", 1.0))
	_sync_collision_shape()
	_update_hp_bar()


func restore_one_damaged_pixel() -> bool:
	if current_hp <= 0.0:
		return false
	var world_mult: float = _get_world_power_multiplier()
	if not scar_cells.is_empty():
		var restored_cell: Vector2i = scar_cells.pop_back()
		if not local_cells.has(restored_cell):
			local_cells.append(restored_cell)
		stats = StatCalculator.compute_stats(local_cells, role_def, null, modifiers)
		max_hp = maxf(1.0, float(stats.get("max_hp", 10)) * world_mult)
		var pixel_hp: float = float(stats.get("hp_per_pixel", 10.0)) * world_mult
		current_hp = minf(max_hp, current_hp + pixel_hp)
		atk = maxf(1.0, float(stats.get("atk", 1)) * world_mult)
		move_speed = float(stats.get("speed", 40.0))
		damage_reduction = float(stats.get("damage_reduction", 0.0))
		hitbox_scale = float(stats.get("hitbox_scale", 1.0))
		_apply_visuals_and_hitbox()
		return true
	if current_hp < max_hp:
		var heal_step: float = float(stats.get("hp_per_pixel", 10.0)) * world_mult
		heal(heal_step)
		return true
	return false


func _is_world3_void_mode() -> bool:
	var scene_root: Node = get_tree().current_scene if get_tree() != null else null
	if scene_root != null and scene_root.has_method("get_effective_world_index"):
		return int(scene_root.call("get_effective_world_index")) == 3
	if RunState != null:
		return RunState.current_world_index == 3
	return false


func _get_world_power_multiplier() -> float:
	var world_index: int = 1
	var scene_root: Node = get_tree().current_scene if get_tree() != null else null
	if scene_root != null and scene_root.has_method("get_effective_world_index"):
		world_index = int(scene_root.call("get_effective_world_index"))
	elif RunState != null:
		world_index = RunState.current_world_index
	if world_index >= 2:
		return WORLD2_OVERCHARGE_MULT
	return 1.0


func _get_effective_target_scale() -> float:
	return target_scale * _visual_scale_multiplier


func _fire_fractal_ink_shards(shard_count: int, damage: float) -> void:
	if get_tree() == null:
		return
	var targets: Array[EnemyEntity] = []
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node is EnemyEntity:
			var enemy: EnemyEntity = node as EnemyEntity
			if is_instance_valid(enemy) and enemy.current_hp > 0.0:
				targets.append(enemy)
	if targets.is_empty():
		return
	targets.sort_custom(func(a: EnemyEntity, b: EnemyEntity) -> bool:
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position)
	)
	var hits: int = mini(shard_count, targets.size())
	var fx: ArenaEffects = ArenaEffects.get_active(get_tree())
	for idx: int in range(hits):
		var target_enemy: EnemyEntity = targets[idx]
		if not is_instance_valid(target_enemy) or target_enemy.current_hp <= 0.0:
			continue
		var dir: Vector2 = (target_enemy.global_position - global_position).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.RIGHT
		var target_pos: Vector2 = target_enemy.global_position
		target_enemy.take_damage(damage)
		if get_parent() != null:
			CombatSlashVFX.spawn(get_parent(), target_pos, dir, Color(0.06, 0.06, 0.09, 0.95), 18.0)
			FloatingText.spawn(get_parent(), target_pos + Vector2(0.0, -24.0), "Fractal! -%d" % roundi(damage), Color(0.08, 0.08, 0.12, 1.0))
		if fx != null:
			fx.spawn_burst(target_pos, Color(0.06, 0.06, 0.09, 1.0), 6)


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


func apply_speed_boost(bonus_ratio: float, duration_sec: float) -> void:
	_speed_boost_mult = maxf(_speed_boost_mult, 1.0 + bonus_ratio)
	_speed_boost_timer = maxf(_speed_boost_timer, duration_sec)


## Briefly rings the army's silhouette in a spell's colour so the player sees
## which armies a spell hit (B-17). Length: GameBalance.spell_outline_sec.
func flash_spell_outline(color: Color) -> void:
	var bal: GameBalance = DataRegistry.balance if DataRegistry.balance != null else GameBalance.new()
	_spell_outline_color = color
	_spell_outline_duration = maxf(0.01, bal.spell_outline_sec)
	_spell_outline_timer = _spell_outline_duration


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
	var half: Vector2 = (_bounds_px * _get_effective_target_scale()) * 0.5
	var local_p: Vector2 = to_local(world_pos)
	var clamped: Vector2 = Vector2(clampf(local_p.x, -half.x, half.x), clampf(local_p.y, -half.y, half.y))
	return local_p.distance_to(clamped)


func get_prompt_world_position() -> Vector2:
	var half_h: float = (_bounds_px.y * _get_effective_target_scale()) * 0.5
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
		_face_anchor_local = Vector2.ZERO
		return null

	var bounds := ShapeUtils.get_bounds(local_cells)
	var ts := GameConfig.TILE_SIZE
	var tex_w := bounds.size.x * ts
	var tex_h := bounds.size.y * ts
	var img := Image.create_empty(tex_w, tex_h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var cell_set: Dictionary = {}
	for cell: Vector2i in local_cells:
		cell_set[cell] = true

	var is_w3: bool = _is_world3_void_mode()
	var fill_col: Color = Color("#F4F1EA") if is_w3 else (role_def.visual_tint if role_def != null else Color.BLACK)
	var seam_col: Color = Color(0.76, 0.75, 0.72, 1.0) if is_w3 else fill_col.lightened(0.24)
	var border_col: Color = Color("#050508") if is_w3 else Color(0.02, 0.02, 0.03, 1.0)
	var rivet_col: Color = Color("#050508") if is_w3 else Color(0.95, 0.94, 0.89, 0.88)

	var center_local := Vector2(bounds.position) + Vector2(bounds.size) * 0.5
	var best_anchor_dist := INF
	_face_anchor_local = Vector2.ZERO

	for cell: Vector2i in local_cells:
		var rel := cell - bounds.position
		var px_pos := rel * ts
		img.fill_rect(Rect2i(px_pos, Vector2i(ts, ts)), fill_col)

		# Subtle internal pixel seams where adjacent pixels touch so unit reads as stitched blocks.
		if cell_set.has(cell + Vector2i.RIGHT):
			img.fill_rect(Rect2i(px_pos.x + ts - 1, px_pos.y + 2, 1, ts - 4), seam_col)
		if cell_set.has(cell + Vector2i.DOWN):
			img.fill_rect(Rect2i(px_pos.x + 2, px_pos.y + ts - 1, ts - 4, 1), seam_col)

		# Outer crisp 2px ink outline on exposed perimeter edges.
		if not cell_set.has(cell + Vector2i.UP):
			img.fill_rect(Rect2i(px_pos.x, px_pos.y, ts, 2), border_col)
		if not cell_set.has(cell + Vector2i.DOWN):
			img.fill_rect(Rect2i(px_pos.x, px_pos.y + ts - 2, ts, 2), border_col)
		if not cell_set.has(cell + Vector2i.LEFT):
			img.fill_rect(Rect2i(px_pos.x, px_pos.y, 2, ts), border_col)
		if not cell_set.has(cell + Vector2i.RIGHT):
			img.fill_rect(Rect2i(px_pos.x + ts - 2, px_pos.y, 2, ts), border_col)

		# Armor rivet marker on interior pixels (all 4 neighbors filled).
		var is_interior := (
			cell_set.has(cell + Vector2i.UP)
			and cell_set.has(cell + Vector2i.DOWN)
			and cell_set.has(cell + Vector2i.LEFT)
			and cell_set.has(cell + Vector2i.RIGHT)
		)
		if is_interior:
			var r_off := Vector2i(ts / 2 - 2, ts / 2 - 2)
			img.fill_rect(Rect2i(px_pos + r_off, Vector2i(4, 4)), rivet_col)

		var cell_center_grid := Vector2(cell) + Vector2(0.5, 0.5)
		var d := cell_center_grid.distance_to(center_local)
		if d < best_anchor_dist:
			best_anchor_dist = d
			_face_anchor_local = (Vector2(rel) + Vector2(0.5, 0.5)) * float(ts) - Vector2(float(tex_w), float(tex_h)) * 0.5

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


func _draw_face_overlay() -> void:
	if _face_overlay == null or local_cells.is_empty():
		return
	if _spell_outline_timer > 0.0:
		_draw_spell_outline()
	var is_w3: bool = _is_world3_void_mode()
	var cream: Color = Color("#050508") if is_w3 else Color(0.96, 0.945, 0.90, 0.96)
	var look_off: Vector2 = _look_dir.normalized() * 2.5
	if is_guardian_role():
		# Protective horizontal visor bar with center notch.
		var v_pos: Vector2 = _face_anchor_local + look_off * 0.5
		_face_overlay.draw_rect(Rect2(v_pos + Vector2(-8.0, -2.5), Vector2(16.0, 4.0)), cream, true)
		var notch_col: Color = Color("#F4F1EA") if is_w3 else Color(0.08, 0.08, 0.1, 1.0)
		_face_overlay.draw_rect(Rect2(v_pos + Vector2(-1.5, -2.5), Vector2(3.0, 2.0)), notch_col, true)
	elif is_medic_role():
		# Crisp Medic '+' emblem.
		var m_pos: Vector2 = _face_anchor_local
		var med_col: Color = Color("#050508") if is_w3 else Color(0.76, 0.98, 0.80, 0.98)
		_face_overlay.draw_rect(Rect2(m_pos + Vector2(-2.0, -6.5), Vector2(4.0, 13.0)), med_col, true)
		_face_overlay.draw_rect(Rect2(m_pos + Vector2(-6.5, -2.0), Vector2(13.0, 4.0)), med_col, true)
	else:
		# Two expressive 1-bit pixel eyes tracking look direction.
		var e_pos := _face_anchor_local + look_off
		_face_overlay.draw_rect(Rect2(e_pos + Vector2(-5.5, -2.5), Vector2(3.5, 5.0)), cream, true)
		_face_overlay.draw_rect(Rect2(e_pos + Vector2(2.0, -2.5), Vector2(3.5, 5.0)), cream, true)


## Draws a 3px band just outside every exposed pixel edge, in the face
## overlay's space (the army texture, centred on the visual).
func _draw_spell_outline() -> void:
	var ts := float(GameConfig.TILE_SIZE)
	var w := 3.0
	var origin := ShapeUtils.get_bounds(local_cells).position
	var tex_half := _bounds_px * 0.5
	var col := _spell_outline_color
	col.a *= clampf(_spell_outline_timer / _spell_outline_duration, 0.0, 1.0)
	var cell_set: Dictionary = {}
	for c: Vector2i in local_cells:
		cell_set[c] = true
	for c: Vector2i in local_cells:
		var p := Vector2(c - origin) * ts - tex_half
		if not cell_set.has(c + Vector2i.UP):
			_face_overlay.draw_rect(Rect2(p + Vector2(-w, -w), Vector2(ts + w * 2.0, w)), col, true)
		if not cell_set.has(c + Vector2i.DOWN):
			_face_overlay.draw_rect(Rect2(p + Vector2(-w, ts), Vector2(ts + w * 2.0, w)), col, true)
		if not cell_set.has(c + Vector2i.LEFT):
			_face_overlay.draw_rect(Rect2(p + Vector2(-w, 0.0), Vector2(w, ts)), col, true)
		if not cell_set.has(c + Vector2i.RIGHT):
			_face_overlay.draw_rect(Rect2(p + Vector2(ts, 0.0), Vector2(w, ts)), col, true)


func _sync_collision_shape() -> void:
	if collision_shape == null:
		return
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = (_bounds_px * _get_effective_target_scale() * hitbox_scale).max(Vector2(10.0, 10.0))
	collision_shape.shape = rect


func _update_hp_bar() -> void:
	if hp_bar_back == null or hp_bar_fill == null:
		return
	var eff_scale: float = _get_effective_target_scale()
	var ratio: float = clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)
	var half_h: float = (_bounds_px.y * eff_scale) * 0.5
	var bar_w: float = clampf(_bounds_px.x * eff_scale, 22.0, 56.0)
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
