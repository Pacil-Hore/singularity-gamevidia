class_name PatternDef
extends Resource
## Data definition for a subpixel or spell pattern (C-05).
## Pure geometry mask; never references buffs, enemies, or story.

@export var id: StringName = &""
@export var display_name: String = ""
## Pure grouping tag (e.g. "subpixel" vs "rune") used by PatternDetector filters.
@export var pattern_group: StringName = &"subpixel"
## Grid cells belonging to the pattern, normalized to (0,0) top-left.
@export var tile_mask: Array[Vector2i] = []
## Fixed orientation by default (false); set true to allow 90-degree rotations.
@export var rotation_allowed: bool = false
## Extra pixels around/inside the shape are ignored when true.
@export var allow_extra_pixels: bool = true


## Returns normalized mask variants (1 for fixed orientation, up to 4 if rotation_allowed).
## Each element is an Array[Vector2i].
func get_normalized_variants() -> Array:
	var base := _normalize_cells(tile_mask)
	if base.is_empty():
		return []

	var variants: Array = [base]
	if not rotation_allowed:
		return variants

	var seen: Dictionary = {_cells_key(base): true}
	var current := base
	for _i in range(3):
		var rotated: Array[Vector2i] = []
		for c: Vector2i in current:
			rotated.append(Vector2i(-c.y, c.x))
		rotated = _normalize_cells(rotated)
		var key := _cells_key(rotated)
		if not seen.has(key):
			seen[key] = true
			variants.append(rotated)
		current = rotated
	return variants


## Returns the bounding width and height of the base tile_mask in cells.
func get_bounds_size() -> Vector2i:
	var norm := _normalize_cells(tile_mask)
	if norm.is_empty():
		return Vector2i.ZERO
	var max_c := Vector2i.ZERO
	for c: Vector2i in norm:
		max_c = max_c.max(c)
	return max_c + Vector2i.ONE


static func _normalize_cells(cells: Array[Vector2i]) -> Array[Vector2i]:
	if cells.is_empty():
		return []
	var min_c := cells[0]
	for c: Vector2i in cells:
		min_c = min_c.min(c)
	var out: Array[Vector2i] = []
	var seen: Dictionary = {}
	for c: Vector2i in cells:
		var rel := c - min_c
		if not seen.has(rel):
			seen[rel] = true
			out.append(rel)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x)
	)
	return out


static func _cells_key(cells: Array[Vector2i]) -> String:
	var parts: PackedStringArray = []
	for c: Vector2i in cells:
		parts.append("%d,%d" % [c.x, c.y])
	return ";".join(parts)
