extends RefCounted
## A supply ship of about 1607, made by code. Its bow is at +X and the waterline at zero.

const Maker := preload("res://scripts/view/map/maker.gd")

const HULL := Color(0.20, 0.125, 0.070)
const WALE := Color(0.085, 0.052, 0.032)
const PAINT := Color(0.42, 0.24, 0.065)
const DECK := Color(0.40, 0.29, 0.175)
const SPAR := Color(0.23, 0.145, 0.080)
const SAIL := Color(0.66, 0.60, 0.475)
const ROPE := Color(0.12, 0.09, 0.06)
## Along the hull: where, half as wide as it is there, and how high the side stands.
const STATIONS := [
	[-1.95, 0.30, 1.02], [-1.55, 0.40, 0.90], [-1.15, 0.47, 0.74], [-1.10, 0.48, 0.50], [-0.4, 0.52, 0.42],
	[0.55, 0.50, 0.44], [0.60, 0.49, 0.62], [1.15, 0.36, 0.66], [1.60, 0.14, 0.74], [1.72, 0.01, 0.78],
]
const MASTS := [[-1.15, 1.75, 0.72], [-0.15, 2.65, 1.15], [0.95, 2.20, 0.95]]  ## Where, how high, and half the widest yard.


static func make(wood: Material, under_sail: bool) -> ArrayMesh:
	var maker := Maker.new()
	for side: float in [-1.0, 1.0]:
		for i in STATIONS.size() - 1:
			var a: Array = STATIONS[i]
			var b: Array = STATIONS[i + 1]
			# From the waterline out to the widest part, and in again to the rail.
			var levels := [[-0.35, 0.55], [0.12, 1.0], [0.24, 1.02], [1.0, 0.86]]
			for j in levels.size() - 1:
				var at := []
				for part: Array in [[a, levels[j]], [b, levels[j]], [b, levels[j + 1]], [a, levels[j + 1]]]:
					var high: float = part[1][0] if part[1][0] < 0.5 else part[0][2]
					at.append(Vector3(part[0][0], high, side * part[0][1] * part[1][1]))
				var out := Vector3((a[1] - b[1]) * 1.5, 0.1 if j == 0 else 0.25, side).normalized()
				var color: Color = [HULL, WALE, HULL * 1.25 if a[0] > -1.12 else PAINT][j]
				maker.quad(at, out, color, at.map(func(point: Vector3) -> Vector2: return Vector2(point.x, point.y)))
				if j == 2:
					maker.quad(at, -out, HULL * 0.6)
	var stern: Array = STATIONS[0]
	for level: Array in [[-0.35, 0.55, 0.12, 1.0, HULL], [0.12, 1.0, 0.24, 1.02, WALE], [0.24, 1.02, stern[2], 0.86, PAINT]]:
		maker.quad([
			Vector3(stern[0], level[0], -stern[1] * level[1]), Vector3(stern[0], level[0], stern[1] * level[1]),
			Vector3(stern[0], level[2], stern[1] * level[3]), Vector3(stern[0], level[2], -stern[1] * level[3]),
		], Vector3.LEFT, level[4])
	for side: float in [-1.0, 1.0]:  # The windows of the great cabin.
		maker.box(Vector3(stern[0], 0.56, side * 0.12), Vector3(0.02, 0.16, 0.15), Color(0.035, 0.045, 0.05))
	for deck: Array in [[-1.93, -1.12, 0.70, 0.36], [-1.12, 0.58, 0.30, 0.45], [0.58, 1.42, 0.50, 0.28]]:
		maker.quad([
			Vector3(deck[0], deck[2], -deck[3]), Vector3(deck[1], deck[2], -deck[3]), Vector3(deck[1], deck[2], deck[3]), Vector3(deck[0], deck[2], deck[3]),
		], Vector3.UP, DECK, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	_spar(maker, Vector3(1.4, 0.68, 0), Vector3(2.55, 1.20, 0), 0.035)
	for mast: Array in MASTS:
		var foot := Vector3(mast[0], 0.3, 0)
		var top := Vector3(mast[0] - 0.05, mast[1], 0)
		_spar(maker, foot, top, 0.042)
		maker.tube([[0.0, 0.09, 0.09], [0.07, 0.12, 0.12]], 8, SPAR, Basis(), foot.lerp(top, 0.62))
		for tier: Array in [[0.60, 1.0, 0.24], [0.93, 0.66, 0.64]]:
			var middle := foot.lerp(top, tier[0]) + Vector3(0.05, 0, 0)
			var half: float = mast[2] * tier[1]
			_spar(maker, middle - Vector3(0, 0, half), middle + Vector3(0, 0, half), 0.022)
			if under_sail:
				_sail(maker, middle, foot.lerp(top, tier[2]) + Vector3(0.05, 0, 0), half)
			else:
				maker.tube([[-half * 0.9, 0.035, 0.035], [0.0, 0.055, 0.055], [half * 0.9, 0.035, 0.035]], 6, SAIL * 0.85, Basis(Vector3.RIGHT, PI / 2.0), middle - Vector3(0, 0.045, 0))
		for side: float in [-1.0, 1.0]:
			for i in 3:
				_spar(maker, Vector3(mast[0] - 0.18 + i * 0.15, 0.52, side * 0.42), foot.lerp(top, 0.64), 0.007, ROPE)
	# St George's cross at the main top.
	var flag := Vector3(MASTS[1][0] - 0.05, MASTS[1][1], 0)
	for part: Array in [[-0.42, 0.0, 0.0, 0.26, Color(0.78, 0.74, 0.66)], [-0.42, 0.0, 0.10, 0.16, Color(0.45, 0.03, 0.03)], [-0.25, -0.17, 0.0, 0.26, Color(0.45, 0.03, 0.03)]]:
		for face: float in [-1.0, 1.0]:
			var z := face * (0.004 if part[4].g > 0.5 else 0.008)
			maker.quad([
				flag + Vector3(part[0], part[2], z), flag + Vector3(part[1], part[2], z), flag + Vector3(part[1], part[3], z), flag + Vector3(part[0], part[3], z),
			], Vector3(0, 0, face), part[4])
	var mesh := ArrayMesh.new()
	maker.finish(mesh, wood)
	return mesh


## Full of wind, and a little narrower at the top.
static func _sail(maker: Maker, top: Vector3, foot: Vector3, half: float) -> void:
	const ACROSS := 6
	const DOWN := 4
	var point := func(i: int, j: int) -> Vector3:
		var across := i / float(ACROSS) * 2.0 - 1.0
		var down := j / float(DOWN)
		var belly := (1.0 - across * across * 0.8) * sin(down * PI * 0.85 + 0.15) * half * 0.42
		return top.lerp(foot, down) + Vector3(belly, 0, across * half * lerpf(0.92, 1.05, down))
	for i in ACROSS:
		for j in DOWN:
			var at := [point.call(i, j), point.call(i + 1, j), point.call(i + 1, j + 1), point.call(i, j + 1)]
			var out: Vector3 = (at[1] - at[0]).cross(at[3] - at[0]).normalized()
			out = out if out.x > 0.0 else -out
			var uv := [Vector2(j, i), Vector2(j, i + 1), Vector2(j + 1, i + 1), Vector2(j + 1, i)]
			maker.quad(at, out, SAIL, uv)
			maker.quad(at, -out, SAIL * 0.72, uv)


static func _spar(maker: Maker, from: Vector3, to: Vector3, thick: float, color := SPAR) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.UP).normalized()
	maker.tube([[0.0, thick, thick], [from.distance_to(to), thick * 0.65, thick * 0.65]], 6, color, Basis(side.cross(along) * -1.0, along, side), from)
