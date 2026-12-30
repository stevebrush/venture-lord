extends MeshInstance3D
## Where people walk, while a building is being placed, or where those who are hired at the chosen one have been: a blue border round each cell, with two footprints in it. Those under
## the building are red if it would be in the way. See footfall.gd.

const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Footfall := preload("res://scripts/sim/footfall.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Palette := preload("res://scripts/view/palette.gd")

const WALKED := Color(Palette.NEWS, 0.85)
const BLOCKED := Palette.BAD
const GAP := 0.05  ## Cells, from the edge of a cell to its border,
const LINE := 0.035  ## and how thick that is.
const EDGES := 10

var blocked := MeshInstance3D.new()

var _land: LandView
var _cells: Dictionary[Vector2i, float] = {}
var _day := -1
var _rect := Rect2i(-1, -1, 0, 0)
var _rounds_of := Vector2i(-1, -1)  ## The building whose people's rounds these are, and when they were last looked up.


func setup(land: LandView, like: StandardMaterial3D) -> void:
	_land = land
	var material: StandardMaterial3D = like.duplicate()
	material.no_depth_test = false  # They lie on the ground, behind whatever stands there.
	add_child(blocked)
	for each: MeshInstance3D in [self, blocked]:
		each.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		each.material_override = material
	visible = false


## `rect` is where the building would stand, or nothing if it would be in nobody's way.
func show_tracks(sim: Colony, rect: Rect2i) -> void:
	if not visible or sim.day() != _day or _rounds_of.x >= 0:
		_rounds_of = Vector2i(-1, -1)
		_day = sim.day()
		_cells = Footfall.tracks(sim)
		_rect = Rect2i(-1, -1, 0, 0)
	visible = true
	if rect != _rect:
		_rect = rect
		var under: Array[Vector2i] = []
		var others: Array[Vector2i] = []
		for cell in _cells:
			(under if rect.has_point(cell) else others).append(cell)
		mesh = _marks(others, WALKED)
		blocked.mesh = _marks(under, BLOCKED)


## Where the people of a watch house or a workshop have walked lately.
func show_rounds(place: Building, tick: int) -> void:
	var now := Vector2i(place.id, tick / 20)
	if visible and now == _rounds_of:
		return
	visible = true
	_rounds_of = now
	_cells = Staff.rounds(place)
	mesh = _marks(_cells.keys(), WALKED)
	blocked.mesh = null


func hide_tracks() -> void:
	_rounds_of = Vector2i(-1, -1)
	visible = false


func _marks(cells: Array[Vector2i], color: Color) -> ArrayMesh:
	if cells.is_empty():
		return null
	var points := PackedVector3Array()
	for cell in cells:
		_border(points, Vector2(cell))
		var way := Footfall.heading(_cells, cell)
		for foot: float in [-1.0, 1.0]:  # One a little before the other.
			var at := Vector2(cell) + way.orthogonal() * foot * 0.13 + way * foot * 0.10
			_round(points, at + way * 0.07, way, Vector2(0.130, 0.080))
			_round(points, at - way * 0.145, way, Vector2(0.055, 0.060))
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(color)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


func _border(points: PackedVector3Array, middle: Vector2) -> void:
	var out := 0.5 - GAP
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var along := way.orthogonal()
		var a := middle + way * out - along * out
		var b := middle + way * out + along * out
		var c := middle + way * (out - LINE) + along * (out - LINE)
		var d := middle + way * (out - LINE) - along * (out - LINE)
		for at: Vector2 in [a, b, c, a, c, d]:
			points.append(_at(at))


## Part of a footprint, `size` long and wide from its middle.
func _round(points: PackedVector3Array, middle: Vector2, way: Vector2, size: Vector2) -> void:
	for i in EDGES:
		points.append(_at(middle))
		for k: int in [i, i + 1]:
			var angle := TAU * k / EDGES
			points.append(_at(middle + way * cos(angle) * size.x + way.orthogonal() * sin(angle) * size.y))


func _at(place: Vector2) -> Vector3:
	return Vector3(place.x, maxf(_land.height_at(place), LandView.SEA_LEVEL) + 0.05, place.y)
