extends CharacterBody2D
## Grid player: one WASD press moves exactly one cell (turn-based prototype).
## Expects animations named "idle_<dir>" and "walk_<dir>" (right, up, left, down).

## Duration of the cell-to-cell animation, in seconds.
@export var step_duration := 0.12

var current_cell := Vector2i.ZERO
var facing := "down"
var is_moving := false
var step_tween: Tween = null

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid != null:
		current_cell = grid.world_to_cell(global_position)
		grid.player_cell = current_cell
	sprite.play("idle_" + facing)


func _process(_delta: float) -> void:
	if is_moving or GameManager.grid == null:
		return
	var direction := _read_direction()
	if direction == Vector2i.ZERO:
		return
	_step(direction)


## Places the player instantly on [param cell], cancelling any in-progress tween.
func set_cell(cell: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	if step_tween != null and step_tween.is_valid():
		step_tween.kill()
	is_moving = false
	current_cell = cell
	global_position = grid.cell_to_world(cell)
	grid.player_cell = cell
	sprite.play("idle_" + facing)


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


func _step(direction: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	var target := current_cell + direction
	if not grid.can_occupy(target):
		sprite.play("idle_" + facing)
		return
	facing = _direction_name(direction)
	sprite.play("walk_" + facing)
	is_moving = true
	step_tween = create_tween()
	step_tween.tween_property(self, "global_position", grid.cell_to_world(target), step_duration)
	step_tween.tween_callback(_finish_step.bind(target))


func _finish_step(target: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	step_tween = null
	current_cell = target
	if grid != null:
		grid.player_cell = target
	sprite.play("idle_" + facing)
	is_moving = false


func _direction_name(direction: Vector2i) -> String:
	if direction == Vector2i.RIGHT:
		return "right"
	if direction == Vector2i.LEFT:
		return "left"
	if direction == Vector2i.UP:
		return "up"
	return "down"
