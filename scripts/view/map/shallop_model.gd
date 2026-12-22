extends RefCounted
## A shallop of about 1607, made by code: open, with oars, and a mast with one sail. Its bow
## is at +X and the waterline at zero.

const Maker := preload("res://scripts/view/map/maker.gd")

const PLANK := Color(0.30, 0.19, 0.10)
const RAIL := Color(0.13, 0.08, 0.045)
const INSIDE := Color(0.36, 0.25, 0.145)
const SPAR := Color(0.27, 0.175, 0.095)
const SAIL := Color(0.62, 0.55, 0.42)
## Along the hull: where, half as wide as it is there, and how high the side stands.
const STATIONS := [
	[-1.22, 0.20, 0.27], [-0.95, 0.30, 0.22], [-0.5, 0.36, 0.18], [0.0, 0.38, 0.17], [0.5, 0.36, 0.18],
	[0.9, 0.27, 0.22], [1.2, 0.12, 0.29], [1.32, 0.01, 0.34],
]
const FLOOR := 0.02
const THWARTS: Array[float] = [-0.82, -0.40, 0.02, 0.44, 0.86]
const OARS := 4  ## On each side.
const MAST := 0.62


static func make(wood: Material, under_way: bool) -> ArrayMesh:
	var maker := Maker.new()
	for i in STATIONS.size() - 1:
		var a: Array = STATIONS[i]
		var b: Array = STATIONS[i + 1]
		for side: float in [-1.0, 1.0]:
			# Two strakes, the upper one standing out a little over the lower.
			for level: Array in [[-0.12, 0.45, 0.5, 0.90, PLANK * 0.85], [0.5, 0.94, 1.0, 1.0, PLANK]]:
				var at := []
				for part: Array in [[a, level[0], level[1]], [b, level[0], level[1]], [b, level[2], level[3]], [a, level[2], level[3]]]:
					var high: float = part[1] if part[1] < 0.0 else part[0][2] * part[1]
					at.append(Vector3(part[0][0], high, side * part[0][1] * part[2]))
				var out := Vector3((a[1] - b[1]) * 1.5, 0.2, side).normalized()
				maker.quad(at, out, level[4], at.map(func(point: Vector3) -> Vector2: return Vector2(point.x, point.y)))
				maker.quad(at, -out, INSIDE * 0.7)
			var from := Vector3(a[0], a[2], side * a[1])
			var to := Vector3(b[0], b[2], side * b[1])
			_spar(maker, from, to, 0.022, RAIL)
		maker.quad([
			Vector3(a[0], FLOOR, -a[1] * 0.85), Vector3(b[0], FLOOR, -b[1] * 0.85), Vector3(b[0], FLOOR, b[1] * 0.85), Vector3(a[0], FLOOR, a[1] * 0.85),
		], Vector3.UP, INSIDE, [Vector2(a[0], 0), Vector2(b[0], 0), Vector2(b[0], 1), Vector2(a[0], 1)])
	var stern: Array = STATIONS[0]
	var end := [
		Vector3(stern[0], -0.12, -stern[1] * 0.45), Vector3(stern[0], -0.12, stern[1] * 0.45),
		Vector3(stern[0], stern[2], stern[1]), Vector3(stern[0], stern[2], -stern[1]),
	]
	maker.quad(end, Vector3.LEFT, PLANK * 0.8)
	maker.quad(end, Vector3.RIGHT, INSIDE * 0.7)
	maker.box(Vector3(stern[0] - 0.05, 0.06, 0), Vector3(0.07, 0.36, 0.03), RAIL)  # The rudder.
	for x in THWARTS:
		maker.box(Vector3(x, 0.10, 0), Vector3(0.09, 0.02, 0.62), INSIDE * 1.1)
	var top := Vector3(MAST - 0.03, 1.55, 0)
	_spar(maker, Vector3(MAST, FLOOR, 0), top, 0.028)
	for i in OARS:
		var x := -0.72 + i * 0.36
		for side: float in [-1.0, 1.0]:
			if under_way:
				var grip := Vector3(x, 0.26, side * 0.18)
				var blade := Vector3(x - 0.16, -0.04, side * 0.98)
				_spar(maker, grip, blade, 0.013)
				maker.box(blade, Vector3(0.05, 0.012, 0.20), SPAR, Basis(Vector3.RIGHT, side * 0.35))
			else:  # Laid along the thwarts.
				_spar(maker, Vector3(-0.85, 0.125 + i * 0.012, side * (0.05 + i * 0.022)), Vector3(0.42, 0.125 + i * 0.012, side * (0.07 + i * 0.022)), 0.012)
	if under_way:
		# A square of canvas held up and out by a sprit, a little full of wind.
		var foot := Vector3(MAST - 0.02, 0.62, 0)
		var peak := Vector3(MAST - 0.92, 1.62, 0.16)
		var clew := Vector3(MAST - 0.98, 0.66, 0.22)
		_spar(maker, foot + Vector3(0, 0.05, 0), peak, 0.014)
		const PARTS := 4
		for i in PARTS:
			for j in PARTS:
				var at := []
				for part: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
					var across := part.x / PARTS
					var down := part.y / PARTS
					var point := top.lerp(peak, across).lerp(foot.lerp(clew, across), down)
					at.append(point + Vector3(0, 0, sin(across * PI) * sin(down * PI) * 0.13))
				var uv := [Vector2(j, i), Vector2(j, i + 1), Vector2(j + 1, i + 1), Vector2(j + 1, i)]
				maker.quad(at, Vector3(0.1, 0.1, 1).normalized(), SAIL, uv)
				maker.quad(at, Vector3(-0.1, 0.1, -1).normalized(), SAIL * 0.78, uv)
	else:  # Brailed up against the mast.
		maker.tube([[0.0, 0.03, 0.03], [0.35, 0.06, 0.06], [0.8, 0.035, 0.035]], 6, SAIL * 0.85, Basis(), Vector3(MAST - 0.05, 0.62, 0))
	var mesh := ArrayMesh.new()
	maker.finish(mesh, wood)
	return mesh


static func _spar(maker: Maker, from: Vector3, to: Vector3, thick: float, color := SPAR) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.UP).normalized()
	maker.tube([[0.0, thick, thick], [from.distance_to(to), thick * 0.8, thick * 0.8]], 6, color, Basis(side.cross(along) * -1.0, along, side), from)
