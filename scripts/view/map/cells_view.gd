extends MeshInstance3D
## Lights the cells that a building reaches, each a little smaller than it is so that they can be counted, with a line round them all.
## The light lies on the ground, under whatever stands there. The line shows through trees.

const LandView := preload("res://scripts/view/map/land_view.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const HELPS := Color(1.0, 0.92, 0.62)
const HARMS := Color(1.0, 0.36, 0.24)
const OTHERS := Color(0.98, 0.66, 0.34)  ## What others of the same kind reach already.
const WATER := Color(0.45, 0.78, 1.0)
const LIGHT := 0.08
const GAP := 0.05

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


## What all of `rects` reach together. `wide` is how thick the line is.
func show_cells(rects: Array[Rect2i], within: float, color: Color, wide: float, is_lit := true) -> void:
	visible = not rects.is_empty() and within > 0.0
	var now := hash([rects, within, color, snappedf(wide, 0.01), is_lit])
	if not visible or now == _shown:
		return
	_shown = now
	var there: Dictionary[Vector2i, bool] = {}
	for rect in rects:
		for cell in Reach.cells(rect, within):
			if WorldMap.WHOLE.has_point(cell):
				there[cell] = true
	if there.is_empty():
		visible = false
		return
	var lines := ImmediateMesh.new()
	if is_lit:
		lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material(false))
		lines.surface_set_color(Color(color, LIGHT))
		for cell in there:
			var low := Vector2(cell) - Vector2.ONE * (0.5 - GAP)
			var high := Vector2(cell) + Vector2.ONE * (0.5 - GAP)
			var round_it: Array[Vector2] = [low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)]
			for i in 4:  # By way of its middle, as a hillside may fold there.
				for at: Vector2 in [Vector2(cell), round_it[i], round_it[(i + 1) % 4]]:
					lines.surface_add_vertex(_above(at, 0.04))
		lines.surface_end()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material(true))
	lines.surface_set_color(Color(color, 0.65))
	for cell in there:
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if there.has(cell + way):
				continue
			var out := Vector2(cell) + Vector2(way) * 0.5
			var along := Vector2(way).orthogonal() * 0.5
			var inward := -Vector2(way) * wide
			for at: Vector2 in [out - along, out + along, out + along + inward, out - along, out + along + inward, out - along + inward]:
				lines.surface_add_vertex(_above(at, 0.05))
	lines.surface_end()
	mesh = lines


func _above(at: Vector2, by: float) -> Vector3:
	return Vector3(at.x, maxf(_land.height_at(at), LandView.SEA_LEVEL) + by, at.y)
