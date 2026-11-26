extends CharacterBody2D
## Prototype NPC: patrols near its spawn, investigates prop alerts and chases
## the player when it can see them. A* and Dijkstra are both available.

enum AIState { PATROL, INVESTIGATE, CHASE, RECHECK }
enum PathMode { ASTAR, DIJKSTRA }

@export var move_speed := 70.0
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
var sighting_registered := false
var facing := "down"

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	# The prototype scene had this NPC in the player group; keep groups accurate.
	if is_in_group("player"):
		remove_from_group("player")
	add_to_group("npc")
	call_deferred("_connect_alerts")
	sprite.play("idle_" + facing)


## Places the NPC on its spawn cell after the grid is generated.
func set_spawn_cell(cell: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	spawn_cell = cell
	current_cell = cell
	global_position = grid.cell_to_world(cell)
	current_path.clear()
	target_cell = Vector2i(-1, -1)
	state = AIState.PATROL
	patrol_timer = 0.0


func _connect_alerts() -> void:
	for prop in get_tree().get_nodes_in_group("interactive"):
		if prop.has_signal("alert_emitted"):
			prop.alert_emitted.connect(_on_alert_emitted)


func _physics_process(delta: float) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	current_cell = grid.world_to_cell(global_position)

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

	_follow_path()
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
		if grid.is_walkable(candidate) and candidate != current_cell:
			_repath_to(candidate)
			return


func _investigate() -> void:
	if current_path.is_empty():
		state = AIState.RECHECK
		state_timer = recheck_interval


func _recheck(delta: float) -> void:
	velocity = Vector2.ZERO
	move_and_slide()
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


func _follow_path() -> void:
	var grid: CasinoGrid = GameManager.grid
	if current_path.is_empty():
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var next_cell: Vector2i = current_path[0]
	var target_pos := grid.cell_to_world(next_cell)
	var to_target := target_pos - global_position
	if to_target.length() < 3.0:
		current_path.remove_at(0)
		if current_path.is_empty():
			velocity = Vector2.ZERO
			move_and_slide()
			return
		next_cell = current_path[0]
		target_pos = grid.cell_to_world(next_cell)
		to_target = target_pos - global_position
	velocity = to_target.normalized() * move_speed
	move_and_slide()


func _update_animation() -> void:
	if velocity == Vector2.ZERO:
		sprite.play("idle_" + facing)
		return
	facing = _direction_name(velocity)
	sprite.play("walk_" + facing)


func _direction_name(v: Vector2) -> String:
	if absf(v.x) > absf(v.y):
		return "right" if v.x > 0.0 else "left"
	return "down" if v.y > 0.0 else "up"


func _manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)
