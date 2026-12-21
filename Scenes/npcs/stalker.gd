class_name StalkerNpc
extends CharacterBody2D
## Turn-based NPC: on its turn it spots the player, investigates prop alerts or
## patrols near its spawn zone, then walks up to a few zones towards its target.
## Movement is zone based, like the player: one zone (the stretch of a room
## around a movement guide) per step (GDD 5.8, P77, S49, S50).
## Vision is measured in zones (S41, S50): the guard chases what it sees in its own
## zone and investigates what it glimpses in the connected zones next to it. On
## patrol it only looks ahead; once alerted it watches every connected zone.
## Security rules (S28-S30): vision is checked after every step of the player
## and of each NPC; an NPC that was already chasing captures the player when it
## ends a step in the player's zone or starts its turn there.

## Emitted when this NPC catches the player (GameManager ends the run).
signal player_captured(npc: Node2D)
## Emitted when this NPC spots the player and logs an error (SecurityOverlay).
signal player_spotted(npc: Node2D, error_id: StringName, weight: float)

enum AIState { PATROL, INVESTIGATE, CHASE }

@export var zone_step_duration := 0.27
## Alerts further away than this many zone steps are not heard (S42).
@export var hearing_radius_zones := 2
## Room steps per turn while investigating or chasing (S47).
@export var alert_steps_per_turn := 2
@export var patrol_radius_zones := 2
@export var debug_path := false

## How clearly the guard sees the player, from worst to best (S41).
enum Sight { NONE, ADJACENT_ZONE, SAME_ZONE }

var spawn_zone := -1
var current_zone := -1
var target_zone := -1
var zone_path: Array[int] = []
var current_cell := Vector2i.ZERO
var state: AIState = AIState.PATROL
## Best sighting already logged in this encounter, which lasts until the guard
## is back on patrol without seeing the player.
var _logged_sight: Sight = Sight.NONE
var facing := "down"
var stun_rounds_left := 0
var step_tween: Tween = null
var _connected_props: Dictionary = {}
## True while this NPC is taking its turn (the overlay highlights it).
var is_acting := false
## Per-NPC generator seeded from the day seed, so patrols are reproducible.
var _rng := RandomNumberGenerator.new()
var _leaving := false
## Emitted when the current zone step ends or is cut short by leaving the tree.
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


## Places the NPC on the center of its spawn zone after the grid is generated.
func set_spawn_zone(zone_index: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or zone_index < 0 or zone_index >= grid.zone_count():
		return
	_cancel_step()
	spawn_zone = zone_index
	current_zone = zone_index
	current_cell = grid.get_zone_center(zone_index)
	global_position = grid.cell_to_world(current_cell)
	zone_path.clear()
	target_zone = -1
	state = AIState.PATROL
	_logged_sight = Sight.NONE
	stun_rounds_left = 0
	modulate = Color.WHITE
	velocity = Vector2.ZERO
	# Start looking at a connected zone, chosen from the day seed.
	var neighbors := grid.get_zone_neighbors(zone_index)
	if not neighbors.is_empty():
		facing = _direction_to_zone(neighbors[_rng.randi_range(0, neighbors.size() - 1)])
		sprite.play("i_" + facing)


## Kept for compatibility: spawns on the zone that contains [param cell].
func set_spawn_cell(cell: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	var zone_index := grid.zone_at_cell(cell)
	if zone_index >= 0:
		set_spawn_zone(zone_index)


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


## True while immobilized by a Tranq Dart gadget (S58).
func is_stunned() -> bool:
	return stun_rounds_left > 0


## Immobilizes this guard for [param rounds] NPC turns and clears active pursuit.
func stun_for_rounds(rounds: int) -> void:
	stun_rounds_left = maxi(stun_rounds_left, rounds)
	state = AIState.PATROL
	zone_path.clear()
	target_zone = -1
	_logged_sight = Sight.NONE
	modulate = Color(0.55, 0.88, 1.0, 0.88)


## Resets an investigating guard back to regular patrol (Trace Eraser gadget, S58).
func calm_to_patrol() -> void:
	if state == AIState.INVESTIGATE:
		state = AIState.PATROL
		zone_path.clear()
		target_zone = -1
		_logged_sight = Sight.NONE


func _run_turn(max_steps: int) -> void:
	if GameManager.grid == null or current_zone < 0 or _leaving:
		return
	if stun_rounds_left > 0:
		stun_rounds_left = maxi(stun_rounds_left - 1, 0)
		if stun_rounds_left == 0:
			modulate = Color.WHITE
		return
	check_player()
	if _is_capturing():
		_capture()
		return
	_choose_target()
	var steps := 0
	while steps < _step_budget(max_steps) and not _leaving:
		if zone_path.is_empty():
			break
		var grid: CasinoGrid = GameManager.grid
		if grid == null:
			return
		var next_zone: int = zone_path[0]
		if next_zone == current_zone or not grid.is_zone_connected(current_zone, next_zone):
			zone_path.clear()
			break
		zone_path.remove_at(0)
		var was_chasing := state == AIState.CHASE
		await _step_to(next_zone)
		if _leaving:
			return
		steps += 1
		check_player()
		var high_alert := RunManager.run_log.is_high_alert(GameManager.get_current_day())
		if (was_chasing or high_alert) and _is_capturing():
			_capture()
			return
	_finish_turn()


## Updates the AI state from what the NPC can see right now. Called at the start
## of its turn, after each of its steps and after each player step (S29).
func check_player() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or current_zone < 0 or _leaving or is_stunned():
		return
	var player_cell := grid.player_cell
	if player_cell == Vector2i(-1, -1):
		return
	var player_zone := grid.zone_at_cell(player_cell)
	var sight := get_sight_of_zone(player_zone)
	if sight == Sight.NONE:
		if state == AIState.PATROL:
			_logged_sight = Sight.NONE
		if state == AIState.CHASE:
			# Lost sight: search the zone the player was last seen heading to (S30).
			state = AIState.INVESTIGATE
			target_zone = -1
			_set_target_zone(player_zone)
		return
	if sight > _logged_sight:
		if GameManager.try_consume_badge_shield(global_position):
			_logged_sight = sight
			return
		_logged_sight = sight
		_register_sighting(sight)
	# A glimpse from the next zone does not start a chase, so a guard can never
	# discover and capture the player in the same turn (S28, S41).
	if sight == Sight.SAME_ZONE:
		state = AIState.CHASE
	elif state != AIState.CHASE:
		state = AIState.INVESTIGATE
	_set_target_zone(player_zone)


## Rooms this guard sees right now: its own first, then the connected ones (only
## the one it is facing while on patrol). "Paso silencioso" leaves just its own
## zone (S32, S41).
func get_watched_zones() -> Array[int]:
	var result: Array[int] = []
	var grid: CasinoGrid = GameManager.grid
	if grid == null or current_zone < 0 or is_stunned() or GameManager.is_smoke_active():
		return result
	result.append(current_zone)
	if GameManager.has_skill("paso_silencioso"):
		return result
	for neighbor in grid.get_zone_neighbors(current_zone):
		if state != AIState.PATROL or _direction_to_zone(neighbor) == facing:
			result.append(neighbor)
	return result


## How well this guard sees [param zone_index].
func get_sight_of_zone(zone_index: int) -> Sight:
	if zone_index < 0:
		return Sight.NONE
	if zone_index == current_zone:
		return Sight.SAME_ZONE
	return Sight.ADJACENT_ZONE if get_watched_zones().has(zone_index) else Sight.NONE


## Alerted guards move slower than the player, so running away can work (S47).
func _step_budget(max_steps: int) -> int:
	return max_steps if state == AIState.PATROL else mini(max_steps, alert_steps_per_turn)


## True when this NPC is chasing and shares the player's zone.
func _is_capturing() -> bool:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or state != AIState.CHASE or is_stunned() or GameManager.is_smoke_active():
		return false
	return grid.zone_at_cell(grid.player_cell) == current_zone


func _capture() -> void:
	# TODO: P78 - S28: capture rule is not confirmed by the team.
	print("[Security] Player captured by %s." % name)
	zone_path.clear()
	player_captured.emit(self)


## Picks a target for this turn when the NPC has no route left.
func _choose_target() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	if state == AIState.CHASE:
		return
	if state == AIState.INVESTIGATE:
		if zone_path.is_empty():
			state = AIState.PATROL
			target_zone = -1
		return
	if not zone_path.is_empty():
		return
	var candidates := _zones_within(grid, spawn_zone, patrol_radius_zones)
	if candidates.is_empty():
		return
	var pick: int = candidates[_rng.randi_range(0, candidates.size() - 1)]
	if pick == current_zone:
		return
	_set_target_zone(pick)


## Rooms reachable from [param origin] within [param radius] zone steps.
func _zones_within(grid: CasinoGrid, origin: int, radius: int) -> Array[int]:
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
		for neighbor in grid.get_zone_neighbors(current):
			var next := int(neighbor)
			if visited.has(next):
				continue
			visited[next] = steps + 1
			queue.append(next)
	return result


func _on_alert_emitted(cell: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid != null:
		hear_alert(grid.zone_at_cell(cell))


## Sends this guard to [param zone_index] if the alert is close enough (S42, S66).
## TODO: noise rules are not confirmed (P79 / S42).
func hear_alert(zone_index: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if state == AIState.CHASE or is_stunned() or grid == null or zone_index < 0:
		return
	var effective_radius := maxi(hearing_radius_zones - (1 if GameManager.has_permanent_upgrade("botas_sigilo") else 0), 1)
	if zone_index != current_zone:
		var steps := grid.find_zone_path(current_zone, zone_index).size()
		if steps == 0 or steps > effective_radius:
			return
	investigate(zone_index)


## Walks to [param zone_index] to search it, whatever the distance.
func investigate(zone_index: int) -> void:
	_set_target_zone(zone_index)
	state = AIState.INVESTIGATE


## Replaces the current route with the shortest zone path to [param zone_index].
func _set_target_zone(zone_index: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or zone_index < 0:
		return
	if target_zone == zone_index and not zone_path.is_empty():
		return
	target_zone = zone_index
	zone_path = grid.find_zone_path(current_zone, zone_index)
	if debug_path:
		print("Room path to %d: %d zones" % [zone_index, zone_path.size()])


func _finish_turn() -> void:
	if state == AIState.INVESTIGATE and zone_path.is_empty():
		state = AIState.PATROL
		target_zone = -1


## Logs an error whose weight depends on how close the sighting is.
## TODO: P77/P95 - S9/S41: error weights are not confirmed.
func _register_sighting(sight: Sight) -> void:
	var id := &"spotted_close"
	var weight := 1.0
	if sight == Sight.ADJACENT_ZONE:
		id = &"spotted_far"
		weight = 0.4
	RunManager.run_log.add_error(id, weight)
	player_spotted.emit(self, id, weight)
	print("[Security] %s spotted the player (%s)." % [name, id])


## Animates one zone step and waits for it to finish.
func _step_to(next_zone: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	var next_cell := grid.get_zone_center(next_zone)
	facing = _direction_to_zone(next_zone)
	sprite.play("w_" + facing)
	step_tween = create_tween()
	step_tween.tween_property(
		self, "global_position", grid.cell_to_world(next_cell), zone_step_duration)
	step_tween.finished.connect(func() -> void: _step_finished.emit())
	await _step_finished
	step_tween = null
	if _leaving:
		return
	current_zone = next_zone
	current_cell = next_cell
	global_position = grid.cell_to_world(current_cell)
	sprite.play("i_" + facing)


func _cancel_step() -> void:
	if step_tween != null and step_tween.is_valid():
		step_tween.kill()
	step_tween = null
	velocity = Vector2.ZERO


func _direction_to_zone(zone_index: int) -> String:
	return _direction_name(GameManager.grid.get_zone_center(zone_index) - current_cell)


func _direction_name(direction: Vector2i) -> String:
	if absi(direction.x) >= absi(direction.y):
		return "right" if direction.x >= 0 else "left"
	return "down" if direction.y >= 0 else "up"
