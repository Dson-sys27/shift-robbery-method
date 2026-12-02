extends Node
## Draws the procedural CasinoGrid with the TileSet patterns from casino.tscn.
## Front walls live in a second layer above the player so they occlude it.

## Pattern indices come from Scenes/scenario/casino.tscn (TileSet pattern_0..13).
const TILE_PATTERNS: Dictionary = {
	"floor": 0,
	"bottom_wall": 1,
	"right_wall": 4,
	"left_wall": 5,
	"right_corner": 6,
	"left_corner": 7,
	"blank": 8,
	"front_door": 9,
	"front_left_corner": 10,
	"front_right_corner": 11,
	"front_border_wall": 12,
	"front_wall": 13,
}

## Front walls must cover the player (z_index 0) and the props (z_index 0).
const FRONT_LAYER_Z := 2

var map_size := 0
var casino_layer: TileMapLayer = null
var front_layer: TileMapLayer = null
var _patterns: Dictionary = {}


## Redraws both layers from the current GameManager.grid.
func draw_terrain() -> void:
	var grid: CasinoGrid = GameManager.grid
	casino_layer = get_tree().get_first_node_in_group("scenario") as TileMapLayer
	if grid == null or casino_layer == null or casino_layer.tile_set == null:
		return
	_patterns.clear()
	_ensure_front_layer()
	casino_layer.clear()
	front_layer.clear()

	for cell in grid.get_all_cells():
		_paint(casino_layer, "blank", cell)
	for cell in grid.get_all_cells():
		if grid.is_walkable(cell):
			_paint(casino_layer, "floor", cell)

	_draw_back_frame(grid)
	_draw_side_walls(grid)
	_draw_front_frame(grid)
	_draw_internal_front_walls(grid)
	_draw_doors(grid)


func _ensure_front_layer() -> void:
	if front_layer != null and is_instance_valid(front_layer):
		front_layer.tile_set = casino_layer.tile_set
		return
	front_layer = TileMapLayer.new()
	front_layer.name = "FrontWalls"
	front_layer.tile_set = casino_layer.tile_set
	front_layer.z_index = FRONT_LAYER_Z
	front_layer.collision_enabled = false
	var parent := casino_layer.get_parent()
	if parent == null:
		parent = get_tree().current_scene
	parent.add_child(front_layer)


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


## Paints a pattern so that [param anchor_cell] inside it lands on [param cell].
func _paint_anchored(layer: TileMapLayer, name: String, cell: Vector2i, anchor_cell: Vector2i) -> void:
	_paint(layer, name, cell - anchor_cell)


## Erases the cells a pattern leaves empty. Needed for door openings, because
## set_pattern() only writes the cells present in the pattern.
func _clear_pattern_gaps(layer: TileMapLayer, pattern: TileMapPattern, origin: Vector2i) -> void:
	var size := pattern.get_size()
	for y in range(size.y):
		for x in range(size.x):
			var offset := Vector2i(x, y)
			if not pattern.has_cell(offset):
				layer.erase_cell(origin + offset)


## Back (top) wall: a four-tile-tall band plus its two top corners.
func _draw_back_frame(grid: CasinoGrid) -> void:
	for x in range(1, grid.width - 1):
		_paint(casino_layer, "bottom_wall", Vector2i(x, 0))
	_paint(casino_layer, "left_corner", Vector2i(0, 0))
	_paint(casino_layer, "right_corner", Vector2i(grid.width - 1, 0))


func _draw_side_walls(grid: CasinoGrid) -> void:
	for y in range(1, grid.height - 1):
		_paint(casino_layer, "left_wall", Vector2i(0, y))
		_paint(casino_layer, "right_wall", Vector2i(grid.width - 1, y))


## Bottom border of the map.
func _draw_front_frame(grid: CasinoGrid) -> void:
	var y := grid.height - 1
	for x in range(1, grid.width - 1):
		_paint(casino_layer, "front_border_wall", Vector2i(x, y))
	_paint(casino_layer, "front_left_corner", Vector2i(0, y))
	_paint(casino_layer, "front_right_corner", Vector2i(grid.width - 1, y))


func _is_front_wall_cell(cell: Vector2i, grid: CasinoGrid) -> bool:
	return not grid.is_walkable(cell) and grid.is_walkable(cell + Vector2i.UP)


## A front wall is drawn on every horizontal run of wall cells with floor above.
## The pattern is three tiles tall and anchored on its bottom cell.
func _draw_internal_front_walls(grid: CasinoGrid) -> void:
	var front_wall := _get_pattern("front_wall")
	if front_wall == null:
		return
	var anchor := Vector2i(0, front_wall.get_size().y - 1)
	var handled: Dictionary = {}
	for y in range(1, grid.height - 1):
		for x in range(1, grid.width - 1):
			var start := Vector2i(x, y)
			if handled.has(start) or not _is_front_wall_cell(start, grid):
				continue
			var run: Array[Vector2i] = []
			var cursor := x
			while cursor < grid.width - 1:
				var cell := Vector2i(cursor, y)
				if not _is_front_wall_cell(cell, grid) or handled.has(cell):
					break
				handled[cell] = true
				run.append(cell)
				cursor += 1
			if run.is_empty():
				continue
			for cell in run:
				_paint_anchored(front_layer, "front_wall", cell, anchor)


## A one-cell-wide vertical passage through a wall gets a door frame.
## The gap of front_door (middle column, two tiles) is aligned with that passage.
func _draw_doors(grid: CasinoGrid) -> void:
	var door := _get_pattern("front_door")
	if door == null:
		return
	var gap_offset := _empty_gap_anchor(door)
	var door_cells: Array[Vector2i] = []
	for cell in grid.get_all_cells():
		if _is_door_cell(cell, grid):
			door_cells.append(cell)
	for cell in door_cells:
		_paint(front_layer, "front_door", cell - gap_offset)
	# Clear after painting every door, so overlapping frames never block a gap.
	for cell in door_cells:
		_clear_pattern_gaps(front_layer, door, cell - gap_offset)


## A corridor cell that opens into a room through a one-cell gap.
func _is_door_cell(cell: Vector2i, grid: CasinoGrid) -> bool:
	return (
		grid.is_walkable(cell)
		and not grid.is_in_room(cell)
		and (grid.is_in_room(cell + Vector2i.UP) or grid.is_in_room(cell + Vector2i.DOWN))
		and grid.is_walkable(cell + Vector2i.UP)
		and grid.is_walkable(cell + Vector2i.DOWN)
		and not grid.is_walkable(cell + Vector2i.LEFT)
		and not grid.is_walkable(cell + Vector2i.RIGHT)
	)


## Returns the empty cell of [param pattern] used as the door opening anchor.
func _empty_gap_anchor(pattern: TileMapPattern) -> Vector2i:
	var size := pattern.get_size()
	var empty_cells: Array[Vector2i] = []
	for y in range(size.y):
		for x in range(size.x):
			var offset := Vector2i(x, y)
			if not pattern.has_cell(offset):
				empty_cells.append(offset)
	if empty_cells.is_empty():
		return Vector2i(size.x / 2, size.y - 1)
	var sum_x := 0
	var max_y := 0
	for cell in empty_cells:
		sum_x += cell.x
		max_y = maxi(max_y, cell.y)
	return Vector2i(int(round(float(sum_x) / float(empty_cells.size()))), max_y)
