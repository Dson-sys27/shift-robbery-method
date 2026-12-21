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
## All board slots occupied by each room (supports merged multi-slot rooms, S40).
var _room_slot_groups: Array = []
## Slot -> room index lookup.
var _slot_to_room: Dictionary = {}
## Movement guide cell (slot centre) for every occupied slot (S49).
var _slot_guides: Dictionary = {}
## Reverse lookup from guide cell to board slot.
var _guide_to_slot: Dictionary = {}
## Slots joined by a carved corridor, stored in both directions.
var _slot_links: Dictionary = {}
## Zone data, one entry per occupied slot (S50).
var _zone_slots: Array[Vector2i] = []
var _zone_rects: Array[Rect2i] = []
var _zone_neighbors: Array = []
var entrance_zone := 0
var exit_zone := 0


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
	_build_zones()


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
	_room_slot_groups.clear()
	_slot_to_room.clear()
	_slot_guides.clear()
	_guide_to_slot.clear()
	_slot_links.clear()
	_zone_slots.clear()
	_zone_rects.clear()
	_zone_neighbors.clear()
	entrance_zone = 0
	exit_zone = 0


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


## Carves room interiors. Supports 1x1, 2x1/1x2 and 3x1/1x3 room types
## inspired by the casino.tscn board example (S40).
## TODO: exact room shapes and merge rules still need design confirmation (S40).
func _place_rooms(chosen: Array[Vector2i]) -> void:
	var taken: Dictionary = {}
	for slot in chosen:
		taken[slot] = true
	var used: Dictionary = {}
	# Prefer larger room types first so the example's big rooms appear.
	var shapes: Array[Vector2i] = [Vector2i(3, 1), Vector2i(1, 3), Vector2i(2, 1), Vector2i(1, 2), Vector2i(1, 1)]
	for slot in chosen:
		if used.has(slot):
			continue
		var shape := Vector2i(1, 1)
		for candidate in shapes:
			if _can_place_shape(slot, candidate, taken, used):
				# Keep some singles so the map stays varied.
				if candidate == Vector2i(1, 1) or _shape_roll(slot, candidate):
					shape = candidate
					break
		# fallback to 1x1
		if not _can_place_shape(slot, shape, taken, used):
			shape = Vector2i(1, 1)
		var slots_in_room: Array[Vector2i] = []
		for dy in range(shape.y):
			for dx in range(shape.x):
				var s: Vector2i = slot + Vector2i(dx, dy)
				slots_in_room.append(s)
				used[s] = true
		_carve_room_shape(slot, shape, slots_in_room)


func _shape_roll(slot: Vector2i, shape: Vector2i) -> bool:
	# Deterministic variety based on slot position/size.
	var n := absi(slot.x * 31 + slot.y * 17 + shape.x * 7 + shape.y * 13)
	return n % 100 < 45


func _can_place_shape(origin: Vector2i, shape: Vector2i, taken: Dictionary, used: Dictionary) -> bool:
	for dy in range(shape.y):
		for dx in range(shape.x):
			var s: Vector2i = origin + Vector2i(dx, dy)
			if not taken.has(s) or used.has(s):
				return false
	return true


func _carve_room_shape(origin: Vector2i, shape: Vector2i, slots_in_room: Array[Vector2i]) -> void:
	var base := _board_origin + Vector2i(origin.x * SLOT_PITCH, origin.y * SLOT_PITCH)
	var last := origin + Vector2i(shape.x - 1, shape.y - 1)
	var base_last := _board_origin + Vector2i(last.x * SLOT_PITCH, last.y * SLOT_PITCH)
	var interior_pos := base + Vector2i(WALL_SIDE, WALL_BACK)
	var interior_end := base_last + Vector2i(WALL_SIDE + ROOM_INNER, WALL_BACK + ROOM_INNER)
	var interior := Rect2i(interior_pos, interior_end - interior_pos)
	_carve_rect(interior)
	_room_rects.append(interior)
	_room_centers.append(interior.position + interior.size / 2)
	_room_slots.append(origin) # representative slot (kept for endpoint scoring)
	_room_slot_groups.append(slots_in_room)
	_room_neighbors.append([])
	# One movement guide per occupied slot, including merged rooms (S49).
	# TODO: S49 - guides are logical slot centres only; never paint them as tiles.
	var room_index := _room_rects.size() - 1
	for slot in slots_in_room:
		_slot_to_room[slot] = room_index
		var slot_base := _board_origin + Vector2i(slot.x * SLOT_PITCH, slot.y * SLOT_PITCH)
		var guide := slot_base + Vector2i(WALL_SIDE + ROOM_INNER / 2, WALL_BACK + ROOM_INNER / 2)
		_slot_guides[slot] = guide
		_guide_to_slot[guide] = slot


## Rooms generated on this grid, used to place props against their back wall.
func get_rooms() -> Array[Rect2i]:
	return _room_rects.duplicate()


## Centers of the generated rooms, kept for room geometry and prop placement.
func get_room_centers() -> Array[Vector2i]:
	return _room_centers.duplicate()


## Corridor segments carved between rooms, used to draw their walls.
func get_corridor_rects() -> Array[Rect2i]:
	return _corridor_rects.duplicate()


## Board slots occupied by rooms, used to derive room adjacency.
func get_room_slots() -> Array[Vector2i]:
	return _room_slots.duplicate()


## All board slots occupied by [param room_index] (merged rooms occupy several).
func get_room_slot_group(room_index: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if room_index < 0 or room_index >= _room_slot_groups.size():
		return result
	for s in _room_slot_groups[room_index]:
		result.append(s)
	return result


## Movement guide cell of [param slot], or (-1,-1) when the slot is unused.
func get_slot_guide(slot: Vector2i) -> Vector2i:
	return _slot_guides.get(slot, Vector2i(-1, -1))


## First guide cell of [param room_index], used as its spawn point.
func get_room_guide(room_index: int) -> Vector2i:
	if room_index < 0 or room_index >= _room_slots.size():
		return Vector2i(-1, -1)
	return get_slot_guide(_room_slots[room_index])


## Every movement guide, one per occupied slot (S49).
func get_guides() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for guide in _slot_guides.values():
		result.append(guide)
	return result


## True when [param cell] is a movement guide.
func is_guide(cell: Vector2i) -> bool:
	return _guide_to_slot.has(cell)


## Adjacent guide cell in [param direction], or (-1,-1) when blocked.
## Guides linked inside a merged room and across carved corridors are connected (S49).
func get_next_guide(cell: Vector2i, direction: Vector2i) -> Vector2i:
	var slot: Vector2i = _guide_to_slot.get(cell, Vector2i(-1, -1))
	if slot == Vector2i(-1, -1):
		return Vector2i(-1, -1)
	var next_slot := slot + direction
	if not _slot_guides.has(next_slot):
		return Vector2i(-1, -1)
	var same_room: bool = int(_slot_to_room.get(next_slot, -1)) == int(_slot_to_room.get(slot, -1))
	if not same_room and not _slot_links.get(slot, []).has(next_slot):
		return Vector2i(-1, -1)
	return _slot_guides[next_slot]


# --- Zones: the unit of movement, sight, noise and capture (S50) ---
# A zone is the stretch of a room around one movement guide. A 1x1 room is a
# single zone and a merged room has one zone per slot.

func zone_count() -> int:
	return _zone_slots.size()


## Zone that contains [param cell], or -1 outside of every room.
func zone_at_cell(cell: Vector2i) -> int:
	for i in range(_zone_rects.size()):
		if _zone_rects[i].has_point(cell):
			return i
	return -1


func zone_at_world(pos: Vector2) -> int:
	return zone_at_cell(world_to_cell(pos))


## Movement guide of zone [param index]: where actors stand.
func get_zone_center(index: int) -> Vector2i:
	if index < 0 or index >= _zone_slots.size():
		return Vector2i(-1, -1)
	return get_slot_guide(_zone_slots[index])


func get_zone_rect(index: int) -> Rect2i:
	if index < 0 or index >= _zone_rects.size():
		return Rect2i()
	return _zone_rects[index]


func get_zone_cells(index: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var rect := get_zone_rect(index)
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			result.append(Vector2i(x, y))
	return result


## Room that zone [param index] belongs to.
func get_zone_room(index: int) -> int:
	if index < 0 or index >= _zone_slots.size():
		return -1
	return int(_slot_to_room[_zone_slots[index]])


## Every zone of room [param room_index].
func get_room_zones(room_index: int) -> Array[int]:
	var result: Array[int] = []
	for i in range(zone_count()):
		if get_zone_room(i) == room_index:
			result.append(i)
	return result


## True when zone [param index] is part of the entrance or the exit room.
func is_endpoint_zone(index: int) -> bool:
	return get_zone_room(index) in [entrance_room, exit_room]


## Zones one step away: next to it in the same room or through a corridor.
func get_zone_neighbors(index: int) -> Array[int]:
	var result: Array[int] = []
	if index >= 0 and index < _zone_neighbors.size():
		result.assign(_zone_neighbors[index])
	return result


func is_zone_connected(a: int, b: int) -> bool:
	return get_zone_neighbors(a).has(b)


## Zones to walk through from [param from_zone] to [param to_zone], excluding the
## start and including the goal. Empty when unreachable.
func find_zone_path(from_zone: int, to_zone: int) -> Array[int]:
	var path: Array[int] = []
	if from_zone < 0 or to_zone < 0 or from_zone == to_zone:
		return path
	var came_from: Dictionary = {from_zone: from_zone}
	var queue: Array[int] = [from_zone]
	while not queue.is_empty():
		var current: int = queue.pop_front()
		if current == to_zone:
			while current != from_zone:
				path.push_front(current)
				current = int(came_from[current])
			return path
		for neighbor in get_zone_neighbors(current):
			if not came_from.has(neighbor):
				came_from[neighbor] = current
				queue.append(neighbor)
	return path


## Builds the zones once the rooms and corridors exist.
func _build_zones() -> void:
	var slot_to_zone: Dictionary = {}
	for slot: Vector2i in _slot_guides:
		slot_to_zone[slot] = _zone_slots.size()
		_zone_slots.append(slot)
		# One board slot around the guide, clipped to the room interior.
		var area := Rect2i(_slot_guides[slot] - Vector2i.ONE * (SLOT_PITCH / 2),
			Vector2i.ONE * SLOT_PITCH)
		_zone_rects.append(area.intersection(_room_rects[int(_slot_to_room[slot])]))
	for slot in _zone_slots:
		var neighbors: Array[int] = []
		for direction: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if get_next_guide(_slot_guides[slot], direction) != Vector2i(-1, -1):
				neighbors.append(int(slot_to_zone[slot + direction]))
		_zone_neighbors.append(neighbors)
	entrance_zone = zone_at_cell(entrance)
	exit_zone = zone_at_cell(exit)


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
## Works with merged multi-slot rooms by checking every occupied slot.
func get_room_neighbor(index: int, direction: Vector2i) -> int:
	if index < 0 or index >= _room_slot_groups.size():
		return -1
	for slot in _room_slot_groups[index]:
		var next: Vector2i = slot + direction
		var other = _slot_to_room.get(next, -1)
		if int(other) != -1 and int(other) != index and is_room_connected(index, int(other)):
			return int(other)
	return -1


func get_room_direction(from_room: int, to_room: int) -> Vector2i:
	for dir in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		if get_room_neighbor(from_room, dir) == to_room:
			return dir
	return Vector2i.ZERO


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
	# Slot->room lookup is already built while carving the rooms.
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
	# Pass 1: reduce dead ends by linking degree<=1 rooms to a touching neighbor (S61).
	var room_order: Array[int] = []
	for i in range(count):
		room_order.append(i)
	_shuffle(room_order, rng)
	for a in room_order:
		if degrees[a] > 1:
			continue
		var best_b := -1
		var best_deg := INF
		for b in range(count):
			if a == b:
				continue
			var key := Vector2i(mini(a, b), maxi(a, b))
			if edges.has(key) or degrees[b] >= 4:
				continue
			if _adjacent_slot_contact(a, b).is_empty():
				continue
			if degrees[b] < best_deg:
				best_deg = degrees[b]
				best_b = b
		if best_b >= 0:
			_register_edge(a, best_b, edges, degrees)
	# Pass 2: extra flanking loops across ALL touching sides, including merged rooms (S61).
	for a in range(count):
		for b in range(a + 1, count):
			var key := Vector2i(mini(a, b), maxi(a, b))
			if edges.has(key) or degrees[a] >= 4 or degrees[b] >= 4:
				continue
			if _adjacent_slot_contact(a, b).is_empty():
				continue
			if rng.randf() < 0.60:
				_register_edge(a, b, edges, degrees)
	for key in edges.keys():
		_carve_corridor(int(key.x), int(key.y))


func _add_frontier(room: int, visited: Dictionary, frontier: Array[Vector2i],
		edges: Dictionary) -> void:
	for other in range(_room_slots.size()):
		if visited.has(other):
			continue
		var contact := _adjacent_slot_contact(room, other)
		if contact.is_empty():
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


func _link_slots(a: Vector2i, b: Vector2i) -> void:
	if not _slot_links.has(a):
		_slot_links[a] = []
	if not _slot_links.has(b):
		_slot_links[b] = []
	if not _slot_links[a].has(b):
		_slot_links[a].append(b)
	if not _slot_links[b].has(a):
		_slot_links[b].append(a)


## Returns one representative pair of adjacent slots [from, to] between rooms,
## or an empty array when the rooms do not touch.
func _adjacent_slot_contact(a: int, b: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for sa in _room_slot_groups[a]:
		for dir in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var sb: Vector2i = sa + dir
			if int(_slot_to_room.get(sb, -1)) == b:
				result.append(sa)
				result.append(sb)
				return result
	return result


## Carves a straight one-cell corridor between adjacent room sides.
func _carve_corridor(a: int, b: int) -> void:
	var contact := _adjacent_slot_contact(a, b)
	if contact.is_empty():
		return
	var sa: Vector2i = contact[0]
	var sb: Vector2i = contact[1]
	_link_slots(sa, sb)
	if sa.y == sb.y:
		var left_room := a if sa.x < sb.x else b
		var right_room := b if left_room == a else a
		var left_slot: Vector2i = sa if sa.x < sb.x else sb
		var right_slot: Vector2i = sb if sa.x < sb.x else sa
		var base_left := _board_origin + Vector2i(left_slot.x * SLOT_PITCH, left_slot.y * SLOT_PITCH)
		var base_right := _board_origin + Vector2i(right_slot.x * SLOT_PITCH, right_slot.y * SLOT_PITCH)
		var y := base_left.y + WALL_BACK + ROOM_INNER / 2
		# Clamp y to the shared overlap of both room interiors.
		var y0 := maxi(_room_rects[left_room].position.y, _room_rects[right_room].position.y)
		var y1 := mini(_room_rects[left_room].end.y - 1, _room_rects[right_room].end.y - 1)
		y = clampi(y, y0, y1)
		var from_x := base_left.x + WALL_SIDE + ROOM_INNER
		var to_x := base_right.x + WALL_SIDE - 1
		for x in range(from_x, to_x + 1):
			_set_cell(Vector2i(x, y), Cell.FLOOR)
		_corridor_rects.append(Rect2i(from_x, y, to_x - from_x + 1, 1))
	else:
		var top_room := a if sa.y < sb.y else b
		var bottom_room := b if top_room == a else a
		var top_slot: Vector2i = sa if sa.y < sb.y else sb
		var bottom_slot: Vector2i = sb if sa.y < sb.y else sa
		var base_top := _board_origin + Vector2i(top_slot.x * SLOT_PITCH, top_slot.y * SLOT_PITCH)
		var base_bottom := _board_origin + Vector2i(bottom_slot.x * SLOT_PITCH, bottom_slot.y * SLOT_PITCH)
		var x := base_top.x + WALL_SIDE + ROOM_INNER / 2
		var x0 := maxi(_room_rects[top_room].position.x, _room_rects[bottom_room].position.x)
		var x1 := mini(_room_rects[top_room].end.x - 1, _room_rects[bottom_room].end.x - 1)
		x = clampi(x, x0, x1)
		var from_y := base_top.y + WALL_BACK + ROOM_INNER
		var to_y := base_bottom.y + WALL_BACK - 1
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
	entrance = get_room_guide(entrance_room)
	exit = get_room_guide(exit_room)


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
