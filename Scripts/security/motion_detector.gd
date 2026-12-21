class_name MotionDetector
extends SecurityDevice
## Detector that is switched on every other round and triggers each time the
## player enters or leaves its room while it is on (S45).
## TODO: motion detector rules are not confirmed (P38 / S45).

const ERROR_ID := &"motion_detected"
const ERROR_WEIGHT := 0.2

var _phase := 0


func setup(index: int, rng: RandomNumberGenerator) -> void:
	super(index, rng)
	_phase = rng.randi_range(0, 1)


func is_active() -> bool:
	return _is_active_at(_current_round())


func is_active_next_round() -> bool:
	return _is_active_at(_current_round() + 1)


func _is_active_at(round_number: int) -> bool:
	return (round_number + _phase) % 2 == 0


func _on_player_moved(from_room: int, to_room: int) -> void:
	if from_room != to_room and is_active() and (from_room == room_index or to_room == room_index):
		_detect(ERROR_ID, ERROR_WEIGHT)
