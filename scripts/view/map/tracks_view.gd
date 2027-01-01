extends MeshInstance3D
## Footprints, with a border round each cell. In blue they are where people walk, while a building is being placed, and those under it are
## red if it would be in the way (footfall.gd). In green, yellow and red they are the walks between a workshop, a watch house or a sick
## tent and the buildings that it is there for (trails.gd).

const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Footfall := preload("res://scripts/sim/footfall.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Palette := preload("res://scripts/view/palette.gd")

const WALKED := Color(Palette.NEWS, 0.85)
const BLOCKED := Palette.BAD
const GAP := 0.05  ## Cells, from the edge of a cell to its border,
const LINE := 0.035  ## and how thick that is.
const EDGES := 10
const FILLED := 0.38  ## How strong the color of a whole cell of a walk is,
const LARGER := 1.45  ## how much larger its footprints are,
const HIDDEN := 0.45  ## and how much of it shows through trees and roofs.

var blocked := MeshInstance3D.new()
var through := MeshInstance3D.new()  ## The walks again, faintly over whatever hides them.

var _land: LandView
var _cells: Dictionary[Vector2i, float] = {}
var _day := -1
var _rect := Rect2i(-1, -1, 0, 0)
var _trails_for := 0  ## What the walks that show were worked out for, if they do.


func setup(land: LandView, like: StandardMaterial3D) -> void:
	_land = land
	var material: StandardMaterial3D = like.duplicate()
	material.no_depth_test = false  # They lie on the ground, behind whatever stands there.
	add_child(blocked)
	for each: MeshInstance3D in [self, blocked]:
		each.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		each.material_override = material
	var over: StandardMaterial3D = like.duplicate()
	over.no_depth_test = true
	over.albedo_color = Color(1.0, 1.0, 1.0, HIDDEN)
	through.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	through.material_override = over
	add_child(through)
	visible = false


## `rect` is where the building would stand, or nothing if it would be in nobody's way.
func show_tracks(sim: Colony, rect: Rect2i) -> void:
	if not visible or sim.day() != _day or _trails_for != 0:
		_trails_for = 0
		through.mesh = null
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
		mesh = _marks(others, func(_cell: Vector2i) -> Color: return WALKED)
		blocked.mesh = _marks(under, func(_cell: Vector2i) -> Color: return BLOCKED)


## The walks between a building and those that it is there for, as Trails.of() gives them: green where they are short, then yellow, and red
## where they are too long. `key` is what they were worked out for.
func show_trails(trails: Dictionary, limits: Vector2, key: int) -> void:
	_day = -1
	if visible and key == _trails_for:
		return
	visible = true
	_trails_for = key
	var days: Dictionary[Vector2i, float] = trails["days"]
	var cells: Array[Vector2i] = []
	cells.assign(days.keys())
	mesh = _marks(cells, func(cell: Vector2i) -> Color: return Color(Palette.GOOD if days[cell] <= limits.x else Palette.POOR if days[cell] <= limits.y else Palette.BAD, 0.9), trails["ways"])
	through.mesh = mesh
	blocked.mesh = null


func hide_tracks() -> void:
	_trails_for = 0
	visible = false


func _marks(cells: Array[Vector2i], look: Callable, ways := {}) -> ArrayMesh:
	if cells.is_empty():
		return null
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	for cell in cells:
		var first := points.size()
		var larger := LARGER if ways.has(cell) else 1.0
		if ways.has(cell):
			_fill(points, Vector2(cell))
		var filled := points.size()
		_border(points, Vector2(cell))
		var way: Vector2 = ways[cell] if ways.has(cell) else Footfall.heading(_cells, cell)
		for foot: float in [-1.0, 1.0]:  # One a little before the other.
			var at := Vector2(cell) + (way.orthogonal() * foot * 0.13 + way * foot * 0.10) * larger
			_round(points, at + way * 0.07 * larger, way, Vector2(0.130, 0.080) * larger)
			_round(points, at - way * 0.145 * larger, way, Vector2(0.055, 0.060) * larger)
		var color: Color = look.call(cell)
		for i in points.size() - first:
			colors.append(color if first + i >= filled else Color(color, FILLED))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


func _fill(points: PackedVector3Array, middle: Vector2) -> void:
	var out := 0.5 - GAP
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		points.append(_at(middle + corner * out) - Vector3(0.0, 0.01, 0.0))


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
