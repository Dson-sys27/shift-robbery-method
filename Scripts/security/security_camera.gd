class_name SecurityCamera
extends SecurityDevice
## Camera that always watches its room plus one connected room, which changes
## every round in a fixed order (S44).
## TODO: camera rules are not confirmed (P38, P76 / S44).

const ERROR_ID := &"spotted_camera"
const ERROR_WEIGHT := 0.4

## Connected rooms the camera cycles through.
var pan_rooms: Array[int] = []
var _pan_offset := 0
## True while the player stays in view, so one sighting is logged only once.
var _player_in_view := false


func setup(index: int, rng: RandomNumberGenerator) -> void:
	super(index, rng)
	var grid: CasinoGrid = GameManager.grid
	pan_rooms.clear()
	for neighbor in grid.get_room_neighbors(index):
		# The entrance and the exit are never watched.
		if neighbor != grid.entrance_room and neighbor != grid.exit_room:
			pan_rooms.append(neighbor)
	pan_rooms.sort()
	_pan_offset = rng.randi_range(0, maxi(pan_rooms.size() - 1, 0))


## Extra room watched this round, or -1 when there is none.
func get_pan_room() -> int:
	return _pan_room_at(_current_round())


## Extra room that will be watched next round, or -1 when there is none.
func get_next_pan_room() -> int:
	return _pan_room_at(_current_round() + 1)


func is_watching(index: int) -> bool:
	return index >= 0 and (index == room_index or index == get_pan_room())


func _pan_room_at(round_number: int) -> int:
	if pan_rooms.is_empty():
		return -1
	return pan_rooms[(round_number + _pan_offset) % pan_rooms.size()]


func _on_player_moved(_from_room: int, _to_room: int) -> void:
	_look()


func _on_round_started() -> void:
	_look()


func _look() -> void:
	var in_view := is_watching(_player_room)
	if in_view and not _player_in_view:
		_detect(ERROR_ID, ERROR_WEIGHT)
	_player_in_view = in_view
