extends MeshInstance3D
## Rubber bands from where a place of work would go to the closest of each of the three things. One hangs slack and green while it is near,
## and is straight and yellow at the edge of its reach, where it twangs for a while at each tug. Past that it snaps, and leaves a gray stub that
## points the way.

const JobRating := preload("res://scripts/sim/job_rating.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Pen := preload("res://scripts/view/pen.gd")
const RatingLook := preload("res://scripts/view/rating_look.gd")
const Tubes := preload("res://scripts/view/map/tubes.gd")

const PLUCKED_FROM := 0.8  ## Of its reach, from where it is tight enough to twang.
const STUB := 52.0  ## Points.
const SPRINGS := 0.28  ## Seconds for the ends to fly back when it snaps.
const APART := 0.6  ## Radians between stubs, for their pictures not to cover each other.
const SAGS := 18.0  ## Points, for one with no pull on it.
const WIDEST := 2.9
const THINNEST := 1.5
const EDGE_WIDE := 0.9  ## The dark edge.
const END := 4.0  ## How far across half of the round end is, where one is fastened.
const STIFF := 260.0  ## How fast it bounces,
const DAMPED := 13.0  ## and how soon it stops.
const STEPS := 24
const TWANG := 7.0  ## Points to either side when it is plucked,
const DIES := 1.7  ## how fast that dies away, a second,
const TURNS := 52.0  ## and how fast it goes, in radians a second.
const PLUCKED_BY := 2.5  ## Cells that it is pulled to twang as much as it can.

var _bands: Dictionary[int, Dictionary] = {}
var _pictures: Dictionary[int, Sprite3D] = {}


func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	material_override = Tubes.material(61)
	for part: int in JobRating.Part.values():
		var picture := Sprite3D.new()
		picture.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		picture.no_depth_test = true
		picture.shaded = false
		picture.render_priority = 62
		add_child(picture)
		_pictures[part] = picture


## `wanted` has, by Part, where each begins ("from") and ends ("to"), and how much of its reach that is ("pull").
func show_bands(wanted: Dictionary[int, Dictionary], camera: Camera3D, delta: float) -> void:
	for part: int in _pictures:
		_pictures[part].visible = wanted.has(part)
		if not wanted.has(part):
			_bands.erase(part)
	visible = not wanted.is_empty()
	if not visible:
		return
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in wanted:
		_move(part, wanted[part], delta)
	_fan_out(camera)
	for part in wanted:
		if _bands[part]["torn"] >= 0.0:
			_add_torn(lines, part, camera)
		else:
			_add(lines, part, camera)
	for part in wanted:  # Over all of the bands. They share the one where they begin, so it has no color of theirs.
		if _bands[part]["torn"] < 0.0:
			_add_end(lines, _bands[part]["to"], Palette.within_reach(_bands[part]["pull"]), camera)
	_add_end(lines, wanted.values()[0]["from"], Palette.CHOSEN, camera)
	lines.surface_end()
	mesh = lines


func _move(part: int, now: Dictionary, delta: float) -> void:
	var pull: float = now["pull"]
	var way: Vector3 = now["to"] - now["from"]
	if not _bands.has(part):
		_bands[part] = {"pull": pull, "sag": 0.0, "speed": 0.0, "way": way, "twang": 0.0, "since": 0.0, "torn": SPRINGS if pull > 1.0 else -1.0, "angle": 0.0}
	var band := _bands[part]
	if pull > 1.0:
		band["torn"] = minf(SPRINGS, maxf(0.0, band["torn"]) + delta)
	elif band["torn"] >= 0.0:  # It catches again, with a bounce.
		band["torn"] = -1.0
		band["twang"] = 1.0
		band["since"] = 0.0
		band["pull"] = 1.0
		band["sag"] = 0.0
		band["speed"] = 0.0
	if pull > PLUCKED_FROM and pull <= 1.0:  # Each tug sets it going again.
		band["twang"] = minf(1.0, band["twang"] + band["way"].distance_to(way) / PLUCKED_BY)
	band["way"] = way
	band["twang"] *= exp(-DIES * delta)
	band["since"] += delta
	band["from"] = now["from"]
	band["to"] = now["to"]
	band["pull"] = lerpf(band["pull"], pull, 1.0 - exp(-14.0 * delta))
	var rests := SAGS * maxf(0.0, 1.0 - band["pull"])
	var left := minf(delta, 0.05)
	while left > 0.0:  # In small steps, or it would fly apart when frames are slow.
		var step := minf(left, 0.008)
		band["speed"] += ((rests - band["sag"]) * STIFF - band["speed"] * DAMPED) * step
		band["sag"] += band["speed"] * step
		left -= step


func _add(lines: ImmediateMesh, part: int, camera: Camera3D) -> void:
	var band := _bands[part]
	var size := Tubes.point(camera)
	var from: Vector3 = band["from"]
	var to: Vector3 = band["to"]
	var pull: float = band["pull"]
	var color := Palette.within_reach(pull)
	var side := (to - from).cross(camera.global_basis.z).normalized() * size
	var down: Vector3 = -camera.global_basis.y * band["sag"] * size
	# As a string does: all of it to and fro, and in halves twice as fast, which dies away sooner.
	var twang: float = band["twang"]
	var whole := TWANG * twang * cos(band["since"] * TURNS)
	var halves := TWANG * 0.45 * twang * twang * cos(band["since"] * TURNS * 2.0)
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	for i in STEPS + 1:
		var along := i / float(STEPS)
		points.append(from.lerp(to, along) + down * 4.0 * along * (1.0 - along) + side * (whole * sin(along * PI) + halves * sin(along * TAU)))
		colors.append(color)
	_add_tube(lines, points, colors, lerpf(WIDEST, THINNEST, clampf(pull, 0.0, 1.0)) / 2.0 * size, camera)
	_show_picture(part, points[STEPS / 2], size, false)


func _add_end(lines: ImmediateMesh, at: Vector3, color: Color, camera: Camera3D) -> void:
	var size := Tubes.point(camera)
	Tubes.add_ball(lines, at, (END + EDGE_WIDE) * size, Tubes.EDGE, camera)
	Tubes.add_ball(lines, at, END * size, color, camera)


## With a dark edge.
func _add_tube(lines: ImmediateMesh, points: PackedVector3Array, colors: PackedColorArray, radius: float, camera: Camera3D) -> void:
	var edges := PackedColorArray()
	edges.resize(points.size())
	edges.fill(Tubes.EDGE)
	Tubes.add_tube(lines, points, edges, radius + EDGE_WIDE * Tubes.point(camera), camera)
	Tubes.add_tube(lines, points, colors, radius, camera)


func _show_picture(part: int, at: Vector3, size: float, is_far: bool) -> void:
	_pictures[part].texture = RatingLook.icons([] if is_far else [part], [part], RatingLook.IN_WINDOW)
	_pictures[part].pixel_size = size / Pen.DETAIL
	_pictures[part].global_position = at


## Turns stubs that point nearly the same way apart, those that point just the same way too, so that each picture can be seen.
func _fan_out(camera: Camera3D) -> void:
	var torn: Array = []  # The angle, and the Part.
	for part in _bands:
		if _bands[part]["torn"] >= 0.0:
			torn.append([_on_screen(_bands[part]["way"], camera).angle(), part])
	torn.sort()
	var count := torn.size()
	# Begins after the widest gap, so that the rest only ever get larger.
	var first := 0
	var widest := -1.0
	for i in count:
		var gap: float = torn[i][0] - torn[i - 1][0] + (TAU if i == 0 else 0.0)
		if gap > widest:
			widest = gap
			first = i
	var angles: Array[float] = []
	for i in count:
		angles.append(torn[(first + i) % count][0] + (TAU if first + i >= count else 0.0))
	for again in 40:
		for i in count - 1:
			var short := APART - (angles[i + 1] - angles[i])
			if short > 0.001:
				angles[i] -= short / 2.0
				angles[i + 1] += short / 2.0
	for i in count:
		_bands[torn[(first + i) % count][1]]["angle"] = angles[i]


## Which way that goes as the camera sees it: right and up.
static func _on_screen(way: Vector3, camera: Camera3D) -> Vector2:
	return Vector2(way.dot(camera.global_basis.x), way.dot(camera.global_basis.y))


## The two ends of one that has snapped, flying back. The one by the place that is being chosen leaves a stub.
func _add_torn(lines: ImmediateMesh, part: int, camera: Camera3D) -> void:
	var band := _bands[part]
	var size := Tubes.point(camera)
	var gone := ease(band["torn"] / SPRINGS, 0.4)
	var way := _on_screen(band["way"], camera)
	var half := way.length() / 2.0
	var color := Palette.POOR.lerp(Palette.MISSING, gone)
	var colors := PackedColorArray([color, color])
	var radius := lerpf(THINNEST, WIDEST, gone) / 2.0 * size
	var out := Vector2.from_angle(lerp_angle(way.angle(), band["angle"], gone)) * lerpf(half, minf(STUB * size, half), gone)
	var end: Vector3 = band["from"] + camera.global_basis.x * out.x + camera.global_basis.y * out.y
	_add_tube(lines, PackedVector3Array([band["from"], end]), colors, radius, camera)
	if gone < 0.98:
		var back := way.normalized() * half * (1.0 - gone)
		_add_tube(lines, PackedVector3Array([band["to"], band["to"] - camera.global_basis.x * back.x - camera.global_basis.y * back.y]), colors, radius, camera)
	_show_picture(part, end, size, true)
