extends CharacterBody2D
## Room-based player: one WASD press moves to the connected neighbouring room.
## Expects animations named "idle_<dir>" and "walk_<dir>" (right, up, left, down).

## Duration of the room-to-room dash, in seconds.
@export var room_step_duration := 0.18

var current_room := -1
var current_cell := Vector2i.ZERO
var facing := "down"
var is_moving := false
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
	var direction := _read_direction()
	if direction == Vector2i.ZERO:
		return
	_try_move(direction)


## Snaps the player to the center of [param room_index].
func set_room(room_index: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or room_index < 0 or room_index >= grid.room_count():
		return
	_cancel_step()
	current_room = room_index
	current_cell = grid.get_room_center(room_index)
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
	var next_room := grid.get_room_neighbor(current_room, direction)
	if next_room < 0:
		sprite.play("idle_" + facing)
		return
	sprite.play("walk_" + facing)
	is_moving = true
	step_tween = create_tween()
	step_tween.tween_property(
		self,
		"global_position",
		grid.cell_to_world(grid.get_room_center(next_room)),
		room_step_duration)
	step_tween.tween_callback(_finish_move.bind(next_room))


func _finish_move(room_index: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	step_tween = null
	current_room = room_index
	current_cell = grid.get_room_center(room_index)
	global_position = grid.cell_to_world(current_cell)
	grid.player_cell = current_cell
	sprite.play("idle_" + facing)
	is_moving = false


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
