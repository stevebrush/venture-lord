extends TileMapLayer
## Draws the terrain. It can't show how high the ground is, so slopes are shaded and
## bluffs are brown, until the 3D view takes over.

const Art := preload("res://scripts/view/placeholder_art.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


const SLOPE := Color(0.86, 0.86, 0.80)
const STEEPER := Color(0.74, 0.74, 0.68)
const BLUFF := Color(0.80, 0.55, 0.42)

var _shades: Dictionary[Vector2i, Color] = {}


func _init() -> void:
	tile_set = Art.tile_set()


func show_map(map: WorldMap) -> void:
	clear()
	_shades.clear()
	for cell in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE)):
		var variant := absi(hash(cell)) % Art.TILE_VARIANTS
		var kind := int(map.terrain_at(cell))
		if map.hollows.has(cell):
			kind = Art.HOLLOW
		elif map.dark.has(cell):
			kind = Art.DARK_EARTH
		set_cell(cell, 0, Vector2i(variant, kind))
		match map.slope_at(cell):
			0:
				pass
			1:
				_shades[cell] = SLOPE
			2:
				_shades[cell] = STEEPER
			_:
				_shades[cell] = BLUFF
	notify_runtime_tile_data_update()


func _use_tile_data_runtime_update(cell: Vector2i) -> bool:
	return _shades.has(cell)


func _tile_data_runtime_update(cell: Vector2i, tile: TileData) -> void:
	tile.modulate = _shades[cell]
