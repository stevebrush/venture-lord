extends RefCounted
## Converts between the sim's square grid and the isometric screen.
##
## The tile layer does the projection. This asks it where the first tiles land
## and works from that, so fractional positions (someone partway between cells)
## come out right and the maths lives in one place.

var _layer: TileMapLayer
var _origin: Vector2
var _axis_x: Vector2
var _axis_y: Vector2


func _init(layer: TileMapLayer) -> void:
	_layer = layer
	_origin = layer.map_to_local(Vector2i.ZERO)
	_axis_x = layer.map_to_local(Vector2i(1, 0)) - _origin
	_axis_y = layer.map_to_local(Vector2i(0, 1)) - _origin


## Whole numbers are the middle of a cell; halves are its edges.
func to_world(grid: Vector2) -> Vector2:
	return _origin + offset(grid)


## The screen offset for a distance on the grid.
func offset(grid: Vector2) -> Vector2:
	return _axis_x * grid.x + _axis_y * grid.y


func to_cell(world: Vector2) -> Vector2i:
	return _layer.local_to_map(world)


## The four corners of a footprint, starting from the one furthest away.
func outline(rect: Rect2i) -> PackedVector2Array:
	var from := Vector2(rect.position) - Vector2(0.5, 0.5)
	var to := Vector2(rect.end) - Vector2(0.5, 0.5)
	return PackedVector2Array([
		to_world(from), to_world(Vector2(to.x, from.y)),
		to_world(to), to_world(Vector2(from.x, to.y)),
	])


## The nearest corner of a footprint, where its building is anchored.
func front_corner(rect: Rect2i) -> Vector2:
	return to_world(Vector2(rect.end) - Vector2(0.5, 0.5))
