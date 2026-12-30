extends MeshInstance3D
## Arrows that go up from the building that is chosen or being placed and come down on each that it does something to, or from whatever
## gives the thing that the map is showing. They are green, and yellower the nearer to the edge of its reach a building
## is. A high red one is for harm. One picture where they begin says what they are for. They grow out once and then hold still. They are drawn over everything, the bands too: see bands_view.gd.

const Palette := preload("res://scripts/view/palette.gd")
const Pen := preload("res://scripts/view/pen.gd")
const Tubes := preload("res://scripts/view/map/tubes.gd")

const AT_START := 0.5  ## How strong each is where it begins. It is whole from halfway on.
const HARMS := Palette.BAD
const STEPS := 28
const RISES := 0.22  ## Of how far it goes,
const LEAST := 0.8  ## but at least and at most so many cells.
const MOST := 3.0
const GROWS := 0.35  ## Seconds.
const RADIUS := 1.9  ## Points.
const APART := 15.0  ## Points to either side of the middle that arrows for good and for harm begin, for their pictures to stand side by side.
const HEAD := Vector2(20, 7.5)  ## How long the cone is, and its radius.

var _grown := 0.0
var _from_what := 0
var _shown := 0
var _pictures: Array[Sprite3D] = []


func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	material_override = Tubes.material(63)


## Each of `arcs` is where it begins, where it ends and its color, and `sources` has the picture for each place where some begin. `what` stands
## for the building they are about: they grow anew for another.
func show_arcs(arcs: Array[Array], sources: Dictionary[Vector3, Texture2D], what: int, camera: Camera3D, delta: float) -> void:
	visible = not arcs.is_empty()
	if not visible:
		_from_what = 0
		return
	_show_pictures(sources, camera)
	if what != _from_what:
		_from_what = what
		_grown = 0.0
	_grown = minf(1.0, _grown + delta / GROWS)
	var now := hash([arcs, _grown, camera.global_basis, camera.size])
	if now == _shown:
		return
	_shown = now
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for arc in arcs:
		_add(lines, arc[0], arc[1], arc[2], camera)
	lines.surface_end()
	mesh = lines


func _show_pictures(sources: Dictionary[Vector3, Texture2D], camera: Camera3D) -> void:
	while _pictures.size() < sources.size():
		var picture := Sprite3D.new()
		picture.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		picture.no_depth_test = true
		picture.shaded = false
		picture.render_priority = 64  # Over the arrows.
		add_child(picture)
		_pictures.append(picture)
	var places := sources.keys()
	for i in _pictures.size():
		_pictures[i].visible = i < places.size()
		if i < places.size():
			_pictures[i].texture = sources[places[i]]
			_pictures[i].pixel_size = Tubes.point(camera) / Pen.DETAIL
			_pictures[i].position = places[i]


func _add(lines: ImmediateMesh, from: Vector3, to: Vector3, color: Color, camera: Camera3D) -> void:
	var size := Tubes.point(camera)
	var is_harm := color == HARMS  # Which goes higher, as two buildings may do good and harm to each other.
	var up := Vector3.UP * clampf(from.distance_to(to) * RISES, LEAST, MOST) * (7.0 if is_harm else 4.0)
	var points := PackedVector3Array()
	for i in STEPS + 1:
		var along := i / float(STEPS) * _grown
		points.append(from.lerp(to, along) + up * along * (1.0 - along))
	var tip := points[STEPS]
	# The line ends just where the cone begins, however the steps fall.
	var long := minf(HEAD.x * size, from.distance_to(to) * _grown * 0.6)
	while points.size() > 2 and points[-2].distance_to(tip) < long:
		points.remove_at(points.size() - 1)
	var inner := points[-2]
	var outer := points[-1]
	var low := 0.0
	var high := 1.0
	for again in 10:
		var half := (low + high) / 2.0
		if inner.lerp(outer, half).distance_to(tip) > long:
			low = half
		else:
			high = half
	points[-1] = inner.lerp(outer, low)
	var colors := PackedColorArray()
	var edges := PackedColorArray()
	for i in points.size():
		var strong := lerpf(AT_START, 1.0, minf(1.0, i * 2.0 / points.size()))
		colors.append(Color(color, strong))
		edges.append(Color(Tubes.EDGE, Tubes.EDGE.a * strong))
	var radius := HEAD.y * size * minf(1.0, long / (HEAD.x * size))
	var edge := Tubes.EDGE_WIDE * size
	var way := (tip - points[-1]).normalized()
	Tubes.add_tube(lines, points, edges, RADIUS * size + edge, camera)
	Tubes.add_cone(lines, points[-1] - way * edge, tip + way * edge * 2.5, radius + edge * 1.4, Tubes.EDGE, camera)
	Tubes.add_tube(lines, points, colors, RADIUS * size, camera)
	Tubes.add_cone(lines, points[-1], tip, radius, color, camera)
