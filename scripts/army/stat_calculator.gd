class_name StatCalculator
extends RefCounted
## Pure formula calculator deriving army stats from shape geometry and RoleDef (D-03).

## Computes stats dictionary from drawn local cells, RoleDef, GameBalance, and optional buff modifiers.
## modifiers keys: "hp_per_pixel" (float), "atk_flat" (int), "atk_mult" (float), "speed_mult" (float).
static func compute_stats(
	cells: Array[Vector2i],
	role: RoleDef,
	balance: GameBalance = null,
	modifiers: Dictionary = {}
) -> Dictionary:
	var bal := balance
	if bal == null and DataRegistry != null:
		bal = DataRegistry.balance
	if bal == null:
		bal = GameBalance.new()

	var pixel_count := cells.size()
	if pixel_count == 0:
		return {
			"pixel_count": 0,
			"edge_pixels": 0,
			"exposed_edges": 0,
			"interior_pixels": 0,
			"width_tiles": 0,
			"height_tiles": 0,
			"max_hp": 0,
			"atk": 0,
			"speed": 0.0,
			"damage_reduction": 0.0,
		}

	var bounds := ShapeUtils.get_bounds(cells)
	var edge_pixels := ShapeUtils.count_edge_pixels(cells)
	var exposed_edges := ShapeUtils.count_exposed_edges(cells)
	var interior_pixels := ShapeUtils.count_interior_pixels(cells)
	var width_tiles := maxi(1, bounds.size.x)
	var height_tiles := maxi(1, bounds.size.y)

	var base_hp_per_px := role.hp_per_pixel if role != null else 10.0
	var hp_per_px := maxf(1.0, base_hp_per_px + float(modifiers.get("hp_per_pixel", 0.0)))
	var max_hp := maxi(1, roundi(float(pixel_count) * hp_per_px))

	var silhouette_bonus := maxi(0, floori(float(exposed_edges - edge_pixels * 2) * 0.35))
	var atk_raw := edge_pixels + silhouette_bonus + int(modifiers.get("atk_flat", 0))
	var atk_mult := maxf(0.1, 1.0 + float(modifiers.get("atk_mult", 0.0)))
	var atk := maxi(bal.min_attack_damage, roundi(float(atk_raw) * atk_mult))

	var thin_dim := mini(width_tiles, height_tiles)
	var long_dim := maxi(width_tiles, height_tiles)
	var effective_span := float(thin_dim) + float(long_dim - thin_dim) * 0.25
	var base_speed := clampf(
		bal.speed_numerator / maxf(1.0, effective_span),
		bal.min_army_speed,
		bal.max_army_speed
	)
	var speed := maxf(5.0, base_speed * maxf(0.1, 1.0 + float(modifiers.get("speed_mult", 0.0))))

	var natural_dr := float(interior_pixels) * 0.04
	var damage_reduction := clampf(
		natural_dr + float(modifiers.get("damage_reduction", 0.0)),
		0.0,
		bal.max_damage_reduction_ratio
	)
	var hitbox_scale := clampf(1.0 - float(modifiers.get("hitbox_shrink", 0.0)), 0.5, 1.0)

	return {
		"pixel_count": pixel_count,
		"edge_pixels": edge_pixels,
		"exposed_edges": exposed_edges,
		"interior_pixels": interior_pixels,
		"width_tiles": width_tiles,
		"height_tiles": height_tiles,
		"hp_per_pixel": hp_per_px,
		"max_hp": max_hp,
		"atk": atk,
		"speed": speed,
		"damage_reduction": damage_reduction,
		"hitbox_scale": hitbox_scale,
	}
