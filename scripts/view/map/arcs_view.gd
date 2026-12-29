extends MeshInstance3D
## On trial: lines with arrowheads that go up from the building that is chosen or being placed and come down on each that it does something
## to: green for good and red for harm. They grow out once, when it is chosen, and then hold still.

const HELPS := Color(0.62, 0.88, 0.42)
const HARMS := Color(1.0, 0.30, 0.20)
const FAINT := 0.35  ## How strong one is that brings a building nothing it doesn't have.
const AT_START := 0.25  ## How strong each is where they all begin, for them not to run together.
const STEPS := 24
const RISES := 0.22  ## Of how far it goes,
const LEAST := 0.8  ## but at least and at most so many cells.
const MOST := 3.0
const GROWS := 0.35  ## Seconds.
const HEAD := 6.0  ## How long an arrowhead is, in widths of the line.

var _grown := 0.0
var _from_what := 0
var _shown := 0


func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	material.render_priority = 61
	material_override = material


## Each of `arcs` is where it begins, where it ends and its color. `what` stands for the building they are about: they grow anew for another.
func show_arcs(arcs: Array[Array], what: int, camera: Camera3D, wide: float, delta: float) -> void:
	visible = not arcs.is_empty()
	if not visible:
		_from_what = 0
		return
	if what != _from_what:
		_from_what = what
		_grown = 0.0
	_grown = minf(1.0, _grown + delta / GROWS)
	var back := camera.global_basis.z
	var now := hash([arcs, _grown, back, snappedf(wide, 0.01)])
	if now == _shown:
		return
	_shown = now
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for arc in arcs:
		_draw(lines, arc[0], arc[1], arc[2], back, wide)
	lines.surface_end()
	mesh = lines


func _draw(lines: ImmediateMesh, from: Vector3, to: Vector3, color: Color, back: Vector3, wide: float) -> void:
	var up := Vector3.UP * clampf(from.distance_to(to) * RISES, LEAST, MOST) * (7.0 if color == HARMS else 4.0)  # Harm goes higher, as two buildings may do good and harm to each other.
	var points: Array[Vector3] = []
	for i in STEPS + 1:
		var along := i / float(STEPS) * _grown
		points.append(from.lerp(to, along) + up * along * (1.0 - along))
	var tip := points[STEPS]
	var length := 0.0  # The line stops where the arrowhead begins.
	var last := STEPS
	while last > 1 and length < wide * HEAD:
		length += points[last].distance_to(points[last - 1])
		last -= 1
	for i in last:
		var side := (points[i + 1] - points[i]).cross(back).normalized() * wide / 2.0
		var near := Color(color, color.a * lerpf(AT_START, 1.0, minf(1.0, i / float(STEPS) * 2.0)))
		var next := Color(color, color.a * lerpf(AT_START, 1.0, minf(1.0, (i + 1) / float(STEPS) * 2.0)))
		for each: Array in [[points[i] - side, near], [points[i] + side, near], [points[i + 1] + side, next], [points[i] - side, near], [points[i + 1] + side, next], [points[i + 1] - side, next]]:
			lines.surface_set_color(each[1])
			lines.surface_add_vertex(each[0])
	var out := (tip - points[last]).cross(back).normalized() * wide * HEAD * 0.42
	lines.surface_set_color(color)
	for at: Vector3 in [points[last] - out, points[last] + out, tip]:
		lines.surface_add_vertex(at)
