extends CharacterBody2D
## Turn-based NPC: on its turn it spots the player, investigates prop alerts or
## patrols near its spawn room, then walks up to a few rooms towards its target.
## Movement is room based, like the player: one room per step, snapping to the
## center (GDD 5.8, P77).

enum AIState { PATROL, INVESTIGATE, CHASE }

@export var room_step_duration := 0.27
@export var vision_radius_cells := 5
@export var patrol_radius_rooms := 2
@export var debug_path := false

var spawn_room := -1
var current_room := -1
var target_room := -1
var room_path: Array[int] = []
var current_cell := Vector2i.ZERO
var state: AIState = AIState.PATROL
var sighting_registered := false
var facing := "down"
var step_tween: Tween = null
var _connected_props: Dictionary = {}

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	# Older copies of this scene lived in the player group; keep groups accurate.
	if is_in_group("player"):
		remove_from_group("player")
	add_to_group("npc")
	call_deferred("refresh_alert_connections")
	sprite.play("idle_" + facing)


## Places the NPC on the center of its spawn room after the grid is generated.
func set_spawn_room(room_index: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or room_index < 0 or room_index >= grid.room_count():
		return
	_cancel_step()
	spawn_room = room_index
	current_room = room_index
	current_cell = grid.get_room_center(room_index)
	global_position = grid.cell_to_world(current_cell)
	room_path.clear()
	target_room = -1
	state = AIState.PATROL
	sighting_registered = false
	velocity = Vector2.ZERO


## Kept for compatibility: spawns on the room that contains [param cell].
func set_spawn_cell(cell: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	var room_index := grid.room_at_cell(cell)
	if room_index >= 0:
		set_spawn_room(room_index)


## Keeps alert signals connected after props are regenerated for a new day.
func refresh_alert_connections() -> void:
	for prop in get_tree().get_nodes_in_group("interactive"):
		if prop.has_signal("alert_emitted") and not _connected_props.has(prop):
			prop.alert_emitted.connect(_on_alert_emitted)
			_connected_props[prop] = true
	for prop in _connected_props.keys():
		if not is_instance_valid(prop):
			_connected_props.erase(prop)


## Runs one NPC turn: observe, choose a route and walk up to [param max_steps].
func take_turn(max_steps: int = 3) -> void:
	if GameManager.grid == null or current_room < 0:
		return
	_update_awareness()
	_choose_target()
	var steps := 0
	while steps < max_steps and is_inside_tree():
		if room_path.is_empty():
			break
		var grid: CasinoGrid = GameManager.grid
		if grid == null:
			return
		var next_room: int = room_path[0]
		if next_room == current_room or not grid.is_room_connected(current_room, next_room):
			room_path.clear()
			break
		room_path.remove_at(0)
		await _step_to(next_room)
		steps += 1
	if not is_inside_tree():
		return
	_finish_turn()


## Updates the AI state from what the NPC can see at the start of its turn.
func _update_awareness() -> void:
	var grid: CasinoGrid = GameManager.grid
	var player_cell := grid.player_cell
	if player_cell != Vector2i(-1, -1) and _can_see(current_cell, player_cell):
		if not sighting_registered:
			_register_sighting(_manhattan(current_cell, player_cell))
			sighting_registered = true
		state = AIState.CHASE
		_set_target_room(grid.room_at_cell(player_cell))
	elif state == AIState.CHASE:
		# Lost the player: go back to patrolling from here.
		sighting_registered = false
		state = AIState.PATROL
		target_room = -1
		room_path.clear()


## Picks a target for this turn when the NPC has no route left.
func _choose_target() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	if state == AIState.CHASE:
		return
	if state == AIState.INVESTIGATE:
		if room_path.is_empty():
			state = AIState.PATROL
			target_room = -1
		return
	if not room_path.is_empty():
		return
	var candidates := _rooms_within(grid, spawn_room, patrol_radius_rooms)
	if candidates.is_empty():
		return
	var pick: int = candidates[randi_range(0, candidates.size() - 1)]
	if pick == current_room:
		return
	_set_target_room(pick)


## Rooms reachable from [param origin] within [param radius] room steps.
func _rooms_within(grid: CasinoGrid, origin: int, radius: int) -> Array[int]:
	var result: Array[int] = []
	if origin < 0:
		return result
	var visited: Dictionary = {origin: 0}
	var queue: Array[int] = [origin]
	while not queue.is_empty():
		var current: int = queue.pop_front()
		var steps := int(visited[current])
		if steps > 0:
			result.append(current)
		if steps >= radius:
			continue
		for neighbor in grid.get_room_neighbors(current):
			var next := int(neighbor)
			if visited.has(next):
				continue
			visited[next] = steps + 1
			queue.append(next)
	return result


func _on_alert_emitted(cell: Vector2i) -> void:
	if state == AIState.CHASE:
		return
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	var room_index := grid.room_at_cell(cell)
	if room_index < 0:
		return
	_set_target_room(room_index)
	state = AIState.INVESTIGATE


## Replaces the current route with the shortest room path to [param room_index].
func _set_target_room(room_index: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or room_index < 0:
		return
	if target_room == room_index and not room_path.is_empty():
		return
	target_room = room_index
	room_path = grid.find_room_path(current_room, room_index)
	if debug_path:
		print("Room path to %d: %d rooms" % [room_index, room_path.size()])


func _finish_turn() -> void:
	if state == AIState.INVESTIGATE and room_path.is_empty():
		state = AIState.PATROL
		target_room = -1


func _can_see(from: Vector2i, to: Vector2i) -> bool:
	var grid: CasinoGrid = GameManager.grid
	if _manhattan(from, to) > vision_radius_cells:
		return false
	return grid.has_line_of_sight(from, to)


func _register_sighting(distance: int) -> void:
	var id := StringName("spotted_d4plus")
	var weight := 0.0
	if distance <= 1:
		id = StringName("spotted_d1")
		weight = 1.0
	elif distance <= 3:
		id = StringName("spotted_d2_3")
		weight = 0.4
	RunManager.run_log.add_error(id, weight)
	if debug_path:
		print("Sighting %s at %d cells" % [id, distance])
	# TODO: P77/P78/P95 - S9/S10: error weight and capture rules are not confirmed.


## Animates one room step and waits for it to finish.
func _step_to(next_room: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	var next_cell := grid.get_room_center(next_room)
	facing = _direction_name(next_cell - current_cell)
	sprite.play("walk_" + facing)
	step_tween = create_tween()
	step_tween.tween_property(
		self, "global_position", grid.cell_to_world(next_cell), room_step_duration)
	await step_tween.finished
	step_tween = null
	if not is_inside_tree():
		return
	current_room = next_room
	current_cell = next_cell
	global_position = grid.cell_to_world(current_cell)
	sprite.play("idle_" + facing)


func _cancel_step() -> void:
	if step_tween != null and step_tween.is_valid():
		step_tween.kill()
	step_tween = null
	velocity = Vector2.ZERO


func _direction_name(direction: Vector2i) -> String:
	if absi(direction.x) >= absi(direction.y):
		return "right" if direction.x >= 0 else "left"
	return "down" if direction.y >= 0 else "up"


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
