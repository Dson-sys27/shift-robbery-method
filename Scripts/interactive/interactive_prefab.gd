class_name InteractivePref
extends StaticBody2D
## Base class for interactive props. Emits an alert on its own grid cell.
## With room-based movement a prop is usable when the player shares its room.

## Alert broadcast when the prop is used. NPCs move to the given cell's room.
signal alert_emitted(cell: Vector2i)

@onready var trigger_area : Area2D = $Area2D
@onready var sprites : Array[Node2D]
@onready var collision_state : S_M_STATE = S_M_STATE.AWAY
@onready var player : CharacterBody2D = get_tree().get_first_node_in_group("player")
enum S_M_STATE{
	AWAY,
	COLLIDING
}

var registered_cell := Vector2i(-1, -1)


func _ready() -> void:
	add_to_group("interactive")
	call_deferred("refresh_grid_cell")


func _input(event: InputEvent) -> void:
	pass


func _process(delta: float) -> void:
	pass


## Updates this prop's blocked cell after the prototype places actors.
func refresh_grid_cell() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	if registered_cell != Vector2i(-1, -1):
		grid.set_prop(registered_cell, false)
	registered_cell = grid.world_to_cell(global_position)
	grid.set_prop(registered_cell, true)


## True when the player stands in the same room as this prop.
func player_in_range() -> bool:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or player == null:
		return false
	var room := grid.room_at_cell(grid.world_to_cell(global_position))
	if room < 0:
		return false
	var player_room = player.get("current_room")
	return typeof(player_room) == TYPE_INT and int(player_room) == room


## Broadcasts an alert from this prop's current cell (environment interaction).
func emit_alert() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	alert_emitted.emit(grid.world_to_cell(global_position))


func _on_area_2d_body_entered(body: Node2D) -> void:
	if(body == player):
		collision_state = S_M_STATE.COLLIDING


func _on_area_2d_body_exited(body: Node2D) -> void:
	if(body == player):
		collision_state = S_M_STATE.AWAY
