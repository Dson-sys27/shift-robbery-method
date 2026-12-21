class_name MinorTreasure
extends InteractivePref
## Minor gold-bullion treasure placed in guarded rooms (S56).
## Pressing E in its room collects a day-scaled random reward, plays
## SoundCoins.wav, spends 1 move and removes the pallet from the map.
## TODO: minor treasure counts and reward curve are not confirmed (P87, P91 / S56).

var room_index: int = -1
var reward_value: int = 250
var _collected: bool = false


func _ready() -> void:
	super()
	add_to_group("minor_treasure")


func setup(target_room: int, cell: Vector2i, reward: int) -> void:
	room_index = target_room
	reward_value = maxi(reward, 50)
	var grid: CasinoGrid = GameManager.grid
	if grid != null:
		global_position = grid.cell_to_world(cell)
		refresh_grid_cell()


## Called by GameManager when pressing E inside this room (costs 1 move).
func interact() -> void:
	if _collected or not GameManager.is_player_turn():
		return
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node != null and bool(player_node.get("is_moving")):
		return
	collect(true)


## Collects the bullion reward; [param spend_move] is false when collected via Loot Magnet.
func collect(spend_move: bool = true) -> int:
	if _collected:
		return 0
	_collected = true
	var grid: CasinoGrid = GameManager.grid
	if grid != null and registered_cell != Vector2i(-1, -1):
		grid.set_prop(registered_cell, false)
		registered_cell = Vector2i(-1, -1)
	var payout := maxi(int(round(float(reward_value) * GameManager.get_loot_multiplier() / 10.0)) * 10, 50)
	GameManager.bounty += payout
	GameManager.play_coins_sfx()
	GameManager.show_world_floater(global_position + Vector2(0, -14), "+$%d" % payout, Color(1.0, 0.86, 0.28))
	if spend_move:
		var player_node := get_tree().get_first_node_in_group("player")
		if player_node != null and player_node.has_method("consume_move"):
			player_node.call("consume_move")
	queue_free()
	return payout
