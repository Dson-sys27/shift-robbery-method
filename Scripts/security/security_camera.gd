class_name SecurityCamera
extends SecurityDevice
## Camera that watches only its single zone (1 square) plus one adjacent zone
## (1 square) that rotates every round in a fixed order (S44, S65).
## TODO: camera rules are not confirmed (P38, P76 / S44, S65).

const ERROR_ID := &"spotted_camera"
const ERROR_WEIGHT := 0.4

## Single adjacent zones that the camera cycles through.
var pan_zones: Array[int] = []
## Room the camera is mounted in.
var room_index := -1
var _pan_offset := 0
## True while the player stays in view, so one sighting is logged only once.
var _player_in_view := false

@onready var _sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D


func setup(index: int, rng: RandomNumberGenerator) -> void:
	super(index, rng)
	var grid: CasinoGrid = GameManager.grid
	room_index = grid.get_zone_room(index)
	var rect := grid.get_zone_rect(index)
	var has_back_wall := not grid.is_walkable(Vector2i(rect.end.x - 1, rect.position.y - 1))
	if has_back_wall:
		# Mounted high on the upper-right wall corner so its bracket meets the right wall.
		global_position = grid.cell_to_world(Vector2i(rect.end.x - 1, rect.position.y)) + Vector2(1.0, -14.0)
	else:
		# Lower zone of a vertical merged room: mount on the right side wall.
		global_position = grid.cell_to_world(Vector2i(rect.end.x - 1, rect.position.y)) + Vector2(4.0, -2.0)
	pan_zones.clear()
	for neighbor in grid.get_zone_neighbors(index):
		# Always a single adjacent zone; the entrance and the exit are never watched.
		if not grid.is_endpoint_zone(neighbor) and not pan_zones.has(neighbor):
			pan_zones.append(neighbor)
	pan_zones.sort()
	_pan_offset = rng.randi_range(0, maxi(pan_zones.size() - 1, 0))
	_refresh_visual()


## Extra zone watched this round, or -1 when there is none.
func get_pan_zone() -> int:
	return _pan_zone_at(_current_round())


## Extra zone that will be watched next round, or -1 when there is none.
func get_next_pan_zone() -> int:
	return _pan_zone_at(_current_round() + 1)


func is_watching(index: int) -> bool:
	if index < 0 or is_disabled() or GameManager.is_smoke_active():
		return false
	return index == zone_index or index == get_pan_zone()


func _pan_zone_at(round_number: int) -> int:
	if pan_zones.is_empty():
		return -1
	return pan_zones[(round_number + _pan_offset) % pan_zones.size()]


func _on_player_moved(_from_zone: int, _to_zone: int) -> void:
	_look()


func _on_round_started() -> void:
	_look()


func _look() -> void:
	if is_disabled():
		_player_in_view = false
		return
	var in_view := is_watching(_player_zone)
	if in_view and not _player_in_view:
		if not GameManager.has_badge_shield():
			GameManager.play_camera_alert_sfx()
		_detect(ERROR_ID, ERROR_WEIGHT)
	_player_in_view = in_view


func _on_disabled_changed() -> void:
	if is_disabled():
		_player_in_view = false
	_refresh_visual()


func _refresh_visual() -> void:
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite != null:
		_sprite.modulate = Color(0.35, 0.35, 0.42, 0.72) if is_disabled() else Color.WHITE
