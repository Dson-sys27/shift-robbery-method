extends CharacterBody2D
## Guide-based player: one WASD press moves to the adjacent movement guide
## (slot centre), including guides inside the same merged room (S49). Vision,
## props and capture still use the room that contains the guide.
## The player spends at most [member moves_left] guide steps per turn; Shift
## ends the turn early (handled by GameManager).
## Expects animations named "idle_<dir>" and "walk_<dir>" (right, up, left, down).

## Duration of the room-to-room dash, in seconds.
@export var room_step_duration := 0.27

var current_room := -1
var current_cell := Vector2i.ZERO
var facing := "down"
var is_moving := false
var moves_left := 0
var step_tween: Tween = null

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid != null:
		var room_index := grid.room_at_cell(grid.world_to_cell(global_position))
		if room_index >= 0:
			set_room(room_index)
	sprite.play("idle_" + facing)


func _process(_delta: float) -> void:
	if is_moving or GameManager.grid == null:
		return
	if not GameManager.is_player_turn() or moves_left <= 0:
		return
	var direction := _read_direction()
	if direction == Vector2i.ZERO:
		return
	_try_move(direction)


## Resets the room steps available for a new player turn.
func begin_turn(max_moves: int) -> void:
	moves_left = maxi(max_moves, 0)


## Spends one move outside room travel (e.g. slot machine) and ends the turn at 0.
func consume_move() -> void:
	if not GameManager.is_player_turn() or moves_left <= 0:
		return
	moves_left = maxi(moves_left - 1, 0)
	if moves_left == 0:
		GameManager.end_player_turn()


## Snaps the player to the guide cell of [param room_index].
func set_room(room_index: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or room_index < 0 or room_index >= grid.room_count():
		return
	_cancel_step()
	current_room = room_index
	current_cell = grid.get_room_guide(room_index)
	global_position = grid.cell_to_world(current_cell)
	grid.player_cell = current_cell
	sprite.play("idle_" + facing)


## Snaps the player directly to the center of [param zone_index] (Warp Beacon gadget, S66).
func set_zone(zone_index: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or zone_index < 0 or zone_index >= grid.zone_count():
		return
	_cancel_step()
	current_cell = grid.get_zone_center(zone_index)
	current_room = grid.get_zone_room(zone_index)
	global_position = grid.cell_to_world(current_cell)
	grid.player_cell = current_cell
	sprite.play("idle_" + facing)


## Kept for compatibility: snaps to the room that contains [param cell].
func set_cell(cell: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	var room_index := grid.room_at_cell(cell)
	if room_index >= 0:
		set_room(room_index)


func _read_direction() -> Vector2i:
	if Input.is_action_just_pressed("move_right"):
		return Vector2i.RIGHT
	if Input.is_action_just_pressed("move_left"):
		return Vector2i.LEFT
	if Input.is_action_just_pressed("move_up"):
		return Vector2i.UP
	if Input.is_action_just_pressed("move_down"):
		return Vector2i.DOWN
	return Vector2i.ZERO


func _try_move(direction: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	facing = _direction_name(direction)
	var next_cell := grid.get_next_guide(current_cell, direction)
	if next_cell == Vector2i(-1, -1):
		sprite.play("idle_" + facing)
		return
	sprite.play("walk_" + facing)
	is_moving = true
	step_tween = create_tween()
	step_tween.tween_property(
		self,
		"global_position",
		grid.cell_to_world(next_cell),
		room_step_duration)
	step_tween.tween_callback(_finish_move.bind(next_cell))


func _finish_move(guide_cell: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	step_tween = null
	current_cell = guide_cell
	current_room = grid.room_at_cell(guide_cell)
	global_position = grid.cell_to_world(current_cell)
	grid.player_cell = current_cell
	sprite.play("idle_" + facing)
	is_moving = false
	moves_left = maxi(moves_left - 1, 0)
	GameManager.notify_player_moved()
	if moves_left == 0:
		GameManager.end_player_turn()


func _cancel_step() -> void:
	if step_tween != null and step_tween.is_valid():
		step_tween.kill()
	step_tween = null
	is_moving = false


func _direction_name(direction: Vector2i) -> String:
	if direction == Vector2i.RIGHT:
		return "right"
	if direction == Vector2i.LEFT:
		return "left"
	if direction == Vector2i.UP:
		return "up"
	return "down"
