extends RefCounted
## Models for the fighting, made by code: the palisade with its bulwarks, and what people fight
## with and wear. See war.gd.
##
## The palisade is made of parts, one for each cell of it, that run along x with the outside
## toward +z.

const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const Maker := preload("res://scripts/view/map/maker.gd")

const TALL := 1.12  ## In tiles. It was about fourteen feet high.
const BULWARK_WIDE := 0.86  ## From the middle to its logs.
const BULWARK_FLOOR := 0.52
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
	# A rail pegged along the inside. There is nothing to stand on: men shoot from the bulwarks.
	maker.box(Vector3(0, TALL * 0.70, -0.15), Vector3(1.0, 0.07, 0.06), BuildingModels.TIMBER_DARK)
	maker.box(Vector3(0, TALL * 0.28, -0.15), Vector3(1.0, 0.07, 0.06), BuildingModels.TIMBER_DARK)


## What fills the space between a corner and the wall on one side of it: half a length.
static func half_wall(maker: Maker) -> void:
	var count := ceili(LOGS / 2.0)
	for i in count:
		_log(maker, Vector3(((i + 0.5) / count - 0.5) * 0.5, 0, 0), TALL - 0.10 + absi(hash(i * 7)) % 14 * 0.011, 0.118, 0.9 + i % 3 * 0.09)
	maker.box(Vector3(0, TALL * 0.70, -0.15), Vector3(0.5, 0.07, 0.06), BuildingModels.TIMBER_DARK)
	maker.box(Vector3(0, TALL * 0.28, -0.15), Vector3(0.5, 0.07, 0.06), BuildingModels.TIMBER_DARK)


static func _log(maker: Maker, at: Vector3, high: float, thick: float, shade: float) -> void:
	maker.tube([[-0.5, thick, thick], [high - 0.15, thick * 0.97, thick * 0.97]], 7, BARK * shade, Basis(), at)
	maker.tube([[high - 0.15, thick * 0.97, thick * 0.97], [high, 0.022, 0.022]], 7, HEWN * shade, Basis(), at)


## Where two sides meet.
static func corner(maker: Maker) -> void:
	for i in 7:
		var way := Vector2.from_angle(TAU * i / 7.0) * 0.24
		_log(maker, Vector3(way.x, 0, way.y), TALL + 0.02 + absi(hash(i * 13)) % 8 * 0.011, 0.118, 0.85 + i % 4 * 0.07)


## A bulwark: a round that swells out from the corner, with a floor for men to shoot from, and steps up
## to it from inside. Its logs stand a little lower between, for the guns.
static func bulwark(maker: Maker) -> void:
	const COUNT := 24
	for i in COUNT:
		var turn := TAU * i / COUNT
		if absf(angle_difference(turn, -PI / 2.0)) < 0.42:  # The way in.
			continue
		var dice := absi(hash(i * 17))
		var way := Vector2.from_angle(turn) * BULWARK_WIDE
		var high := TALL + 0.16 + dice % 6 * 0.011 if i % 4 != 0 else TALL - 0.08
		_log(maker, Vector3(way.x, 0, way.y), high, 0.120, 0.85 + dice % 10 * 0.035)
	maker.tube([[-0.2, BULWARK_WIDE, BULWARK_WIDE], [BULWARK_FLOOR - 0.04, BULWARK_WIDE, BULWARK_WIDE]], 16, Color(0.20, 0.135, 0.078))  # Filled with earth.
	maker.tube([[BULWARK_FLOOR - 0.04, BULWARK_WIDE - 0.05, BULWARK_WIDE - 0.05], [BULWARK_FLOOR, BULWARK_WIDE - 0.05, BULWARK_WIDE - 0.05]], 16, BuildingModels.BOARDS * 0.8)
	for i in 3:
		maker.box(Vector3(0, BULWARK_FLOOR * (0.75 - i * 0.25) - 0.03, -BULWARK_WIDE - 0.08 - i * 0.14), Vector3(0.46, 0.05, 0.16), BuildingModels.TIMBER)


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


## St George's cross on a pole, over a bulwark.
static func flag(maker: Maker) -> void:
	const FOOT := BULWARK_FLOOR
	maker.box(Vector3(0, FOOT + 1.25, -0.42), Vector3(0.06, 2.5, 0.06), HEWN)
	maker.box(Vector3(0.50, FOOT + 2.15, -0.42), Vector3(0.94, 0.60, 0.02), Color(0.86, 0.84, 0.78))
	maker.box(Vector3(0.50, FOOT + 2.15, -0.42), Vector3(0.94, 0.13, 0.03), RED)
	maker.box(Vector3(0.42, FOOT + 2.15, -0.42), Vector3(0.13, 0.60, 0.03), RED)


## The cannon on a bulwark, on its carriage, looking out over the logs.
static func cannon(maker: Maker) -> void:
	const BRONZE := Color(0.23, 0.155, 0.065)
	var lying := Basis(Vector3.RIGHT, PI / 2.0 - 0.05)
	var at := Vector3(0, BULWARK_FLOOR + 0.47, 0.10)
	maker.tube([[-0.52, 0.03, 0.03], [-0.47, 0.050, 0.050], [-0.42, 0.125, 0.125], [0.05, 0.110, 0.110], [0.85, 0.080, 0.080], [0.90, 0.105, 0.105], [0.97, 0.098, 0.098], [0.971, 0.045, 0.045]], 12, BRONZE, lying, at)
	for ring: float in [-0.20, 0.30]:
		maker.tube([[ring, 0.128, 0.128], [ring + 0.05, 0.126, 0.126]], 12, BRONZE * 1.35, lying, at)
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(side * 0.15, BULWARK_FLOOR + 0.27, -0.05), Vector3(0.07, 0.30, 0.72), BuildingModels.TIMBER)
		for z: float in [-0.28, 0.20]:
			maker.tube([[-0.035, 0.11, 0.11], [0.035, 0.11, 0.11]], 10, BuildingModels.TIMBER_DARK, Basis(Vector3.FORWARD, PI / 2.0), Vector3(side * 0.23, BULWARK_FLOOR + 0.11, z))


## A man of straw on a post, inside the wall, for those at a bulwark to shoot at.
static func target(maker: Maker) -> void:
	const STRAW := Color(0.50, 0.36, 0.12)
	var at := Vector3(0.95, 0, -BULWARK_WIDE - 0.75)
	maker.tube([[-0.1, 0.035, 0.035], [0.86, 0.03, 0.03]], 6, BuildingModels.TIMBER_DARK, Basis(), at)
	maker.box(at + Vector3(0, 0.62, 0), Vector3(0.62, 0.05, 0.05), BuildingModels.TIMBER)
	maker.tube([[0.30, 0.09, 0.07], [0.45, 0.14, 0.10], [0.66, 0.13, 0.10], [0.71, 0.05, 0.05]], 8, STRAW, Basis(), at)
	maker.tube([[0.72, 0.05, 0.05], [0.79, 0.09, 0.09], [0.87, 0.08, 0.08], [0.92, 0.03, 0.03]], 8, STRAW * 1.15, Basis(), at)
	for side: float in [-1.0, 1.0]:
		maker.box(at + Vector3(side * 0.20, 0.62, 0), Vector3(0.17, 0.10, 0.10), STRAW)


## One that raiders have burned: black logs, eaten down unevenly round scorched earth.
static func burned_bulwark(maker: Maker) -> void:
	const COUNT := 24
	const SOOT := Color(0.040, 0.033, 0.029)
	for i in COUNT:
		var turn := TAU * i / COUNT
		if absf(angle_difference(turn, -PI / 2.0)) < 0.42:
			continue
		var way := Vector2.from_angle(turn) * BULWARK_WIDE
		var tall := TALL * (0.30 + absi(hash(i * 31)) % 9 * 0.075)
		maker.tube([[-0.2, 0.115, 0.115], [tall * 0.8, 0.105, 0.105], [tall, 0.03, 0.05]], 6, SOOT * (0.8 + i % 3 * 0.35), Basis(), Vector3(way.x, 0, way.y))
	maker.tube([[-0.2, BULWARK_WIDE, BULWARK_WIDE], [BULWARK_FLOOR * 0.45, BULWARK_WIDE * 0.9, BULWARK_WIDE * 0.9]], 16, Color(0.075, 0.060, 0.048))
	for i in 4:  # What was the floor.
		maker.box(Vector3(-0.42 + i * 0.27, BULWARK_FLOOR * 0.5, 0.12 * (i % 2)), Vector3(0.10, 0.06, 1.0 - i % 2 * 0.3), SOOT, Basis(Vector3.UP, 0.5 - i * 0.37))


## A short piece of it with a gate and a bulwark, for the picture in the Build window.
static func sample(maker: Maker) -> void:
	for x: int in [-1, 1]:
		var from := maker.points.size()
		wall(maker, x + 5)
		shift(maker, from, Vector3(x, 0, 0))
	gate(maker)
	var at := maker.points.size()
	bulwark(maker)
	shift(maker, at, Vector3(-2.3, 0, 0))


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


## A canoe burned and scraped out of one log, along z, with the waterline at zero.
static func canoe(material: Material) -> ArrayMesh:
	var maker := Maker.new()
	var lying := Basis(Vector3.RIGHT, PI / 2.0)
	maker.tube([[-1.55, 0.05, 0.05], [-1.35, 0.17, 0.12], [-0.9, 0.23, 0.15], [0.9, 0.23, 0.15], [1.35, 0.17, 0.12], [1.55, 0.05, 0.05]], 10, BARK * 1.3, lying, Vector3(0, 0.03, 0))
	maker.box(Vector3(0, 0.172, 0), Vector3(0.30, 0.02, 2.2), Color(0.035, 0.024, 0.017))  # Scorched inside.
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(side * 0.185, 0.185, 0), Vector3(0.05, 0.05, 2.4), HEWN * 0.7)
	for z: float in [-0.6, 0.5]:
		maker.box(Vector3(0.08, 0.205, z), Vector3(0.05, 0.02, 0.85), SHAFT)
	var mesh := ArrayMesh.new()
	maker.finish(mesh, material)
	return mesh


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
