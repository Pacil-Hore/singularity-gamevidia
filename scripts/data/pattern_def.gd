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
## Optional editable Sprite2D scene representing this pattern; preferred when set.
@export var sprite_scene: PackedScene = null
## Optional custom texture override; auto-generates from tile_mask when null.
@export var icon: Texture2D = null
## Fixed orientation by default (false); set true to allow 90-degree rotations.
@export var rotation_allowed: bool = false
## Extra pixels around/inside the shape are ignored when true.
@export var allow_extra_pixels: bool = true

var _preview_cache: Dictionary = {}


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


## Instantiates an editable Sprite2D for this pattern (or creates one from preview texture).
func instantiate_sprite() -> Sprite2D:
	if sprite_scene != null:
		var inst := sprite_scene.instantiate()
		if inst is Sprite2D:
			return inst as Sprite2D
		if inst != null:
			inst.queue_free()
	var fallback := Sprite2D.new()
	fallback.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fallback.texture = get_preview_texture(5, 1, Color(0.08, 0.08, 0.1, 1.0), Color.TRANSPARENT, Color.TRANSPARENT)
	return fallback


## Returns a crisp pixel-grid Texture2D representing this pattern (or custom icon if assigned).
func get_preview_texture(
	cell_px: int = 5,
	gap_px: int = 1,
	fill_color: Color = Color(0.08, 0.08, 0.1, 1.0),
	slot_color: Color = Color.TRANSPARENT,
	outline_color: Color = Color.TRANSPARENT
) -> Texture2D:
	if icon != null:
		return icon
	var norm := _normalize_cells(tile_mask)
	if norm.is_empty():
		return null

	var cache_key := "%d|%d|%s|%s|%s" % [cell_px, gap_px, fill_color.to_html(true), slot_color.to_html(true), outline_color.to_html(true)]
	if _preview_cache.has(cache_key):
		return _preview_cache[cache_key] as Texture2D

	var bounds := get_bounds_size()
	var step := cell_px + gap_px
	var pad := 1 if outline_color.a > 0.0 else 0
	var img_w := maxi(1, bounds.x * step - gap_px) + pad * 2
	var img_h := maxi(1, bounds.y * step - gap_px) + pad * 2
	var img := Image.create_empty(img_w, img_h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	if slot_color.a > 0.0:
		for gx in range(bounds.x):
			for gy in range(bounds.y):
				img.fill_rect(Rect2i(pad + gx * step, pad + gy * step, cell_px, cell_px), slot_color)

	if pad > 0:
		for c: Vector2i in norm:
			img.fill_rect(Rect2i(pad + c.x * step - 1, pad + c.y * step - 1, cell_px + 2, cell_px + 2), outline_color)

	for c: Vector2i in norm:
		img.fill_rect(Rect2i(pad + c.x * step, pad + c.y * step, cell_px, cell_px), fill_color)

	var tex := ImageTexture.create_from_image(img)
	_preview_cache[cache_key] = tex
	return tex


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
