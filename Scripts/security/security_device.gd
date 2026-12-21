class_name SecurityDevice
extends Node2D
## Base class for fixed security devices (S44, S45). A device belongs to one
## zone, logs an error when it detects the player and alerts nearby guards; it
## never captures. Its state depends only on the round number, so the player can
## always foresee it. SecurityOverlay draws it.

## Emitted when the device detects the player (relayed by GameManager).
signal player_spotted(device: Node2D, error_id: StringName, weight: float)

var zone_index := -1
var _player_zone := -1
var permanently_disabled := false
var disabled_rounds_left := 0


func _ready() -> void:
	add_to_group("security_device")


## Places the device in [param index]; GameManager calls it once per day.
func setup(index: int, _rng: RandomNumberGenerator) -> void:
	var grid: CasinoGrid = GameManager.grid
	zone_index = index
	_player_zone = grid.entrance_zone
	permanently_disabled = false
	disabled_rounds_left = 0
	# Back corner of the zone, away from the actors that stand on its center.
	var rect := grid.get_zone_rect(index)
	global_position = grid.cell_to_world(Vector2i(rect.end.x - 1, rect.position.y))


## Called after every player step.
func notify_player_moved() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	var from_zone := _player_zone
	_player_zone = grid.zone_at_cell(grid.player_cell)
	_on_player_moved(from_zone, _player_zone)


## Called when a new round starts and the device changes its state.
func notify_round_started() -> void:
	if disabled_rounds_left > 0:
		disabled_rounds_left = maxi(disabled_rounds_left - 1, 0)
		_on_disabled_changed()
	_on_round_started()


## True while jammed permanently or temporarily by EMP.
func is_disabled() -> bool:
	return permanently_disabled or disabled_rounds_left > 0


func disable_permanently() -> void:
	permanently_disabled = true
	_on_disabled_changed()


func disable_for_rounds(rounds: int) -> void:
	disabled_rounds_left = maxi(disabled_rounds_left, rounds)
	_on_disabled_changed()


func _on_disabled_changed() -> void:
	pass


func _on_player_moved(_from_zone: int, _to_zone: int) -> void:
	pass


func _on_round_started() -> void:
	pass


## Round used for the device state; Search previews the first round.
func _current_round() -> int:
	return maxi(GameManager.round_number, 1)


func _detect(error_id: StringName, weight: float) -> void:
	if GameManager.try_consume_badge_shield(global_position):
		return
	RunManager.run_log.add_error(error_id, weight)
	print("[Security] %s detected the player (%s)." % [name, error_id])
	player_spotted.emit(self, error_id, weight)
	for node in get_tree().get_nodes_in_group("npc"):
		var guard := node as StalkerNpc
		if guard != null:
			guard.hear_alert(_player_zone)
