class_name CasinoGrid
extends RefCounted
## Logical square grid shared by the player, props and NPCs.
## Rooms are generated procedurally and connected with corridors (GDD 7.1).

const CELL_SIZE := 16
const INF := 1 << 28

# Space reserved for the flat back wall, side walls and front border.
const TOP_MARGIN := 2
const SIDE_MARGIN := 3
const BOTTOM_MARGIN := 2

## Minimum free cells between room interiors; each room paints its wall outside.
const ROOM_WALL_GAP := 2

## Corridors are carved two cells wide, like the map preset.
const CORRIDOR_WIDTH := 2

enum Cell { FLOOR, WALL }
enum PathAlgorithm { ASTAR, DIJKSTRA }

var width := 0
var height := 0
var cells: Array[int] = []
var prop_cells: Dictionary = {}
var player_cell := Vector2i(-1, -1)
var entrance := Vector2i.ZERO
var exit := Vector2i.ZERO

var _room_rects: Array[Rect2i] = []
var _room_centers: Array[Vector2i] = []
var _corridor_rects: Array[Rect2i] = []


## Builds a new grid from [param seed] with square [param size].
## [param room_budget] overrides the automatic room count; 0 keeps the old rule.
func generate(seed_value: int, size: int, room_budget: int = 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	width = maxi(size, 12)
	height = width
	cells.clear()
	cells.resize(width * height)
	cells.fill(Cell.WALL)
	prop_cells.clear()
	player_cell = Vector2i(-1, -1)
	_room_rects.clear()
	_room_centers.clear()
	_corridor_rects.clear()
	_place_rooms(rng, room_budget)
	_connect_rooms(rng)
	if not _room_centers.is_empty():
		entrance = _room_centers[0]
		exit = _room_centers[_room_centers.size() - 1]


func _place_rooms(rng: RandomNumberGenerator, room_budget: int) -> void:
	var target := room_budget if room_budget > 0 else clampi(width / 7, 3, 6)
	var max_side := mini(width - SIDE_MARGIN * 2, height - TOP_MARGIN - BOTTOM_MARGIN)
	var attempts := 0
	while _room_centers.size() < target and attempts < 400:
		attempts += 1
		var side := mini(rng.randi_range(5, mini(9, width / 6 + 1)), max_side)
		if side < 3:
			continue
		var x := rng.randi_range(SIDE_MARGIN, width - SIDE_MARGIN - side)
		var y := rng.randi_range(TOP_MARGIN, height - BOTTOM_MARGIN - side)
		var rect := Rect2i(x, y, side, side)
		if _overlaps_existing(rect):
			continue
		_carve_rect(rect)
		_room_rects.append(rect)
		_room_centers.append(Vector2i(x + side / 2, y + side / 2))


## Rooms generated on this grid, used to place props against their back wall.
func get_rooms() -> Array[Rect2i]:
	return _room_rects.duplicate()


## Centers of the generated rooms, used to check reachability after props.
func get_room_centers() -> Array[Vector2i]:
	return _room_centers.duplicate()


## Corridor segments carved between rooms, used to draw their walls.
func get_corridor_rects() -> Array[Rect2i]:
	return _corridor_rects.duplicate()


## True when [param cell] belongs to the interior of a generated room.
func is_in_room(cell: Vector2i) -> bool:
	for rect in _room_rects:
		if rect.has_point(cell):
			return true
	return false


func _overlaps_existing(rect: Rect2i) -> bool:
	for other in _room_rects:
		if rect.grow(ROOM_WALL_GAP).intersects(other):
			return true
	return false


func _connect_rooms(rng: RandomNumberGenerator) -> void:
	for i in range(1, _room_centers.size()):
		var a: Vector2i = _room_centers[i - 1]
		var b: Vector2i = _room_centers[i]
		if rng.randf() < 0.5:
			_carve_horizontal(a.x, b.x, a.y)
			_carve_vertical(a.y, b.y, b.x)
		else:
			_carve_vertical(a.y, b.y, a.x)
			_carve_horizontal(a.x, b.x, b.y)


func _carve_rect(rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			_set_cell(Vector2i(x, y), Cell.FLOOR)


func _carve_horizontal(x0: int, x1: int, y: int) -> void:
	var from_x := mini(x0, x1)
	var to_x := maxi(x0, x1)
	for x in range(from_x, to_x + 1):
		for dy in range(CORRIDOR_WIDTH):
			_set_cell(Vector2i(x, y + dy), Cell.FLOOR)
	_corridor_rects.append(Rect2i(from_x, y, to_x - from_x + 1, CORRIDOR_WIDTH))


func _carve_vertical(y0: int, y1: int, x: int) -> void:
	var from_y := mini(y0, y1)
	var to_y := maxi(y0, y1)
	for y in range(from_y, to_y + 1):
		for dx in range(CORRIDOR_WIDTH):
			_set_cell(Vector2i(x + dx, y), Cell.FLOOR)
	_corridor_rects.append(Rect2i(x, from_y, CORRIDOR_WIDTH, to_y - from_y + 1))


func _index(cell: Vector2i) -> int:
	return cell.y * width + cell.x


func _set_cell(cell: Vector2i, value: Cell) -> void:
	if is_in_bounds(cell):
		cells[_index(cell)] = value


func get_cell(cell: Vector2i) -> Cell:
	if not is_in_bounds(cell):
		return Cell.WALL
	return cells[_index(cell)]


func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func is_walkable(cell: Vector2i) -> bool:
	return is_in_bounds(cell) and get_cell(cell) == Cell.FLOOR


## A cell the actor can stand on: floor without a prop on it.
func can_occupy(cell: Vector2i) -> bool:
	return is_walkable(cell) and not has_prop(cell)


func blocks_vision(cell: Vector2i) -> bool:
	return not is_walkable(cell)


func has_prop(cell: Vector2i) -> bool:
	return prop_cells.has(cell)


## Registers or unregisters a prop on [param cell].
func set_prop(cell: Vector2i, present: bool) -> void:
	if present:
		prop_cells[cell] = true
	else:
		prop_cells.erase(cell)


func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2((cell.x + 0.5) * CELL_SIZE, (cell.y + 0.5) * CELL_SIZE)


func world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / CELL_SIZE), floori(pos.y / CELL_SIZE))


func get_all_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y in range(height):
		for x in range(width):
			result.append(Vector2i(x, y))
	return result


func get_walkable_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell in get_all_cells():
		if is_walkable(cell):
			result.append(cell)
	return result


## Walkable cells that are free of props, used for actor placement.
func get_free_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for cell in get_all_cells():
		if can_occupy(cell):
			result.append(cell)
	return result


## True when [param to] can be reached from [param from] through free cells.
func is_cell_connected(from: Vector2i, to: Vector2i) -> bool:
	if not can_occupy(from) or not can_occupy(to):
		return false
	if from == to:
		return true
	var visited: Dictionary = {from: true}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		for neighbor in _neighbors(current):
			if neighbor == to:
				return true
			if not visited.has(neighbor):
				visited[neighbor] = true
				queue.append(neighbor)
	return false


## True when no wall blocks the straight line between two cells.
func has_line_of_sight(from: Vector2i, to: Vector2i) -> bool:
	var x0 := from.x
	var y0 := from.y
	var dx := absi(to.x - x0)
	var dy := absi(to.y - y0)
	var step_x := 1 if x0 < to.x else -1
	var step_y := 1 if y0 < to.y else -1
	var err := dx - dy
	while true:
		var current := Vector2i(x0, y0)
		if current == to:
			return true
		if current != from and blocks_vision(current):
			return false
		if x0 == to.x and y0 == to.y:
			break
		var err2 := 2 * err
		if err2 > -dy:
			err -= dy
			x0 += step_x
		if err2 < dx:
			err += dx
			y0 += step_y
	return true


## Finds a 4-direction path using A* or Dijkstra, selected by [param algorithm].
func find_path(start: Vector2i, goal: Vector2i, algorithm: PathAlgorithm = PathAlgorithm.ASTAR) -> Array[Vector2i]:
	if not can_occupy(start) or not can_occupy(goal) or start == goal:
		return []
	if algorithm == PathAlgorithm.DIJKSTRA:
		return _find_path_dijkstra(start, goal)
	return _find_path_astar(start, goal)


func _neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var offsets: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
	for offset in offsets:
		var next_cell: Vector2i = cell + offset
		if can_occupy(next_cell):
			result.append(next_cell)
	return result


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func _reconstruct(came_from: Dictionary, current: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = [current]
	while came_from.has(current):
		current = came_from[current]
		if came_from.has(current):
			path.push_front(current)
	return path


func _find_path_astar(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var open: Array[Vector2i] = [start]
	var came_from: Dictionary = {}
	var g_score: Dictionary = {start: 0}
	var f_score: Dictionary = {start: _manhattan(start, goal)}
	while not open.is_empty():
		var current: Vector2i = open[0]
		for node in open:
			if int(f_score.get(node, INF)) < int(f_score.get(current, INF)):
				current = node
		if current == goal:
			return _reconstruct(came_from, current)
		open.erase(current)
		for neighbor in _neighbors(current):
			var tentative := int(g_score.get(current, INF)) + 1
			if tentative < int(g_score.get(neighbor, INF)):
				came_from[neighbor] = current
				g_score[neighbor] = tentative
				f_score[neighbor] = tentative + _manhattan(neighbor, goal)
				if neighbor not in open:
					open.append(neighbor)
	return []


func _find_path_dijkstra(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var unvisited: Array[Vector2i] = [start]
	var came_from: Dictionary = {}
	var cost: Dictionary = {start: 0}
	var visited: Dictionary = {}
	while not unvisited.is_empty():
		var current: Vector2i = unvisited[0]
		for node in unvisited:
			if int(cost.get(node, INF)) < int(cost.get(current, INF)):
				current = node
		if current == goal:
			return _reconstruct(came_from, current)
		unvisited.erase(current)
		visited[current] = true
		for neighbor in _neighbors(current):
			if visited.has(neighbor):
				continue
			var new_cost := int(cost.get(current, INF)) + 1
			if new_cost < int(cost.get(neighbor, INF)):
				came_from[neighbor] = current
				cost[neighbor] = new_cost
				if neighbor not in unvisited:
					unvisited.append(neighbor)
	return []
