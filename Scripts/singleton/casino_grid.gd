class_name CasinoGrid
extends RefCounted
## Logical square grid shared by the player, props and NPCs.
## Rooms are fixed-size and placed on a square board: each board slot holds one
## room and the corridors between slots connect them (GDD 7.1, 7.3).

const CELL_SIZE := 16
const INF := 1 << 28

## Fixed room interior, excluding walls (model embedded in casino.tscn).
const ROOM_INNER := 5

## Wall grammar copied from the preset: tall back band, one-cell sides and front.
const WALL_SIDE := 1
const WALL_BACK := 4
const WALL_FRONT := 1
const ROOM_WIDTH := ROOM_INNER + WALL_SIDE * 2
const ROOM_HEIGHT := WALL_BACK + ROOM_INNER + WALL_FRONT

## Distance between two board slots. Rooms keep a gap on every side, and the
## leftover cells are where the one-cell corridors are carved.
const SLOT_PITCH := 11

## Blank space kept around the whole board.
const OUTER_MARGIN := 2

## Kept as an alias for the terrain painter.
const TOP_WALL_HEIGHT := WALL_BACK

enum Cell { FLOOR, WALL }
enum PathAlgorithm { ASTAR, DIJKSTRA }

var width := 0
var height := 0
var cells: Array[int] = []
var prop_cells: Dictionary = {}
var player_cell := Vector2i(-1, -1)
var entrance := Vector2i.ZERO
var exit := Vector2i.ZERO
var entrance_room := 0
var exit_room := 0

var _room_rects: Array[Rect2i] = []
var _room_centers: Array[Vector2i] = []
var _room_slots: Array[Vector2i] = []
var _room_neighbors: Array = []
var _corridor_rects: Array[Rect2i] = []
var _board_origin := Vector2i.ZERO


## Builds a new square board holding [param room_budget] rooms.
## The map size follows the number of rooms, not the other way round.
func generate(seed_value: int, room_budget: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var target := maxi(room_budget, 1)
	var board_side := maxi(ceili(sqrt(float(target))), 1)
	_reset(board_side)
	var chosen := _choose_slots(rng, board_side, target)
	_place_rooms(chosen)
	_connect_rooms(rng)
	_set_endpoints()


## Clears the grid and computes a square map for a [param board_side] slots board.
func _reset(board_side: int) -> void:
	var content_w := (board_side - 1) * SLOT_PITCH + ROOM_WIDTH
	var content_h := (board_side - 1) * SLOT_PITCH + ROOM_HEIGHT
	var content := maxi(content_w, content_h)
	width = content + OUTER_MARGIN * 2
	height = width
	_board_origin = Vector2i((width - content_w) / 2, (height - content_h) / 2)
	cells.clear()
	cells.resize(width * height)
	cells.fill(Cell.WALL)
	prop_cells.clear()
	player_cell = Vector2i(-1, -1)
	entrance = Vector2i.ZERO
	exit = Vector2i.ZERO
	entrance_room = 0
	exit_room = 0
	_room_rects.clear()
	_room_centers.clear()
	_room_slots.clear()
	_room_neighbors.clear()
	_corridor_rects.clear()


## Picks [param target] connected board slots so every room can reach the rest.
func _choose_slots(rng: RandomNumberGenerator, side: int, target: int) -> Array[Vector2i]:
	var all_slots: Array[Vector2i] = []
	for y in range(side):
		for x in range(side):
			all_slots.append(Vector2i(x, y))
	_shuffle(all_slots, rng)
	var chosen: Array[Vector2i] = []
	if all_slots.is_empty():
		return chosen
	chosen.append(all_slots[0])
	var taken: Dictionary = {all_slots[0]: true}
	while chosen.size() < mini(target, all_slots.size()):
		var candidates: Array[Vector2i] = []
		for slot in chosen:
			for offset in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
				var next: Vector2i = slot + offset
				if next.x < 0 or next.y < 0 or next.x >= side or next.y >= side:
					continue
				if taken.has(next) or candidates.has(next):
					continue
				candidates.append(next)
		if candidates.is_empty():
			break
		var pick: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
		chosen.append(pick)
		taken[pick] = true
	return chosen


## Carves the fixed 5x5 interior of every chosen slot.
func _place_rooms(chosen: Array[Vector2i]) -> void:
	for slot in chosen:
		var base := _board_origin + Vector2i(slot.x * SLOT_PITCH, slot.y * SLOT_PITCH)
		var interior := Rect2i(
			base + Vector2i(WALL_SIDE, WALL_BACK),
			Vector2i(ROOM_INNER, ROOM_INNER))
		_carve_rect(interior)
		_room_rects.append(interior)
		_room_centers.append(interior.position + Vector2i(ROOM_INNER / 2, ROOM_INNER / 2))
		_room_slots.append(slot)
		_room_neighbors.append([])


## Rooms generated on this grid, used to place props against their back wall.
func get_rooms() -> Array[Rect2i]:
	return _room_rects.duplicate()


## Centers of the generated rooms, used by room-based movement and spawns.
func get_room_centers() -> Array[Vector2i]:
	return _room_centers.duplicate()


## Corridor segments carved between rooms, used to draw their walls.
func get_corridor_rects() -> Array[Rect2i]:
	return _corridor_rects.duplicate()


## Board slots occupied by rooms, used to derive room adjacency.
func get_room_slots() -> Array[Vector2i]:
	return _room_slots.duplicate()


func room_count() -> int:
	return _room_rects.size()


func get_room_center(index: int) -> Vector2i:
	if index < 0 or index >= _room_centers.size():
		return Vector2i(-1, -1)
	return _room_centers[index]


func get_room_rect(index: int) -> Rect2i:
	if index < 0 or index >= _room_rects.size():
		return Rect2i()
	return _room_rects[index]


## Every cell of the interior of room [param index].
func get_room_cells(index: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var rect := get_room_rect(index)
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			result.append(Vector2i(x, y))
	return result


## Index of the room whose interior contains [param cell], or -1.
func room_at_cell(cell: Vector2i) -> int:
	for i in range(_room_rects.size()):
		if _room_rects[i].has_point(cell):
			return i
	return -1


func room_at_world(pos: Vector2) -> int:
	return room_at_cell(world_to_cell(pos))


## Rooms openly connected to [param index] through a corridor.
func get_room_neighbors(index: int) -> Array[int]:
	var result: Array[int] = []
	if index < 0 or index >= _room_neighbors.size():
		return result
	for other in _room_neighbors[index]:
		result.append(int(other))
	return result


## Connected room reached from [param index] going [param direction], or -1.
func get_room_neighbor(index: int, direction: Vector2i) -> int:
	if index < 0 or index >= _room_slots.size():
		return -1
	for other in _room_neighbors[index]:
		if _room_slots[other] - _room_slots[index] == direction:
			return other
	return -1


func get_room_direction(from_room: int, to_room: int) -> Vector2i:
	if from_room < 0 or to_room < 0:
		return Vector2i.ZERO
	if from_room >= _room_slots.size() or to_room >= _room_slots.size():
		return Vector2i.ZERO
	var delta := _room_slots[to_room] - _room_slots[from_room]
	if absi(delta.x) + absi(delta.y) != 1:
		return Vector2i.ZERO
	return delta


func is_room_connected(a: int, b: int) -> bool:
	if a < 0 or a >= _room_neighbors.size():
		return false
	return _room_neighbors[a].has(b)


## Room indices to walk through to go from [param from_room] to [param to_room],
## excluding the start room and including the goal. Empty when unreachable.
func find_room_path(from_room: int, to_room: int) -> Array[int]:
	var path: Array[int] = []
	if from_room < 0 or to_room < 0:
		return path
	if from_room >= _room_neighbors.size() or to_room >= _room_neighbors.size():
		return path
	if from_room == to_room:
		return path
	var came_from: Dictionary = {}
	var visited: Dictionary = {from_room: true}
	var queue: Array[int] = [from_room]
	while not queue.is_empty():
		var current: int = queue.pop_front()
		if current == to_room:
			var node := current
			while node != from_room:
				path.push_front(node)
				node = int(came_from[node])
			return path
		for neighbor in _room_neighbors[current]:
			if visited.has(int(neighbor)):
				continue
			visited[int(neighbor)] = true
			came_from[int(neighbor)] = current
			queue.append(int(neighbor))
	return path


## True when [param cell] belongs to the interior of a generated room.
func is_in_room(cell: Vector2i) -> bool:
	return room_at_cell(cell) >= 0


func _connect_rooms(rng: RandomNumberGenerator) -> void:
	var count := _room_slots.size()
	if count < 2:
		return
	var degrees: Array[int] = []
	degrees.resize(count)
	degrees.fill(0)
	var edges: Dictionary = {}
	var visited: Dictionary = {0: true}
	var frontier: Array[Vector2i] = []
	_add_frontier(0, visited, frontier, edges)
	while visited.size() < count and not frontier.is_empty():
		var pick := rng.randi_range(0, frontier.size() - 1)
		var edge: Vector2i = frontier[pick]
		frontier.remove_at(pick)
		if visited.has(edge.y):
			continue
		visited[edge.y] = true
		_register_edge(edge.x, edge.y, edges, degrees)
		_add_frontier(edge.y, visited, frontier, edges)
	# A few extra corridors between rooms that already share a side.
	for a in range(count):
		for b in range(a + 1, count):
			var key := Vector2i(mini(a, b), maxi(a, b))
			if edges.has(key) or degrees[a] >= 4 or degrees[b] >= 4:
				continue
			if not _are_slots_adjacent(_room_slots[a], _room_slots[b]):
				continue
			if rng.randf() < 0.3:
				_register_edge(a, b, edges, degrees)
	for key in edges.keys():
		_carve_corridor(int(key.x), int(key.y))


func _add_frontier(room: int, visited: Dictionary, frontier: Array[Vector2i],
		edges: Dictionary) -> void:
	for other in range(_room_slots.size()):
		if visited.has(other) or not _are_slots_adjacent(_room_slots[room], _room_slots[other]):
			continue
		var key := Vector2i(mini(room, other), maxi(room, other))
		if edges.has(key):
			continue
		frontier.append(Vector2i(room, other))


func _register_edge(a: int, b: int, edges: Dictionary, degrees: Array[int]) -> void:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if edges.has(key):
		return
	edges[key] = true
	degrees[a] += 1
	degrees[b] += 1
	_room_neighbors[a].append(b)
	_room_neighbors[b].append(a)


func _are_slots_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1


## Carves a straight one-cell corridor between the centers of two rooms.
func _carve_corridor(a: int, b: int) -> void:
	if _room_slots[a].y == _room_slots[b].y:
		var left := a if _room_slots[a].x < _room_slots[b].x else b
		var right := b if left == a else a
		var y := _room_centers[left].y
		var from_x := _room_rects[left].end.x
		var to_x := _room_rects[right].position.x - 1
		for x in range(from_x, to_x + 1):
			_set_cell(Vector2i(x, y), Cell.FLOOR)
		_corridor_rects.append(Rect2i(from_x, y, to_x - from_x + 1, 1))
	else:
		var top := a if _room_slots[a].y < _room_slots[b].y else b
		var bottom := b if top == a else a
		var x := _room_centers[top].x
		var from_y := _room_rects[top].end.y
		var to_y := _room_rects[bottom].position.y - 1
		for y in range(from_y, to_y + 1):
			_set_cell(Vector2i(x, y), Cell.FLOOR)
		_corridor_rects.append(Rect2i(x, from_y, 1, to_y - from_y + 1))


## Entrance is the room closest to the top-left corner, exit the closest to the
## bottom-right one.
func _set_endpoints() -> void:
	if _room_centers.is_empty():
		return
	var best_start := INF
	var best_end := -INF
	for i in range(_room_rects.size()):
		var slot := _room_slots[i]
		var score := slot.x + slot.y
		if score < best_start:
			best_start = score
			entrance_room = i
		if score > best_end:
			best_end = score
			exit_room = i
	entrance = _room_centers[entrance_room]
	exit = _room_centers[exit_room]


func _carve_rect(rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			_set_cell(Vector2i(x, y), Cell.FLOOR)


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


func _shuffle(cells: Array, rng: RandomNumberGenerator) -> void:
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var temp = cells[i]
		cells[i] = cells[j]
		cells[j] = temp
