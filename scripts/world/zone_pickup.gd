class_name ZonePickup
extends Node2D
## Temporary tactical pickup spawned inside Neutral Zones mid-wave (B-13).

enum PickupType { INK_CACHE, HEAL_ORB, HASTE_SPARK }

var pickup_type: PickupType = PickupType.INK_CACHE
var _player: Node2D
var _ink_manager: InkManager
var _time: float = 0.0
var _lifetime: float = 14.0


func _ready() -> void:
	add_to_group("zone_pickups")
	z_index = 4


func setup(p_type: PickupType, p_player: Node2D, p_ink: InkManager) -> void:
	pickup_type = p_type
	_player = p_player
	_ink_manager = p_ink
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	_lifetime -= delta
	if _lifetime <= 0.0:
		queue_free()
		return

	queue_redraw()
	if _player != null and is_instance_valid(_player):
		if global_position.distance_to(_player.global_position) <= 28.0:
			_collect()


func _collect() -> void:
	if EventBus != null:
		EventBus.sfx_requested.emit(&"pickup_collect")
	var parent := get_parent()
	var bal: GameBalance = DataRegistry.balance if DataRegistry.balance != null else GameBalance.new()
	match pickup_type:
		PickupType.INK_CACHE:
			if _ink_manager != null:
				_ink_manager.add(bal.pickup_ink_amount)
			if parent != null:
				FloatingText.spawn(parent, global_position + Vector2(0.0, -18.0), "+%d Ink!" % bal.pickup_ink_amount, Color(0.08, 0.35, 0.14, 1.0))
		PickupType.HEAL_ORB:
			if _player != null and _player.has_method("heal"):
				_player.heal(bal.pickup_heal_amount)
			for node in get_tree().get_nodes_in_group("armies"):
				if node is ArmyEntity:
					var army := node as ArmyEntity
					if army.is_deployed and army.global_position.distance_to(global_position) <= 140.0:
						army.heal(bal.pickup_heal_amount)
			if parent != null:
				FloatingText.spawn(parent, global_position + Vector2(0.0, -18.0), "+%d HP!" % int(bal.pickup_heal_amount), Color(0.12, 0.58, 0.24, 1.0))
		PickupType.HASTE_SPARK:
			if _player != null and _player.has_method("apply_speed_boost"):
				_player.apply_speed_boost(0.35, 4.0)
			for node in get_tree().get_nodes_in_group("armies"):
				if node is ArmyEntity:
					var army := node as ArmyEntity
					if army.is_deployed and army.global_position.distance_to(global_position) <= 140.0:
						army.apply_speed_boost(0.35, 4.0)
			if parent != null:
				FloatingText.spawn(parent, global_position + Vector2(0.0, -18.0), "Zone Haste!", _haste_color().darkened(0.25))
	queue_free()


func _draw() -> void:
	var bob := sin(_time * 4.0) * 2.5
	var pulse := 0.55 + 0.45 * sin(_time * 6.0)
	var col := Color(0.1, 0.1, 0.12, 1.0)
	match pickup_type:
		PickupType.INK_CACHE:
			col = Color(0.08, 0.08, 0.1, 1.0)
		PickupType.HEAL_ORB:
			col = Color(0.12, 0.62, 0.26, 1.0)
		PickupType.HASTE_SPARK:
			col = _haste_color()

	var c := Vector2(0.0, bob)
	draw_arc(c, 11.0, 0.0, TAU, 20, Color(col.r, col.g, col.b, 0.35 * pulse), 1.4, true)
	var pts := PackedVector2Array([
		c + Vector2(0.0, -6.5),
		c + Vector2(6.5, 0.0),
		c + Vector2(0.0, 6.5),
		c + Vector2(-6.5, 0.0),
	])
	draw_colored_polygon(pts, col)
	draw_rect(Rect2(c - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), Color(0.97, 0.96, 0.92, 0.95), true)


func _haste_color() -> Color:
	var bal: GameBalance = DataRegistry.balance if DataRegistry.balance != null else GameBalance.new()
	return bal.haste_color
