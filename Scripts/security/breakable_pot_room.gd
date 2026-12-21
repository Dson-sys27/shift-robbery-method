class_name BreakablePotRoom
extends SecurityDevice
## Room hazard appearing on days > 4 (0..2 rooms per level): decorative white
## ceramic pots that shatter the first time the player enters the room, playing
## 1s of SoundPlayerNoise3.mp3, logging an error and alerting nearby guards (S54).
## TODO: breakable pot room frequency and error weight are not confirmed (P38, P80 / S54).

signal alert_emitted(cell: Vector2i)

const ERROR_ID := &"pot_broken"
const ERROR_WEIGHT := 0.2
const POTS_TEXTURE: Texture2D = preload("res://Textures/Breakable/breakable pots (white).png")
const FRAME_SIZE := 32
const BREAK_FRAME_TIME := 0.07

## Room whose floor holds these breakable pots.
var room_index: int = -1
## Once shattered, the shards stay on the floor and make no further noise.
var is_broken: bool = false

var _pot_sprites: Array[Sprite2D] = []
var _pot_rows: Array[int] = []


func _ready() -> void:
	super()
	add_to_group("breakable_pot_room")


func setup(index: int, rng: RandomNumberGenerator) -> void:
	super(index, rng)
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	room_index = grid.get_zone_room(index)
	global_position = grid.cell_to_world(grid.get_room_center(room_index))
	is_broken = false
	_build_pots(grid, rng)


func _on_player_moved(from_zone: int, to_zone: int) -> void:
	if is_broken or from_zone == to_zone or to_zone < 0:
		return
	if GameManager.has_permanent_upgrade("botas_sigilo"):
		return
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	if grid.get_zone_room(to_zone) == room_index:
		_shatter(grid.get_zone_center(to_zone))


func _build_pots(grid: CasinoGrid, rng: RandomNumberGenerator) -> void:
	for sprite in _pot_sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	_pot_sprites.clear()
	_pot_rows.clear()

	# Place 2-3 white amphoras per zone in the room, right next to the guide path
	# so the room reads clearly as a pot hazard and walking in visibly smashes them.
	var offsets: Array[Vector2] = [
		Vector2(-9.0, -5.0),
		Vector2(10.0, 4.0),
		Vector2(-11.0, 10.0),
	]
	for zone_idx in grid.get_room_zones(room_index):
		var center_world := grid.cell_to_world(grid.get_zone_center(zone_idx))
		var count := rng.randi_range(2, 3)
		for i in range(count):
			# Row 2 = tall ornate white vase; Row 1 = medium two-handled amphora.
			var sheet_row := 2 if (i == 0 or rng.randf() < 0.65) else 1
			var sprite := Sprite2D.new()
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.texture = _make_frame_atlas(0, sheet_row)
			add_child(sprite)
			sprite.global_position = center_world + offsets[i % offsets.size()]
			_pot_sprites.append(sprite)
			_pot_rows.append(sheet_row)


func _shatter(trigger_cell: Vector2i) -> void:
	is_broken = true
	GameManager.play_pot_break_sfx()
	alert_emitted.emit(trigger_cell)
	_detect(ERROR_ID, ERROR_WEIGHT)
	var tween := create_tween()
	for frame_col in [1, 2, 3]:
		tween.tween_callback(_set_all_frames.bind(frame_col))
		if frame_col < 3:
			tween.tween_interval(BREAK_FRAME_TIME)


func _set_all_frames(frame_col: int) -> void:
	for i in range(_pot_sprites.size()):
		var sprite := _pot_sprites[i]
		if sprite != null and is_instance_valid(sprite):
			sprite.texture = _make_frame_atlas(frame_col, _pot_rows[i])


func _make_frame_atlas(col: int, row: int) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = POTS_TEXTURE
	atlas.region = Rect2(
		float(col * FRAME_SIZE),
		float(row * FRAME_SIZE),
		float(FRAME_SIZE),
		float(FRAME_SIZE))
	return atlas
