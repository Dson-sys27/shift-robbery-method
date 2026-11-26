extends Node

@onready var map_size = GameManager.map_size
@onready var casino_layer : TileMapLayer = get_tree().get_first_node_in_group("scenario")
const TILE_SIZE = 16	
const TILE_PATTERNS : Dictionary = {
	"floor" : 0,
	"bottom_wall" : 1,
	"right_wall" : 4,
	"left_wall" : 5,
	"right_corner" : 6,
	"left_corner" : 7
}

#Solución dibujado en una capa 
#func create_terrain() -> void:
	#for x in map_size:	
		#for y in map_size:
			#var tile_pos : Vector2i
			#var pattern_index : int
			#var pattern : TileMapPattern
			#tile_pos = Vector2i(x, y)
			#pattern_index = get_pattern_from_pos(x, y)
			#if(pattern_index != -1):
				#pattern = casino_layer.tile_set.get_pattern(pattern_index)
				#casino_layer.set_pattern(tile_pos, pattern)

#func get_pattern_from_pos(x : int, y : int) -> int:
	#var index : int = 0
	#if((x == map_size - 1)):
		#if(y != 0):
			#index = TILE_PATTERNS.get("right_wall")
		#else:
			#index = TILE_PATTERNS.get("right_corner")
	#elif((x == 0)):
		#if(y != 0):
			#index = TILE_PATTERNS.get("left_wall")
		#else:
			#index = TILE_PATTERNS.get("left_corner")
	#elif(y == 0 and x > 0 and x < map_size - 1):
			#index = TILE_PATTERNS.get("bottom_wall") 
	#elif(y > 3):
		#index = TILE_PATTERNS.get("floor")
	#else:
		#index = -1
	#return index
	
# Draws the logical grid into the existing TileMapLayer.
func draw_terrain() -> void:
	var grid: CasinoGrid = GameManager.grid
	if casino_layer == null or casino_layer.tile_set == null or grid == null:
		return
	casino_layer.clear()
	for cell in grid.get_all_cells():
		var index: int = TILE_PATTERNS["floor"] if grid.is_walkable(cell) else _wall_pattern(cell, grid)
		casino_layer.set_pattern(Vector2i(cell.x, cell.y), casino_layer.tile_set.get_pattern(index))


func _wall_pattern(cell: Vector2i, grid: CasinoGrid) -> int:
	if cell.x == 0 and cell.y == 0:
		return TILE_PATTERNS["left_corner"]
	if cell.x == grid.width - 1 and cell.y == 0:
		return TILE_PATTERNS["right_corner"]
	if cell.x == 0:
		return TILE_PATTERNS["left_wall"]
	if cell.x == grid.width - 1:
		return TILE_PATTERNS["right_wall"]
	# Internal room walls use the horizontal wall pattern for this prototype.
	return TILE_PATTERNS["bottom_wall"]

