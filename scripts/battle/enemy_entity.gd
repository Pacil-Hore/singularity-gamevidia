class_name EnemyEntity
extends CharacterBody2D
## Data-driven enemy unit built from pixel masks (B-05, B-06).
## Targets nearest player or army with weighted bias toward armies (B-04).

signal died(enemy: EnemyEntity, was_gold_bonus: bool)
signal damaged(enemy: EnemyEntity, amount: float)
signal colossus_fractured(colossus: EnemyEntity)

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
var is_colossus: bool = false
var hp_multiplier: float = 1.0
var speed_multiplier: float = 1.0
var attack_multiplier: float = 1.0
var glass_damage_multiplier: float = 1.0
var max_hp: float = 20.0
var current_hp: float = 20.0
var time_scale_multiplier: float = 1.0
var slow_ratio: float = 0.0
var stun_timer: float = 0.0
var _colossus_fractured: bool = false

var _attack_timer: float = 0.0
var _alive_time: float = 0.0
var _hit_flash_timer: float = 0.0
var _bounds_px: Vector2 = Vector2(32.0, 32.0)
var _weave_phase: float = 0.0
var _lunge_offset: Vector2 = Vector2.ZERO
var _knockback_vel: Vector2 = Vector2.ZERO
var _face_overlay: Node2D
var _face_anchor_local: Vector2 = Vector2.ZERO
var _look_dir: Vector2 = Vector2.LEFT


func _ready() -> void:
	add_to_group("enemies")
	_weave_phase = randf() * TAU
	if visual != null:
		_face_overlay = Node2D.new()
		_face_overlay.z_index = 1
		visual.add_child(_face_overlay)
		_face_overlay.draw.connect(_draw_face_overlay)
	if enemy_def != null:
		_apply_def()


func setup(
	p_def: EnemyDef,
	p_gold: bool = false,
	p_hp_multiplier: float = 1.0,
	p_speed_multiplier: float = 1.0,
	p_attack_multiplier: float = 1.0,
	p_glass_multiplier: float = 1.0,
	p_is_colossus: bool = false
) -> void:
	enemy_def = p_def
	is_gold = p_gold and (p_def == null or p_def.is_gold_variant_allowed)
	is_colossus = p_is_colossus
	_colossus_fractured = false
	hp_multiplier = maxf(0.1, p_hp_multiplier)
	speed_multiplier = maxf(0.1, p_speed_multiplier)
	attack_multiplier = maxf(0.1, p_attack_multiplier)
	glass_damage_multiplier = maxf(0.1, p_glass_multiplier)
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

	_lunge_offset = _lunge_offset.lerp(Vector2.ZERO, 1.0 - exp(-18.0 * delta))
	if visual != null:
		visual.position = _lunge_offset
		visual.scale = visual.scale.lerp(Vector2.ONE * target_scale, 1.0 - exp(-14.0 * delta))

	if _knockback_vel.length_squared() > 4.0:
		velocity = _knockback_vel
		move_and_slide()
		_knockback_vel *= exp(-12.0 * delta)
	else:
		_knockback_vel = Vector2.ZERO

	if _face_overlay != null:
		_face_overlay.queue_redraw()
	queue_redraw()

	var target := _find_best_target()
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - sim_dt)
		velocity = Vector2.ZERO
		return
	if target == null:
		velocity = Vector2.ZERO
		return

	var to_target := target.global_position - global_position
	var dist := to_target.length()
	if dist > 0.001:
		_look_dir = to_target / dist
	var effective_range := enemy_def.attack_range_px
	if dist > effective_range:
		var dir := to_target / maxf(dist, 0.001)
		if enemy_def.ai_behavior_id == &"swarm":
			var perp := Vector2(-dir.y, dir.x)
			dir = (dir + perp * sin(_alive_time * 5.0 + _weave_phase) * 0.35).normalized()
		var speed: float = enemy_def.move_speed * speed_multiplier * maxf(0.2, 1.0 - slow_ratio) * time_scale_multiplier
		velocity = dir * speed
		move_and_slide()
	else:
		velocity = Vector2.ZERO
		if _attack_timer <= 0.0:
			_attack_timer = enemy_def.attack_interval
			var dir := to_target / maxf(dist, 0.001)
			_lunge_offset = dir * 8.0
			if visual != null:
				visual.scale = Vector2(1.16, 0.86) * target_scale
			CombatSlashVFX.spawn(get_parent(), target.global_position, dir, enemy_def.visual_color, 14.0)
			_perform_attack(target)


func apply_knockback(impulse: Vector2) -> void:
	_knockback_vel = impulse


func apply_stun(duration: float) -> void:
	if duration > 0.0:
		stun_timer = maxf(stun_timer, duration)


func take_damage(amount: float) -> void:
	if amount <= 0.0 or current_hp <= 0.0:
		return
	var zone_mult: float = NeutralZone.get_damage_multiplier_at(get_tree(), global_position)
	var final_damage: float = amount * glass_damage_multiplier * zone_mult
	current_hp = maxf(0.0, current_hp - final_damage)
	EventBus.sfx_requested.emit(&"enemy_hit")
	_update_hp_bar()
	if is_colossus and not _colossus_fractured and current_hp > 0.0 and current_hp <= max_hp * 0.5:
		_colossus_fractured = true
		var frac_fx: ArenaEffects = ArenaEffects.get_active(get_tree())
		if frac_fx != null:
			frac_fx.trigger_flash(0.35)
			frac_fx.add_trauma(0.45)
			frac_fx.spawn_burst(global_position, Color("#FFD166"), 16)
		if get_parent() != null:
			FloatingText.spawn(get_parent(), global_position + Vector2(0.0, -34.0), "CORE FRACTURE!", Color("#FFD166"))
		colossus_fractured.emit(self)
	if visual != null:
		visual.modulate = Color(0.9, 0.2, 0.2, 1.0)
		visual.scale = Vector2(1.22, 0.78) * target_scale
		_hit_flash_timer = 0.10
	var dmg_i := maxi(1, roundi(final_damage))
	if get_parent() != null:
		FloatingText.spawn(get_parent(), global_position + Vector2(randf_range(-8.0, 8.0), -18.0), "-%d" % dmg_i, Color(0.15, 0.15, 0.18, 1.0))
	damaged.emit(self, final_damage)
	if current_hp <= 0.0:
		var bonus_window := 15.0
		if DataRegistry != null and DataRegistry.balance != null:
			bonus_window = DataRegistry.balance.gold_enemy_bonus_window_sec
		var gold_bonus := is_gold and _alive_time <= bonus_window
		var fx := ArenaEffects.get_active(get_tree())
		if fx != null:
			var heavy := gold_bonus or enemy_def.id == &"boss_core"
			fx.spawn_burst(global_position, enemy_def.visual_color, 16 if heavy else 10)
			fx.add_trauma(0.55 if heavy else 0.25)
			if heavy:
				fx.hit_stop(0.04, 0.08)
				fx.trigger_flash(0.32)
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
	var dealt_damage: float = enemy_def.attack_damage * attack_multiplier * glass_damage_multiplier
	if target is ArmyEntity:
		var army: ArmyEntity = target as ArmyEntity
		army.take_damage(dealt_damage)
		if enemy_def.destroys_pixels and is_instance_valid(army) and army.current_hp > 0.0:
			# Medics slow pixel loss during battle (Issue #5).
			var medic_protected: bool = ArmyEntity.has_medic_in_range(get_tree(), army.global_position)
			if not medic_protected or randf() >= 0.5:
				army.erode_one_pixel(global_position)
	elif target.has_method("take_damage"):
		target.take_damage(dealt_damage)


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
	max_hp = enemy_def.max_hp * hp_multiplier
	current_hp = max_hp
	var tex := _bake_enemy_texture()
	if visual != null:
		visual.texture = tex
		visual.scale = Vector2.ONE * target_scale
		visual.modulate = _get_base_modulate()
		visual.show_behind_parent = is_gold
	_bounds_px = tex.get_size() if tex != null else Vector2(32.0, 32.0)

	if collision_shape != null:
		var rect: RectangleShape2D = RectangleShape2D.new()
		if is_colossus:
			rect.size = Vector2(36.0, 36.0)
		else:
			rect.size = (_bounds_px * target_scale).max(Vector2(12.0, 12.0))
		collision_shape.shape = rect

	if name_label != null:
		name_label.text = ("* " if is_gold else "") + enemy_def.display_name
		if _is_world3_void_mode():
			name_label.add_theme_color_override("font_color", Color("#FF4D6D"))
	_update_hp_bar()


func _is_world3_void_mode() -> bool:
	var scene_root: Node = get_tree().current_scene if get_tree() != null else null
	if scene_root != null and scene_root.has_method("get_effective_world_index"):
		return int(scene_root.call("get_effective_world_index")) == 3
	if RunState != null:
		return RunState.current_world_index == 3
	return false


func _get_base_modulate() -> Color:
	return Color.WHITE


func _draw() -> void:
	if enemy_def == null:
		return
	var half_h := (_bounds_px.y * target_scale) * 0.5
	var shadow_w := clampf((_bounds_px.x * target_scale) * 0.48, 6.0, 38.0)
	draw_set_transform(Vector2(0.0, half_h + 3.0), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, shadow_w, Color(0.12, 0.04, 0.04, 0.16))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if stun_timer > 0.0:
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

	# Draw remaining 2x Ink bonus timer bar under HP bar for Gold enemies.
	var bonus_window := 15.0
	if DataRegistry != null and DataRegistry.balance != null:
		bonus_window = DataRegistry.balance.gold_enemy_bonus_window_sec
	var rem_ratio := clampf(1.0 - (_alive_time / maxf(0.1, bonus_window)), 0.0, 1.0)
	if rem_ratio > 0.0 and hp_bar_back != null:
		var timer_pos := hp_bar_back.position + Vector2(0.0, hp_bar_back.size.y + 1.5)
		var timer_w := hp_bar_back.size.x
		draw_rect(Rect2(timer_pos, Vector2(timer_w, 3.0)), Color(0.1, 0.08, 0.02, 0.8), true)
		draw_rect(Rect2(timer_pos + Vector2(0.5, 0.5), Vector2(maxf(0.0, (timer_w - 1.0) * rem_ratio), 2.0)), gold_outline_color, true)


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
	var tex_w := bounds.size.x * ts
	var tex_h := bounds.size.y * ts
	var img := Image.create_empty(tex_w, tex_h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var cell_set: Dictionary = {}
	for c: Vector2i in cells:
		cell_set[c] = true

	var fill_col: Color = enemy_def.visual_color
	if _is_world3_void_mode():
		var boosted: Color = Color(
			clampf(fill_col.r * 1.35, 0.0, 1.0),
			clampf(fill_col.g * 1.35, 0.0, 1.0),
			clampf(fill_col.b * 1.35, 0.0, 1.0),
			fill_col.a
		)
		fill_col = boosted.lerp(Color("#FF4D6D"), 0.45)
	var seam_col: Color = fill_col.lightened(0.2)
	var border_col: Color = fill_col.darkened(0.45) if _is_world3_void_mode() else fill_col.darkened(0.55)
	border_col.a = 1.0

	var center_local := Vector2(bounds.position) + Vector2(bounds.size) * 0.5
	var best_anchor_dist := INF
	_face_anchor_local = Vector2.ZERO

	for c: Vector2i in cells:
		var rel := c - bounds.position
		var px_pos := rel * ts
		img.fill_rect(Rect2i(px_pos, Vector2i(ts, ts)), fill_col)

		if cell_set.has(c + Vector2i.RIGHT):
			img.fill_rect(Rect2i(px_pos.x + ts - 1, px_pos.y + 2, 1, ts - 4), seam_col)
		if cell_set.has(c + Vector2i.DOWN):
			img.fill_rect(Rect2i(px_pos.x + 2, px_pos.y + ts - 1, ts - 4, 1), seam_col)

		if not cell_set.has(c + Vector2i.UP):
			img.fill_rect(Rect2i(px_pos.x, px_pos.y, ts, 2), border_col)
		if not cell_set.has(c + Vector2i.DOWN):
			img.fill_rect(Rect2i(px_pos.x, px_pos.y + ts - 2, ts, 2), border_col)
		if not cell_set.has(c + Vector2i.LEFT):
			img.fill_rect(Rect2i(px_pos.x, px_pos.y, 2, ts), border_col)
		if not cell_set.has(c + Vector2i.RIGHT):
			img.fill_rect(Rect2i(px_pos.x + ts - 2, px_pos.y, 2, ts), border_col)

		var cell_center_grid := Vector2(c) + Vector2(0.5, 0.5)
		var d := cell_center_grid.distance_to(center_local)
		if d < best_anchor_dist:
			best_anchor_dist = d
			_face_anchor_local = (Vector2(rel) + Vector2(0.5, 0.5)) * float(ts) - Vector2(float(tex_w), float(tex_h)) * 0.5

	return ImageTexture.create_from_image(img)


func _draw_face_overlay() -> void:
	if _face_overlay == null or enemy_def == null:
		return
	var cream := Color(0.98, 0.94, 0.86, 0.96)
	var look_off := _look_dir.normalized() * 2.5
	if is_colossus:
		var pulse: float = 0.80 + 0.25 * sin(_alive_time * 5.5)
		var outer_r: float = 18.0 * pulse
		var inner_r: float = 10.0 * pulse
		var c: Vector2 = _face_anchor_local
		var purple_pts: PackedVector2Array = PackedVector2Array([
			c + Vector2(0.0, -outer_r),
			c + Vector2(outer_r, 0.0),
			c + Vector2(0.0, outer_r),
			c + Vector2(-outer_r, 0.0),
		])
		var gold_pts: PackedVector2Array = PackedVector2Array([
			c + Vector2(0.0, -inner_r),
			c + Vector2(inner_r, 0.0),
			c + Vector2(0.0, inner_r),
			c + Vector2(-inner_r, 0.0),
		])
		_face_overlay.draw_colored_polygon(purple_pts, Color("#9D4EDD"))
		_face_overlay.draw_colored_polygon(gold_pts, Color("#FFD166"))
	elif enemy_def.id == &"boss_core":
		var pulse := 0.75 + 0.25 * sin(_alive_time * 5.0)
		var r := 7.0 * pulse
		var c := _face_anchor_local
		var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		_face_overlay.draw_colored_polygon(pts, Color(1.0, 0.88, 0.28, 0.95))
	else:
		# Sharp angled enemy eye slits tracking target.
		var e_pos := _face_anchor_local + look_off
		_face_overlay.draw_line(e_pos + Vector2(-6.5, -2.5), e_pos + Vector2(-2.0, -0.5), cream, 2.2)
		_face_overlay.draw_line(e_pos + Vector2(6.5, -2.5), e_pos + Vector2(2.0, -0.5), cream, 2.2)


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
