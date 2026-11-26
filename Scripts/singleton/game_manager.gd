extends Node
## Prototype autoload: builds the procedural casino grid and places actors.
## Run-level state lives in RunManager, not here (AGENTS.md section 5).

# Variables
var map_size: int
var exp_mult: float
var game_state: GAME_STATE
var bounty: int
var noise: FastNoiseLite
var grid: CasinoGrid = null

# Constants
const MIN_SIZE: int = 20
enum GAME_STATE{
	starting,
	searching,
	heist,
	improvising,
	end_match
}
const SLOT_MACHINE : PackedScene = preload("res://Scenes/prefabs/animated/slot_machine.tscn")
const  REFILL_TABLE : PackedScene = preload("res://Scenes/prefabs/animated/refill_table.tscn")

# Nodes
@onready var casino_layer : TileMapLayer = get_tree().get_first_node_in_group("scenario")
@onready var player : CharacterBody2D = get_tree().get_first_node_in_group("player")


func _ready() -> void:
	check_if_loaded()
	# Skip setup when the casino scene is not loaded (e.g. the run flow starts at the menu).
	if game_state != GAME_STATE.searching:
		return
	map_size = get_new_size()
	grid = CasinoGrid.new()
	var run_seed := RunManager.run_seed
	if run_seed == 0:
		run_seed = randi()
	grid.generate(run_seed, map_size)
	TerrainGenerator.map_size = map_size
	exp_mult = get_new_exp_mult()
	game_state = GAME_STATE.starting
	bounty = 0
	TerrainGenerator.draw_terrain()
	call_deferred("_place_actors")


func _process(delta: float) -> void:
	pass


func check_if_loaded() -> void:
	if casino_layer and player:
		game_state = GAME_STATE.searching


func get_new_size() -> int:
	return MIN_SIZE + (randi() % 11)


func get_new_exp_mult() -> float:
	return map_size / 10


func next_stage() -> void:
	game_state = GAME_STATE.starting


func _place_actors() -> void:
	if grid == null:
		return
	var used: Dictionary = {}
	var player_node := get_tree().get_first_node_in_group("player") as Node2D
	if player_node != null and player_node.has_method("set_cell"):
		player_node.call("set_cell", grid.entrance)
		used[grid.entrance] = true
	grid.player_cell = grid.entrance
	for npc_node in get_tree().get_nodes_in_group("npc"):
		var npc := npc_node as Node2D
		if npc != null and npc.has_method("set_spawn_cell"):
			var spawn := _pick_cell(used, grid.entrance, 5)
			npc.call("set_spawn_cell", spawn)
			used[spawn] = true
	for prop_node in get_tree().get_nodes_in_group("interactive"):
		var prop := prop_node as Node2D
		if prop != null:
			var cell := _pick_cell(used, grid.entrance, 2)
			prop.global_position = grid.cell_to_world(cell)
			used[cell] = true
			if prop.has_method("refresh_grid_cell"):
				prop.call("refresh_grid_cell")


func _pick_cell(used: Dictionary, origin: Vector2i, min_distance: int) -> Vector2i:
	var candidates := grid.get_walkable_cells()
	candidates.shuffle()
	for cell in candidates:
		if used.has(cell) or cell == grid.exit:
			continue
		if absi(cell.x - origin.x) + absi(cell.y - origin.y) < min_distance:
			continue
		return cell
	return candidates[0] if not candidates.is_empty() else Vector2i.ZERO
