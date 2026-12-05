@tool
class_name NeutralZone
extends Node2D
## Jungle-style tactical zone reducing incoming damage by a universal multiplier
## for all entities inside (player, armies, enemies) (B-12, D4).

@export var zone_size_tiles: Vector2i = Vector2i(5, 5):
	set(value):
		zone_size_tiles = Vector2i(maxi(1, value.x), maxi(1, value.y))
		_refresh_visuals()

@export var tile_size: int = 32:
	set(value):
		tile_size = maxi(8, value)
		_refresh_visuals()

## Override damage multiplier (< 0 uses DataRegistry.balance.neutral_zone_damage_multiplier).
@export var damage_multiplier_override: float = -1.0:
	set(value):
		damage_multiplier_override = value
		_refresh_visuals()

@export var fill_color: Color = Color(0.16, 0.42, 0.24, 0.11)
@export var border_color: Color = Color(0.14, 0.4, 0.22, 0.7)

@onready var zone_label: Label = get_node_or_null("ZoneLabel") as Label


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("neutral_zones")
	_refresh_visuals()


func get_world_rect() -> Rect2:
	var sz := Vector2(zone_size_tiles) * float(tile_size)
	return Rect2(global_position - sz * 0.5, sz)


func contains_world_pos(world_pos: Vector2) -> bool:
	return get_world_rect().has_point(world_pos)


func get_damage_multiplier() -> float:
	if damage_multiplier_override >= 0.0:
		return damage_multiplier_override
	if not Engine.is_editor_hint() and DataRegistry != null and DataRegistry.balance != null:
		return DataRegistry.balance.neutral_zone_damage_multiplier
	return 0.65


## Returns the lowest damage multiplier of any NeutralZone containing world_pos (1.0 if outside).
static func get_damage_multiplier_at(tree: SceneTree, world_pos: Vector2) -> float:
	if tree == null:
		return 1.0
	var mult := 1.0
	for node in tree.get_nodes_in_group("neutral_zones"):
		if node is NeutralZone:
			var zone := node as NeutralZone
			if is_instance_valid(zone) and zone.contains_world_pos(world_pos):
				mult = minf(mult, zone.get_damage_multiplier())
	return mult


func _refresh_visuals() -> void:
	var sz := Vector2(zone_size_tiles) * float(tile_size)
	if zone_label != null:
		var pct := roundi((1.0 - get_damage_multiplier()) * 100.0)
		zone_label.text = "NEUTRAL -%d%%" % pct
		zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		zone_label.add_theme_font_size_override("font_size", 8 if zone_size_tiles.x <= 3 else 11)
		zone_label.position = Vector2(-sz.x * 0.5 + 2.0, -sz.y * 0.5 + 2.0)
		zone_label.size = Vector2(maxf(1.0, sz.x - 4.0), 12.0)
	queue_redraw()


func _draw() -> void:
	var sz := Vector2(zone_size_tiles) * float(tile_size)
	var half := sz * 0.5
	var rect := Rect2(-half, sz)
	draw_rect(rect, fill_color, true)

	# 45-degree architectural hatching clipped cleanly to rect bounds.
	var hatch_col := Color(border_color.r, border_color.g, border_color.b, 0.14)
	var step := 14.0
	var max_d := sz.x + sz.y
	var d := step
	while d < max_d:
		var p1 := Vector2(-half.x + clampf(d - sz.y, 0.0, sz.x), -half.y + minf(d, sz.y))
		var p2 := Vector2(-half.x + minf(d, sz.x), -half.y + clampf(d - sz.x, 0.0, sz.y))
		draw_line(p1, p2, hatch_col, 1.0)
		d += step

	# Crisp dashed border + bold corner L-ticks
	var tl := -half
	var tr := Vector2(half.x, -half.y)
	var bl := Vector2(-half.x, half.y)
	var br := half
	draw_dashed_line(tl, tr, border_color, 2.0, 6.0)
	draw_dashed_line(tr, br, border_color, 2.0, 6.0)
	draw_dashed_line(br, bl, border_color, 2.0, 6.0)
	draw_dashed_line(bl, tl, border_color, 2.0, 6.0)

	var tick := 8.0
	draw_line(tl, tl + Vector2(tick, 0.0), border_color, 2.5)
	draw_line(tl, tl + Vector2(0.0, tick), border_color, 2.5)
	draw_line(tr, tr + Vector2(-tick, 0.0), border_color, 2.5)
	draw_line(tr, tr + Vector2(0.0, tick), border_color, 2.5)
	draw_line(bl, bl + Vector2(tick, 0.0), border_color, 2.5)
	draw_line(bl, bl + Vector2(0.0, -tick), border_color, 2.5)
	draw_line(br, br + Vector2(-tick, 0.0), border_color, 2.5)
	draw_line(br, br + Vector2(0.0, -tick), border_color, 2.5)
