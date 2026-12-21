extends Node
## Draws the procedural CasinoGrid with the TileSet patterns from casino.tscn.
## Walls follow map_preset.txt: a four-tile back wall, one-tile side and front
## borders, and one-cell door openings on every side.

## Pattern indices come from Scenes/scenario/casino.tscn (TileSet pattern_0..18).
const TILE_PATTERNS: Dictionary = {
	"floor": 0,
	"top_strip": 1,
	"strip_cap_right_of_door": 2,
	"strip_cap_left_of_door": 3,
	"right_wall": 4,
	"left_wall": 5,
	"corner_top_right": 6,
	"corner_top_left": 7,
	"blank": 8,
	"bottom_cap_right_of_door": 10,
	"bottom_cap_left_of_door": 11,
	"bottom_run": 12,
	"bottom_outer_left": 14,
	"bottom_outer_right": 15,
	"right_wall_cap_above": 16,
	"left_wall_cap_above": 17,
	"top_row": 18,
}

## The preset horizon is a solid black tile; use the clear colour instead of
## painting thousands of blank tiles every time the day changes.
const HORIZON_COLOR := Color.BLACK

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
	RenderingServer.set_default_clear_color(HORIZON_COLOR)

	# Movement guides are logical slot centres only; never paint them as tiles (S49).
	for cell in grid.get_all_cells():
		if grid.is_walkable(cell):
			_paint(casino_layer, "floor", cell)

	# Only track the wall passes from here on.
	_painted_cells.clear()
	for room in grid.get_rooms():
		_draw_room(room, grid)
	_draw_corridors(grid)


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


## Paints a pattern and records every cell it covers, so later passes do not
## overwrite a strip that spans several rows (patterns 1, 2 and 3 are 1x4).
func _paint(layer: TileMapLayer, name: String, position: Vector2i) -> void:
	var pattern := _get_pattern(name)
	if pattern == null:
		return
	layer.set_pattern(position, pattern)
	for offset in pattern.get_used_cells():
		_painted_cells[position + offset] = true


## Paints a wall pattern only when every cell it covers is not walkable.
func _paint_wall(name: String, cell: Vector2i, grid: CasinoGrid) -> void:
	if _pattern_covers_walkable(name, cell, grid):
		return
	_paint(casino_layer, name, cell)


## Paints a corridor edge only when it is still blank and not walkable.
func _paint_edge(name: String, cell: Vector2i, grid: CasinoGrid) -> void:
	if _painted_cells.has(cell) or not grid.is_in_bounds(cell) or grid.is_walkable(cell):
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


func _draw_room(room: Rect2i, grid: CasinoGrid) -> void:
	_draw_room_top(room, grid)
	_draw_room_bottom(room, grid)
	_draw_room_sides(room, grid)


## Back wall: four rows of vertical strips, with corners at both outer columns.
func _draw_room_top(room: Rect2i, grid: CasinoGrid) -> void:
	var top := room.position.y - CasinoGrid.TOP_WALL_HEIGHT
	var left_x := room.position.x - 1
	var right_x := room.end.x
	_paint(casino_layer, "corner_top_left", Vector2i(left_x, top))
	_paint(casino_layer, "corner_top_right", Vector2i(right_x, top))
	for y in range(top + 1, room.position.y):
		_paint_wall("left_wall", Vector2i(left_x, y), grid)
		_paint_wall("right_wall", Vector2i(right_x, y), grid)
	var door_row := room.position.y - 1
	for x in range(room.position.x, room.end.x):
		if grid.is_walkable(Vector2i(x, door_row)):
			continue
		var name := "top_strip"
		if grid.is_walkable(Vector2i(x + 1, door_row)):
			name = "strip_cap_left_of_door"
		elif grid.is_walkable(Vector2i(x - 1, door_row)):
			name = "strip_cap_right_of_door"
		_paint(casino_layer, name, Vector2i(x, top))


## Front wall: one row of runs, capped where a door opens.
func _draw_room_bottom(room: Rect2i, grid: CasinoGrid) -> void:
	var row := room.end.y
	if row >= grid.height:
		return
	var x0 := room.position.x - 1
	var x1 := room.end.x
	var x := x0
	while x <= x1:
		if grid.is_walkable(Vector2i(x, row)):
			x += 1
			continue
		var start := x
		while x <= x1 and not grid.is_walkable(Vector2i(x, row)):
			x += 1
		var end := x - 1
		for cx in range(start, end + 1):
			var name := "bottom_run"
			if cx == start:
				name = "bottom_outer_left" if start == x0 else "bottom_cap_right_of_door"
			elif cx == end:
				name = "bottom_outer_right" if end == x1 else "bottom_cap_left_of_door"
			_paint(casino_layer, name, Vector2i(cx, row))


func _draw_room_sides(room: Rect2i, grid: CasinoGrid) -> void:
	_draw_room_side(room, room.position.x - 1, true, grid)
	_draw_room_side(room, room.end.x, false, grid)


## Side walls use patterns 5/4, with 16/17 and 10/11 caps around side doors.
func _draw_room_side(room: Rect2i, x: int, is_left: bool, grid: CasinoGrid) -> void:
	var y0 := room.position.y
	var y1 := room.end.y
	var wall_name := "left_wall" if is_left else "right_wall"
	var above_name := "left_wall_cap_above" if is_left else "right_wall_cap_above"
	var below_name := "bottom_cap_left_of_door" if is_left else "bottom_cap_right_of_door"
	for y in range(y0, y1):
		if grid.is_walkable(Vector2i(x, y)):
			continue
		_paint_wall(wall_name, Vector2i(x, y), grid)
	for y in range(y0, y1):
		if not grid.is_walkable(Vector2i(x, y)):
			continue
		if y - 1 >= y0 and not grid.is_walkable(Vector2i(x, y - 1)):
			_paint(casino_layer, above_name, Vector2i(x, y - 1))
		if y + 1 < y1 and not grid.is_walkable(Vector2i(x, y + 1)):
			_paint(casino_layer, below_name, Vector2i(x, y + 1))


## Draws the walls along every corridor edge without disturbing room borders.
## Uses the same wall grammar as the casino.tscn example (S40).
## TODO: confirm the corridor wall tiles match the reviewed example (S40).
func _draw_corridors(grid: CasinoGrid) -> void:
	for rect in grid.get_corridor_rects():
		if rect.size.x >= rect.size.y:
			_draw_horizontal_corridor(rect, grid)
		else:
			_draw_vertical_corridor(rect, grid)


func _draw_horizontal_corridor(rect: Rect2i, grid: CasinoGrid) -> void:
	var y0 := rect.position.y
	var y1 := rect.end.y - 1
	var x0 := rect.position.x
	var x1 := rect.end.x - 1
	# Top edge: cap above the opening, then the 4-row back-wall strip.
	# Left/right ends of the corridor opening get door caps.
	if x0 == x1:
		# 1-cell horizontal corridor: draw top cap strip and bottom run.
		_paint_corridor_top_strip(x0, y0 - CasinoGrid.TOP_WALL_HEIGHT, grid)
		_paint_edge("bottom_run", Vector2i(x0, y1 + 1), grid)
		return
	for x in range(x0, x1 + 1):
		# top band above corridor
		_paint_corridor_top_strip(x, y0 - CasinoGrid.TOP_WALL_HEIGHT, grid)
		# bottom edge
		var bname := "bottom_run"
		if x == x0:
			bname = "bottom_cap_right_of_door"
		elif x == x1:
			bname = "bottom_cap_left_of_door"
		_paint_edge(bname, Vector2i(x, y1 + 1), grid)
	# Side caps at corridor mouths
	_paint_edge("left_wall", Vector2i(x0 - 1, y0), grid)
	_paint_edge("right_wall", Vector2i(x1 + 1, y0), grid)
	# Upper-wall corners belong on the TOP row of the strip, as in the casino
	# example. Repaint both end columns with a full cap strip so the corner
	# tiles (14,18)/(16,18) land on that row (S40).
	var top_y := y0 - CasinoGrid.TOP_WALL_HEIGHT
	_repaint_corner_cap(Vector2i(x0, top_y), "strip_cap_right_of_door", grid)
	_repaint_corner_cap(Vector2i(x1, top_y), "strip_cap_left_of_door", grid)


func _repaint_corner_cap(pos: Vector2i, name: String, grid: CasinoGrid) -> void:
	if _pattern_covers_walkable(name, pos, grid):
		return
	_paint(casino_layer, name, pos)


func _paint_corridor_top_strip(x: int, top_y: int, grid: CasinoGrid) -> void:
	# Use a 4-row strip like rooms: top_row at top, then 3 rows of strip body.
	# Avoid painting over walkable cells or existing room walls.
	var pos := Vector2i(x, top_y)
	if _pattern_covers_walkable("top_strip", pos, grid):
		# Fallback: paint only the top row when full strip would hit floor.
		_paint_edge("top_row", Vector2i(x, top_y), grid)
		return
	# Paint strip only where not already painted.
	if not _painted_cells.has(pos):
		_paint(casino_layer, "top_strip", pos)


func _draw_vertical_corridor(rect: Rect2i, grid: CasinoGrid) -> void:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var y1 := rect.end.y - 1
	for y in range(y0, y1 + 1):
		# Left edge
		var lname := "left_wall"
		if y == y0:
			lname = "left_wall_cap_above"
		elif y == y1:
			lname = "bottom_cap_left_of_door"
		_paint_edge(lname, Vector2i(x0 - 1, y), grid)
		# Right edge
		var rname := "right_wall"
		if y == y0:
			rname = "right_wall_cap_above"
		elif y == y1:
			rname = "bottom_cap_right_of_door"
		_paint_edge(rname, Vector2i(x0 + 1, y), grid)
