class_name SecurityDevice
extends Node2D
## Base class for fixed security devices (S44, S45). A device belongs to one
## room, logs an error when it detects the player and alerts nearby guards; it
## never captures. Its state depends only on the round number, so the player can
## always foresee it. SecurityOverlay draws it.

## Emitted when the device detects the player (relayed by GameManager).
signal player_spotted(device: Node2D, error_id: StringName, weight: float)

var room_index := -1
var _player_room := -1


func _ready() -> void:
	add_to_group("security_device")


## Places the device in [param index]; GameManager calls it once per day.
func setup(index: int, _rng: RandomNumberGenerator) -> void:
	var grid: CasinoGrid = GameManager.grid
	room_index = index
	_player_room = grid.entrance_room
	# Back corner of the room, away from the actors that stand on its center.
	var rect := grid.get_room_rect(index)
	global_position = grid.cell_to_world(Vector2i(rect.end.x - 1, rect.position.y))


## Called after every player step.
func notify_player_moved() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	var from_room := _player_room
	_player_room = grid.room_at_cell(grid.player_cell)
	_on_player_moved(from_room, _player_room)


## Called when a new round starts and the device changes its state.
func notify_round_started() -> void:
	_on_round_started()


func _on_player_moved(_from_room: int, _to_room: int) -> void:
	pass


func _on_round_started() -> void:
	pass


## Round used for the device state; Search previews the first round.
func _current_round() -> int:
	return maxi(GameManager.round_number, 1)


func _detect(error_id: StringName, weight: float) -> void:
	RunManager.run_log.add_error(error_id, weight)
	print("[Security] %s detected the player (%s)." % [name, error_id])
	player_spotted.emit(self, error_id, weight)
	for node in get_tree().get_nodes_in_group("npc"):
		var guard := node as StalkerNpc
		if guard != null:
			guard.hear_alert(_player_room)
