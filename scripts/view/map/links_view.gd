extends MeshInstance3D
## Pipes on the ground between the building that is chosen or being placed and the others that matter to it: gold from what makes it
## a good place to work, with a pattern that runs toward it, gray and still from what is too far, and red from what harms it.

const LandView := preload("res://scripts/view/map/land_view.gd")
const LINK := preload("res://scripts/view/map/link.gdshader")
const Reach := preload("res://scripts/sim/reach.gd")

enum Kind { HELPS, TOO_FAR, HARMS }

const COLORS := {
	Kind.HELPS: Color(0.95, 0.74, 0.20, 0.95), Kind.TOO_FAR: Color(0.62, 0.61, 0.58, 0.80), Kind.HARMS: Color(0.90, 0.20, 0.13, 0.95),
}
const WIDE := 0.13  ## Cells, to either side.
const STEP := 0.5
const ROUND := 12  ## Sides, enough to look round.

var _land: LandView
var _shown := 0


func setup(land: LandView) -> void:
	_land = land
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = LINK
	material.render_priority = 61  # Over the mist, and the lit cells.
	material_override = material
	visible = false


## Each has where it goes "from" and "to", as rects, and its "kind".
func show_links(links: Array[Dictionary], wide := WIDE) -> void:
	visible = not links.is_empty()
	var now := hash([links, snappedf(wide, 0.01)])
	if not visible or now == _shown:
		return
	_shown = now
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	lines.surface_set_color(Color.WHITE)
	lines.surface_set_normal(Vector3.UP)
	lines.surface_set_tangent(Plane(Vector3.RIGHT, 1.0))
	lines.surface_set_uv(Vector2.ZERO)
	lines.surface_set_uv2(Vector2.ZERO)
	for i in 3:  # So that there is always something in it.
		lines.surface_add_vertex(Vector3.ZERO)
	for link in links:
		_add(lines, link, wide)
	lines.surface_end()
	mesh = lines


## From wall to wall, and not from middle to middle.
func _add(lines: ImmediateMesh, link: Dictionary, wide: float) -> void:
	var from := Reach.middle(link["from"])
	var to := Reach.middle(link["to"])
	var long := from.distance_to(to)
	var way := (to - from).normalized()
	var start := _leaves(link["from"], way)
	var end := long - _leaves(link["to"], -way)
	if end - start < STEP:
		return
	var steps := ceili((end - start) / STEP)
	lines.surface_set_color(COLORS[link["kind"]])
	lines.surface_set_uv2(Vector2(0.0 if link["kind"] == Kind.TOO_FAR else 1.0, 0.0))
	var side := Vector3(-way.y, 0.0, way.x)
	var heading := Vector3(way.x, 0.0, way.y)
	for i in steps:
		var ends: Array[float] = [lerpf(start, end, i / float(steps)), lerpf(start, end, (i + 1) / float(steps))]
		var middles: Array[Vector3] = [_on_land(from + way * ends[0], wide), _on_land(from + way * ends[1], wide)]
		lines.surface_set_tangent(Plane((middles[1] - middles[0]).normalized(), 1.0))
		for k in ROUND:
			var out: Array[Vector3] = [_out(side, k), _out(side, k + 1)]
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				_corner(lines, middles[corner.x] + out[corner.y] * wide, out[corner.y], ends[corner.x])
			if i == 0:
				for at: Vector3 in [Vector3.ZERO, out[1], out[0]]:
					_corner(lines, middles[0] + at * wide, -heading, ends[0])
			if i == steps - 1:
				for at: Vector3 in [Vector3.ZERO, out[0], out[1]]:
					_corner(lines, middles[1] + at * wide, heading, ends[1])


## The way out from the middle of the pipe, to one of the edges round it.
static func _out(side: Vector3, k: int) -> Vector3:
	return side * cos(TAU * k / ROUND) + Vector3.UP * sin(TAU * k / ROUND)


## Where the middle of the pipe is, with the pipe lying on the ground.
func _on_land(at: Vector2, wide: float) -> Vector3:
	return Vector3(at.x, maxf(_land.height_at(at), LandView.SEA_LEVEL) + wide + 0.03, at.y)


func _corner(lines: ImmediateMesh, at: Vector3, normal: Vector3, along: float) -> void:
	lines.surface_set_normal(normal)
	lines.surface_set_uv(Vector2(along, 0.0))
	lines.surface_add_vertex(at)


## How far it is from the middle of a building to its edge, going this way.
static func _leaves(rect: Rect2i, way: Vector2) -> float:
	var half := Vector2(rect.size) / 2.0
	return minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
