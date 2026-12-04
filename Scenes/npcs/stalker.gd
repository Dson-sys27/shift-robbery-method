extends CharacterBody2D
## Prototype NPC: patrols near its spawn, investigates prop alerts and chases
## the player when it can see them. A* and Dijkstra are both available.
## Movement is grid based: one cell per [member step_interval] seconds.

enum AIState { PATROL, INVESTIGATE, CHASE, RECHECK }
enum PathMode { ASTAR, DIJKSTRA }

@export var step_interval := 0.5
@export var step_duration := 0.12
@export var vision_radius_cells := 5
@export var patrol_radius_cells := 4
@export var reaction_delay := 0.25
@export var recheck_interval := 0.5
@export var patrol_wait_time := 0.8
@export var algorithm: PathMode = PathMode.ASTAR
@export var debug_path := false

var spawn_cell := Vector2i.ZERO
var current_cell := Vector2i.ZERO
var target_cell := Vector2i(-1, -1)
var path_goal := Vector2i(-1, -1)
var current_path: Array[Vector2i] = []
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


## Places the NPC on its spawn cell after the grid is generated.
func set_spawn_cell(cell: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	_cancel_step()
	spawn_cell = cell
	current_cell = cell
	global_position = grid.cell_to_world(cell)
	current_path.clear()
	target_cell = Vector2i(-1, -1)
	state = AIState.PATROL
	patrol_timer = 0.0
	step_timer = step_interval
	velocity = Vector2.ZERO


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
		target_cell = player_cell
		if current_path.is_empty() or path_goal != target_cell:
			_repath_to(target_cell)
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


func _repath_to(cell: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	var grid_algorithm := CasinoGrid.PathAlgorithm.DIJKSTRA if algorithm == PathMode.DIJKSTRA else CasinoGrid.PathAlgorithm.ASTAR
	current_path = grid.find_path(current_cell, cell, grid_algorithm)
	path_goal = cell
	if debug_path:
		var algo_name := "A*" if algorithm == PathMode.ASTAR else "Dijkstra"
		print("%s path to %s: %d cells" % [algo_name, cell, current_path.size()])


func _patrol(delta: float) -> void:
	if not current_path.is_empty():
		return
	patrol_timer -= delta
	if patrol_timer > 0.0:
		return
	patrol_timer = patrol_wait_time
	var grid: CasinoGrid = GameManager.grid
	for _i in range(30):
		var offset := Vector2i(
			randi_range(-patrol_radius_cells, patrol_radius_cells),
			randi_range(-patrol_radius_cells, patrol_radius_cells)
		)
		var candidate := spawn_cell + offset
		if grid.can_occupy(candidate) and candidate != current_cell:
			_repath_to(candidate)
			return


func _investigate() -> void:
	if current_path.is_empty():
		state = AIState.RECHECK
		state_timer = recheck_interval


func _recheck(delta: float) -> void:
	state_timer -= delta
	if state_timer > 0.0:
		return
	sighting_registered = false
	target_cell = Vector2i(-1, -1)
	current_path.clear()
	state = AIState.PATROL
	patrol_timer = 0.0


func _on_alert_emitted(cell: Vector2i) -> void:
	if state == AIState.CHASE:
		return
	target_cell = cell
	_repath_to(cell)
	state = AIState.INVESTIGATE


## Spends one tick of [member step_interval] and starts the next cell step.
## The timer keeps running during the step tween so cells start every interval.
func _advance_step(delta: float) -> void:
	step_timer -= delta
	if is_stepping or step_timer > 0.0 or current_path.is_empty():
		return
	var grid: CasinoGrid = GameManager.grid
	var next_cell: Vector2i = current_path[0]
	if _manhattan(next_cell, current_cell) != 1 or not grid.can_occupy(next_cell):
		current_path.clear()
		return
	current_path.remove_at(0)
	_start_step(next_cell)


func _start_step(next_cell: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	var delta_cell := next_cell - current_cell
	facing = _direction_name(delta_cell)
	sprite.play("walk_" + facing)
	is_stepping = true
	step_timer = step_interval
	step_tween = create_tween()
	step_tween.tween_property(self, "global_position", grid.cell_to_world(next_cell), step_duration)
	step_tween.tween_callback(_finish_step.bind(next_cell))


func _finish_step(next_cell: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	current_cell = next_cell
	if grid != null:
		global_position = grid.cell_to_world(next_cell)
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
	if direction == Vector2i.RIGHT:
		return "right"
	if direction == Vector2i.LEFT:
		return "left"
	if direction == Vector2i.UP:
		return "up"
	return "down"


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
