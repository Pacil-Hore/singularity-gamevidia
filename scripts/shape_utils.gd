class_name ShapeUtils
extends RefCounted
## Pure grid-shape geometry utilities (C-09).
## Treats 8-connected (diagonal) neighbors as connected for shape analysis.

const NEIGHBORS_4: Array[Vector2i] = [
	Vector2i.UP,
	Vector2i.DOWN,
	Vector2i.LEFT,
	Vector2i.RIGHT,
]

const NEIGHBORS_8: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0),                   Vector2i(1, 0),
	Vector2i(-1, 1),  Vector2i(0, 1),  Vector2i(1, 1),
]


## Groups grid cells into connected components.
## When include_diagonals is true (C-09 / D6), diagonal tiles count as connected.
static func get_connected_components(cells: Array[Vector2i], include_diagonals: bool = true) -> Array:
	var remaining: Dictionary = {}
	for c: Vector2i in cells:
		remaining[c] = true

	var neighbors := NEIGHBORS_8 if include_diagonals else NEIGHBORS_4
	var components: Array = []

	for start: Vector2i in cells:
		if not remaining.has(start):
			continue
		var comp: Array[Vector2i] = []
		var queue: Array[Vector2i] = [start]
		remaining.erase(start)

		while not queue.is_empty():
			var curr: Vector2i = queue.pop_front()
			comp.append(curr)
			for offset: Vector2i in neighbors:
				var nb := curr + offset
				if remaining.has(nb):
					remaining.erase(nb)
					queue.append(nb)

		components.append(comp)
	return components


## Counts pixels that have at least one empty 4-neighbor (exposed perimeter pixels).
## Used for edge-derived ATK (D-03).
static func count_edge_pixels(cells: Array[Vector2i]) -> int:
	if cells.is_empty():
		return 0
	var cell_set: Dictionary = {}
	for c: Vector2i in cells:
		cell_set[c] = true

	var edge_count := 0
	for c: Vector2i in cell_set.keys():
		for offset: Vector2i in NEIGHBORS_4:
			if not cell_set.has(c + offset):
				edge_count += 1
				break
	return edge_count


## Counts total exposed 4-neighbor faces across all cells (sharp/spiky silhouettes score higher).
static func count_exposed_edges(cells: Array[Vector2i]) -> int:
	if cells.is_empty():
		return 0
	var cell_set: Dictionary = {}
	for c: Vector2i in cells:
		cell_set[c] = true

	var exposed := 0
	for c: Vector2i in cell_set.keys():
		for offset: Vector2i in NEIGHBORS_4:
			if not cell_set.has(c + offset):
				exposed += 1
	return exposed


## Counts interior cells where all 4 cardinal neighbors are filled (solid bulk grants natural armor).
static func count_interior_pixels(cells: Array[Vector2i]) -> int:
	if cells.is_empty():
		return 0
	var cell_set: Dictionary = {}
	for c: Vector2i in cells:
		cell_set[c] = true

	var interior := 0
	for c: Vector2i in cell_set.keys():
		var surrounded := true
		for offset: Vector2i in NEIGHBORS_4:
			if not cell_set.has(c + offset):
				surrounded = false
				break
		if surrounded:
			interior += 1
	return interior


## Returns the inclusive bounding Rect2i of the given cells, or empty Rect2i if empty.
static func get_bounds(cells: Array[Vector2i]) -> Rect2i:
	if cells.is_empty():
		return Rect2i()
	var min_c := cells[0]
	var max_c := cells[0]
	for c: Vector2i in cells:
		min_c = min_c.min(c)
		max_c = max_c.max(c)
	return Rect2i(min_c, (max_c - min_c) + Vector2i.ONE)


## Shifts cells so their top-left bounding corner sits at (0, 0), sorted deterministically.
static func normalize_cells(cells: Array[Vector2i]) -> Array[Vector2i]:
	if cells.is_empty():
		return []
	var bounds := get_bounds(cells)
	var seen: Dictionary = {}
	var out: Array[Vector2i] = []
	for c: Vector2i in cells:
		var rel := c - bounds.position
		if not seen.has(rel):
			seen[rel] = true
			out.append(rel)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x)
	)
	return out


## Grid cells on the 8-connected (Bresenham) line from `from` to `to`, both ends included.
## Used to fill cells a fast mouse drag skipped between two motion events.
static func line_cells(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var dx := absi(to.x - from.x)
	var dy := -absi(to.y - from.y)
	var sx := 1 if from.x < to.x else -1
	var sy := 1 if from.y < to.y else -1
	var err := dx + dy
	var c := from
	while true:
		cells.append(c)
		if c == to:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			c.x += sx
		if e2 <= dx:
			err += dx
			c.y += sy
	return cells
