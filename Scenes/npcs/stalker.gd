class_name StalkerNpc
extends CharacterBody2D
## Turn-based NPC: on its turn it spots the player, investigates prop alerts or
## patrols near its spawn room, then walks up to a few rooms towards its target.
## Movement follows the same movement guides as the player: one slot centre per
## step, including guides inside a merged room. Vision, investigation and
## capture still use the room containing the current guide (GDD 5.8, P77, S41).
## Security rules (S28-S30): vision is checked after every step of the player
## and of each NPC; an NPC that was already chasing captures the player when it
## ends a step in the player's room or starts its turn there.

## Emitted when this NPC catches the player (GameManager ends the run).
signal player_captured(npc: Node2D)
## Emitted when this NPC spots the player and logs an error (SecurityOverlay).
signal player_spotted(npc: Node2D, error_id: StringName, weight: float)

enum AIState { PATROL, INVESTIGATE, CHASE }

@export var room_step_duration := 0.27
@export var vision_radius_cells := 5
@export var patrol_radius_rooms := 2
@export var debug_path := false

var spawn_room := -1
var current_room := -1
var target_room := -1
## Guide cells to walk through, excluding the current one.
var guide_path: Array[Vector2i] = []
var current_cell := Vector2i.ZERO
var state: AIState = AIState.PATROL
var sighting_registered := false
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
	while steps < max_steps and not _leaving:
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
	if _can_see(current_cell, player_cell):
		if not sighting_registered:
			_register_sighting(_manhattan(current_cell, player_cell))
			sighting_registered = true
		state = AIState.CHASE
		_set_target_room(player_room)
	elif state == AIState.CHASE:
		# Lost sight: search the room the player was last seen heading to (S30).
		sighting_registered = false
		state = AIState.INVESTIGATE
		target_room = -1
		_set_target_room(player_room)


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


func _can_see(from: Vector2i, to: Vector2i) -> bool:
	var grid: CasinoGrid = GameManager.grid
	var radius := vision_radius_cells
	# "Paso silencioso" shortens guard sight for one day (S32).
	if GameManager.has_skill("paso_silencioso"):
		radius = maxi(radius - 1, 0)
	if _manhattan(from, to) > radius:
		return false
	return grid.has_line_of_sight(from, to)


func _register_sighting(distance: int) -> void:
	if distance > 3:
		# Warning only (S10): no zero-weight entry in the run log.
		if debug_path:
			print("Sighting warning at %d cells" % distance)
		return
	var id := StringName("spotted_d1")
	var weight := 1.0
	if distance > 1:
		id = StringName("spotted_d2_3")
		weight = 0.4
	RunManager.run_log.add_error(id, weight)
	player_spotted.emit(self, id, weight)
	print("[Security] %s spotted the player (%s)." % [name, id])
	# TODO: P77/P78/P95 - S9/S10: error weight and capture rules are not confirmed.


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


func _direction_name(direction: Vector2i) -> String:
	if absi(direction.x) >= absi(direction.y):
		return "right" if direction.x >= 0 else "left"
	return "down" if direction.y >= 0 else "up"


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
