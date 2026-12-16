extends TileMapLayer
## Draws the terrain.

const Art := preload("res://scripts/view/placeholder_art.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


func _init() -> void:
	tile_set = Art.tile_set()


func show_map(map: WorldMap) -> void:
	clear()
	for cell in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE)):
		var variant := absi(hash(cell)) % Art.TILE_VARIANTS
		set_cell(cell, 0, Vector2i(variant, map.terrain_at(cell)))
