extends Node
## Prototype autoload: builds the procedural casino grid and places actors.
## Run-level state lives in RunManager, not here (AGENTS.md section 5).

# Constants
const START_ROOMS: int = 7
const MAX_ROOMS: int = 15
const SEED_STEP: int = 7919
const MACHINES_PER_ROW_MIN: int = 2
const MACHINES_PER_ROW_MAX: int = 4
const MIN_ROOM_SIDE_FOR_MACHINES: int = 5
const PREFERRED_ROOM_SIDE_FOR_MACHINES: int = 7
enum GAME_STATE{
	starting,
	searching,
	heist,
	improvising,
	end_match
}
const SLOT_MACHINE : PackedScene = preload("res://Scenes/prefabs/animated/slot_machine.tscn")
const  REFILL_TABLE : PackedScene = preload("res://Scenes/prefabs/animated/refill_table.tscn")

# Variables
var map_size: int
var exp_mult: float
var game_state: GAME_STATE
var bounty: int
var grid: CasinoGrid = null
var debug_day: int = 0
var spawned_props: Array[Node2D] = []


func _ready() -> void:
	# Keep the fixed camera fitted if the window is resized.
	get_viewport().size_changed.connect(_configure_camera)
	check_if_loaded()
	if game_state != GAME_STATE.searching:
		return
	initialize_for_day(get_current_day())


func _process(_delta: float) -> void:
	# Autoloads can be ready before the main scene exists; retry until it does.
	if grid == null:
		check_if_loaded()
		if game_state == GAME_STATE.searching:
			initialize_for_day(get_current_day())


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	# The prototype stays in `starting` after setup, so F1 works while it is loaded.
	if (event as InputEventKey).keycode == KEY_F1 and grid != null:
		debug_next_day()


func check_if_loaded() -> void:
	var scenario := get_tree().get_first_node_in_group("scenario")
	var player_node := get_tree().get_first_node_in_group("player")
	if scenario != null and player_node != null:
		game_state = GAME_STATE.searching


func get_current_day() -> int:
	if debug_day > 0:
		return debug_day
	return maxi(RunManager.day, 1)


func get_rooms_for_day(day: int) -> int:
	return mini(START_ROOMS + day - 1, MAX_ROOMS)


## Daily difficulty still grows with the number of rooms; the grid derives the
## square map size from it (CasinoGrid.generate).
func get_new_exp_mult() -> float:
	return float(map_size) / 10.0


## Rebuilds the whole prototype for [param day]: grid, walls, props and actors.
func initialize_for_day(day: int) -> void:
	_clear_spawned_props()
	var run_seed := RunManager.run_seed
	if run_seed == 0:
		run_seed = randi()
	var day_seed := run_seed + day * SEED_STEP
	grid = CasinoGrid.new()
	grid.generate(day_seed, get_rooms_for_day(day))
	map_size = grid.width
	TerrainGenerator.map_size = map_size
	exp_mult = get_new_exp_mult()
	game_state = GAME_STATE.starting
	bounty = 0
	TerrainGenerator.draw_terrain()
	_spawn_slot_machines(day_seed)
	# Deferred so the player and NPC nodes finish their own _ready first.
	call_deferred("_place_actors", day_seed)


## Prototype shortcut: F1 advances one day and regenerates everything.
func debug_next_day() -> void:
	debug_day = get_current_day() + 1
	initialize_for_day(debug_day)
	print("Casino prototype: day %d, map %dx%d, rooms %d" % [
		debug_day, grid.width, grid.height, grid.room_count()])


func next_stage() -> void:
	game_state = GAME_STATE.starting


func _clear_spawned_props() -> void:
	for prop in spawned_props:
		if is_instance_valid(prop):
			prop.queue_free()
	spawned_props.clear()


func _spawn_slot_machines(day_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = day_seed ^ 0x9E3779B9
	var rooms := _ordered_machine_rooms(rng)
	var rows_to_place := rng.randi_range(1, 2)
	var placed := 0
	for room in rooms:
		if placed >= rows_to_place:
			break
		if _contains(room, grid.entrance) or _contains(room, grid.exit):
			continue
		var count := mini(
			rng.randi_range(MACHINES_PER_ROW_MIN, MACHINES_PER_ROW_MAX), room.size.x - 2)
		if count < MACHINES_PER_ROW_MIN:
			continue
		for start_x in _machine_row_starts(room, count):
			var cells: Array[Vector2i] = []
			for i in range(count):
				# First floor row: the sprite's base touches the wall band above it.
				cells.append(Vector2i(start_x + i, room.position.y))
			if not _free_footprint(cells):
				continue
			_reserve_footprint(cells, true)
			if not _grid_stays_connected():
				_reserve_footprint(cells, false)
				continue
			_spawn_machine_cells(cells)
			placed += 1
			break


## Rooms that can host a machine row: large ones first, then the rest.
func _ordered_machine_rooms(rng: RandomNumberGenerator) -> Array[Rect2i]:
	var rooms := grid.get_rooms()
	_shuffle(rooms, rng)
	var ordered: Array[Rect2i] = []
	for room in rooms:
		if room.size.x >= MACHINES_PER_ROW_MAX and room.size.y >= PREFERRED_ROOM_SIDE_FOR_MACHINES:
			ordered.append(room)
	for room in rooms:
		if room.size.x < MACHINES_PER_ROW_MAX or room.size.y < MIN_ROOM_SIDE_FOR_MACHINES:
			continue
		if room.size.y >= PREFERRED_ROOM_SIDE_FOR_MACHINES:
			continue
		ordered.append(room)
	return ordered


## Candidate left edges for a row: centered first, then every other position.
func _machine_row_starts(room: Rect2i, count: int) -> Array[int]:
	var first := room.position.x
	var last := room.end.x - count
	var starts: Array[int] = []
	var seen: Dictionary = {}
	var center := room.position.x + (room.size.x - count) / 2
	for candidate in [center, first, last]:
		if candidate < first or candidate > last or seen.has(candidate):
			continue
		seen[candidate] = true
		starts.append(candidate)
	for x in range(first, last + 1):
		if not seen.has(x):
			starts.append(x)
	return starts


func _spawn_machine_cells(cells: Array[Vector2i]) -> void:
	for cell in cells:
		var machine := SLOT_MACHINE.instantiate() as Node2D
		if machine == null:
			continue
		var parent := get_tree().current_scene
		parent.add_child(machine)
		# The prefab sets z_index 1; share z with the player so y-sorting works.
		machine.z_index = 0
		machine.global_position = grid.cell_to_world(cell)
		machine.add_to_group("slot_machine_spawn")
		if machine.has_method("refresh_grid_cell"):
			machine.call("refresh_grid_cell")
		spawned_props.append(machine)


## The 1x2 footprint is the wall row plus the first floor row; only the floor
## cell blocks movement, while the sprite is drawn upward against the wall.
func _free_footprint(cells: Array[Vector2i]) -> bool:
	for cell in cells:
		if not grid.is_walkable(cell) or grid.has_prop(cell):
			return false
		if grid.is_walkable(cell + Vector2i.UP):
			return false
	return true


func _reserve_footprint(cells: Array[Vector2i], present: bool) -> void:
	for cell in cells:
		grid.set_prop(cell, present)


func _grid_stays_connected() -> bool:
	if not grid.is_cell_connected(grid.entrance, grid.exit):
		return false
	for center in grid.get_room_centers():
		if grid.can_occupy(center) and not grid.is_cell_connected(grid.entrance, center):
			return false
	return true


func _contains(rect: Rect2i, cell: Vector2i) -> bool:
	return rect.has_point(cell)


## Room centers are kept free so every room stays reachable after props.
func _is_room_center(cell: Vector2i) -> bool:
	for center in grid.get_room_centers():
		if center == cell:
			return true
	return false


func _place_actors(day_seed: int) -> void:
	if grid == null:
		return
	var used: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = day_seed ^ 0x5f3759df
	# Keep the interaction cell in front of every machine free for other props.
	for node in get_tree().get_nodes_in_group("slot_machine_spawn"):
		var machine := node as Node2D
		if machine != null:
			used[grid.world_to_cell(machine.global_position) + Vector2i.DOWN] = true
	var player_node := get_tree().get_first_node_in_group("player") as Node2D
	if player_node != null and player_node.has_method("set_room"):
		player_node.call("set_room", grid.entrance_room)
	used[grid.entrance] = true
	grid.player_cell = grid.entrance
	for npc_node in get_tree().get_nodes_in_group("npc"):
		var npc := npc_node as Node2D
		if npc == null:
			continue
		var npc_room := _pick_npc_room(rng)
		if npc.has_method("set_spawn_room"):
			npc.call("set_spawn_room", npc_room)
		used[grid.get_room_center(npc_room)] = true
		if npc.has_method("refresh_alert_connections"):
			npc.call("refresh_alert_connections")
	for prop_node in get_tree().get_nodes_in_group("interactive"):
		var prop := prop_node as Node2D
		if prop == null or prop.is_in_group("slot_machine_spawn"):
			continue
		var cell := _pick_prop_cell(used, grid.entrance, 2, rng)
		if cell == Vector2i(-1, -1):
			continue
		prop.global_position = grid.cell_to_world(cell)
		used[cell] = true
		if prop.has_method("refresh_grid_cell"):
			prop.call("refresh_grid_cell")
	_configure_camera()


## Picks a room for the NPC that is never the player's starting room.
func _pick_npc_room(rng: RandomNumberGenerator) -> int:
	var candidates: Array[int] = []
	for i in range(grid.room_count()):
		if i == grid.entrance_room:
			continue
		if i == grid.exit_room and grid.room_count() > 2:
			continue
		candidates.append(i)
	if candidates.is_empty():
		for i in range(grid.room_count()):
			if i != grid.entrance_room:
				candidates.append(i)
	if candidates.is_empty():
		return grid.entrance_room
	return candidates[rng.randi_range(0, candidates.size() - 1)]


## Fixed camera that frames and centers the whole level after every rebuild.
func _configure_camera() -> void:
	var scene := get_tree().current_scene
	if scene == null or grid == null:
		return
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node != null:
		var player_camera := player_node.get_node_or_null("Camera2D") as Camera2D
		if player_camera != null:
			player_camera.enabled = false
	var camera := scene.get_node_or_null("LevelCamera") as Camera2D
	if camera == null:
		return
	camera.enabled = true
	camera.position_smoothing_enabled = false
	var world_size := Vector2(
		grid.width * CasinoGrid.CELL_SIZE,
		grid.height * CasinoGrid.CELL_SIZE)
	camera.position = world_size * 0.5
	var view := get_viewport().get_visible_rect().size
	var scale := minf(view.x * 0.95 / world_size.x, view.y * 0.95 / world_size.y)
	camera.zoom = Vector2(scale, scale)
	camera.make_current()


## Picks a free cell inside a room for a prop without cutting the map in two.
func _pick_prop_cell(used: Dictionary, origin: Vector2i, min_distance: int, rng: RandomNumberGenerator) -> Vector2i:
	var candidates := grid.get_free_cells()
	_shuffle(candidates, rng)
	for cell in candidates:
		if used.has(cell) or cell == grid.exit or _is_room_center(cell):
			continue
		if not grid.is_in_room(cell):
			continue
		if absi(cell.x - origin.x) + absi(cell.y - origin.y) < min_distance:
			continue
		return cell
	return Vector2i(-1, -1)


func _shuffle(cells: Array, rng: RandomNumberGenerator) -> void:
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var temp = cells[i]
		cells[i] = cells[j]
		cells[j] = temp
