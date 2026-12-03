extends Node
## Draws the procedural CasinoGrid with the TileSet patterns from casino.tscn.
## All wall patterns are painted on the base layer (no front occlusion layer).

## Pattern indices come from Scenes/scenario/casino.tscn (TileSet pattern_0..15).
const TILE_PATTERNS: Dictionary = {
	"floor": 0,
	"bottom_wall": 1,
	"hall_left_corner": 2,
	"hall_right_corner": 3,
	"right_wall": 4,
	"left_wall": 5,
	"right_corner": 6,
	"left_corner": 7,
	"blank": 8,
	"front_door": 9,
	"front_left_corner": 10,
	"front_right_corner": 11,
	"front_border_wall": 12,
	"left_down_corner": 14,
	"right_down_corner": 15,
}

## Extra blank cells drawn beyond the logical map so the horizon is always blank.
const MAP_MARGIN := 24

var map_size := 0
var casino_layer: TileMapLayer = null
var _patterns: Dictionary = {}


## Redraws the base layer from the current GameManager.grid.
func draw_terrain() -> void:
	var grid: CasinoGrid = GameManager.grid
	casino_layer = get_tree().get_first_node_in_group("scenario") as TileMapLayer
	if grid == null or casino_layer == null or casino_layer.tile_set == null:
		return
	_patterns.clear()
	_remove_front_layer()
	casino_layer.clear()

	for y in range(-MAP_MARGIN, grid.height + MAP_MARGIN):
		for x in range(-MAP_MARGIN, grid.width + MAP_MARGIN):
			_paint(casino_layer, "blank", Vector2i(x, y))

	for cell in grid.get_all_cells():
		if grid.is_walkable(cell):
			_paint(casino_layer, "floor", cell)

	_draw_map_border(grid)
	for room in grid.get_rooms():
		_draw_room_borders(room, grid)
	_draw_doors(grid)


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
	_draw_room_top_band(room, grid)
	_draw_room_side_walls(room, grid)
	_draw_room_bottom_border(room, grid)


## Top wall band: 4 rows (cap + 3 faces), flanked by side walls and corners.
func _draw_room_top_band(room: Rect2i, grid: CasinoGrid) -> void:
	var top := room.position.y - 4
	var left := room.position.x - 1
	var right := room.end.x
	if top < 0:
		return

	for x in range(room.position.x, room.end.x):
		var cap := Vector2i(x, top)
		if _pattern_covers_walkable("bottom_wall", cap, grid):
			continue
		_paint(casino_layer, "bottom_wall", cap)

	for y in range(top + 1, room.position.y):
		_paint_wall("left_wall", Vector2i(left, y), grid)
		_paint_wall("right_wall", Vector2i(right, y), grid)

	_paint_top_corner(Vector2i(left, top), "left_corner", "hall_left_corner", true, grid)
	_paint_top_corner(Vector2i(right, top), "right_corner", "hall_right_corner", false, grid)


func _paint_top_corner(cell: Vector2i, corner_name: String, hall_name: String, hall_on_left: bool, grid: CasinoGrid) -> void:
	if _pattern_covers_walkable(corner_name, cell, grid):
		return
	var above := cell + Vector2i.UP
	var corridor_side := cell + (Vector2i.LEFT if hall_on_left else Vector2i.RIGHT)
	if grid.is_walkable(above) and grid.is_walkable(corridor_side):
		if not _pattern_covers_walkable(hall_name, cell, grid):
			_paint(casino_layer, hall_name, cell)
			return
	_paint(casino_layer, corner_name, cell)


func _draw_room_side_walls(room: Rect2i, grid: CasinoGrid) -> void:
	var left := room.position.x - 1
	var right := room.end.x
	for y in range(room.position.y, room.end.y):
		_paint_wall("left_wall", Vector2i(left, y), grid)
		_paint_wall("right_wall", Vector2i(right, y), grid)


func _draw_room_bottom_border(room: Rect2i, grid: CasinoGrid) -> void:
	var y := room.end.y
	if y >= grid.height:
		return
	for x in range(room.position.x, room.end.x):
		_paint_wall("front_border_wall", Vector2i(x, y), grid)
	# Names are swapped to match the atlas brightness on each end.
	_paint_wall("front_right_corner", Vector2i(room.position.x - 1, y), grid)
	_paint_wall("front_left_corner", Vector2i(room.end.x, y), grid)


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


## A south border opening through a room wall gets a door frame.
func _draw_doors(grid: CasinoGrid) -> void:
	var door := _get_pattern("front_door")
	if door == null:
		return
	var gap_offset := _empty_gap_anchor(door)
	var door_cells := _south_door_cells(grid)
	door_cells = _filter_adjacent_doors(door_cells)
	for cell in door_cells:
		_paint(casino_layer, "front_door", cell - gap_offset)
	# Clear after painting every door, so overlapping frames never block a gap.
	for cell in door_cells:
		_clear_door_gap(door, cell - gap_offset)


func _south_door_cells(grid: CasinoGrid) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	for room in grid.get_rooms():
		var y := room.end.y
		if y < 0 or y >= grid.height:
			continue
		var x := room.position.x
		while x < room.end.x:
			if not _is_south_door_candidate(Vector2i(x, y), grid):
				x += 1
				continue
			var segment: Array[Vector2i] = []
			while x < room.end.x and _is_south_door_candidate(Vector2i(x, y), grid):
				segment.append(Vector2i(x, y))
				x += 1
			var best := segment[segment.size() / 2]
			for cell in segment:
				if grid.is_walkable(cell + Vector2i.DOWN):
					best = cell
					break
			candidates.append(best)
	return candidates


func _is_south_door_candidate(cell: Vector2i, grid: CasinoGrid) -> bool:
	if not grid.is_walkable(cell) or grid.is_in_room(cell):
		return false
	# A door is a one-cell opening, not a corridor running along the border.
	if grid.is_walkable(cell + Vector2i.LEFT) or grid.is_walkable(cell + Vector2i.RIGHT):
		return false
	# The cell above is the room's last floor row; the cell below is the corridor.
	if not grid.is_in_room(cell + Vector2i.UP) or not grid.is_walkable(cell + Vector2i.UP):
		return false
	return grid.is_walkable(cell + Vector2i.DOWN)


## Keeps at least two tiles between door delimiting cells on the same row.
func _filter_adjacent_doors(door_cells: Array[Vector2i]) -> Array[Vector2i]:
	var sorted := door_cells.duplicate()
	sorted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.y != b.y:
			return a.y < b.y
		return a.x < b.x
	)
	var filtered: Array[Vector2i] = []
	var last_by_row: Dictionary = {}
	for cell in sorted:
		var last_x: int = int(last_by_row.get(cell.y, -999))
		if cell.x - last_x < 5:
			continue
		last_by_row[cell.y] = cell.x
		filtered.append(cell)
	return filtered


## Removes every non-floor tile under the door gap and restores floor.
func _clear_door_gap(door: TileMapPattern, origin: Vector2i) -> void:
	var size := door.get_size()
	for y in range(size.y):
		for x in range(size.x):
			var offset := Vector2i(x, y)
			if door.has_cell(offset):
				continue
			var cell := origin + offset
			casino_layer.erase_cell(cell)
			_paint(casino_layer, "floor", cell)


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
