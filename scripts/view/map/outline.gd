extends MeshInstance3D
## Outlines an area of ground, lying along it: what is being dragged over, where a
## building would go, or the building that is selected.

const LandView := preload("res://scripts/view/map/land_view.gd")
const Palette := preload("res://scripts/view/palette.gd")

const AREA := Palette.CHOSEN
const GOOD := Palette.GOOD
const POOR := Palette.POOR  ## It can go here, but there is a drawback.
const BAD := Palette.BAD
const SELECTED := Palette.CHOSEN
const FILL := 0.22
const MOST_FILLED := 1600  ## Cells. A bigger area is only outlined.

var color := AREA
var rect := Rect2i()

var _cells: Array[Vector2i] = []
var _land: LandView
var _wide := 0.0


func setup(land: LandView) -> void:
	_land = land
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.render_priority = 60  # Over the mist, to show why nothing can be built there.
	material_override = material


## `wide` is how thick the line should be, in cells.
func show_area(area: Rect2i, shade: Color, wide := 0.05) -> void:
	if area == rect and _cells.is_empty() and shade == color and is_equal_approx(wide, _wide):
		return
	_cells = []
	rect = area
	color = shade
	_wide = wide
	visible = area.has_area()
	if visible:
		_draw()


## The same for cells that needn't make a square, each once.
func show_cells(cells: Array[Vector2i], shade: Color, wide := 0.05) -> void:
	if cells == _cells and shade == color and is_equal_approx(wide, _wide):
		return
	_cells = cells
	rect = Rect2i()
	color = shade
	_wide = wide
	visible = not cells.is_empty()
	if visible:
		_draw_cells()


func clear_area() -> void:
	show_area(Rect2i(), AREA)


func _draw() -> void:
	var on_map := rect.intersection(LandView.WorldMap.WHOLE)
	if not on_map.has_area():
		visible = false
		return
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if on_map.get_area() <= MOST_FILLED:
		lines.surface_set_color(Color(color, FILL))
		for cell in LandView.WorldMap.cells_in(on_map):
			var at := [_above(cell), _above(cell + Vector2i(1, 0)), _above(cell + Vector2i(1, 1)), _above(cell + Vector2i(0, 1))]
			for i: int in [0, 1, 2, 0, 2, 3]:
				lines.surface_add_vertex(at[i])
	lines.surface_set_color(Color(color, 0.95))
	var corners := [on_map.position, Vector2i(on_map.end.x, on_map.position.y), on_map.end, Vector2i(on_map.position.x, on_map.end.y)]
	for i in 4:
		var from: Vector2i = corners[i]
		var to: Vector2i = corners[(i + 1) % 4]
		var step := (to - from).sign()
		var inward := Vector3(-step.y, 0.0, step.x) * _wide
		while from != to:
			var a := _above(from) + Vector3.UP * 0.01
			var b := _above(from + step) + Vector3.UP * 0.01
			_add_line(lines, a, b, inward)
			from += step
	lines.surface_end()
	mesh = lines


func _draw_cells() -> void:
	var there: Dictionary[Vector2i, bool] = {}
	for cell in _cells:
		if LandView.WorldMap.WHOLE.has_point(cell):
			there[cell] = true
	if there.is_empty():
		visible = false
		return
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell in there:
		var round_it: Array[Vector2i] = [cell, cell + Vector2i(1, 0), cell + Vector2i(1, 1), cell + Vector2i(0, 1)]
		var at := round_it.map(_above)
		lines.surface_set_color(Color(color, FILL))
		for i: int in [0, 1, 2, 0, 2, 3]:
			lines.surface_add_vertex(at[i])
		lines.surface_set_color(Color(color, 0.95))
		for i in 4:
			var step := round_it[(i + 1) % 4] - round_it[i]
			if there.has(cell + Vector2i(step.y, -step.x)):
				continue
			var a: Vector3 = at[i] + Vector3.UP * 0.01
			var b: Vector3 = at[(i + 1) % 4] + Vector3.UP * 0.01
			var inward := Vector3(-step.y, 0.0, step.x) * _wide
			_add_line(lines, a, b, inward)
	lines.surface_end()
	mesh = lines


## With a thinner dark one outside it.
func _add_line(lines: ImmediateMesh, a: Vector3, b: Vector3, inward: Vector3) -> void:
	for side: Array in [[inward * -0.5, Palette.RIM], [inward, Color(color, 0.95)]]:
		lines.surface_set_color(side[1])
		for point: Vector3 in [a, b, b + side[0], a, b + side[0], a + side[0]]:
			lines.surface_add_vertex(point)


func _above(corner: Vector2i) -> Vector3:
	return Vector3(corner.x - 0.5, maxf(_land.corner(corner.x, corner.y), LandView.SEA_LEVEL) + 0.03, corner.y - 0.5)
