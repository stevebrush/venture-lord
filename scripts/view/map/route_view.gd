extends MeshInstance3D
## The way that water carriers go, as a dashed line on the ground: blue where it is safe, and red where people could
## lie in wait for them with nobody to see it.

const LandView := preload("res://scripts/view/map/land_view.gd")
const ReachView := preload("res://scripts/view/map/reach_view.gd")

const SAFE := ReachView.WATER
const OPEN := Color(0.95, 0.20, 0.13, 0.9)
const WIDE := 0.10  ## Cells, to either side.
const NEAR := Color(0.50, 0.90, 0.30, 0.95)  ## To what is close enough to a place of work.
const FAIR := Color(1.0, 0.80, 0.20, 0.95)  ## To what will do, though there is better.
const THIN := 0.025
const DASH := 0.62  ## Of each cell. The rest is a gap.

var safe := SAFE
var dash := DASH  ## 1 for a line with no gaps.

var _land: LandView
var _shown := 0


func setup(land: LandView) -> void:
	_land = land
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Straight from one place to another, as show_ways() takes it.
static func straight(from: Vector2, to: Vector2) -> Array:
	var steps := maxi(1, roundi(from.distance_to(to)))
	return range(steps + 1).map(func(i: int) -> Vector2: return from.lerp(to, i / float(steps)))


## Each of `ways` is the cells from one end to the other. `open` has those that nobody guards. `colors` has one for each way instead.
func show_ways(ways: Array, open: Dictionary, wide := WIDE, colors: Array[Color] = []) -> void:
	visible = ways.any(func(way: Array) -> bool: return way.size() > 1)
	var now := hash([ways, open, snappedf(wide, 0.01), colors])
	if not visible or now == _shown:
		return
	_shown = now
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for number in ways.size():
		var way: Array = ways[number]
		for i in way.size() - 1:
			lines.surface_set_color(colors[number] if not colors.is_empty() else OPEN if open.has(way[i]) else safe)
			var from := Vector2(way[i])
			var to := from.lerp(Vector2(way[i + 1]), dash)
			var side := (to - from).normalized().orthogonal() * wide
			var points: Array[Vector3] = []
			for at: Vector2 in [from - side, from + side, to - side, to + side]:
				points.append(Vector3(at.x, maxf(_land.height_at(at), LandView.SEA_LEVEL) + 0.06, at.y))
			for j: int in [0, 1, 3, 0, 3, 2]:
				lines.surface_add_vertex(points[j])
	lines.surface_end()
	mesh = lines
