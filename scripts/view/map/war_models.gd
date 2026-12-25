extends RefCounted
## Models for the fighting, made by code: the palisade, the guardhouse, and what people fight
## with and wear. See war.gd.
##
## The palisade is made of parts, one for each cell of it, that run along x with the outside
## toward +z.

const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const Maker := preload("res://scripts/view/map/maker.gd")

const TALL := 1.12  ## In tiles. It was about fourteen feet high.
const STEP := 0.44  ## How high they stand to shoot over it.
const LOGS := 4  ## In each cell.
const BARK := Color(0.215, 0.145, 0.090)
const HEWN := Color(0.50, 0.35, 0.19)
const STEEL := Color(0.36, 0.38, 0.41)
const STEEL_DARK := Color(0.17, 0.18, 0.20)
const IRON := Color(0.30, 0.31, 0.33)
const SHAFT := Color(0.40, 0.28, 0.15)
const HIDE := Color(0.33, 0.20, 0.10)
const FEATHER := Color(0.33, 0.29, 0.24)
const CLOTH := Color(0.68, 0.66, 0.60)
const RED := Color(0.45, 0.02, 0.02)


# --- The palisade ------------------------------------------------------------


## A cell of wall. The logs aren't quite the same height, and there are a few to choose from.
static func wall(maker: Maker, variant: int) -> void:
	for i in LOGS:
		var dice := absi(hash(variant * 31 + i))
		var high := TALL - 0.10 + dice % 14 * 0.011
		var thick := 0.118 + dice / 14 % 5 * 0.004
		_log(maker, Vector3((i + 0.5) / LOGS - 0.5, 0, 0), high, thick, 0.85 + dice / 70 % 10 * 0.035)
	# A rail pegged along the inside, and the ledge they stand on.
	maker.box(Vector3(0, TALL * 0.70, -0.15), Vector3(1.0, 0.07, 0.06), BuildingModels.TIMBER_DARK)
	maker.box(Vector3(0, STEP - 0.03, -0.42), Vector3(1.0, 0.045, 0.50), BuildingModels.BOARDS * 0.9)
	if variant % 2 == 0:
		maker.box(Vector3(0, STEP / 2.0 - 0.03, -0.60), Vector3(0.07, STEP, 0.07), BuildingModels.TIMBER_DARK)


static func _log(maker: Maker, at: Vector3, high: float, thick: float, shade: float) -> void:
	maker.tube([[-0.5, thick, thick], [high - 0.15, thick * 0.97, thick * 0.97]], 7, BARK * shade, Basis(), at)
	maker.tube([[high - 0.15, thick * 0.97, thick * 0.97], [high, 0.022, 0.022]], 7, HEWN * shade, Basis(), at)


## The corners, where it swells out into a round bulwark.
static func corner(maker: Maker) -> void:
	const ROUND := 0.62
	const COUNT := 17
	for i in COUNT:
		var dice := absi(hash(i * 17))
		var way := Vector2.from_angle(TAU * i / COUNT) * ROUND
		_log(maker, Vector3(way.x, 0, way.y), TALL + 0.05 + dice % 12 * 0.011, 0.118, 0.85 + dice % 10 * 0.035)
	maker.tube([[STEP - 0.04, ROUND, ROUND], [STEP, ROUND, ROUND]], 14, BuildingModels.BOARDS * 0.8)


## The posts and beam of a gate.
static func gate_frame(maker: Maker) -> void:
	for side: float in [-1.0, 1.0]:
		maker.tube([[-0.5, 0.10, 0.10], [TALL + 0.36, 0.095, 0.095]], 8, BARK * 0.9, Basis(), Vector3(side * 0.47, 0, 0))
	maker.box(Vector3(0, TALL + 0.24, 0), Vector3(1.12, 0.12, 0.14), BuildingModels.TIMBER_DARK)
	maker.box(Vector3(0, 0.012, 0), Vector3(0.9, 0.024, 0.5), Color(0.23, 0.17, 0.105))  # Trodden earth.


## One leaf of it, which hangs at zero and reaches to +x.
static func gate_leaf(maker: Maker) -> void:
	for i in 3:
		maker.box(Vector3(0.07 + i * 0.135, TALL * 0.47, 0), Vector3(0.128, TALL * 0.90, 0.055), BuildingModels.BOARDS * (0.80 + i * 0.09))
	for high: float in [0.22, 0.78]:
		maker.box(Vector3(0.20, TALL * high, -0.045), Vector3(0.40, 0.075, 0.04), BuildingModels.TIMBER_DARK)
		maker.box(Vector3(0.15, TALL * high, 0.035), Vector3(0.28, 0.035, 0.015), IRON * 0.5)


## Where it will go, before there is anything of it but a trench and a stake.
static func trench(maker: Maker) -> void:
	maker.box(Vector3(0, 0.012, 0), Vector3(1.0, 0.024, 0.26), Color(0.10, 0.068, 0.040))
	maker.box(Vector3(0, 0.035, -0.24), Vector3(0.96, 0.08, 0.15), Color(0.23, 0.155, 0.088))
	maker.box(Vector3(-0.42, 0.15, 0.17), Vector3(0.04, 0.34, 0.04), HEWN)


## A short piece of it with a gate, for the picture in the Build window.
static func sample(maker: Maker) -> void:
	for x: int in [-2, -1, 1, 2]:
		var from := maker.points.size()
		wall(maker, x + 5)
		shift(maker, from, Vector3(x, 0, 0))
	gate(maker)


## A gate standing open.
static func gate(maker: Maker) -> void:
	gate_frame(maker)
	for side: float in [-1.0, 1.0]:
		var from := maker.points.size()
		gate_leaf(maker)
		for i in range(from, maker.points.size()):  # Standing open.
			var point := maker.points[i]
			maker.points[i] = Vector3(side * (0.42 + absf(point.z)), point.y, point.x + 0.08)


static func shift(maker: Maker, from: int, by: Vector3) -> void:
	for i in range(from, maker.points.size()):
		maker.points[i] += by


# --- The guardhouse ----------------------------------------------------------


## What stands before and on it: a flag, a rack of matchlocks and halberds, a drum and a
## brazier to light their matches at.
static func guard_yard(maker: Maker) -> void:
	const POLE := Vector3(-0.72, 0, 0.80)
	BuildingModels.beam(maker, POLE, POLE + Vector3.UP * 2.35, 0.045, BuildingModels.CUT_WOOD * 0.8)
	var flag := POLE + Vector3(0.36, 2.10, 0)
	maker.box(flag, Vector3(0.66, 0.42, 0.012), CLOTH)  # Saint George's cross.
	maker.box(flag, Vector3(0.66, 0.085, 0.018), RED)
	maker.box(flag, Vector3(0.10, 0.42, 0.018), RED)
	for x: float in [-0.12, 0.62]:
		maker.box(Vector3(x, 0.26, 0.84), Vector3(0.05, 0.52, 0.05), BuildingModels.TIMBER_DARK)
	maker.box(Vector3(0.25, 0.46, 0.84), Vector3(0.80, 0.05, 0.06), BuildingModels.TIMBER)
	for i in 6:
		var x := -0.04 + i * 0.115
		if i in [1, 4]:  # A halberd among the guns.
			BuildingModels.beam(maker, Vector3(x, 0, 0.96), Vector3(x, 1.22, 0.80), 0.022, SHAFT)
			maker.box(Vector3(x, 1.08, 0.80), Vector3(0.015, 0.16, 0.13), STEEL)
			maker.box(Vector3(x, 1.28, 0.79), Vector3(0.018, 0.16, 0.025), STEEL)
		else:
			BuildingModels.beam(maker, Vector3(x, 0.02, 0.97), Vector3(x, 0.30, 0.90), 0.036, SHAFT)
			BuildingModels.beam(maker, Vector3(x, 0.28, 0.905), Vector3(x, 0.86, 0.80), 0.020, IRON * 0.55)
	maker.tube([[0.0, 0.13, 0.13], [0.03, 0.14, 0.14]], 10, RED * 0.7, Basis(), Vector3(-0.38, 0, 0.92))
	maker.tube([[0.03, 0.128, 0.128], [0.21, 0.128, 0.128]], 10, Color(0.10, 0.15, 0.26), Basis(), Vector3(-0.38, 0, 0.92))
	maker.tube([[0.21, 0.14, 0.14], [0.24, 0.13, 0.13]], 10, CLOTH, Basis(), Vector3(-0.38, 0, 0.92))


## A guard post: a small platform on legs with a roof of bark, for two men to look out from.
static func guard_post(maker: Maker, stage: int, stages: int) -> void:
	const HIGH := 0.95
	var up := clampf(float(stage) / stages, 0.0, 1.0)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var tall := 1.85 if z > 0.0 else 1.62
			BuildingModels.beam(maker, Vector3(x * 0.40, 0, z * 0.40), Vector3(x * 0.34, maxf(0.3, tall * up), z * 0.34), 0.075, BARK * 1.2)
	if up < 0.5:
		return
	maker.box(Vector3(0, HIGH, 0), Vector3(0.88, 0.05, 0.88), BuildingModels.BOARDS * 0.9)
	if up < 1.0:
		return
	for side: float in [-1.0, 1.0]:
		BuildingModels.beam(maker, Vector3(side * 0.39, 0.10, -0.39), Vector3(side * 0.36, HIGH, 0.36), 0.045, BuildingModels.TIMBER_DARK)
		for rail: float in [0.14, 0.27]:  # Breast high, to shoot over.
			maker.box(Vector3(side * 0.39, HIGH + rail, 0), Vector3(0.04, 0.10, 0.84), BuildingModels.BOARDS * 0.8)
			maker.box(Vector3(0, HIGH + rail, side * 0.39), Vector3(0.84, 0.10, 0.04), BuildingModels.BOARDS * (0.8 if side > 0.0 else 0.7))
	maker.box(Vector3(0, 1.76, 0), Vector3(1.12, 0.05, 1.16), BARK * 1.5, Basis(Vector3.RIGHT, -0.27))
	for i in 5:  # Up a ladder behind.
		maker.box(Vector3(0, 0.16 + i * 0.17, -0.62 + i * 0.045), Vector3(0.26, 0.028, 0.028), BuildingModels.TIMBER)
	for side: float in [-0.13, 0.13]:
		BuildingModels.beam(maker, Vector3(side, 0, -0.66), Vector3(side, 1.05, -0.40), 0.035, BuildingModels.TIMBER)


# --- What they fight with ----------------------------------------------------


## Each is held in the right hand, as the tools in people_view.gd are: it points along +z when the arm
## hangs down, and up when the forearm is held out in front. Those that are aimed lie along
## the forearm instead.
static func gear(material: Material) -> Dictionary[String, ArrayMesh]:
	var made: Dictionary[String, ArrayMesh] = {}
	var maker := Maker.new()
	var keep := func(name: String) -> void:
		made[name] = ArrayMesh.new()
		maker.finish(made[name], material)
	_musket(maker, func(at: Vector3) -> Vector3: return Vector3(at.x, 0.15 - at.z, at.y + 0.10), 0.48)
	keep.call("aimed")
	# The bow bent: its stave upright, and the arrow at the ear.
	const BEND := 0.17
	for i in 8:
		var low := Vector2(i / 8.0 * 0.94 - 0.47, -sin(PI * i / 8.0) * BEND)
		var high := Vector2((i + 1) / 8.0 * 0.94 - 0.47, -sin(PI * (i + 1) / 8.0) * BEND)
		var middle := (low + high) / 2.0
		maker.box(Vector3(0, middle.y + BEND, middle.x), Vector3(0.020, 0.022, low.distance_to(high) + 0.01), SHAFT * 0.55, Basis(Vector3.RIGHT, -atan2(high.y - low.y, high.x - low.x)))
	for side: float in [-1.0, 1.0]:
		BuildingModels.beam(maker, Vector3(0, BEND, side * 0.47), Vector3(0, 0.42, 0), 0.005, CLOTH)
	_arrow(maker, Vector3(0, 0.42, 0), Vector3(0, -0.20, 0))
	keep.call("drawn")
	# A wooden sword and war club of theirs, edged with stone.
	maker.box(Vector3(0, 0, 0.16), Vector3(0.026, 0.030, 0.44), SHAFT * 0.7)
	maker.tube([[0.34, 0.035, 0.040], [0.40, 0.062, 0.070], [0.46, 0.050, 0.055], [0.49, 0.020, 0.020]], 7, SHAFT * 0.5, Basis(Vector3.RIGHT, PI / 2.0))
	keep.call("club")
	maker.box(Vector3(0, 0, 0.30), Vector3(0.024, 0.024, 1.40), SHAFT)
	maker.box(Vector3(0, -0.075, 0.84), Vector3(0.014, 0.15, 0.15), STEEL)
	maker.box(Vector3(0, 0.055, 0.84), Vector3(0.012, 0.09, 0.05), STEEL)
	maker.box(Vector3(0, 0, 1.10), Vector3(0.016, 0.030, 0.26), STEEL)
	keep.call("halberd")
	# Round shields of thick bark, which hung from the left shoulder.
	maker.tube([[-0.012, 0.185, 0.185], [0.012, 0.175, 0.175]], 13, HIDE * 1.1, Basis(Vector3.RIGHT, PI / 2.0))
	maker.tube([[0.012, 0.115, 0.115], [0.018, 0.110, 0.110]], 13, RED * 0.6, Basis(Vector3.RIGHT, PI / 2.0))
	keep.call("shield")
	# A morion, with its comb and its brim turned up before and behind.
	maker.tube([[0.128, 0.132, 0.150], [0.142, 0.122, 0.138], [0.150, 0.092, 0.100]], 14, STEEL_DARK * 1.5)
	maker.tube([[0.140, 0.092, 0.100], [0.20, 0.084, 0.094], [0.255, 0.052, 0.062], [0.272, 0.014, 0.020]], 12, STEEL)
	maker.box(Vector3(0, 0.262, 0), Vector3(0.012, 0.070, 0.150), STEEL * 1.1)
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(0, 0.160, side * 0.155), Vector3(0.075, 0.014, 0.060), STEEL, Basis(Vector3.RIGHT, -side * 0.6))
	keep.call("morion")
	# A breastplate, and a bandolier of powder for the matchlock.
	maker.tube([[-0.035, 0.112, 0.092], [0.09, 0.128, 0.112, 0, 0.004], [0.19, 0.134, 0.100], [0.235, 0.096, 0.076]], 12, STEEL * 0.8)
	maker.tube([[-0.085, 0.128, 0.106], [-0.030, 0.114, 0.094]], 12, STEEL_DARK)
	for i in 5:
		maker.box(Vector3(-0.075 + i * 0.036, 0.175 - i * 0.043, 0.118), Vector3(0.022, 0.050, 0.022), HIDE * 0.6)
	keep.call("corselet")
	return made


## `turn` puts each part where it is held.
static func _musket(maker: Maker, turn: Callable, long: float) -> void:
	for part: Array in [
		[Vector3(0, -0.02, -0.06), Vector3(0.03, 0.06, 0.24), SHAFT],
		[Vector3(0, 0, 0.12 + long / 2.0), Vector3(0.02, 0.025, long + 0.14), SHAFT * 0.8],
		[Vector3(0, 0.014, 0.10 + long / 2.0), Vector3(0.015, 0.015, long + 0.34), IRON * 0.6],
		[Vector3(0.016, 0.01, 0.06), Vector3(0.012, 0.03, 0.07), IRON],
	]:
		var size: Vector3 = part[1]
		maker.box(turn.call(part[0]), Vector3(size.x, size.z, size.y), part[2])


static func _arrow(maker: Maker, tail: Vector3, head: Vector3) -> void:
	BuildingModels.beam(maker, tail, head, 0.009, HEWN)
	BuildingModels.beam(maker, tail, tail.lerp(head, 0.20), 0.019, FEATHER)
	BuildingModels.beam(maker, head, head + (head - tail) * 0.05, 0.018, IRON * 0.5)


## An arrow in the air, along +z with its point at zero.
static func arrow(material: Material) -> ArrayMesh:
	var maker := Maker.new()
	_arrow(maker, Vector3(0, 0, -0.52), Vector3.ZERO)
	var mesh := ArrayMesh.new()
	maker.finish(mesh, material)
	return mesh
