class_name StalkerNpc
extends CharacterBody2D
## Turn-based NPC: on its turn it spots the player, investigates prop alerts or
## patrols near its spawn room, then walks up to a few rooms towards its target.
## Movement follows the same movement guides as the player: one slot centre per
## step, including guides inside a merged room. Vision, investigation and
## capture still use the room containing the current guide (GDD 5.8, P77, S49).
## Vision is measured in rooms (S41): the guard chases what it sees in its own
## room and investigates what it glimpses in the connected rooms next to it. On
## patrol it only looks ahead; once alerted it watches every connected room.
## Security rules (S28-S30): vision is checked after every step of the player
## and of each NPC; an NPC that was already chasing captures the player when it
## ends a step in the player's room or starts its turn there.

## Emitted when this NPC catches the player (GameManager ends the run).
signal player_captured(npc: Node2D)
## Emitted when this NPC spots the player and logs an error (SecurityOverlay).
signal player_spotted(npc: Node2D, error_id: StringName, weight: float)

enum AIState { PATROL, INVESTIGATE, CHASE }

@export var room_step_duration := 0.27
## Alerts further away than this many room steps are not heard (S42).
@export var hearing_radius_rooms := 2
## Room steps per turn while investigating or chasing (S47).
@export var alert_steps_per_turn := 2
@export var patrol_radius_rooms := 2
@export var debug_path := false

## How clearly the guard sees the player, from worst to best (S41).
enum Sight { NONE, ADJACENT_ROOM, SAME_ROOM }

var spawn_room := -1
var current_room := -1
var target_room := -1
## Guide cells to walk through, excluding the current one.
var guide_path: Array[Vector2i] = []
var current_cell := Vector2i.ZERO
var state: AIState = AIState.PATROL
## Best sighting already logged in this encounter, which lasts until the guard
## is back on patrol without seeing the player.
var _logged_sight: Sight = Sight.NONE
var facing := "down"
var step_tween: Tween = null
var _connected_props: Dictionary = {}
## True while this NPC is taking its turn (the overlay highlights it).
var is_acting := false
## Per-NPC generator seeded from the day seed, so patrols are reproducible.
var _rng := RandomNumberGenerator.new()
var _leaving := false
## Emitted when the current room step ends or is cut short by leaving the tree.
signal _step_finished

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	# Older copies of this scene lived in the player group; keep groups accurate.
	if is_in_group("player"):
		remove_from_group("player")
	add_to_group("npc")
	call_deferred("refresh_alert_connections")
	sprite.play("i_" + facing)


func _exit_tree() -> void:
	# A day rebuild can free the NPC mid-step; release the awaiting turn.
	_leaving = true
	if step_tween != null:
		_cancel_step()
		_step_finished.emit()


## Seeds the patrol choices; GameManager derives it from the day seed.
func set_rng_seed(value: int) -> void:
	_rng.seed = value


## Places the NPC on the center of its spawn room after the grid is generated.
func set_spawn_room(room_index: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or room_index < 0 or room_index >= grid.room_count():
		return
	_cancel_step()
	spawn_room = room_index
	current_room = room_index
	current_cell = grid.get_room_guide(room_index)
	global_position = grid.cell_to_world(current_cell)
	guide_path.clear()
	target_room = -1
	state = AIState.PATROL
	_logged_sight = Sight.NONE
	velocity = Vector2.ZERO
	# Start looking at a connected room, chosen from the day seed.
	var neighbors := grid.get_room_neighbors(room_index)
	if not neighbors.is_empty():
		facing = _direction_to_room(neighbors[_rng.randi_range(0, neighbors.size() - 1)])
		sprite.play("i_" + facing)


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
	is_acting = true
	await _run_turn(max_steps)
	is_acting = false


func _run_turn(max_steps: int) -> void:
	if GameManager.grid == null or current_room < 0 or _leaving:
		return
	check_player()
	if _is_capturing():
		_capture()
		return
	_choose_target()
	var steps := 0
	while steps < _step_budget(max_steps) and not _leaving:
		if guide_path.is_empty():
			break
		var grid: CasinoGrid = GameManager.grid
		if grid == null:
			return
		var next_cell: Vector2i = guide_path[0]
		if not grid.is_guide(next_cell):
			guide_path.clear()
			break
		guide_path.remove_at(0)
		var was_chasing := state == AIState.CHASE
		await _step_to(next_cell)
		if _leaving:
			return
		steps += 1
		check_player()
		if was_chasing and _is_capturing():
			_capture()
			return
	_finish_turn()


## Updates the AI state from what the NPC can see right now. Called at the start
## of its turn, after each of its steps and after each player step (S29).
func check_player() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or current_room < 0 or _leaving:
		return
	var player_cell := grid.player_cell
	if player_cell == Vector2i(-1, -1):
		return
	var player_room := grid.room_at_cell(player_cell)
	var sight := get_sight_of_room(player_room)
	if sight == Sight.NONE:
		if state == AIState.PATROL:
			_logged_sight = Sight.NONE
		if state == AIState.CHASE:
			# Lost sight: search the room the player was last seen heading to (S30).
			state = AIState.INVESTIGATE
			target_room = -1
			_set_target_room(player_room)
		return
	if sight > _logged_sight:
		_logged_sight = sight
		_register_sighting(sight)
	# A glimpse from the next room does not start a chase, so a guard can never
	# discover and capture the player in the same turn (S28, S41).
	if sight == Sight.SAME_ROOM:
		state = AIState.CHASE
	elif state != AIState.CHASE:
		state = AIState.INVESTIGATE
	_set_target_room(player_room)


## Rooms this guard sees right now: its own first, then the connected ones (only
## the one it is facing while on patrol). "Paso silencioso" leaves just its own
## room (S32, S41).
func get_watched_rooms() -> Array[int]:
	var result: Array[int] = []
	var grid: CasinoGrid = GameManager.grid
	if grid == null or current_room < 0:
		return result
	result.append(current_room)
	if GameManager.has_skill("paso_silencioso"):
		return result
	for neighbor in grid.get_room_neighbors(current_room):
		if state != AIState.PATROL or _direction_to_room(neighbor) == facing:
			result.append(neighbor)
	return result


## How well this guard sees [param room_index].
func get_sight_of_room(room_index: int) -> Sight:
	if room_index < 0:
		return Sight.NONE
	if room_index == current_room:
		return Sight.SAME_ROOM
	return Sight.ADJACENT_ROOM if get_watched_rooms().has(room_index) else Sight.NONE


## Alerted guards move slower than the player, so running away can work (S47).
func _step_budget(max_steps: int) -> int:
	return max_steps if state == AIState.PATROL else mini(max_steps, alert_steps_per_turn)


## True when this NPC is chasing and shares the player's room.
func _is_capturing() -> bool:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or state != AIState.CHASE:
		return false
	return grid.room_at_cell(grid.player_cell) == current_room


func _capture() -> void:
	# TODO: P78 - S28: capture rule is not confirmed by the team.
	print("[Security] Player captured by %s." % name)
	guide_path.clear()
	player_captured.emit(self)


## Picks a target for this turn when the NPC has no route left.
func _choose_target() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	if state == AIState.CHASE:
		return
	if state == AIState.INVESTIGATE:
		if guide_path.is_empty():
			state = AIState.PATROL
			target_room = -1
		return
	if not guide_path.is_empty():
		return
	var candidates := _rooms_within(grid, spawn_room, patrol_radius_rooms)
	if candidates.is_empty():
		return
	var pick: int = candidates[_rng.randi_range(0, candidates.size() - 1)]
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
	var grid: CasinoGrid = GameManager.grid
	if grid != null:
		hear_alert(grid.room_at_cell(cell))


## Sends this guard to [param room_index] if the alert is close enough (S42).
## TODO: noise rules are not confirmed (P79 / S42).
func hear_alert(room_index: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if state == AIState.CHASE or grid == null or room_index < 0:
		return
	if room_index != current_room:
		var steps := grid.find_room_path(current_room, room_index).size()
		if steps == 0 or steps > hearing_radius_rooms:
			return
	investigate(room_index)


## Walks to [param room_index] to search it, whatever the distance.
func investigate(room_index: int) -> void:
	_set_target_room(room_index)
	state = AIState.INVESTIGATE


## Replaces the current route with the shortest guide path into [param room_index].
func _set_target_room(room_index: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or room_index < 0:
		return
	if target_room == room_index and not guide_path.is_empty():
		return
	target_room = room_index
	var target_cell := grid.get_room_guide_near(room_index, current_cell)
	if target_cell == Vector2i(-1, -1):
		return
	guide_path = grid.find_guide_path(current_cell, target_cell)
	if debug_path:
		print("Guide path to room %d: %d steps" % [room_index, guide_path.size()])


func _finish_turn() -> void:
	if state == AIState.INVESTIGATE and guide_path.is_empty():
		state = AIState.PATROL
		target_room = -1


## Logs an error whose weight depends on how close the sighting is.
## TODO: P77/P95 - S9/S41: error weights are not confirmed.
func _register_sighting(sight: Sight) -> void:
	var id := &"spotted_same_room"
	var weight := 1.0
	if sight == Sight.ADJACENT_ROOM:
		id = &"spotted_next_room"
		weight = 0.4
	RunManager.run_log.add_error(id, weight)
	player_spotted.emit(self, id, weight)
	print("[Security] %s spotted the player (%s)." % [name, id])


## Animates one guide step and waits for it to finish.
func _step_to(next_cell: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	facing = _direction_name(next_cell - current_cell)
	sprite.play("w_" + facing)
	step_tween = create_tween()
	step_tween.tween_property(
		self, "global_position", grid.cell_to_world(next_cell), room_step_duration)
	step_tween.finished.connect(func() -> void: _step_finished.emit())
	await _step_finished
	step_tween = null
	if _leaving:
		return
	current_room = grid.room_at_cell(next_cell)
	current_cell = next_cell
	global_position = grid.cell_to_world(current_cell)
	sprite.play("i_" + facing)


func _cancel_step() -> void:
	if step_tween != null and step_tween.is_valid():
		step_tween.kill()
	step_tween = null
	velocity = Vector2.ZERO


func _direction_to_room(room_index: int) -> String:
	return _direction_name(GameManager.grid.get_room_center(room_index) - current_cell)


func _direction_name(direction: Vector2i) -> String:
	if absi(direction.x) >= absi(direction.y):
		return "right" if direction.x >= 0 else "left"
	return "down" if direction.y >= 0 else "up"
