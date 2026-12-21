class_name MotionDetector
extends SecurityDevice
## Metal-detector arch placed in a doorway between two connected rooms.
## Switches on every other round and triggers whenever the player crosses its
## doorway while active, playing the 1s camera/detector alert (S45, S53).
## TODO: doorway detector rules and cadence are not confirmed (P38 / S45, S53).

const ERROR_ID := &"motion_detected"
const ERROR_WEIGHT := 0.2
const MODULATE_ACTIVE := Color(1.0, 1.0, 1.0, 1.0)
const MODULATE_INACTIVE := Color(0.52, 0.52, 0.58, 0.84)
const MODULATE_DISABLED := Color(0.3, 0.3, 0.36, 0.65)

## Zone on the other side of this doorway arch.
var partner_zone: int = -1
## Grid cell of the doorway opening where the arch stands.
var door_cell: Vector2i = Vector2i(-1, -1)
var _phase: int = 0

@onready var _sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D


func _ready() -> void:
	super()
	_refresh_visual()


func setup(index: int, rng: RandomNumberGenerator) -> void:
	var grid: CasinoGrid = GameManager.grid
	var fallback_partner := -1
	if grid != null:
		var own_room := grid.get_zone_room(index)
		for neighbor in grid.get_zone_neighbors(index):
			if grid.get_zone_room(neighbor) != own_room:
				fallback_partner = neighbor
				break
	setup_doorway(index, fallback_partner, rng)


## Places the metal-detector arch on the doorway connecting [param from_zone] and [param to_zone].
func setup_doorway(from_zone: int, to_zone: int, rng: RandomNumberGenerator) -> void:
	super.setup(from_zone, rng)
	partner_zone = to_zone
	_phase = rng.randi_range(0, 1)
	var grid: CasinoGrid = GameManager.grid
	if grid != null and from_zone >= 0 and to_zone >= 0:
		door_cell = _compute_door_cell(grid, from_zone, to_zone)
		global_position = grid.cell_to_world(door_cell)
	elif grid != null and from_zone >= 0:
		door_cell = grid.get_zone_center(from_zone)
		global_position = grid.cell_to_world(door_cell)
	_refresh_visual()


func is_active() -> bool:
	if is_disabled():
		return false
	return _is_active_at(_current_round())


func is_active_next_round() -> bool:
	if permanently_disabled or disabled_rounds_left > 1:
		return false
	return _is_active_at(_current_round() + 1)


## True when a single player step traverses the doorway guarded by this arch.
func crosses_doorway(from_zone: int, to_zone: int) -> bool:
	if partner_zone < 0:
		return from_zone != to_zone and (from_zone == zone_index or to_zone == zone_index)
	return (from_zone == zone_index and to_zone == partner_zone) \
		or (from_zone == partner_zone and to_zone == zone_index)


func _is_active_at(round_number: int) -> bool:
	return (round_number + _phase) % 2 == 0


func _on_round_started() -> void:
	_refresh_visual()


func _on_disabled_changed() -> void:
	_refresh_visual()


func _on_player_moved(from_zone: int, to_zone: int) -> void:
	if crosses_doorway(from_zone, to_zone) and is_active():
		if not GameManager.has_badge_shield():
			GameManager.play_camera_alert_sfx()
		_detect(ERROR_ID, ERROR_WEIGHT)


func _refresh_visual() -> void:
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite != null:
		if is_disabled():
			_sprite.modulate = MODULATE_DISABLED
		elif is_active():
			_sprite.modulate = MODULATE_ACTIVE
		else:
			_sprite.modulate = MODULATE_INACTIVE


func _compute_door_cell(grid: CasinoGrid, zone_a: int, zone_b: int) -> Vector2i:
	var ca := grid.get_zone_center(zone_a)
	var cb := grid.get_zone_center(zone_b)
	var ra := grid.get_room_rect(grid.get_zone_room(zone_a))
	var rb := grid.get_room_rect(grid.get_zone_room(zone_b))
	if ca.y == cb.y:
		var y := clampi(ca.y, maxi(ra.position.y, rb.position.y), mini(ra.end.y - 1, rb.end.y - 1))
		if cb.x > ca.x:
			return Vector2i(ra.end.x, y)
		return Vector2i(ra.position.x - 1, y)
	var x := clampi(ca.x, maxi(ra.position.x, rb.position.x), mini(ra.end.x - 1, rb.end.x - 1))
	# Use the south doorway of whichever room is above, avoiding the 4-tile north back wall.
	var top_rect := ra if ca.y < cb.y else rb
	return Vector2i(x, top_rect.end.y)
