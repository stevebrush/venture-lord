extends MeshInstance3D
## The cells that something reaches, as a line round them all that shows through trees, or how good each cell is, as a color on the ground.

const LandView := preload("res://scripts/view/map/land_view.gd")
const Palette := preload("res://scripts/view/palette.gd")
const WaterTable := preload("res://scripts/sim/water_table.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const WORTH := Palette.GOOD_GROUND
const FADES := 3.0  ## Cells from its edge that the color of a kind of ground takes to fade away.
const FAINTEST := 0.05  ## How strong the color of the worst place is,
const STRONGEST := 0.55  ## and of the best.

## How each kind of ground looks for a well.
const GROUND := {
	WaterTable.Ground.NONE: Palette.BAD_GROUND, WaterTable.Ground.ORDINARY: Palette.POOR_GROUND, WaterTable.Ground.GOOD: Palette.GOOD_WATER,
}

var _land: LandView
var _shown := 0


func setup(land: LandView) -> void:
	_land = land
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


static func _material(is_over: bool) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	made.vertex_color_use_as_albedo = true
	made.vertex_color_is_srgb = true
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	made.render_priority = 60
	made.no_depth_test = is_over
	return made


## A line round cells. `wide` is how thick it is.
func show_edge(there: Dictionary[Vector2i, int], color: Color, wide: float) -> void:
	visible = not there.is_empty()
	var now := hash([there, color, snappedf(wide, 0.01)])
	if not visible or now == _shown:
		return
	_shown = now
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material(true))
	_add_edge(lines, there, Palette.RIM, wide * 1.8)
	_add_edge(lines, there, color, wide)
	lines.surface_end()
	mesh = lines


func _add_edge(lines: ImmediateMesh, there: Dictionary[Vector2i, int], color: Color, wide: float) -> void:
	lines.surface_set_color(color)
	for cell in there:
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if there.has(cell + way):
				continue
			var out := Vector2(cell) + Vector2(way) * 0.5
			var along := Vector2(way).orthogonal() * (0.5 + wide / 2.0)  # A little over the end, to fill the corners.
			var aside := Vector2(way) * wide / 2.0
			for at: Vector2 in [out - along - aside, out + along - aside, out + along + aside, out - along - aside, out + along + aside, out - along + aside]:
				lines.surface_add_vertex(_above(at, 0.05))


## Colors cells, the stronger the more each is worth, up to `most`. `now` stands for all of it, as looking through so many cells
## each frame would take too long.
func show_worth(worth: Dictionary[Vector2i, int], most: int, now: int) -> void:
	visible = not worth.is_empty()
	if not visible or now == _shown:
		return
	var colors: Dictionary[Vector2i, Color] = {}
	for cell in worth:
		colors[cell] = Color(WORTH, lerpf(FAINTEST, STRONGEST, worth[cell] / float(most)))
	show_colors(colors, now)


## What water lies under the ground, wherever anyone has been. Only the good, if it isn't a well that is being placed.
func show_water(map: WorldMap, only_good: bool) -> void:
	var now := hash([map.explored_count, only_good, map.get_instance_id()])
	visible = true
	if now == _shown:
		return
	var kinds: Dictionary[Vector2i, int] = {}
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		if not map.is_explored(cell) or map.is_water(cell):
			continue
		var ground := WaterTable.at(map, cell)
		kinds[cell] = ground if ground == WaterTable.Ground.GOOD or not only_good else -1
	_shown = now
	var deep := _depths(kinds)
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	for cell in kinds:
		if kinds[cell] < 0 or deep.get(cell, INF) > FADES + 1.0:
			continue
		var color: Color = GROUND[kinds[cell]]
		var middle := _above(Vector2(cell), 0.035)
		var corners: Array[Vector3] = []
		var strong: Array[Color] = []
		for out: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
			corners.append(_above(Vector2(cell) + Vector2(out) * 0.5, 0.035))
			var least: float = deep.get(cell, INF)
			for beside: Vector2i in [cell + Vector2i(out.x, 0), cell + Vector2i(0, out.y), cell + out]:
				if kinds.has(beside):
					least = minf(least, deep.get(beside, INF)) if kinds[beside] == kinds[cell] else 0.0
				if least == 0.0:
					break
			strong.append(_faded(color, least - 0.5 if least > 0.0 else 0.0))
		for i in 4:
			points.append_array([middle, corners[i], corners[(i + 1) % 4]])
			colors.append_array([_faded(color, deep[cell]), strong[i], strong[(i + 1) % 4]])
	_lay(points, colors)


## The strip along all water that is too close to it to build on, wherever anyone has been.
func show_shore(map: WorldMap) -> void:
	var now := hash([map.explored_count, map.get_instance_id()])
	visible = true
	if now == _shown:
		return
	var there: Dictionary[Vector2i, Color] = {}
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		if map.is_water(cell) or not map.is_explored(cell):
			continue
		for beside in WorldMap.cells_in(Rect2i(cell - Vector2i.ONE, Vector2i(3, 3))):
			if map.in_bounds(beside) and map.is_water(beside):
				there[cell] = Palette.BAD_GROUND
				break
	show_colors(there, now)


## How far each cell is from the edge of its kind of ground, in cells, as far as the colors go. The sea and what nobody has seen are no edge.
static func _depths(kinds: Dictionary[Vector2i, int]) -> Dictionary[Vector2i, float]:
	var deep: Dictionary[Vector2i, float] = {}
	var edge: Array[Vector2i] = []
	const ROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
	for cell in kinds:
		for way in ROUND:
			if kinds.get(cell + way, kinds[cell]) != kinds[cell]:
				deep[cell] = 0.5
				edge.append(cell)
				break
	var far := 0.5
	while far <= FADES:
		far += 1.0
		var next: Array[Vector2i] = []
		for cell in edge:
			for way in ROUND:
				var beside := cell + way
				if not deep.has(beside) and kinds.get(beside, -2) == kinds[cell]:
					deep[beside] = far
					next.append(beside)
		edge = next
	return deep


static func _faded(color: Color, far: float) -> Color:
	var left := clampf(1.0 - far / FADES, 0.0, 1.0)
	return Color(color, color.a * left * left)


## The water has no color. With `is_over`, trees and buildings don't hide it, and a gap shows each cell by itself.
func show_colors(shown: Dictionary[Vector2i, Color], now: int, is_over := false) -> void:
	if is_over and visible and now == _shown:
		return
	visible = true
	_shown = now
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	for cell in shown:
		if not WorldMap.WHOLE.has_point(cell) or _land.map.is_water(cell):
			continue
		var strong := shown[cell]
		var middle := _above(Vector2(cell), 0.035)
		var corners: Array[Vector3] = []
		for out: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(_above(Vector2(cell) + out * (0.46 if is_over else 0.5), 0.035))
		for i in 4:
			points.append_array([middle, corners[i], corners[(i + 1) % 4]])
			for k in 3:
				colors.append(strong)
	_lay(points, colors, is_over)


func _lay(points: PackedVector3Array, colors: PackedColorArray, is_over := false) -> void:
	var made := ArrayMesh.new()
	if not points.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_COLOR] = colors
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		made.surface_set_material(0, _material(is_over))
	mesh = made


func _above(at: Vector2, by: float) -> Vector3:
	return Vector3(at.x, maxf(_land.height_at(at), LandView.SEA_LEVEL) + by, at.y)
