class_name CasinoGrid
extends RefCounted
## Logical square grid shared by the player, props and NPCs.
## Rooms are generated procedurally and connected with corridors (GDD 7.1).

const CELL_SIZE := 16
const INF := 1 << 28

## Room interior size range, excluding walls (GDD 7.1, map preset).
const ROOM_MIN := 7
const ROOM_MAX := 20

## The preset draws a four-tile-tall back wall (pattern 1) above every room.
const TOP_WALL_HEIGHT := 4
const BOTTOM_WALL_HEIGHT := 1

## Corridors and door openings are two cells wide, like the map preset.
const CORRIDOR_WIDTH := 2

## Minimum free cells between two room walls (map preset style).
const ROOM_GAP := 2

## Blank space kept around the generated block of rooms.
const OUTER_MARGIN := 2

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
var _room_slots: Array[Vector2i] = []
var _corridor_rects: Array[Rect2i] = []


## Builds a new grid from [param seed] with square [param size].
## [param room_budget] overrides the automatic room count; 0 keeps the old rule.
func generate(seed_value: int, size: int, room_budget: int = 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	width = maxi(size, 40)
	height = width
	cells.clear()
	cells.resize(width * height)
	cells.fill(Cell.WALL)
	prop_cells.clear()
	player_cell = Vector2i(-1, -1)
	_room_rects.clear()
	_room_centers.clear()
	_room_slots.clear()
	_corridor_rects.clear()
	var layout := _plan_layout(room_budget)
	_place_rooms(rng, layout)
	_connect_rooms(rng)
	_set_endpoints()


## Chooses the slot grid (columns, rows and maximum room side) that best fits
## [param room_budget] rooms inside the current map, following the preset.
func _plan_layout(room_budget: int) -> Dictionary:
	var target := room_budget if room_budget > 0 else clampi(width / 7, 3, 6)
	var best: Dictionary = {}
	var best_room := -INF
	var best_balance := INF
	for cols in range(1, target + 1):
		var rows := ceili(float(target) / float(cols))
		var room_w := (width - OUTER_MARGIN * 2 - (cols - 1) * ROOM_GAP) / cols - 2
		var room_h := (height - OUTER_MARGIN * 2 - (rows - 1) * ROOM_GAP) / rows \
			- TOP_WALL_HEIGHT - BOTTOM_WALL_HEIGHT
		var room_side := mini(ROOM_MAX, mini(room_w, room_h))
		var balance := absi(cols - rows)
		if room_side > best_room or (room_side == best_room and balance < best_balance):
			best_room = room_side
			best_balance = balance
			best = {
				"cols": cols,
				"rows": rows,
				"room": maxi(room_side, ROOM_MIN),
				"target": target,
			}
	if best.is_empty():
		best = {"cols": 1, "rows": target, "room": ROOM_MIN, "target": target}
	return best


func _place_rooms(rng: RandomNumberGenerator, layout: Dictionary) -> void:
	var cols: int = int(layout["cols"])
	var rows: int = int(layout["rows"])
	var room_max: int = int(layout["room"])
	var target: int = int(layout["target"])
	var slot_w := room_max + 2
	var slot_h := room_max + TOP_WALL_HEIGHT + BOTTOM_WALL_HEIGHT
	var grid_w := cols * slot_w + (cols - 1) * ROOM_GAP
	var grid_h := rows * slot_h + (rows - 1) * ROOM_GAP
	var origin_x := (width - grid_w) / 2
	var origin_y := (height - grid_h) / 2
	for slot in _choose_slots(rng, cols, rows, target):
		var slot_x := origin_x + slot.x * (slot_w + ROOM_GAP)
		var slot_y := origin_y + slot.y * (slot_h + ROOM_GAP)
		var side := rng.randi_range(ROOM_MIN, room_max)
		var roll := rng.randf()
		if roll < 0.25:
			side = room_max
		elif roll < 0.4:
			side = ROOM_MIN
		var center := Vector2i(
			slot_x + 1 + room_max / 2,
			slot_y + TOP_WALL_HEIGHT + room_max / 2)
		var rect := Rect2i(center.x - side / 2, center.y - side / 2, side, side)
		_carve_rect(rect)
		_room_rects.append(rect)
		_room_centers.append(center)
		_room_slots.append(slot)


## Picks [param target] connected slots so every room can reach the others
## through the shared corridors.
func _choose_slots(rng: RandomNumberGenerator, cols: int, rows: int, target: int) -> Array[Vector2i]:
	var all_slots: Array[Vector2i] = []
	for y in range(rows):
		for x in range(cols):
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
				if next.x < 0 or next.y < 0 or next.x >= cols or next.y >= rows:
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
	# A few extra doors between rooms that already share a side.
	for a in range(count):
		for b in range(a + 1, count):
			var key := Vector2i(mini(a, b), maxi(a, b))
			if edges.has(key) or degrees[a] >= 4 or degrees[b] >= 4:
				continue
			if not _are_slots_adjacent(_room_slots[a], _room_slots[b]):
				continue
			if rng.randf() < 0.25:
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


func _are_slots_adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1


## Carves a straight two-cell corridor through the wall shared by two rooms.
func _carve_corridor(a: int, b: int) -> void:
	var slot_a: Vector2i = _room_slots[a]
	var slot_b: Vector2i = _room_slots[b]
	if slot_a.y == slot_b.y:
		var left := a if slot_a.x < slot_b.x else b
		var right := b if left == a else a
		var dy := _room_centers[left].y - CORRIDOR_WIDTH / 2
		var from_x := _room_rects[left].end.x
		var to_x := _room_rects[right].position.x - 1
		for x in range(from_x, to_x + 1):
			for d in range(CORRIDOR_WIDTH):
				_set_cell(Vector2i(x, dy + d), Cell.FLOOR)
		_corridor_rects.append(
			Rect2i(from_x, dy, to_x - from_x + 1, CORRIDOR_WIDTH))
	else:
		var top := a if slot_a.y < slot_b.y else b
		var bottom := b if top == a else a
		var dx := _room_centers[top].x - CORRIDOR_WIDTH / 2
		var from_y := _room_rects[top].end.y
		var to_y := _room_rects[bottom].position.y - 1
		for y in range(from_y, to_y + 1):
			for d in range(CORRIDOR_WIDTH):
				_set_cell(Vector2i(dx + d, y), Cell.FLOOR)
		_corridor_rects.append(
			Rect2i(dx, from_y, CORRIDOR_WIDTH, to_y - from_y + 1))


## Entrance is the top-left room, exit the bottom-right one.
func _set_endpoints() -> void:
	if _room_centers.is_empty():
		return
	var entrance_index := 0
	var exit_index := 0
	var best_start := INF
	var best_end := -INF
	for i in range(_room_rects.size()):
		var rect := _room_rects[i]
		var start_score := rect.position.x + rect.position.y
		var end_score := rect.end.x + rect.end.y
		if start_score < best_start:
			best_start = start_score
			entrance_index = i
		if end_score > best_end:
			best_end = end_score
			exit_index = i
	entrance = _room_centers[entrance_index]
	exit = _room_centers[exit_index]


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
