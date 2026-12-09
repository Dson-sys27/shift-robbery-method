extends Node
## Draws the procedural CasinoGrid with the TileSet patterns from casino.tscn.
## All wall patterns are painted on the base layer (no front occlusion layer).

## Pattern indices come from Scenes/scenario/casino.tscn (TileSet pattern_0..18).
## The four-row top band and the 3x3 front door (patterns 1, 2, 3 and 9) are no
## longer painted; the tiles stay in the TileSet in case the team reuses them.
const TILE_PATTERNS: Dictionary = {
	"floor": 0,
	"right_wall": 4,
	"left_wall": 5,
	"right_corner": 6,
	"left_corner": 7,
	"blank": 8,
	"front_left_corner": 10,
	"front_right_corner": 11,
	"front_border_wall": 12,
	"left_down_corner": 14,
	"right_down_corner": 15,
	"top_wall_left_end": 16,
	"top_wall_right_end": 17,
	"top_wall": 18,
}

## Extra blank cells drawn beyond the logical map so the horizon is always blank.
const MAP_MARGIN := 24

var map_size := 0
var casino_layer: TileMapLayer = null
var _patterns: Dictionary = {}
var _painted_cells: Dictionary = {}


## Redraws the base layer from the current GameManager.grid.
func draw_terrain() -> void:
	var grid: CasinoGrid = GameManager.grid
	casino_layer = get_tree().get_first_node_in_group("scenario") as TileMapLayer
	if grid == null or casino_layer == null or casino_layer.tile_set == null:
		return
	_patterns.clear()
	_painted_cells.clear()
	_remove_front_layer()
	casino_layer.clear()

	for y in range(-MAP_MARGIN, grid.height + MAP_MARGIN):
		for x in range(-MAP_MARGIN, grid.width + MAP_MARGIN):
			_paint(casino_layer, "blank", Vector2i(x, y))

	for cell in grid.get_all_cells():
		if grid.is_walkable(cell):
			_paint(casino_layer, "floor", cell)

	# Background tiles are not walls; only track the wall pass from here on.
	_painted_cells.clear()
	_draw_map_border(grid)
	for room in grid.get_rooms():
		_draw_room_borders(room, grid)
	_draw_corridor_walls(grid)


func _remove_front_layer() -> void:
	for node in get_tree().get_nodes_in_group("scenario"):
		if node is TileMapLayer and node.name == "FrontWalls":
			node.queue_free()
	var current := get_tree().current_scene
	if current == null:
		return
	var legacy := current.get_node_or_null("FrontWalls")
	if legacy is TileMapLayer:
		legacy.queue_free()


func _get_pattern(name: String) -> TileMapPattern:
	if _patterns.has(name):
		return _patterns[name]
	var pattern := casino_layer.tile_set.get_pattern(int(TILE_PATTERNS[name])) as TileMapPattern
	_patterns[name] = pattern
	return pattern


func _paint(layer: TileMapLayer, name: String, position: Vector2i) -> void:
	var pattern := _get_pattern(name)
	if pattern != null:
		layer.set_pattern(position, pattern)
		_painted_cells[position] = true


func _draw_map_border(grid: CasinoGrid) -> void:
	var y_bottom := grid.height - 1
	for x in range(1, grid.width - 1):
		_paint_wall("front_border_wall", Vector2i(x, y_bottom), grid)
	# Bottom corners use the down-corner patterns (names follow TILE_PATTERNS).
	_paint_wall("left_down_corner", Vector2i(0, y_bottom), grid)
	_paint_wall("right_down_corner", Vector2i(grid.width - 1, y_bottom), grid)
	for y in range(1, grid.height - 1):
		_paint_wall("left_wall", Vector2i(0, y), grid)
		_paint_wall("right_wall", Vector2i(grid.width - 1, y), grid)


func _draw_room_borders(room: Rect2i, grid: CasinoGrid) -> void:
	_draw_room_top_border(room, grid)
	_draw_room_side_walls(room, grid)
	_draw_room_bottom_border(room, grid)


## Top wall: one flat row above the room's first floor row (map preset style).
func _draw_room_top_border(room: Rect2i, grid: CasinoGrid) -> void:
	var row := room.position.y - 1
	if row < 0:
		return
	_draw_flat_border_row(
		row, room.position.x - 1, room.end.x, grid,
		"left_corner", "top_wall_left_end", "top_wall",
		"top_wall_right_end", "right_corner")


func _draw_room_side_walls(room: Rect2i, grid: CasinoGrid) -> void:
	var left := room.position.x - 1
	var right := room.end.x
	for y in range(room.position.y, room.end.y):
		_paint_wall("left_wall", Vector2i(left, y), grid)
		_paint_wall("right_wall", Vector2i(right, y), grid)


func _draw_room_bottom_border(room: Rect2i, grid: CasinoGrid) -> void:
	var row := room.end.y
	if row >= grid.height:
		return
	_draw_flat_border_row(
		row, room.position.x - 1, room.end.x, grid,
		"left_down_corner", "front_left_corner", "front_border_wall",
		"front_right_corner", "right_down_corner")


## Paints a one-row border, skipping walkable gaps and capping every run.
## Outer ends join the side walls; inner ends sit next to a two-cell opening.
func _draw_flat_border_row(y: int, x0: int, x1: int, grid: CasinoGrid,
		outer_left: String, inner_left: String, middle: String,
		inner_right: String, outer_right: String) -> void:
	var x := x0
	while x <= x1:
		if grid.is_walkable(Vector2i(x, y)):
			x += 1
			continue
		var start := x
		while x <= x1 and not grid.is_walkable(Vector2i(x, y)):
			x += 1
		var end := x - 1
		var left_name := outer_left if start == x0 else inner_left
		var right_name := outer_right if end == x1 else inner_right
		for cx in range(start, end + 1):
			var cell := Vector2i(cx, y)
			if cx == start:
				_paint(casino_layer, left_name, cell)
			elif cx == end:
				_paint(casino_layer, right_name, cell)
			else:
				_paint(casino_layer, middle, cell)


## Paints a wall pattern only when every cell it covers is not walkable.
func _paint_wall(name: String, cell: Vector2i, grid: CasinoGrid) -> void:
	if _pattern_covers_walkable(name, cell, grid):
		return
	_paint(casino_layer, name, cell)


func _pattern_covers_walkable(name: String, origin: Vector2i, grid: CasinoGrid) -> bool:
	var pattern := _get_pattern(name)
	if pattern == null:
		return true
	for offset in pattern.get_used_cells():
		if grid.is_walkable(origin + offset):
			return true
	return false


## Draws the walls around every carved corridor so it does not float on void.
## Edges are collected first, so overlapping corridors make one continuous run
## with a single cap per end instead of stray caps in the middle.
func _draw_corridor_walls(grid: CasinoGrid) -> void:
	var top: Dictionary = {}
	var bottom: Dictionary = {}
	var left: Dictionary = {}
	var right: Dictionary = {}
	for rect in grid.get_corridor_rects():
		for x in range(rect.position.x, rect.end.x):
			_add_edge(top, rect.position.y - 1, x)
			_add_edge(bottom, rect.end.y, x)
		for y in range(rect.position.y, rect.end.y):
			_add_edge(left, rect.position.x - 1, y)
			_add_edge(right, rect.end.x, y)

	for y in _sorted_keys(top):
		_paint_edge_row(y, top[y], grid,
			"top_wall_left_end", "top_wall", "top_wall_right_end")
	for y in _sorted_keys(bottom):
		_paint_edge_row(y, bottom[y], grid,
			"front_left_corner", "front_border_wall", "front_right_corner")
	for x in _sorted_keys(left):
		_paint_edge_column(x, left[x], "left_wall", grid)
	for x in _sorted_keys(right):
		_paint_edge_column(x, right[x], "right_wall", grid)


func _add_edge(edges: Dictionary, line: int, position: int) -> void:
	if not edges.has(line):
		edges[line] = {}
	edges[line][position] = true


func _sorted_keys(edges: Dictionary) -> Array[int]:
	var keys: Array[int] = []
	for key in edges.keys():
		keys.append(int(key))
	keys.sort()
	return keys


## Paints a run of wall along one row, capping every gap.
func _paint_edge_row(y: int, columns: Dictionary, grid: CasinoGrid,
		left_end: String, middle: String, right_end: String) -> void:
	var xs: Array[int] = []
	for key in columns.keys():
		xs.append(int(key))
	xs.sort()
	if xs.is_empty():
		return
	var lo := xs[0]
	var hi := xs[xs.size() - 1]
	var run_start := -1
	for cx in range(lo, hi + 2):
		var cell := Vector2i(cx, y)
		var in_run := cx <= hi and columns.has(cx) and grid.is_in_bounds(cell) \
			and not grid.is_walkable(cell)
		if in_run and run_start < 0:
			run_start = cx
		elif not in_run and run_start >= 0:
			_paint_row_run(y, run_start, cx - 1, grid, left_end, middle, right_end)
			run_start = -1


func _paint_row_run(y: int, start: int, end: int, grid: CasinoGrid,
		left_end: String, middle: String, right_end: String) -> void:
	for cx in range(start, end + 1):
		var name := middle
		if cx == start:
			name = left_end
		elif cx == end:
			name = right_end
		_paint_wall_if_empty(name, Vector2i(cx, y), grid)


func _paint_edge_column(x: int, rows: Dictionary, name: String, grid: CasinoGrid) -> void:
	for key in rows.keys():
		_paint_wall_if_empty(name, Vector2i(x, int(key)), grid)


func _paint_wall_if_empty(name: String, cell: Vector2i, grid: CasinoGrid) -> void:
	if _painted_cells.has(cell):
		return
	_paint_wall(name, cell, grid)
