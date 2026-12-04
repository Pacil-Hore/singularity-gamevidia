class_name EnemyEntity
extends CharacterBody2D
## Data-driven enemy unit built from pixel masks (B-05, B-06).
## Targets nearest player or army with weighted bias toward armies (B-04).

signal died(enemy: EnemyEntity, was_gold_bonus: bool)
signal damaged(enemy: EnemyEntity, amount: float)

@export_range(0.2, 2.0, 0.05) var target_scale: float = 0.50
@export var gold_outline_color: Color = Color(1.0, 0.88, 0.14, 1.0)
@export var gold_secondary_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export_range(1.0, 6.0, 0.5) var gold_outline_width: float = 2.5
@export_range(1.0, 16.0, 0.5) var gold_pulse_speed: float = 7.0
@export_range(0.02, 0.5, 0.02) var gold_wave_frequency: float = 0.14

@onready var visual: Sprite2D = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hp_bar_back: ColorRect = $HPBarBack
@onready var hp_bar_fill: ColorRect = $HPBarFill
@onready var name_label: Label = $NameLabel

var enemy_def: EnemyDef
var is_gold: bool = false
var max_hp: float = 20.0
var current_hp: float = 20.0
var time_scale_multiplier: float = 1.0
var slow_ratio: float = 0.0
var stun_timer: float = 0.0

var _knockback_vel: Vector2 = Vector2.ZERO

var _attack_timer: float = 0.0
var _alive_time: float = 0.0
var _hit_flash_timer: float = 0.0
var _bounds_px: Vector2 = Vector2(32.0, 32.0)
var _weave_phase: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	_weave_phase = randf() * TAU
	if enemy_def != null:
		_apply_def()


func setup(p_def: EnemyDef, p_gold: bool = false) -> void:
	enemy_def = p_def
	is_gold = p_gold and (p_def == null or p_def.is_gold_variant_allowed)
	if is_node_ready():
		_apply_def()


func _physics_process(delta: float) -> void:
	if enemy_def == null or current_hp <= 0.0:
		return

	var sim_dt := delta * time_scale_multiplier
	_alive_time += sim_dt
	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - sim_dt)

	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0 and visual != null:
			visual.modulate = _get_base_modulate()

	if is_gold or stun_timer > 0.0:
		queue_redraw()

	# Knockback slides through move_and_collide so walls still stop the enemy.
	if _knockback_vel.length_squared() > 4.0:
		move_and_collide(_knockback_vel * sim_dt)
		_knockback_vel *= exp(-12.0 * sim_dt)
	else:
		_knockback_vel = Vector2.ZERO

	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - sim_dt)
		velocity = Vector2.ZERO
		if stun_timer <= 0.0:
			queue_redraw()
		return

	var target := _find_best_target()
	if target == null:
		velocity = Vector2.ZERO
		return

	var to_target := target.global_position - global_position
	var dist := to_target.length()
	var effective_range := enemy_def.attack_range_px
	if dist > effective_range:
		var dir := to_target / maxf(dist, 0.001)
		if enemy_def.ai_behavior_id == &"swarm":
			var perp := Vector2(-dir.y, dir.x)
			dir = (dir + perp * sin(_alive_time * 5.0 + _weave_phase) * 0.35).normalized()
		var speed := enemy_def.move_speed * maxf(0.2, 1.0 - slow_ratio) * time_scale_multiplier
		velocity = dir * speed
		move_and_slide()
	else:
		velocity = Vector2.ZERO
		if _attack_timer <= 0.0:
			_attack_timer = enemy_def.attack_interval
			_perform_attack(target)


func apply_knockback(impulse: Vector2) -> void:
	_knockback_vel = impulse


func apply_stun(duration: float) -> void:
	if duration > 0.0:
		stun_timer = maxf(stun_timer, duration)


func take_damage(amount: float) -> void:
	if amount <= 0.0 or current_hp <= 0.0:
		return
	var zone_mult := NeutralZone.get_damage_multiplier_at(get_tree(), global_position)
	var final_damage := amount * zone_mult
	current_hp = maxf(0.0, current_hp - final_damage)
	_update_hp_bar()
	if visual != null:
		visual.modulate = Color(0.9, 0.2, 0.2, 1.0)
		_hit_flash_timer = 0.10
	damaged.emit(self, final_damage)
	if current_hp <= 0.0:
		var bonus_window := 15.0
		if DataRegistry != null and DataRegistry.balance != null:
			bonus_window = DataRegistry.balance.gold_enemy_bonus_window_sec
		var gold_bonus := is_gold and _alive_time <= bonus_window
		died.emit(self, gold_bonus)
		queue_free()


func get_ink_reward(gold_bonus: bool) -> int:
	if enemy_def == null:
		return 0
	var base := enemy_def.ink_reward
	if gold_bonus:
		var mult := 2.0
		if DataRegistry != null and DataRegistry.balance != null:
			mult = DataRegistry.balance.gold_enemy_ink_multiplier
		return roundi(float(base) * mult)
	return base


func _perform_attack(target: Node2D) -> void:
	if target is ArmyEntity:
		var army := target as ArmyEntity
		army.take_damage(enemy_def.attack_damage)
		if enemy_def.destroys_pixels and is_instance_valid(army) and army.current_hp > 0.0:
			# Medics slow pixel loss during battle (Issue #5).
			var medic_protected := ArmyEntity.has_medic_in_range(get_tree(), army.global_position)
			if not medic_protected or randf() >= 0.5:
				army.erode_one_pixel()
	elif target.has_method("take_damage"):
		target.take_damage(enemy_def.attack_damage)


func _find_best_target() -> Node2D:
	var best: Node2D = null
	var best_score := INF
	var army_bias := maxf(0.5, enemy_def.target_army_bias)

	for node in get_tree().get_nodes_in_group("barricades"):
		if not (node is Node2D):
			continue
		var bar := node as Node2D
		if bar.get("current_hp") != null and float(bar.get("current_hp")) <= 0.0:
			continue
		var d := global_position.distance_to(bar.global_position)
		if d <= 140.0:
			var score := d / 1.5
			if score < best_score:
				best_score = score
				best = bar

	for node in get_tree().get_nodes_in_group("armies"):
		if not (node is ArmyEntity):
			continue
		var army := node as ArmyEntity
		if not army.is_deployed or army.current_hp <= 0.0:
			continue
		var score := global_position.distance_to(army.global_position) / army_bias
		if score < best_score:
			best_score = score
			best = army

	for node in get_tree().get_nodes_in_group("player"):
		if not (node is Node2D):
			continue
		var p := node as Node2D
		if p.get("current_hp") != null and float(p.get("current_hp")) <= 0.0:
			continue
		var score := global_position.distance_to(p.global_position)
		if score < best_score:
			best_score = score
			best = p

	return best


func _apply_def() -> void:
	max_hp = enemy_def.max_hp
	current_hp = max_hp
	var tex := _bake_enemy_texture()
	if visual != null:
		visual.texture = tex
		visual.scale = Vector2.ONE * target_scale
		visual.modulate = _get_base_modulate()
		visual.show_behind_parent = is_gold
	_bounds_px = tex.get_size() if tex != null else Vector2(32.0, 32.0)

	if collision_shape != null:
		var rect := RectangleShape2D.new()
		rect.size = (_bounds_px * target_scale).max(Vector2(12.0, 12.0))
		collision_shape.shape = rect

	if name_label != null:
		name_label.text = ("* " if is_gold else "") + enemy_def.display_name
	_update_hp_bar()


func _get_base_modulate() -> Color:
	return Color.WHITE


func _draw() -> void:
	if enemy_def == null:
		return
	if stun_timer > 0.0:
		# Three orbiting stars above the head while stunned.
		var half_h := (_bounds_px.y * target_scale) * 0.5
		for i in range(3):
			var ang := _alive_time * 6.5 + float(i) * (TAU / 3.0)
			var star := Vector2(cos(ang) * 10.0, -half_h - 14.0 + sin(ang) * 3.5)
			draw_circle(star, 2.2, Color(0.96, 0.80, 0.14, 0.95))
	if not is_gold:
		return
	var cells: Array[Vector2i] = enemy_def.pixel_mask
	if cells.is_empty():
		cells = [Vector2i.ZERO]
	var cell_set: Dictionary = {}
	for c: Vector2i in cells:
		cell_set[c] = true

	var bounds := ShapeUtils.get_bounds(cells)
	var cs := float(GameConfig.TILE_SIZE) * target_scale
	var origin := -Vector2(bounds.size) * cs * 0.5
	var inset := gold_outline_width * 0.5

	for c: Vector2i in cell_set.keys():
		var rel := c - bounds.position
		var top_left := origin + Vector2(rel) * cs
		var top_right := top_left + Vector2(cs, 0.0)
		var bottom_left := top_left + Vector2(0.0, cs)
		var bottom_right := top_left + Vector2(cs, cs)

		if not cell_set.has(c + Vector2i.UP):
			_draw_wave_edge(top_left + Vector2(0.0, inset), top_right + Vector2(0.0, inset))
		if not cell_set.has(c + Vector2i.DOWN):
			_draw_wave_edge(bottom_left + Vector2(0.0, -inset), bottom_right + Vector2(0.0, -inset))
		if not cell_set.has(c + Vector2i.LEFT):
			_draw_wave_edge(top_left + Vector2(inset, 0.0), bottom_left + Vector2(inset, 0.0))
		if not cell_set.has(c + Vector2i.RIGHT):
			_draw_wave_edge(top_right + Vector2(-inset, 0.0), bottom_right + Vector2(-inset, 0.0))


func _draw_wave_edge(p0: Vector2, p1: Vector2) -> void:
	const SUBDIVS := 4
	for i in range(SUBDIVS):
		var t0 := float(i) / float(SUBDIVS)
		var t1 := float(i + 1) / float(SUBDIVS)
		var a := p0.lerp(p1, t0)
		var b := p0.lerp(p1, t1)
		var mid := (a + b) * 0.5
		var wave := (sin((mid.x + mid.y) * gold_wave_frequency - _alive_time * gold_pulse_speed) + 1.0) * 0.5
		var col := gold_secondary_color.lerp(gold_outline_color, wave)
		draw_line(a, b, col, gold_outline_width)


func _bake_enemy_texture() -> Texture2D:
	var cells: Array[Vector2i] = enemy_def.pixel_mask
	if cells.is_empty():
		cells = [Vector2i.ZERO]
	var bounds := ShapeUtils.get_bounds(cells)
	var ts := GameConfig.TILE_SIZE
	var img := Image.create_empty(bounds.size.x * ts, bounds.size.y * ts, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var fill_col := enemy_def.visual_color
	for c: Vector2i in cells:
		var rel := c - bounds.position
		var px_rect := Rect2i(rel * ts, Vector2i(ts, ts))
		img.fill_rect(px_rect, fill_col)
	return ImageTexture.create_from_image(img)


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
	if name_label != null:
		name_label.position = Vector2(-34.0, hp_bar_back.position.y - 13.0)
