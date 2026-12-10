extends CharacterBody2D
## Prototype NPC: patrols near its spawn room, investigates prop alerts and
## chases the player when it can see them. Movement is room based, like the
## player: one room per [member step_interval] seconds, snapping to the center.

enum AIState { PATROL, INVESTIGATE, CHASE, RECHECK }

@export var step_interval := 0.5
@export var room_step_duration := 0.18
@export var vision_radius_cells := 5
@export var patrol_radius_rooms := 2
@export var reaction_delay := 0.25
@export var recheck_interval := 0.5
@export var patrol_wait_time := 0.8
@export var debug_path := false

var spawn_room := -1
var current_room := -1
var target_room := -1
var room_path: Array[int] = []
var current_cell := Vector2i.ZERO
var state: AIState = AIState.PATROL
var state_timer := 0.0
var patrol_timer := 0.0
var step_timer := 0.0
var is_stepping := false
var sighting_registered := false
var facing := "down"
var step_tween: Tween = null
var _connected_props: Dictionary = {}

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	# The prototype scene had this NPC in the player group; keep groups accurate.
	if is_in_group("player"):
		remove_from_group("player")
	add_to_group("npc")
	call_deferred("refresh_alert_connections")
	step_timer = step_interval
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
	patrol_timer = 0.0
	step_timer = step_interval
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


func _physics_process(delta: float) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return

	var seen := false
	var distance := -1
	var player_cell := grid.player_cell
	if player_cell != Vector2i(-1, -1) and _can_see(current_cell, player_cell):
		seen = true
		distance = _manhattan(current_cell, player_cell)

	if seen:
		if not sighting_registered:
			_register_sighting(distance)
			sighting_registered = true
		state = AIState.CHASE
		_set_target_room(grid.room_at_cell(player_cell))
	else:
		if state == AIState.CHASE:
			state = AIState.RECHECK
			state_timer = recheck_interval

	match state:
		AIState.PATROL:
			_patrol(delta)
		AIState.INVESTIGATE:
			_investigate()
		AIState.CHASE:
			pass
		AIState.RECHECK:
			_recheck(delta)

	_advance_step(delta)
	_update_animation()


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


## Replaces the current route with the shortest room path to [param room_index].
func _set_target_room(room_index: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or room_index < 0:
		return
	if target_room == room_index:
		return
	target_room = room_index
	room_path = grid.find_room_path(current_room, room_index)
	if debug_path:
		print("Room path to %d: %d rooms" % [room_index, room_path.size()])


func _patrol(delta: float) -> void:
	if not room_path.is_empty():
		return
	patrol_timer -= delta
	if patrol_timer > 0.0:
		return
	patrol_timer = patrol_wait_time
	var grid: CasinoGrid = GameManager.grid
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


func _investigate() -> void:
	if room_path.is_empty():
		state = AIState.RECHECK
		state_timer = recheck_interval


func _recheck(delta: float) -> void:
	state_timer -= delta
	if state_timer > 0.0:
		return
	sighting_registered = false
	target_room = -1
	room_path.clear()
	state = AIState.PATROL
	patrol_timer = 0.0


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


## Spends one tick of [member step_interval] and starts the next room step.
## The timer keeps running during the step tween so rooms advance every interval.
func _advance_step(delta: float) -> void:
	step_timer -= delta
	if is_stepping or step_timer > 0.0 or room_path.is_empty():
		return
	var grid: CasinoGrid = GameManager.grid
	var next_room: int = room_path[0]
	if next_room == current_room or not grid.is_room_connected(current_room, next_room):
		room_path.clear()
		return
	room_path.remove_at(0)
	_start_step(next_room)


func _start_step(next_room: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	var next_cell := grid.get_room_center(next_room)
	var delta_cell := next_cell - current_cell
	facing = _direction_name(delta_cell)
	sprite.play("walk_" + facing)
	is_stepping = true
	step_timer = step_interval
	step_tween = create_tween()
	step_tween.tween_property(
		self, "global_position", grid.cell_to_world(next_cell), room_step_duration)
	step_tween.tween_callback(_finish_step.bind(next_room))


func _finish_step(next_room: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	current_room = next_room
	current_cell = grid.get_room_center(next_room)
	global_position = grid.cell_to_world(current_cell)
	is_stepping = false
	step_tween = null
	sprite.play("idle_" + facing)


func _cancel_step() -> void:
	if step_tween != null and step_tween.is_valid():
		step_tween.kill()
	step_tween = null
	is_stepping = false
	velocity = Vector2.ZERO


func _update_animation() -> void:
	if is_stepping:
		return
	sprite.play("idle_" + facing)


func _direction_name(direction: Vector2i) -> String:
	if absi(direction.x) >= absi(direction.y):
		return "right" if direction.x >= 0 else "left"
	return "down" if direction.y >= 0 else "up"


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
