extends RefCounted
## Models of buildings and goods, made by code as stand-ins for ones from Blender.
##
## Each stands on level ground with its middle at zero. One that faces some way, such as
## a seine landing, faces +X.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const CornLook := preload("res://scripts/view/map/corn_look.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const WarModels := preload("res://scripts/view/map/war_models.gd")

const INSET := 0.22
const TIMBER := Color(0.255, 0.165, 0.095)
const TIMBER_DARK := Color(0.125, 0.078, 0.045)
const BOARDS := Color(0.33, 0.225, 0.135)
const DAUB := Color(0.62, 0.52, 0.375)
const THATCH := Color(0.47, 0.35, 0.165)
const CUT_WOOD := Color(0.62, 0.44, 0.235)
const CANVAS := Color(0.56, 0.49, 0.37)
const BAND := Color(0.075, 0.07, 0.065)
const BELL := Color(0.15, 0.10, 0.04)  ## Bronze.
const LINEN := Color(0.52, 0.48, 0.40)  ## A shroud.
const VENISON := Color(0.17, 0.045, 0.03)
const IRON := Color(0.13, 0.13, 0.135)
const STONE := Color(0.30, 0.285, 0.26)
const BRICK := Color(0.25, 0.095, 0.058)
const CRUST := Color(0.36, 0.17, 0.05)
const EARTH := Color(0.20, 0.140, 0.080)
const MOUND := Color(0.29, 0.205, 0.125)
const BASKET := Color(0.45, 0.315, 0.16)
const NET := Color(0.23, 0.155, 0.085)  ## Tarred, or steeped in bark.
const CORN := Color(0.66, 0.42, 0.06)
const WATER := Color(0.05, 0.10, 0.12)
const TENTS: Array[float] = [90.0, 35.0, 145.0, -35.0, 215.0]  ## Which way each tent of an outpost is from its middle, in degrees. The front is open.
const WEIR := 500  ## The same for a seine landing with one.
const CABIN := 1000  ## Added to `goods` for a place whose crew have one.
const HOMESTEAD_CHIMNEY := Vector3(-1.93, 2.1, -1.0)
const HOUSE_WINDOWS: Array[Vector2] = [Vector2(-0.36, 0.28), Vector2(-0.36, 0.76), Vector2(0.36, 0.28), Vector2(0.36, 0.76)]  ## Along each side, and up it.
const BUNK_WINDOWS: Array[Vector2] = [
	Vector2(-1.15, 0.28), Vector2(-0.40, 0.28), Vector2(0.40, 0.28), Vector2(1.15, 0.28),
	Vector2(-1.15, 0.80), Vector2(-0.40, 0.80), Vector2(0.40, 0.80), Vector2(1.15, 0.80),
]
const HUT_WINDOWS: Array[Vector2] = [Vector2(0.25, 0.36)]
const HUT_EAVE := 0.58
const HUT_RIDGE := 1.24
const PUB_WINDOWS: Array[Vector2] = [Vector2(-0.80, 0.40), Vector2(0.0, 0.40), Vector2(0.80, 0.40)]
const BUNK_EAVE := 1.02
const BUNK_RIDGE := 1.70
const WINDOW := 0.17  ## How wide and high a small one is.
const CASKS := 3  ## In a water house.
const TOWER_FLOOR := 1.42  ## How high the men in a watchtower stand.
const STAGES := 5  ## How many steps of building there are to see.
const HILLS: Array[Vector2] = [Vector2(-0.25, -0.25), Vector2(0.25, -0.25), Vector2(-0.25, 0.25), Vector2(0.25, 0.25)]

var wood := ShaderMaterial.new()  ## Grained wood, for anything else made of it.
var _thatch := ShaderMaterial.new()
const BARRED := Color(0.42, 0.05, 0.03)  ## Red paint on boards nailed across a way in,
const CHALKED := Color(0.80, 0.72, 0.55)  ## and the sign over them.

var bare := ShaderMaterial.new()
var _leaf := StandardMaterial3D.new()
var _hearth := ShaderMaterial.new()


func _init(noise: Texture2D) -> void:
	for material: ShaderMaterial in [wood, _thatch]:
		material.shader = preload("res://scripts/view/map/grain.gdshader")
		material.set_shader_parameter("noise", noise)
	_thatch.set_shader_parameter("streak", Vector2(0.55, 7.0))
	_thatch.set_shader_parameter("strength", 0.95)
	bare.shader = preload("res://scripts/view/map/bare.gdshader")
	bare.set_shader_parameter("noise", noise)
	_hearth.shader = preload("res://scripts/view/map/hearth_light.gdshader")
	_hearth.set_shader_parameter("noise", noise)
	_hearth.render_priority = 1
	_leaf.vertex_color_use_as_albedo = true
	_leaf.roughness = 1.0
	_leaf.cull_mode = BaseMaterial3D.CULL_DISABLED


## A building of some kind. `stage` is how far it has got, up to STAGES, and `goods` how
## many barrels, baskets or logs to show with it.
func building(kind: String, stage := STAGES, goods := 0) -> ArrayMesh:
	var size := Vector2(Defs.DEFS[kind]["size"])
	var mesh := ArrayMesh.new()
	var maker := Maker.new()
	patch(maker, size)
	maker.finish(mesh, bare)
	var thatch := Maker.new()
	var has_cabin := goods >= CABIN
	goods %= CABIN
	var has_weir := goods >= WEIR
	goods %= WEIR
	if has_cabin:
		_cabin(mesh, kind)
		goods = mini(goods, 6) if kind == Defs.LUMBER_CAMP else goods  # To leave it room.
	match kind:
		Defs.STOREHOUSE:
			_house(maker, thatch, size, 0.74, 1.46, BOARDS, stage, true)
			for stack in goods:  # Barrels outside, to show how full it is.
				for i in 4:
					barrel(maker, Vector3(stack * 0.92 - 1.20 + (1 if i == 3 else i) * 0.28, 0.30 if i == 3 else 0.0, size.y / 2.0 - 0.02))
		Defs.FARM:
			_barn(maker, thatch, size, stage)
		Defs.CHAPEL:
			_house(maker, thatch, size, 0.72, 1.62, BOARDS, stage, true, -1.0)
			if stage >= 4:
				_chapel_windows(maker, size / 2.0 - Vector2(INSET, INSET), 0.72)
			if stage == STAGES and goods > 0:
				_bells(maker, Vector3(-(size.x / 2.0 - INSET) + 0.12, 1.62, 0.0))
		Defs.MEETING_HOUSE:  # A small place at the back of its ground, with its door to the yard before it.
			var inside := Vector2(size.x / 2.0, size.y)
			if stage == 0:
				_stakes(maker, size)
			else:
				_house(maker, thatch, inside, 0.54, 1.22, DAUB * 0.85, stage, true, -1.0, false)
				_side_windows(maker, inside, stage, [-0.42, 0.42], 0.31)
				if stage >= 3:
					_cross(maker, Vector3(-(inside.x / 2.0 - INSET) + 0.04, 1.20, 0.0), 0.42)
				for each: Maker in [maker, thatch]:
					for i in each.points.size():
						each.points[i].x += inside.x / 2.0
			if stage >= 4:
				_meeting_yard(maker, size / 2.0 - Vector2(0.12, 0.14), INSET)
		Defs.SAIL_CHURCH:
			_sail_church(maker, size, stage)
		Defs.BUNKHOUSE:
			_house(maker, thatch, size, BUNK_EAVE, BUNK_RIDGE, [DAUB, BOARDS, BRICK][goods], stage, false, 1.0, goods == 1)
			if stage >= 3:  # The floor of the upper story.
				var frame := size / 2.0 - Vector2(INSET, INSET)
				for side: float in [-1.0, 1.0]:
					maker.box(Vector3(0, BUNK_EAVE * 0.55, side * (frame.y + 0.015)), Vector3(frame.x * 2.0 + 0.1, 0.07, 0.06), TIMBER_DARK)
					maker.box(Vector3(side * (frame.x + 0.015), BUNK_EAVE * 0.55, 0), Vector3(0.06, 0.07, frame.y * 2.0 + 0.1), TIMBER_DARK)
			if stage >= 4:
				for side: float in [-1.0, 1.0]:
					for at in BUNK_WINDOWS:
						_window(maker, Vector3(at.x, at.y, side * (size.y / 2.0 - INSET)), side)
			if stage == STAGES:  # A fire at each end.
				var half := size / 2.0 - Vector2(INSET, INSET)
				maker.box(Vector3(half.x * 0.45, BUNK_RIDGE + 0.02, 0.0), Vector3(0.22, 0.5, 0.22), Color(0.33, 0.27, 0.215))
				maker.box(Vector3(half.x * 0.45, BUNK_RIDGE + 0.27, 0.0), Vector3(0.14, 0.02, 0.14), BAND)
		Defs.HUT:
			_house(maker, thatch, size, HUT_EAVE, HUT_RIDGE, [DAUB, BOARDS, BRICK][goods], stage, false, 1.0, goods == 1)
			if stage >= 4:
				for side: float in [-1.0, 1.0]:
					for at in HUT_WINDOWS:
						_window(maker, Vector3(at.x, at.y, side * (size.y / 2.0 - INSET)), side)
		Defs.PUBLIC_HOUSE:
			_public_house(maker, thatch, size, stage)
		Defs.NINE_PINS:
			_nine_pins(maker, stage)
		Defs.SICK_TENT:
			_sick_tent(maker, size, stage)
		Defs.SICK_HOUSE:
			_house(maker, thatch, size, 0.68, 1.40, Color(0.80, 0.77, 0.69), stage, false)
			_side_windows(maker, size, stage, [-0.42, 0.42])
			if stage == STAGES:  # A bed outside, for the sun.
				var at := Vector3(0.62, 0.0, size.y / 2.0 + 0.02)
				maker.box(at + Vector3(0, 0.15, 0), Vector3(0.62, 0.05, 0.28), TIMBER)
				maker.box(at + Vector3(0.04, 0.20, 0), Vector3(0.52, 0.06, 0.25), Color(0.72, 0.70, 0.64))
				maker.box(at + Vector3(-0.24, 0.23, 0), Vector3(0.13, 0.06, 0.20), Color(0.86, 0.84, 0.79))
				for x: float in [-0.28, 0.28]:
					maker.box(at + Vector3(x, 0.10, 0), Vector3(0.04, 0.22, 0.26), TIMBER_DARK)
		Defs.HOMESTEAD:
			var garden := Maker.new()
			_homestead(maker, thatch, garden, size, stage, goods)
			if not garden.points.is_empty():
				garden.finish(mesh, _leaf)
		Defs.HOUSE:
			_family_house(maker, thatch, size, stage)
		Defs.LANDING:
			_awning(maker, goods)
		Defs.COOK_FIRE:
			_cook_fire(maker, stage, goods)
		Defs.KITCHEN:
			var brick := Maker.new()
			_kitchen(maker, thatch, brick, stage, goods)
			if not brick.points.is_empty():
				brick.finish(mesh, _leaf)
		Defs.FISHING_STAGE:
			_seine_landing(maker, stage, goods, has_cabin, has_weir)
		Defs.WELL:
			_well(maker, thatch, stage, goods > 0)
		Defs.HUNTING_CAMP:
			_hunting_camp(maker, thatch, stage, goods, has_cabin)
		Defs.SMOKEHOUSE:
			_smokehouse(maker, thatch, stage, goods)
		Defs.TAR_KILN:
			_tar_kiln(maker, stage, goods)
		Defs.WORKSHOP:
			_workshop(maker, thatch, size, stage, goods)
		Defs.COOPERAGE:
			_cooperage(maker, thatch, stage, goods)
		Defs.WATER_HOUSE:
			_water_house(maker, thatch, size, stage, goods)
		Defs.WATCHTOWER:
			_watchtower(maker, stage)
		Defs.OUTPOST:
			_outpost(maker, stage, goods)
		Defs.PALISADE:
			WarModels.sample(maker)
		Defs.WATCH_HOUSE:
			_watch_house(maker, thatch, stage)
		Defs.GRAVEYARD:
			var earth := Maker.new()
			_graveyard(maker, earth, size, stage, goods)
			if not earth.points.is_empty():
				earth.finish(mesh, _leaf)
		Defs.CLAPBOARD_YARD:
			_clapboard_yard(maker, size, stage, goods)
		Defs.HOG_PEN:
			var earth := Maker.new()
			_hog_pen(maker, thatch, earth, size, stage)
			earth.finish(mesh, _leaf)
		Defs.DIGGINGS:
			var earth := Maker.new()
			_diggings(maker, earth, size, stage, goods)
			earth.finish(mesh, _leaf)
		Defs.FIELD:
			_field(maker, stage)
		_:
			_stakes(maker, size)
			for i in goods:
				_stacked_log(maker, i)
	if not maker.points.is_empty():
		maker.finish(mesh, wood)
	if not thatch.points.is_empty():
		thatch.finish(mesh, _thatch)
	return mesh


## A field on ground that isn't level. `lift` says how much higher than its middle the land
## is at a point.
func field_on(lift: Callable, dug: int, in_rows := false) -> ArrayMesh:
	var size := Vector2(Defs.DEFS[Defs.FIELD]["size"])
	var mesh := ArrayMesh.new()
	var maker := Maker.new()
	for x in int(size.x):
		for z in int(size.y):
			_fan(maker, Vector2(x, z) - size / 2.0, 0.012, Color.WHITE, Vector2(x, z) / size, Vector2.ONE / size)
	_raise_by(maker, lift)
	maker.finish(mesh, bare)
	if in_rows:
		_hill_rows(maker, dug, absf(lift.call(1.9, 0.0) - lift.call(-1.9, 0.0)) > absf(lift.call(0.0, 1.9) - lift.call(0.0, -1.9)))
	else:
		_field(maker, dug)
	_raise_by(maker, lift)
	maker.finish(mesh, wood)
	return mesh


## The land of a farm: hills of earth wherever it is dug, and a worm fence of split rails round all of it, but for where the barn stands.
func farm_land(dug: Array[Vector2i], fenced: Array, barn: Rect2i, lift: Callable, worn := 0.0, burnt: Dictionary[Vector2i, bool] = {}, has_scarecrow := false) -> ArrayMesh:
	const ASH := Color(0.07, 0.065, 0.06)
	const PALE := Color(0.46, 0.37, 0.24)  ## What soil goes to as it wears out.
	var earth := EARTH.lerp(PALE, clampf(worn * 1.2, 0.0, 1.0))
	var mound := MOUND.lerp(PALE * 1.12, clampf(worn * 1.2, 0.0, 1.0))
	const RAIL := Color(0.36, 0.29, 0.21)
	var mesh := ArrayMesh.new()
	var maker := Maker.new()
	var middle := Vector2(barn.position) + Vector2(barn.size - Vector2i.ONE) / 2.0
	for cell in dug:
		var at := Vector2(cell) - middle
		var i := absi(hash(cell)) % 16
		_fan(maker, at - Vector2.ONE / 2.0, 0.02, ASH if burnt.has(cell) else earth, at, Vector2.ONE)
		for hill in HILLS:
			maker.tube([[0.0, 0.19, 0.19], [0.055, 0.12, 0.12], [0.075, 0.02, 0.02]], 6, (ASH * 1.5 if burnt.has(cell) else mound) * (0.9 + (i * 5 + int(hill.x * 4)) % 4 * 0.06), Basis(), Vector3(at.x + hill.x, 0.01, at.y + hill.y))
	if has_scarecrow and not dug.is_empty():  # As near the middle as it is dug.
		var middle_of: Vector2 = Vector2(fenced.reduce(func(sum: Vector2i, cell: Vector2i) -> Vector2i: return sum + cell, Vector2i.ZERO)) / fenced.size()
		var stands := dug[0]
		for cell in dug:
			if Vector2(cell).distance_squared_to(middle_of) < Vector2(stands).distance_squared_to(middle_of):
				stands = cell
		_scarecrow(maker, Vector3(stands.x - middle.x, 0.0, stands.y - middle.y))
	var there: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in fenced:
		there[cell] = true
	for cell: Vector2i in there:
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if there.has(cell + way) or barn.has_point(cell):
				continue
			var out := Vector2(way)
			var along := out.orthogonal().abs()
			var foot := Vector2(cell) - middle + out * 0.5
			for half in 2:  # Each length leans the other way, and lies across the end of the last.
				var lean := 0.10 if half == 0 else -0.10
				var from := foot + along * (half * 0.5 - 0.5 - 0.06) - out.abs() * lean
				var to := foot + along * (half * 0.5 + 0.06) + out.abs() * lean
				for rail in 3:
					var high := 0.07 + rail * 0.12 + half * 0.05
					beam(maker, Vector3(from.x, high, from.y), Vector3(to.x, high, to.y), 0.05, RAIL * (0.88 + (absi(hash(cell)) + rail + half) % 4 * 0.07))
	_raise_by(maker, lift)
	maker.finish(mesh, wood)
	return mesh


## An old coat and hat on a cross of poles, a good head taller than the corn.
func _scarecrow(maker: Maker, at: Vector3) -> void:
	const COAT := Color(0.34, 0.10, 0.06)
	maker.box(at + Vector3(0, 0.75, 0), Vector3(0.06, 1.5, 0.06), TIMBER)
	maker.box(at + Vector3(0, 1.28, 0), Vector3(1.15, 0.05, 0.05), TIMBER)
	maker.tube([[0.72, 0.25, 0.16], [1.05, 0.17, 0.12], [1.34, 0.19, 0.12]], 8, COAT, Basis(), at)
	for side: float in [-1.0, 1.0]:
		maker.box(at + Vector3(side * 0.31, 1.25, 0), Vector3(0.36, 0.17, 0.13), COAT * 0.9)
		maker.box(at + Vector3(side * 0.53, 1.22, 0), Vector3(0.12, 0.10, 0.08), THATCH)
	maker.tube([[1.36, 0.06, 0.06], [1.44, 0.11, 0.11], [1.56, 0.11, 0.11], [1.62, 0.06, 0.06]], 8, CANVAS, Basis(), at)
	maker.tube([[1.57, 0.27, 0.27], [1.60, 0.27, 0.27], [1.605, 0.13, 0.13], [1.78, 0.10, 0.10]], 10, TIMBER_DARK, Basis(), at)


## A barn of boards, with a wide pair of doors to its field.
func _barn(maker: Maker, thatch: Maker, size: Vector2, stage: int) -> void:
	_house(maker, thatch, size, 0.60, 1.22, BOARDS * 0.82, stage, true)
	if stage < 4:
		return
	var out := size.y / 2.0 - INSET + 0.02
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(side * 0.22, 0.26, out), Vector3(0.42, 0.50, 0.05), BOARDS * 0.55)
		for high: float in [0.07, 0.45]:
			maker.box(Vector3(side * 0.22, high, out + 0.035), Vector3(0.42, 0.05, 0.03), BOARDS * 1.05)
		beam(maker, Vector3(side * 0.04, 0.09, out + 0.04), Vector3(side * 0.40, 0.43, out + 0.04), 0.04, BOARDS * 1.05)


static func _raise_by(maker: Maker, lift: Callable) -> void:
	for i in maker.points.size():
		maker.points[i].y += lift.call(maker.points[i].x, maker.points[i].z)


## A square of ground in four triangles, so that it can bend whichever way the land does.
static func _fan(maker: Maker, from: Vector2, high: float, color: Color, uv: Vector2, uv_size: Vector2) -> void:
	var round_it := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in 4:
		for part: Vector2 in [Vector2(0.5, 0.5), round_it[i], round_it[(i + 1) % 4]]:
			maker.corner(Vector3(from.x + part.x, high, from.y + part.y), Vector3.UP, color, uv + part * uv_size)


## Things lying in a heap: logs, barrels or baskets.
func pile(is_timber: bool, is_basket: bool, count: int) -> ArrayMesh:
	var maker := Maker.new()
	for i in count:
		if is_timber:
			trunk(maker, Vector3(0, 0.07 + i / 3 * 0.12, (i % 3 - 1) * 0.15 + i / 3 * 0.075), 0.85, 0.07)
		elif is_basket:
			_basket(maker, Vector3((i % 2 - 0.5) * 0.3, 0, (i / 2 - 0.5) * 0.3))
		else:
			barrel(maker, Vector3((i % 2 - 0.5) * 0.3, 0, (i / 2 - 0.5) * 0.3))
	var mesh := ArrayMesh.new()
	maker.finish(mesh, wood)
	return mesh


## Someone dead, sewn in a shroud, lying on the ground or carried in someone's arms.
func shroud(carried: bool) -> ArrayMesh:
	var maker := Maker.new()
	shroud_shape(maker, carried)
	var mesh := ArrayMesh.new()
	maker.finish(mesh, _leaf)
	return mesh


static func shroud_shape(maker: Maker, carried: bool) -> void:
	var at := Vector3(0, -0.06, 0.24) if carried else Vector3(0, 0.075, 0)
	# Lying along x, the head at the +x end, tied at the neck and the ankles.
	var rings := [[-0.29, 0.02, 0.02], [-0.26, 0.055, 0.05], [-0.18, 0.045, 0.04], [-0.1, 0.07, 0.065],
		[0.1, 0.085, 0.07], [0.17, 0.06, 0.055], [0.2, 0.065, 0.06], [0.27, 0.05, 0.045], [0.3, 0.015, 0.015]]
	maker.tube(rings, 8, LINEN, Basis(Vector3.BACK, -PI / 2.0), at)


## A barrel broken open where a thief ate: its staves sprung, a hoop off, the lid
## thrown aside.
func broken_barrel() -> ArrayMesh:
	var maker := Maker.new()
	# What is left of it, on its side.
	maker.tube([[-0.13, 0.10, 0.10], [0.0, 0.125, 0.125], [0.08, 0.12, 0.12]], 9, TIMBER * 1.15, Basis(Vector3.BACK, PI / 2.0), Vector3(0, 0.10, 0))
	maker.tube([[-0.07, 0.115, 0.115], [-0.05, 0.13, 0.13]], 9, BAND, Basis(Vector3.BACK, PI / 2.0), Vector3(0, 0.10, 0))
	maker.tube([[0.081, 0.105, 0.105], [0.083, 0.105, 0.105]], 9, Color(0.05, 0.035, 0.02), Basis(Vector3.BACK, PI / 2.0), Vector3(0, 0.10, 0))
	# Staves scattered about.
	for i in 6:
		var angle := 0.4 + i * 0.93
		var out := Vector3(cos(angle), 0, sin(angle)) * (0.24 + i % 3 * 0.07)
		maker.box(out + Vector3(0.12, 0.012, 0), Vector3(0.30, 0.018, 0.045), TIMBER * (1.05 + i % 2 * 0.15), Basis(Vector3.UP, angle * 1.7))
	# A hoop lying flat, and the lid.
	maker.tube([[0.0, 0.13, 0.13], [0.012, 0.13, 0.13]], 12, BAND, Basis(), Vector3(-0.30, 0, 0.18))
	maker.tube([[0.0, 0.10, 0.10], [0.02, 0.10, 0.10]], 10, CUT_WOOD * 0.8, Basis(), Vector3(0.05, 0, -0.30))
	var mesh := ArrayMesh.new()
	maker.finish(mesh, wood)
	return mesh


## Two posts with boards nailed across them and a sign on top, for the way into somewhere that is closed. It faces both ways.
func barred_way() -> ArrayMesh:
	var maker := Maker.new()
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(side * 0.50, 0.50, 0), Vector3(0.08, 1.0, 0.08), TIMBER_DARK)
		var turn := Basis(Vector3.BACK, side * atan2(0.42, 1.0))
		maker.box(Vector3(0, 0.33, side * 0.045), Vector3(1.10, 0.11, 0.03), BARRED, turn)
	maker.box(Vector3(0, 0.90, 0), Vector3(1.16, 0.34, 0.06), CHALKED)
	var mesh := ArrayMesh.new()
	maker.finish(mesh, wood)
	return mesh


## An axe, or a box of fish hooks, lying where someone left it.
func dropped_tool(good: int) -> ArrayMesh:
	var maker := Maker.new()
	if good == B.Good.AXE:
		maker.box(Vector3(0, 0.03, 0), Vector3(0.42, 0.03, 0.03), CUT_WOOD * 0.7)
		maker.box(Vector3(0.18, 0.03, 0.05), Vector3(0.07, 0.025, 0.12), IRON)
	elif good == B.Good.MUSKET:
		maker.box(Vector3(0, 0.025, 0), Vector3(0.9, 0.03, 0.035), CUT_WOOD * 0.55)
		maker.box(Vector3(-0.36, 0.03, 0), Vector3(0.22, 0.05, 0.045), CUT_WOOD * 0.7)
	else:
		maker.box(Vector3(0, 0.05, 0), Vector3(0.20, 0.10, 0.15), BOARDS)
	var mesh := ArrayMesh.new()
	maker.finish(mesh, wood)
	return mesh


## The corn on one tile: a hill in each quarter of it, with a few stalks on each.
func corn(look: CornLook.Look, is_weedy: bool, is_parched: bool, variant: int, kind := Crops.Kind.MAIZE) -> ArrayMesh:
	const HIGH := {
		CornLook.Look.SPROUTS: 0.12, CornLook.Look.KNEE_HIGH: 0.30, CornLook.Look.TALL: 0.55, CornLook.Look.TASSELS: 0.74,
		CornLook.Look.RIPE: 0.72, CornLook.Look.STUBBLE: 0.09,
	}
	var maker := Maker.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = variant * 31 + look
	var green := Color(0.105, 0.235, 0.045)
	if look in [CornLook.Look.RIPE, CornLook.Look.STUBBLE]:
		green = Color(0.46, 0.34, 0.125)
	elif is_parched:
		green = Color(0.33, 0.32, 0.085)
	for hill in HILLS:
		if look != CornLook.Look.BARE and kind != Crops.Kind.MAIZE:
			_other_crop(maker, kind, look, Vector3(hill.x, 0.05, hill.y), green, dice)
		elif look != CornLook.Look.BARE:
			for i in 4:
				var foot := Vector3(hill.x, 0.05, hill.y) + Vector3(dice.randf_range(-0.07, 0.07), 0, dice.randf_range(-0.07, 0.07))
				var high: float = HIGH[look] * dice.randf_range(0.85, 1.12)
				_stalk(maker, foot, high, green * dice.randf_range(0.85, 1.15), dice, look)
		if is_weedy:
			for i in 5:
				var foot := Vector3(hill.x + dice.randf_range(-0.22, 0.22), 0.02, hill.y + dice.randf_range(-0.22, 0.22))
				_blade(maker, foot, foot + Vector3(dice.randf_range(-0.1, 0.1), 0.17, dice.randf_range(-0.1, 0.1)), 0.02, Color(0.10, 0.19, 0.05))
	var mesh := ArrayMesh.new()
	if not maker.points.is_empty():
		maker.finish(mesh, _leaf)
	return mesh


## Peas climb sticks, beans and squash sprawl over the ground, and wheat stands thick.
func _other_crop(maker: Maker, kind: int, look: CornLook.Look, foot: Vector3, color: Color, dice: RandomNumberGenerator) -> void:
	var grown: float = {
		CornLook.Look.SPROUTS: 0.25, CornLook.Look.KNEE_HIGH: 0.5, CornLook.Look.TALL: 0.8, CornLook.Look.STUBBLE: 0.2,
	}.get(look, 1.0)
	var is_ripe := look == CornLook.Look.RIPE
	var is_cut := look == CornLook.Look.STUBBLE
	if kind == Crops.Kind.WHEAT:
		var straw := Color(0.60, 0.43, 0.13) if is_ripe or is_cut else Color(0.17, 0.29, 0.07)
		for i in 16:
			var from := foot + Vector3(dice.randf_range(-0.24, 0.24), -0.03, dice.randf_range(-0.24, 0.24))
			var to := from + Vector3(dice.randf_range(-0.05, 0.05), 0.46 * grown * dice.randf_range(0.85, 1.1), dice.randf_range(-0.05, 0.05))
			_blade(maker, from, to, 0.022, straw * dice.randf_range(0.85, 1.15))
			if is_ripe or look == CornLook.Look.TASSELS:
				maker.box(to, Vector3(0.022, 0.085, 0.022), straw * 1.2)
		return
	if kind == Crops.Kind.TOBACCO:  # Broad leaves, up a stem.
		var green := Color(0.27, 0.33, 0.055) if is_ripe else color * 0.9 if color.r > 0.3 and not is_cut else Color(0.12, 0.29, 0.06)
		var tall := 0.62 * grown
		_blade(maker, foot, foot + Vector3(0, tall, 0), 0.03, green * 0.8)
		for i in 0 if is_cut else 4 + int(grown * 8.0):
			var up := (i + 1) / (5.0 + grown * 8.0)
			var angle := i * 2.4 + dice.randf() * 0.5
			var from := foot + Vector3(0, tall * up, 0)
			var out := Vector3(cos(angle), 0.35 - up * 0.2, sin(angle)) * (0.27 - up * 0.13) * (0.4 + grown * 0.6)
			_broad_leaf(maker, from, from + out, 0.13 * (0.4 + grown * 0.6), green * dice.randf_range(0.8, 1.25))
		if look == CornLook.Look.TASSELS:
			maker.box(foot + Vector3(0, tall + 0.03, 0), Vector3(0.07, 0.06, 0.07), Color(0.72, 0.42, 0.46))
		return
	if is_cut:
		for i in 4:
			_blade(maker, foot, foot + Vector3(dice.randf_range(-0.12, 0.12), 0.05, dice.randf_range(-0.12, 0.12)), 0.02, color * 0.8)
		return
	var leaf := Color(0.13, 0.27, 0.06) if kind == Crops.Kind.PEAS else Color(0.08, 0.20, 0.045)
	if color.r > 0.3 and not is_ripe:  # Parched.
		leaf = color * 0.9
	var high := (0.42 if kind == Crops.Kind.PEAS else 0.13) * grown
	var wide := (0.17 if kind == Crops.Kind.PEAS else 0.23) * (0.5 + grown / 2.0)
	if kind == Crops.Kind.PEAS and grown >= 0.5:
		maker.box(foot + Vector3(0, 0.23, 0), Vector3(0.018, 0.50, 0.018), CUT_WOOD * 0.55)
	for i in 26 if kind == Crops.Kind.PEAS else 14:
		var angle := i * 2.4 + dice.randf()
		var at := foot + Vector3(cos(angle) * wide * dice.randf(), high * (i % 14 + 1) / 14.0, sin(angle) * wide * dice.randf())
		var out := Vector3(cos(angle), 0.25, sin(angle)) * (0.075 if kind == Crops.Kind.PEAS else 0.085)
		_blade(maker, at, at + out, 0.085 if kind == Crops.Kind.PEAS else 0.10, leaf * dice.randf_range(0.8, 1.3))
	if look == CornLook.Look.TASSELS or is_ripe:
		for i in 3:
			var angle := i * 2.1 + dice.randf()
			var at := foot + Vector3(cos(angle) * wide, high * dice.randf_range(0.4, 0.9), sin(angle) * wide)
			if kind == Crops.Kind.PEAS:
				maker.box(at, Vector3(0.025, 0.085, 0.025), Color(0.30, 0.45, 0.10) if is_ripe else Color(0.80, 0.76, 0.70))
			elif is_ripe:
				at.y = 0.04
				maker.tube([[-0.045, 0.03, 0.03], [0.0, 0.065, 0.065], [0.045, 0.03, 0.03]], 7, Color(0.72, 0.27, 0.035), Basis(), at)


## Widest in the middle, and hanging a little at the tip.
func _broad_leaf(maker: Maker, from: Vector3, to: Vector3, wide: float, color: Color) -> void:
	var side := (to - from).cross(Vector3.UP).normalized() * wide / 2.0
	var middle := from.lerp(to, 0.5) + Vector3(0, wide * 0.25, 0)
	for point: Vector3 in [from, middle + side, middle - side, middle - side, middle + side, to]:
		maker.corner(point, (Vector3.UP * 1.4 + to - from).normalized(), color if point != to else color * 0.85)


func _stalk(maker: Maker, foot: Vector3, high: float, color: Color, dice: RandomNumberGenerator, look: CornLook.Look) -> void:
	var top := foot + Vector3(dice.randf_range(-0.05, 0.05), high, dice.randf_range(-0.05, 0.05))
	_blade(maker, foot, top, 0.026, color * 0.8)
	if look == CornLook.Look.STUBBLE:
		return
	for i in 6 if high > 0.4 else 3:  # Leaves arch up and over.
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + dice.randf() * 0.8) * high * dice.randf_range(0.20, 0.30)
		var from := foot.lerp(top, 0.15 + i * 0.14)
		var bend := from + out + Vector3.UP * high * 0.12
		var tip := bend + out * 0.8 - Vector3.UP * high * 0.10
		var side := out.cross(Vector3.UP).normalized() * 0.024
		var light := (Vector3.UP * 1.3 + out).normalized()
		var shade := color * dice.randf_range(0.85, 1.2)
		maker.quad([from - side * 0.5, from + side * 0.5, bend + side, bend - side], light, shade)
		for point: Vector3 in [bend - side, bend + side, tip]:
			maker.corner(point, light, shade)
	if look in [CornLook.Look.TASSELS, CornLook.Look.RIPE]:
		for i in 3:
			var angle := i * 2.1
			_blade(maker, top, top + Vector3(cos(angle) * 0.05, 0.10, sin(angle) * 0.05), 0.010, Color(0.52, 0.40, 0.17))
	if look == CornLook.Look.RIPE:
		var middle := foot.lerp(top, 0.55)
		maker.tube([[0.0, 0.016, 0.016], [0.05, 0.028, 0.028], [0.13, 0.008, 0.008]], 5, CORN, Basis(Vector3.BACK, dice.randf_range(-0.6, 0.6)), middle)


func _blade(maker: Maker, from: Vector3, to: Vector3, wide: float, color: Color) -> void:
	var side := (to - from).cross(Vector3.UP)
	side = (side.normalized() if side.length() > 0.01 else Vector3.RIGHT) * wide / 2.0
	var light := (Vector3.UP * 1.4 + to - from).normalized()
	for point: Vector3 in [from - side, from + side, to]:
		maker.corner(point, light, color)


## A ring of stones with a pot over it, a bench to work at and provisions beside it.
func _cook_fire(maker: Maker, stage: int, goods: int) -> void:
	for i in 11:
		if i < 11 * stage / STAGES:
			var angle := TAU * i / 11.0
			var size := 0.13 + i * 7 % 5 * 0.012
			maker.box(Vector3(cos(angle) * 0.34, 0.05, sin(angle) * 0.34), Vector3(size, 0.11, size), STONE * (0.85 + i % 4 * 0.1), Basis(Vector3.UP, angle))
	if stage < STAGES:
		_stakes(maker, Vector2(3, 2))
		return
	# A block to cut on, and a rack for the pots, to one side.
	maker.tube([[0.0, 0.15, 0.15], [0.26, 0.15, 0.15]], 9, TIMBER, Basis(), Vector3(1.02, 0.0, 0.34))
	maker.tube([[0.26, 0.15, 0.15], [0.262, 0.0, 0.0]], 9, CUT_WOOD, Basis(), Vector3(1.02, 0.0, 0.34))
	for z: float in [-0.62, 0.0]:
		beam(maker, Vector3(1.10, 0.0, z), Vector3(1.10, 0.66, z), 0.032, TIMBER_DARK)
	beam(maker, Vector3(1.10, 0.62, -0.70), Vector3(1.10, 0.62, 0.08), 0.026, TIMBER)
	for i in 2:
		maker.tube([[0.34, 0.03, 0.03], [0.37, 0.08, 0.08], [0.47, 0.085, 0.085]], 9, IRON, Basis(), Vector3(1.10, 0.0, -0.46 + i * 0.28))
		beam(maker, Vector3(1.10, 0.46, -0.46 + i * 0.28), Vector3(1.10, 0.62, -0.46 + i * 0.28), 0.010, BAND)
	for i in 4:
		trunk(maker, Vector3(0, 0.05 + i % 2 * 0.04, 0), 0.42, 0.035, Basis(Vector3.UP, i * 0.8))
	for i in 3:
		var angle := TAU * i / 3.0 + 0.5
		var foot := Vector3(cos(angle) * 0.36, 0, sin(angle) * 0.36)
		beam(maker, foot, Vector3(0, 0.78, 0), 0.032, TIMBER)
	beam(maker, Vector3(0, 0.76, 0), Vector3(0, 0.42, 0), 0.012, BAND)
	maker.tube([[0.27, 0.05, 0.05], [0.31, 0.105, 0.105], [0.39, 0.110, 0.110], [0.42, 0.120, 0.120]], 10, IRON)
	maker.tube([[0.419, 0.095, 0.095], [0.423, 0.095, 0.095]], 10, Color(0.30, 0.165, 0.060))
	maker.box(Vector3(-0.05, 0.27, 0.74), Vector3(0.95, 0.045, 0.24), BOARDS)
	for x: float in [-0.45, 0.35]:
		maker.box(Vector3(x, 0.13, 0.74), Vector3(0.05, 0.26, 0.2), TIMBER_DARK)
	for i in mini(goods, 4):
		barrel(maker, Vector3(-1.05, 0, -0.62 + i * 0.32))


## A low roof over a cellar, with the earth out of it banked against the walls, and a brick
## oven built into the end, its mouth to the front.
func _kitchen(maker: Maker, thatch: Maker, brick: Maker, stage: int, goods: int) -> void:
	if stage == 0:
		_stakes(maker, Vector2(3, 2))
		return
	var size := Vector2(2.35, 1.95)
	_house(maker, thatch, size, 0.44, 1.12, DAUB, stage, false, -1.0)
	var half := size / 2.0 - Vector2(INSET, INSET)
	for side: float in [-1.0, 1.0]:
		var bank := Basis(Vector3.BACK, PI / 2.0)
		maker.tube([[-half.x, 0.05 + stage * 0.02, 0.10], [half.x * 0.9, 0.05 + stage * 0.02, 0.10]], 8, MOUND, bank, Vector3(0, 0.02, side * (half.y + 0.05)))
	if stage < 3:
		return
	var oven := Vector3(half.x + 0.24, 0, 0.18)
	var courses := 8
	for i in courses:  # A dome, a course of bricks at a time.
		var low := sqrt(1.0 - pow(maxf(0.0, i / float(courses) - 0.25) / 0.78, 2.0))
		var high := sqrt(1.0 - pow(maxf(0.0, (i + 1) / float(courses) - 0.25) / 0.78, 2.0))
		brick.tube([[i * 0.069, 0.38 * low, 0.43 * low], [(i + 1) * 0.069, 0.38 * high, 0.43 * high]], 14, BRICK * _course(i), Basis(), oven)
	if stage < 4:
		return
	for i in 5:
		brick.box(oven + Vector3(0, 0.038 + i * 0.076, 0.36), Vector3(0.40, 0.076, 0.16), BRICK * _course(i + 1))
	maker.box(oven + Vector3(0, 0.17, 0.442), Vector3(0.24, 0.22, 0.01), Color(0.02, 0.014, 0.01))
	maker.box(oven + Vector3(0, 0.045, 0.52), Vector3(0.44, 0.05, 0.18), STONE)
	if stage < STAGES:
		return
	for i in 19:
		brick.box(Vector3(half.x + 0.14, 0.038 + i * 0.076, -0.34), Vector3(0.30, 0.076, 0.30), BRICK * _course(i))
	brick.box(Vector3(half.x + 0.14, 1.46, -0.34), Vector3(0.36, 0.07, 0.36), BRICK * 0.75)
	maker.box(Vector3(half.x + 0.14, 1.50, -0.34), Vector3(0.18, 0.02, 0.18), BAND)
	# A table for the loaves, before the wall.
	maker.box(Vector3(0.18, 0.27, half.y + 0.30), Vector3(0.80, 0.045, 0.24), BOARDS)
	for x: float in [-0.14, 0.50]:
		maker.box(Vector3(x, 0.13, half.y + 0.30), Vector3(0.05, 0.26, 0.2), TIMBER_DARK)
	for i in 5:
		brick.tube([[0.0, 0.055, 0.065], [0.045, 0.062, 0.075], [0.085, 0.03, 0.04]], 8, CRUST, Basis(), Vector3(-0.12 + i * 0.15, 0.292, half.y + 0.30))
	for i in mini(goods, 4):
		barrel(maker, Vector3(-0.42 - i * 0.28, 0, half.y + 0.28))


## How light a course of bricks is, so that they can be told apart.
static func _course(i: int) -> float:
	return (0.80 if i % 2 == 0 else 1.08) + hash(i) % 100 * 0.0016


## Two stories of framed timber, with a door to the corn loft in its gable, and a brick
## chimney at the back.
func _family_house(maker: Maker, thatch: Maker, size: Vector2, stage: int) -> void:
	const EAVE := 1.02
	const RIDGE := 1.78
	var half := size / 2.0 - Vector2(INSET, INSET)
	_house(maker, thatch, size, EAVE, RIDGE, DAUB, mini(stage, STAGES - 1), false)
	if stage < 3:
		return
	for side: float in [-1.0, 1.0]:  # The floor of the upper story.
		maker.box(Vector3(0, EAVE * 0.52, side * (half.y + 0.015)), Vector3(half.x * 2.0 + 0.1, 0.07, 0.06), TIMBER_DARK)
		maker.box(Vector3(side * (half.x + 0.015), EAVE * 0.52, 0), Vector3(0.06, 0.07, half.y * 2.0 + 0.1), TIMBER_DARK)
	if stage < 4:
		return
	for side: float in [-1.0, 1.0]:  # Windows, with their shutters open.
		for at in HOUSE_WINDOWS:
			_window(maker, Vector3(at.x, at.y, side * half.y), side)
	var front := half.x + 0.03
	maker.box(Vector3(front, 1.26, 0), Vector3(0.03, 0.27, 0.25), Color(0.022, 0.016, 0.012))
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(front + 0.012, 1.26, side * 0.13), Vector3(0.04, 0.30, 0.035), TIMBER)
	if stage < STAGES:
		return
	_roof(thatch, half, EAVE, RIDGE)
	beam(maker, Vector3(half.x - 0.1, 1.56, 0), Vector3(half.x + 0.42, 1.56, 0), 0.032, TIMBER_DARK)
	beam(maker, Vector3(half.x + 0.36, 1.56, 0), Vector3(half.x + 0.36, 1.12, 0), 0.010, CANVAS)
	_basket(maker, Vector3(half.x + 0.36, 0.92, 0))
	for i in 27:
		maker.box(Vector3(-half.x - 0.06, 0.038 + i * 0.076, 0), Vector3(0.26, 0.076, 0.36 if i < 14 else 0.26), BRICK * _course(i))
	maker.box(Vector3(-half.x - 0.06, 2.07, 0), Vector3(0.31, 0.05, 0.31), BRICK * 0.75)
	maker.box(Vector3(-half.x - 0.06, 2.10, 0), Vector3(0.17, 0.02, 0.17), BAND)


## Posts and two rails all round, with a way in. In short pieces, so that it can follow the land.
func _fence(maker: Maker, half: Vector2) -> void:
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for side in 4:
		var from: Vector2 = corners[side] * half
		var to: Vector2 = corners[(side + 1) % 4] * half
		var turn := Basis(Vector3.UP, atan2(from.y - to.y, to.x - from.x))
		for i in 8:
			var post := from.lerp(to, i / 8.0)
			maker.box(Vector3(post.x, 0.18, post.y), Vector3(0.055, 0.36, 0.055), TIMBER_DARK, turn)
			if side == 2 and i in [3, 4]:  # The way in.
				continue
			var at := from.lerp(to, (i + 0.5) / 8.0)
			for high: float in [0.14, 0.28]:
				maker.box(Vector3(at.x, high, at.y), Vector3(from.distance_to(to) / 8.0, 0.035, 0.03), TIMBER, turn)


## A house in one corner, and beds of corn, beans and wheat in the rest, with a fence round it all. `growth` is what
## buildings_view.gd says: 0 in winter, then sprouts, tall, ripe and stubble.
func _homestead(maker: Maker, thatch: Maker, garden: Maker, size: Vector2, stage: int, growth: int) -> void:
	_family_house(maker, thatch, size / 2.0, stage)
	for part: Maker in [maker, thatch]:
		for i in part.points.size():
			part.points[i] += Vector3(-size.x / 4.0, 0, -size.y / 4.0)
	if stage < STAGES:
		return
	_fence(maker, size / 2.0 - Vector2(0.10, 0.10))
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var look: CornLook.Look = [CornLook.Look.BARE, CornLook.Look.SPROUTS, CornLook.Look.TALL, CornLook.Look.RIPE, CornLook.Look.STUBBLE][growth]
	var green := Color(0.46, 0.34, 0.125) if growth >= 3 else Color(0.105, 0.235, 0.045)
	var high: float = [0.0, 0.14, 0.55, 0.72, 0.09][growth]
	for bed: Array in [[Vector2(1.0, -1.35), Crops.Kind.MAIZE], [Vector2(1.0, -0.50), Crops.Kind.MAIZE], [Vector2(1.0, 0.50), Crops.Kind.BEANS], [Vector2(1.0, 1.35), Crops.Kind.WHEAT], [Vector2(-1.05, 1.35), Crops.Kind.BEANS]]:
		var middle: Vector2 = bed[0]
		garden.box(Vector3(middle.x, 0.02, middle.y), Vector3(1.55, 0.07, 0.55), EARTH * 0.85)
		if growth == 0:
			continue
		for i in 4:
			var foot := Vector3(middle.x - 0.57 + i * 0.38, 0.05, middle.y)
			if bed[1] == Crops.Kind.MAIZE:
				for each in 3:
					_stalk(garden, foot + Vector3(dice.randf_range(-0.08, 0.08), 0, dice.randf_range(-0.15, 0.15)), high * dice.randf_range(0.85, 1.12), green * dice.randf_range(0.85, 1.15), dice, look)
			else:
				_other_crop(garden, bed[1], look, foot, green, dice)


## A small window in a wall of daub, with its shutters open.
## Windows down both long sides, once there are walls.
func _side_windows(maker: Maker, size: Vector2, stage: int, along: Array, high := 0.38) -> void:
	if stage < 4:
		return
	for side: float in [-1.0, 1.0]:
		for x: float in along:
			_window(maker, Vector3(x, high, side * (size.y / 2.0 - INSET)), side)


func _window(maker: Maker, at: Vector3, side: float) -> void:
	maker.box(at + Vector3(0, 0, side * 0.02), Vector3(WINDOW, WINDOW, 0.03), Color(0.03, 0.024, 0.02))
	for shutter: float in [-1.0, 1.0]:
		maker.box(at + Vector3(shutter * 0.13, 0, side * 0.03), Vector3(0.075, 0.19, 0.02), BOARDS)


## The firelight in the windows and the front door of a home, and what falls outside them.
func hearth_light(kind: String) -> ArrayMesh:
	const HALO := 0.62
	const SPILL := Vector2(0.62, 0.80)
	var half := Vector2(Defs.DEFS[kind]["size"]) / 2.0 - Vector2(INSET, INSET)
	var maker := Maker.new()
	var number := 0
	for side: float in [-1.0, 1.0]:
		var out := Vector3(0, 0, side)
		for window: Vector2 in {Defs.HOUSE: HOUSE_WINDOWS, Defs.HUT: HUT_WINDOWS, Defs.PUBLIC_HOUSE: PUB_WINDOWS}.get(kind, BUNK_WINDOWS):
			var at := Vector3(window.x, window.y, side * (half.y + 0.040))
			number += 1
			_lit(maker, at, Vector2(WINDOW, WINDOW), out, Color(number / 16.0, 0, 1.0, 1.0))
			_lit(maker, at + out * 0.012, Vector2(HALO, HALO), out, Color(number / 16.0, 0, 0.42, 0.0))
			if window.y < 0.5:
				_lit(maker, Vector3(window.x, 0.035, side * (half.y + SPILL.y * 0.42)), SPILL, Vector3.UP, Color(number / 16.0, 0, 0.30, 0.0))
	const DOOR := Vector2(0.23, 0.46)
	var door := Vector3(half.x + 0.052, DOOR.y / 2.0, 0)
	_lit(maker, door, DOOR, Vector3.RIGHT, Color((number + 1) / 16.0, 0, 0.55, 1.0))
	_lit(maker, door + Vector3(0.02, 0, 0), Vector2(HALO, HALO), Vector3.RIGHT, Color((number + 1) / 16.0, 0, 0.30, 0.0))
	_lit(maker, Vector3(half.x + SPILL.y * 0.42, 0.035, 0), Vector2(SPILL.y, SPILL.x), Vector3.UP, Color((number + 1) / 16.0, 0, 0.34, 0.0))
	var mesh := ArrayMesh.new()
	maker.finish(mesh, _hearth)
	return mesh


## A flat patch of light that faces `out`. See hearth_light.gdshader for its color.
func _lit(maker: Maker, at: Vector3, size: Vector2, out: Vector3, color: Color) -> void:
	var across := Vector3.RIGHT if out != Vector3.RIGHT else Vector3.BACK
	var up := Vector3.UP if out != Vector3.UP else Vector3.BACK
	across *= size.x / 2.0
	up *= size.y / 2.0
	maker.quad(
		[at - across + up, at + across + up, at + across - up, at - across - up], out, color,
		[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	)


## Barrels stacked in the open, with a ring of tents round them that face in, and the flag
## up so that it can be found. The barrels are there before the tents are.
func _outpost(maker: Maker, stage: int, goods: int) -> void:
	if stage < STAGES:
		_stakes(maker, Vector2(3, 2))
	for i in TENTS.size() * stage / STAGES:
		var angle := deg_to_rad(TENTS[i])
		_tent(maker, Vector3(cos(angle) * 1.02, 0, -sin(angle) * 0.7), angle + PI)
	for i in goods:  # Four by three, and the rest on top of those.
		var is_on_top := i >= 12
		var along := (i % 4 - 1.5) * 0.27
		var across := (i / 4 % 3 - 1) * 0.27 + 0.14 + (0.13 if is_on_top else 0.0)
		barrel(maker, Vector3(along, 0.30 if is_on_top else 0.0, across))
	if stage < STAGES:
		return
	const POLE := Vector3(0.52, 0, -0.82)
	beam(maker, POLE, POLE + Vector3(0, 1.7, 0), 0.03, TIMBER_DARK)
	maker.box(POLE + Vector3(0.27, 1.5, 0), Vector3(0.5, 0.32, 0.012), Color(0.72, 0.69, 0.62))
	maker.box(POLE + Vector3(0.27, 1.5, 0), Vector3(0.5, 0.065, 0.02), Color(0.45, 0.03, 0.02))
	maker.box(POLE + Vector3(0.27, 1.5, 0), Vector3(0.065, 0.32, 0.02), Color(0.45, 0.03, 0.02))


## Canvas over a pole on two sticks, open at the front.
## One of the tents that people without a roof live in, with its way in at +X.
func tent() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var maker := Maker.new()
	_tent(maker, Vector3.ZERO, 0.0)
	maker.finish(mesh, wood)
	return mesh


func _tent(maker: Maker, at: Vector3, turn: float) -> void:
	const HALF := Vector3(0.36, 0.56, 0.3)  # Length, height and width.
	var basis := Basis(Vector3.UP, turn)
	var put := func(point: Vector3) -> Vector3: return at + basis * point
	for side: float in [-1.0, 1.0]:
		var corners := [
			Vector3(-HALF.x, HALF.y, 0), Vector3(HALF.x, HALF.y, 0),
			Vector3(HALF.x + 0.04, 0, side * HALF.z), Vector3(-HALF.x, 0, side * HALF.z),
		]
		var uv := corners.map(func(point: Vector3) -> Vector2: return Vector2(point.y * 0.15, point.x * 0.9))
		var out: Vector3 = basis * Vector3(0, HALF.z, side * HALF.y).normalized()
		maker.quad(corners.map(put), out, CANVAS, uv)
		maker.quad(corners.map(put), -out, CANVAS * 0.45, uv)
	var back := [Vector3(-HALF.x, HALF.y, 0), Vector3(-HALF.x, HALF.y, 0), Vector3(-HALF.x, 0, HALF.z), Vector3(-HALF.x, 0, -HALF.z)]
	for face: float in [-1.0, 1.0]:
		var corner := back.map(put)
		for i: int in ([0, 2, 3] if face < 0.0 else [0, 3, 2]):
			maker.corner(corner[i], basis * Vector3(face, 0, 0), CANVAS * (0.85 if face < 0.0 else 0.4))
	beam(maker, put.call(Vector3(-HALF.x - 0.03, HALF.y, 0)), put.call(Vector3(HALF.x + 0.09, HALF.y, 0)), 0.016, TIMBER_DARK)
	beam(maker, put.call(Vector3(HALF.x + 0.04, 0, 0)), put.call(Vector3(HALF.x + 0.04, HALF.y + 0.05, 0)), 0.018, TIMBER_DARK)


## A small lock-up with a barred window, a lookout on posts beside it for the sentry,
## a lantern at the door, a rack for the muskets, and the stocks and whipping post before it.
func _watch_house(maker: Maker, thatch: Maker, stage: int) -> void:
	_house(maker, thatch, Vector2(1.3, 1.25), 0.58, 1.12, BOARDS, stage, true)
	if stage < 3:
		return
	# The lookout: four posts, braced, with a railed platform at the top and a ladder.
	const LOOK := Vector2(-0.74, -0.42)
	const TOP := 1.75
	for corner: Vector2 in [Vector2(-0.2, -0.2), Vector2(0.2, -0.2), Vector2(-0.2, 0.2), Vector2(0.2, 0.2)]:
		var at := LOOK + corner
		beam(maker, Vector3(at.x, 0, at.y), Vector3(at.x, TOP + 0.3, at.y), 0.03, TIMBER)
	for side: float in [-0.2, 0.2]:
		beam(maker, Vector3(LOOK.x - 0.2, 0.2, LOOK.y + side), Vector3(LOOK.x + 0.2, TOP - 0.1, LOOK.y + side), 0.018, TIMBER_DARK)
	maker.box(Vector3(LOOK.x, TOP, LOOK.y), Vector3(0.5, 0.05, 0.5), BOARDS)
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(LOOK.x, TOP + 0.22, LOOK.y + side * 0.23), Vector3(0.5, 0.03, 0.03), TIMBER_DARK)
		maker.box(Vector3(LOOK.x + side * 0.23, TOP + 0.22, LOOK.y), Vector3(0.03, 0.03, 0.5), TIMBER_DARK)
	for rail in 2:  # The ladder, up the front of it.
		var x := LOOK.x - 0.09 + rail * 0.18
		beam(maker, Vector3(x, 0, LOOK.y + 0.42), Vector3(x, TOP, LOOK.y + 0.22), 0.015, TIMBER_DARK)
	for rung in 7:
		var up := (rung + 0.5) / 7.0
		maker.box(Vector3(LOOK.x, TOP * up, LOOK.y + 0.42 - 0.2 * up), Vector3(0.18, 0.015, 0.02), TIMBER_DARK)
	if stage < STAGES:
		return
	# A small barred window in the side.
	maker.box(Vector3(0, 0.36, 0.63), Vector3(0.16, 0.12, 0.02), Color(0.02, 0.015, 0.01))
	for bar in 3:
		maker.box(Vector3(-0.05 + bar * 0.05, 0.36, 0.645), Vector3(0.012, 0.13, 0.012), IRON)
	# The lantern on its post, by the door.
	beam(maker, Vector3(0.82, 0, 0.42), Vector3(0.82, 0.92, 0.42), 0.025, TIMBER_DARK)
	maker.box(Vector3(0.82, 0.9, 0.42), Vector3(0.11, 0.14, 0.11), IRON)
	maker.box(Vector3(0.82, 0.9, 0.42), Vector3(0.08, 0.1, 0.12), Color(1.0, 0.62, 0.18))
	# Muskets standing in a rack against the back wall.
	maker.box(Vector3(0.1, 0.42, -0.7), Vector3(0.5, 0.04, 0.05), TIMBER_DARK)
	for i in 4:
		var x := -0.08 + i * 0.12
		beam(maker, Vector3(x, 0, -0.74), Vector3(x + 0.03, 0.62, -0.67), 0.012, IRON * 0.7)
	# The stocks, and the whipping post.
	for x: float in [-0.25, 0.15]:
		maker.box(Vector3(x, 0.17, 0.86), Vector3(0.06, 0.34, 0.06), TIMBER_DARK)
	maker.box(Vector3(-0.05, 0.3, 0.86), Vector3(0.6, 0.1, 0.05), TIMBER)
	maker.box(Vector3(-0.05, 0.08, 0.68), Vector3(0.5, 0.1, 0.16), BOARDS)
	beam(maker, Vector3(0.62, 0, 0.84), Vector3(0.62, 0.72, 0.84), 0.035, TIMBER_DARK)
	maker.box(Vector3(0.62, 0.6, 0.84), Vector3(0.09, 0.03, 0.09), IRON)


## A small open-fronted hut with antlers over it, a deer hide stretched on a frame to dry, and a pole between two forked
## posts that the deer hang from, one for each barrel there.
func _hunting_camp(maker: Maker, thatch: Maker, stage: int, goods: int, has_cabin: bool) -> void:
	if stage == 0:
		_stakes(maker, Vector2(2, 2))
		return
	const HUT := Vector3(-0.15, 0, -0.52)
	const SIZE := Vector2(1.70, 1.15)
	const EAVE := 0.56
	const RIDGE := 0.98
	var half := SIZE / 2.0 - Vector2(INSET, INSET)
	if not has_cabin:
		var hut := Maker.new()
		var roof := Maker.new()
		_house(hut, roof, SIZE, EAVE, RIDGE, BOARDS, mini(stage, 3), true)
		if stage >= 4:  # Logs at the back and the ends. The front is open.
			for row in 5:
				hut.box(Vector3(0, 0.06 + row * 0.11, -half.y - 0.02), Vector3(half.x * 2.0 + 0.1, 0.10, 0.07), TIMBER * (0.85 + row % 2 * 0.2))
				for side: float in [-1.0, 1.0]:
					hut.box(Vector3(side * half.x, 0.06 + row * 0.11, 0), Vector3(0.07, 0.10, half.y * 2.0), TIMBER * (0.85 + (row + 1) % 2 * 0.2))
		if stage == STAGES:
			_roof(roof, half, EAVE, RIDGE, 0.12)
		for each: Maker in [hut, roof]:
			for i in each.points.size():
				each.points[i] += HUT
			var into := maker if each == hut else thatch
			into.points.append_array(each.points)
			into.normals.append_array(each.normals)
			into.colors.append_array(each.colors)
			into.uvs.append_array(each.uvs)
	if stage < STAGES:
		return
	var antler := Color(0.62, 0.53, 0.38)
	var skull := HUT + Vector3(half.x + 0.20, (0.94 if has_cabin else RIDGE) + 0.02, 0)
	maker.box(skull, Vector3(0.06, 0.16, 0.09), antler)
	for side: float in [-1.0, 1.0]:
		var bend := skull + Vector3(0.02, 0.20, side * 0.20)
		var tip := bend + Vector3(0.02, 0.22, side * 0.02)
		beam(maker, skull + Vector3(0, 0.06, 0), bend, 0.030, antler)
		beam(maker, bend, tip, 0.026, antler)
		beam(maker, bend, bend + Vector3(0.02, 0.11, side * 0.13), 0.022, antler)
		beam(maker, bend.lerp(tip, 0.5), bend.lerp(tip, 0.5) + Vector3(0.02, 0.10, -side * 0.09), 0.020, antler)
	# The hide, laced to its frame and leaning back.
	var lean := Basis(Vector3.UP, 0.25) * Basis(Vector3.RIGHT, -0.22)
	var foot := Vector3(-0.50, 0, 0.62)
	var on := func(x: float, y: float) -> Vector3: return foot + lean * Vector3(x, y, 0)
	for x: float in [-0.30, 0.30]:
		beam(maker, on.call(x, 0.0), on.call(x, 0.86), 0.035, TIMBER_DARK)
	for y: float in [0.08, 0.80]:
		beam(maker, on.call(-0.36, y), on.call(0.36, y), 0.030, TIMBER_DARK)
	var hide: Array[Vector2] = [  # Its neck at the top, and a leg toward each corner.
		Vector2(0.05, 0.75), Vector2(0.09, 0.65), Vector2(0.25, 0.73), Vector2(0.16, 0.55), Vector2(0.17, 0.36), Vector2(0.25, 0.14),
		Vector2(0.09, 0.22), Vector2(0.0, 0.14), Vector2(-0.09, 0.22), Vector2(-0.25, 0.14), Vector2(-0.17, 0.36), Vector2(-0.16, 0.55),
		Vector2(-0.25, 0.73), Vector2(-0.09, 0.65), Vector2(-0.05, 0.75),
	]
	for i in hide.size():
		var next := hide[(i + 1) % hide.size()]
		for face: float in [-1.0, 1.0]:
			var three: Array[Vector3] = [on.call(0.0, 0.45), on.call(hide[i].x, hide[i].y), on.call(next.x, next.y)]
			if (three[2] - three[0]).cross(three[1] - three[0]).dot(lean * Vector3(0, 0, face)) < 0.0:
				three.reverse()
			for point in three:
				maker.corner(point, lean * Vector3(0, 0, face), Color(0.80, 0.66, 0.46) if face > 0.0 else Color(0.36, 0.20, 0.10))
	for i: int in [2, 5, 9, 12]:
		beam(maker, on.call(hide[i].x, hide[i].y), on.call(signf(hide[i].x) * 0.30, hide[i].y + signf(hide[i].y - 0.4) * 0.07), 0.010, CANVAS)
	# The pole for the deer.
	const POLE := 0.84
	for x: float in [0.10, 0.90]:
		beam(maker, Vector3(x, 0, 0.62), Vector3(x, POLE, 0.62), 0.045, TIMBER)
		for side: float in [-1.0, 1.0]:
			beam(maker, Vector3(x, POLE - 0.04, 0.62), Vector3(x, POLE + 0.08, 0.62 + side * 0.07), 0.028, TIMBER)
	beam(maker, Vector3(0.02, POLE, 0.62), Vector3(0.98, POLE, 0.62), 0.038, TIMBER_DARK)
	for i in mini(ceili(goods / 2.0), 3):
		_hung_deer(maker, Vector3(0.26 + i * 0.24, POLE, 0.62))


## Head down, by its hind legs.
func _hung_deer(maker: Maker, from: Vector3) -> void:
	const COAT := Color(0.34, 0.19, 0.09)
	const BELLY := Color(0.58, 0.48, 0.34)
	for side: float in [-1.0, 1.0]:
		beam(maker, from + Vector3(side * 0.02, 0, 0), from + Vector3(side * 0.045, -0.20, 0), 0.022, COAT)
		beam(maker, from + Vector3(side * 0.04, -0.46, 0.03), from + Vector3(side * 0.05, -0.66, 0.05), 0.018, COAT)
	maker.tube([[-0.66, 0.020, 0.030], [-0.58, 0.036, 0.046], [-0.50, 0.036, 0.040], [-0.42, 0.070, 0.090], [-0.28, 0.062, 0.080], [-0.17, 0.075, 0.085], [-0.13, 0.030, 0.030]], 8, COAT, Basis(), from)
	maker.box(from + Vector3(0, -0.32, 0.075), Vector3(0.05, 0.22, 0.03), BELLY)


## A tall, narrow house of sooty boards, with no windows and gaps under the ridge for the
## smoke, split wood against one side, and what is waiting to be hung on a rack before it.
func _smokehouse(maker: Maker, thatch: Maker, stage: int, goods: int) -> void:
	if stage == 0:
		_stakes(maker, Vector2(2, 2))
		return
	var size := Vector2(1.45, 1.35)
	_house(maker, thatch, size, 0.86, 1.52, BOARDS * 0.62, stage, true)
	if stage < STAGES:
		return
	var half := size / 2.0 - Vector2(INSET, INSET)
	for side: float in [-1.0, 1.0]:  # Black where the smoke comes out.
		maker.box(Vector3(side * (half.x + 0.045), 1.16, 0), Vector3(0.02, 0.10, 0.22), Color(0.012, 0.010, 0.009))
	for i in 9:  # The wood.
		trunk(maker, Vector3(-half.x - 0.20, 0.07 + i / 3 * 0.12, (i % 3 - 1) * 0.15), 0.34, 0.06)
	for x: float in [-0.52, 0.52]:  # The rack.
		beam(maker, Vector3(x, 0, 0.80), Vector3(x, 0.66, 0.80), 0.03, TIMBER)
	beam(maker, Vector3(-0.60, 0.64, 0.80), Vector3(0.60, 0.64, 0.80), 0.028, TIMBER_DARK)
	for i in mini(goods, 6):
		var at := Vector3(-0.42 + i * 0.168, 0.0, 0.80)
		if i % 3 == 2:
			maker.box(at + Vector3(0, 0.46, 0), Vector3(0.10, 0.28, 0.06), VENISON)
		else:  # A fish by its tail.
			maker.tube([[0.24, 0.008, 0.012], [0.36, 0.030, 0.048], [0.52, 0.020, 0.030], [0.58, 0.006, 0.010], [0.63, 0.012, 0.040]], 6, Color(0.30, 0.31, 0.29), Basis(), at)


## A mound of turf, open at the top, with a gutter that the tar runs down into a barrel.
func _tar_kiln(maker: Maker, stage: int, goods: int) -> void:
	if stage == 0:
		_stakes(maker, Vector2(2, 2))
		return
	var tall := stage / float(STAGES)
	var turf := Color(0.115, 0.095, 0.055)
	maker.tube([[0.0, 0.78, 0.78], [0.26 * tall, 0.72, 0.72], [0.52 * tall, 0.52, 0.52], [0.74 * tall, 0.27, 0.27], [0.76 * tall, 0.17, 0.17], [0.60 * tall, 0.13, 0.13]], 14, turf)
	for i in 10:  # Stones round its foot.
		var angle := TAU * i / 10.0
		maker.box(Vector3(cos(angle) * 0.78, 0.05, sin(angle) * 0.78), Vector3(0.20, 0.13, 0.20), Color(0.30, 0.29, 0.27) * (0.85 + i * 3 % 4 * 0.08))
	if stage < STAGES:
		return
	maker.box(Vector3(0.0, 0.10, 0.78), Vector3(0.24, 0.20, 0.10), Color(0.015, 0.012, 0.010))  # Its mouth.
	beam(maker, Vector3(0.0, 0.13, 0.72), Vector3(0.30, 0.05, 0.98), 0.05, TIMBER_DARK)
	for i in goods:
		barrel(maker, Vector3(0.88 - (i % 2) * 0.30, 0.0, 0.92 - i / 2 * 0.30))


## A roof on posts, boarded only at the back, with the cooper's work before it: a bench, a
## cask with its staves still spread, finished casks, and stacks of staves for London.
func _cooperage(maker: Maker, thatch: Maker, stage: int, goods: int) -> void:
	const EAVE := 0.70
	const RIDGE := 1.18
	var size := Vector2(1.95, 1.45)
	_house(maker, thatch, size, EAVE, RIDGE, BOARDS, mini(stage, 3), true)
	if stage < 4:
		return
	var half := size / 2.0 - Vector2(INSET, INSET)
	for row in 7:
		maker.box(Vector3(0, 0.05 + row * 0.1, -half.y - 0.02), Vector3(half.x * 2.0, 0.092, 0.03), BOARDS * (0.82 + row * 3 % 5 * 0.07))
	if stage < STAGES:
		return
	_roof(thatch, half, EAVE, RIDGE)
	maker.box(Vector3(-0.38, 0.27, 0.62), Vector3(0.56, 0.05, 0.20), CUT_WOOD * 0.8)  # The bench.
	for x: float in [-0.60, -0.16]:
		for z: float in [0.55, 0.69]:
			maker.box(Vector3(x, 0.13, z), Vector3(0.035, 0.26, 0.035), TIMBER_DARK)
	maker.box(Vector3(-0.46, 0.31, 0.62), Vector3(0.30, 0.02, 0.05), CUT_WOOD)
	const STAVES := 12
	for i in STAVES:  # Held at the foot by one hoop, and leaning out above it.
		var round_it := Basis(Vector3.UP, TAU * i / STAVES)
		maker.box(Vector3(0.24, 0, 0.72) + round_it * Vector3(0, 0.17, 0.145), Vector3(0.062, 0.34, 0.016), CUT_WOOD * (0.78 + i % 3 * 0.1), round_it * Basis(Vector3.RIGHT, 0.22))
	maker.tube([[0.07, 0.128, 0.128], [0.10, 0.134, 0.134]], 12, BAND, Basis(), Vector3(0.24, 0, 0.72))
	for at: Vector3 in [Vector3(-0.42, 0, -0.18), Vector3(-0.10, 0, -0.24), Vector3(0.22, 0, -0.20)]:  # Under the roof.
		barrel(maker, at)
	for i in mini(goods, 6):  # Each stack is laid across the one below.
		var at := Vector3(0.72, 0.035 + i % 3 * 0.075, 0.66 - i / 3 * 0.62)
		for j in 5:
			var along := (j - 2) * 0.062
			maker.box(at + (Vector3(along, 0, 0) if i % 2 == 0 else Vector3(0, 0, along)), Vector3(0.05, 0.06, 0.34) if i % 2 == 0 else Vector3(0.34, 0.06, 0.05), CUT_WOOD * (0.85 + j % 2 * 0.12))


## A boarded shop, open in front, with a bench under its roof, ladders against the wall, and a log on trestles
## outside that is half sawn into planks. `goods` is how much lumber lies by it.
func _workshop(maker: Maker, thatch: Maker, size: Vector2, stage: int, goods: int) -> void:
	const EAVE := 0.72
	const RIDGE := 1.24
	var shed := Vector2(size.x - 0.05, size.y - 0.50)
	_house(maker, thatch, shed, EAVE, RIDGE, BOARDS, mini(stage, 3), true)
	if stage < 4:
		return
	var half := shed / 2.0 - Vector2(INSET, INSET)
	for row in 7:
		maker.box(Vector3(0, 0.05 + row * 0.1, -half.y - 0.02), Vector3(half.x * 2.0, 0.092, 0.03), BOARDS * (0.80 + row * 3 % 5 * 0.07))
		maker.box(Vector3(-half.x - 0.02, 0.05 + row * 0.1, 0), Vector3(0.03, 0.092, half.y * 2.0), BOARDS * (0.82 + row * 2 % 5 * 0.06))
	if stage < STAGES:
		return
	_roof(thatch, half, EAVE, RIDGE)
	maker.box(Vector3(-0.70, 0.29, 0.28), Vector3(0.90, 0.06, 0.26), CUT_WOOD * 0.8)  # The bench.
	for x: float in [-1.08, -0.32]:
		for z: float in [0.18, 0.38]:
			maker.box(Vector3(x, 0.14, z), Vector3(0.045, 0.28, 0.045), TIMBER_DARK)
	maker.box(Vector3(-0.60, 0.34, 0.27), Vector3(0.22, 0.05, 0.06), TIMBER)
	for x: float in [-0.05, 1.05]:  # The trestles, and the log on them.
		for lean: float in [-1.0, 1.0]:
			maker.box(Vector3(x, 0.17, 0.86 + lean * 0.09), Vector3(0.05, 0.38, 0.05), TIMBER_DARK, Basis(Vector3.RIGHT, -lean * 0.45))
	trunk(maker, Vector3(0.50, 0.42, 0.86), 1.45, 0.085)
	maker.box(Vector3(0.82, 0.515, 0.86), Vector3(0.80, 0.025, 0.15), CUT_WOOD)
	maker.box(Vector3(0.44, 0.60, 0.86), Vector3(0.012, 0.40, 0.07), IRON, Basis(Vector3.BACK, 0.25))
	var leans := Basis(Vector3.BACK, 0.20)  # A ladder against the end wall.
	var foot := Vector3(half.x + 0.20, 0.52, -0.10)
	for z: float in [-0.12, 0.12]:
		maker.box(foot + Vector3(0, 0, z), Vector3(0.035, 1.10, 0.035), CUT_WOOD * 0.75, leans)
	for i in 5:
		maker.box(foot + leans * Vector3(0, -0.40 + i * 0.20, 0), Vector3(0.025, 0.025, 0.24), CUT_WOOD * 0.8, leans)
	for i in mini(goods, 6):  # Planks, under the roof.
		maker.box(Vector3(0.62, 0.03 + i * 0.05, 0.02), Vector3(0.95, 0.04, 0.34), CUT_WOOD * (0.78 + i % 3 * 0.1), Basis(Vector3.UP, (i % 2) * 0.06))


## A little thatched roof on posts, open in front, over a few great ship's casks on a stand, each with a tap. `goods`
## of them have water in them, and drip into the tubs below.
func _water_house(maker: Maker, thatch: Maker, size: Vector2, stage: int, goods: int) -> void:
	const EAVE := 0.74
	const RIDGE := 1.02
	_house(maker, thatch, size, EAVE, RIDGE, BOARDS, mini(stage, 3), false)
	if stage < 4:
		return
	var half := size / 2.0 - Vector2(INSET, INSET)
	for row in 7:
		maker.box(Vector3(0, 0.05 + row * 0.1, -half.y - 0.02), Vector3(half.x * 2.0, 0.092, 0.03), BOARDS * (0.82 + row * 3 % 5 * 0.07))
	for z: float in [-0.12, 0.18]:  # The stand.
		maker.box(Vector3(0, 0.15, z), Vector3(half.x * 1.9, 0.07, 0.08), TIMBER_DARK)
		for i in 3:
			maker.box(Vector3(lerpf(-half.x, half.x, (i + 0.5) / 3.0), 0.06, z), Vector3(0.07, 0.14, 0.07), TIMBER_DARK)
	if stage < STAGES:
		return
	_roof(thatch, half, EAVE, RIDGE)
	for i in CASKS:
		var x := lerpf(-half.x + 0.04, half.x - 0.04, (i + 0.5) / CASKS)
		_cask(maker, Vector3(x, 0.19, 0.04))
		maker.box(Vector3(x, 0.27, 0.27), Vector3(0.035, 0.035, 0.12), IRON)
		maker.box(Vector3(x, 0.31, 0.30), Vector3(0.02, 0.07, 0.02), CUT_WOOD)
		var at := Vector3(x, 0, 0.40)
		maker.tube([[0.0, 0.08, 0.08], [0.13, 0.11, 0.11]], 10, CUT_WOOD * 0.8, Basis(), at)
		maker.tube([[0.131, 0.093, 0.093], [0.135, 0.093, 0.093]], 10, WATER * 2.2 if i < goods else TIMBER_DARK * 0.6, Basis(), at)


## Standing on its end, and as high as a man's chest.
static func _cask(maker: Maker, at: Vector3) -> void:
	maker.tube([[0.0, 0.155, 0.155], [0.22, 0.20, 0.20], [0.44, 0.155, 0.155]], 12, TIMBER * 1.25, Basis(), at)
	for y: float in [0.05, 0.14, 0.29, 0.38]:
		var wide := 0.162 + 0.036 * (1.0 - absf(y + 0.012 - 0.22) / 0.22)
		maker.tube([[y, wide, wide], [y + 0.025, wide + 0.003, wide + 0.003]], 12, BAND, Basis(), at)


## Four long legs, braced, with a railed platform on top and a ladder up to it.
func _watchtower(maker: Maker, stage: int) -> void:
	const FOOT := 0.40
	const HEAD := 0.33
	const RAIL := 0.27
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	if stage == 0:
		_stakes(maker, Vector2.ONE)
		return
	var high := TOWER_FLOOR * minf(1.0, (stage + 1) / 4.0)
	for i in 4:
		var leg := func(y: float, which: int) -> Vector3:
			var spot := corners[which % 4] * lerpf(FOOT, HEAD, y / TOWER_FLOOR)
			return Vector3(spot.x, y, spot.y)
		beam(maker, leg.call(-0.2, i), leg.call(high, i), 0.085, TIMBER)
		if stage >= 2:
			beam(maker, leg.call(0.10, i), leg.call(high * 0.62, i + 1), 0.045, TIMBER_DARK)
		if stage >= 3:
			beam(maker, leg.call(high * 0.66, i), leg.call(high * 0.66, i + 1), 0.055, TIMBER_DARK)
	if stage < 4:
		return
	for i in 7:
		maker.box(Vector3(lerpf(-0.44, 0.44, i / 6.0), TOWER_FLOOR - 0.03, 0), Vector3(0.135, 0.05, 1.0), BOARDS * (0.85 + i * 3 % 5 * 0.07))
	if stage < STAGES:
		return
	for i in 4:
		var a := Vector3(corners[i].x, 0, corners[i].y) * 0.47 + Vector3.UP * TOWER_FLOOR
		var b := Vector3(corners[(i + 1) % 4].x, 0, corners[(i + 1) % 4].y) * 0.47 + Vector3.UP * TOWER_FLOOR
		beam(maker, a, a + Vector3.UP * RAIL, 0.05, TIMBER)
		beam(maker, a + Vector3.UP * RAIL, b + Vector3.UP * RAIL, 0.045, CUT_WOOD * 0.85)
		if i != 1:  # Open at the top of the ladder, on the front.
			beam(maker, a + Vector3.UP * RAIL * 0.5, b + Vector3.UP * RAIL * 0.5, 0.045, CUT_WOOD * 0.75)
	for side: float in [-1.0, 1.0]:
		beam(maker, Vector3(0.80, -0.05, side * 0.13), Vector3(0.47, TOWER_FLOOR + 0.12, side * 0.13), 0.04, TIMBER)
	for i in 8:
		var up := (i + 0.7) / 8.5
		beam(maker, Vector3(lerpf(0.80, 0.47, up), up * TOWER_FLOOR, -0.13), Vector3(lerpf(0.80, 0.47, up), up * TOWER_FLOOR, 0.13), 0.03, CUT_WOOD * 0.8)


## A boarded platform on posts, reaching out over the water.
## Where people haul a net up the bank: a stout post to tie its end to, nets hung up to dry, the boat that rows it out, and baskets
## for the catch. The water is at +X. With a weir there are fences in it as well. See weirs.gd.
func _seine_landing(maker: Maker, stage: int, goods: int, has_cabin: bool, has_weir: bool) -> void:
	if stage < 2:
		_stakes(maker, Vector2(2, 2))
	if stage == 0:
		return
	const POST := Vector3(0.72, 0, 0.62)
	maker.tube([[-0.2, 0.085, 0.085], [0.52, 0.075, 0.075]], 8, TIMBER_DARK, Basis(Vector3.BACK, 0.16), POST)
	for y: float in [0.24, 0.29, 0.34]:
		maker.tube([[y, 0.105, 0.105], [y + 0.035, 0.105, 0.105]], 8, NET, Basis(Vector3.BACK, 0.16), POST)
	if stage < 3:
		return
	# Two frames, with nets over the pole between them.
	for x: float in [-0.70] if has_cabin else [-0.70, -0.05]:
		var z := -0.62
		var far := 0.55 if not has_cabin else 0.2
		for end: float in [z, far]:
			for lean: float in [-1.0, 1.0]:
				beam(maker, Vector3(x + lean * 0.17, 0, end), Vector3(x - lean * 0.03, 0.86, end), 0.045, TIMBER)
		beam(maker, Vector3(x, 0.80, z - 0.10), Vector3(x, 0.80, far + 0.10), 0.045, TIMBER_DARK)
		if stage < STAGES:
			continue
		_net(maker, x, z + 0.05, far - 0.05)
	if stage < STAGES:
		return
	# The boat, half out of the water.
	var boat := Basis(Vector3.UP, 0.18) * Basis(Vector3.BACK, -0.07)
	var at := Vector3(1.28, 0.10, -0.35)
	const HULL := [[-0.62, 0.17, 0.15], [-0.30, 0.23, 0.13], [0.10, 0.23, 0.13], [0.42, 0.15, 0.16], [0.66, 0.01, 0.21]]
	for i in HULL.size() - 1:
		var a: Array = HULL[i]
		var b: Array = HULL[i + 1]
		for side: float in [-1.0, 1.0]:
			var points := [Vector3(a[0], -0.08, side * a[1] * 0.5), Vector3(b[0], -0.08, side * b[1] * 0.5), Vector3(b[0], b[2], side * b[1]), Vector3(a[0], a[2], side * a[1])].map(func(point: Vector3) -> Vector3: return at + boat * point)
			maker.quad(points, boat * Vector3(0, 0.2, side), BOARDS * 0.75)
			maker.quad(points, boat * Vector3(0, 0.2, -side), BOARDS * 0.5)
			beam(maker, points[3], points[2], 0.03, TIMBER_DARK)
		maker.quad([Vector3(a[0], -0.05, -a[1] * 0.6), Vector3(b[0], -0.05, -b[1] * 0.6), Vector3(b[0], -0.05, b[1] * 0.6), Vector3(a[0], -0.05, a[1] * 0.6)].map(func(point: Vector3) -> Vector3: return at + boat * point), Vector3.UP, BOARDS * 0.55)
	maker.box(at + boat * Vector3(-0.62, 0.04, 0), Vector3(0.03, 0.22, 0.32), BOARDS * 0.65, boat)
	for x: float in [-0.25, 0.15]:
		maker.box(at + boat * Vector3(x, 0.09, 0), Vector3(0.09, 0.02, 0.42), BOARDS, boat)
	for side: float in [-1.0, 1.0]:  # Oars.
		beam(maker, at + boat * Vector3(-0.45, 0.14, side * 0.10), at + boat * Vector3(0.52, 0.18, side * 0.05), 0.022, CUT_WOOD)
	for i in mini(goods, 6):
		var place := Vector3(0.28 + i / 2 * 0.27, 0, 0.32 + i % 2 * 0.27)
		maker.tube([[0.0, 0.09, 0.09], [0.17, 0.125, 0.125]], 9, BASKET, Basis(), place)
		maker.tube([[0.14, 0.115, 0.115], [0.21, 0.04, 0.04]], 7, Color(0.33, 0.35, 0.34), Basis(), place)
	if has_weir:
		_weir(maker)


## A brown net over a pole, hanging in curves, with corks along its edge.
func _net(maker: Maker, x: float, from: float, to: float) -> void:
	const ROWS := 6
	var across := roundi((to - from) / 0.10)
	for side: float in [-1.0, 1.0]:
		var on := func(i: int, row: int) -> Vector3:
			var down := row / float(ROWS)
			var low := 0.20 + sin(i * 0.9) * 0.04
			return Vector3(x + side * (0.03 + down * (0.09 + sin(i * 1.3) * 0.025)), lerpf(0.84, low, down), lerpf(from, to, i / float(across)))
		for i in across:
			for row in ROWS:
				if (i + row) % 2 == 0:
					beam(maker, on.call(i, row), on.call(i + 1, row + 1), 0.016, NET)
				else:
					beam(maker, on.call(i + 1, row), on.call(i, row + 1), 0.016, NET)
			beam(maker, on.call(i, ROWS), on.call(i + 1, ROWS), 0.024, NET)
			if i % 2 == 0:
				maker.box(on.call(i, ROWS), Vector3(0.05, 0.05, 0.05), CUT_WOOD)


## Two fences of stakes and reeds that close in on a round pen.
func _weir(maker: Maker) -> void:
	const PEN := Vector3(4.0, 0, 0.35)
	const REEDS := Color(0.44, 0.35, 0.19)
	const TOP := 0.30
	var rows: Array[Array] = []
	for side: float in [-1.0, 1.0]:
		rows.append([Vector3(2.0, 0, PEN.z + side * 1.55), PEN + Vector3(-0.62, 0, side * 0.20)])
	const SIDES := 10
	for i in SIDES:
		if i != SIDES / 2:  # Where they swim in, on the side of the shore.
			var a := TAU * (i - 0.5) / SIDES
			var b := TAU * (i + 0.5) / SIDES
			rows.append([PEN + Vector3(cos(a), 0, sin(a)) * 0.65, PEN + Vector3(cos(b), 0, sin(b)) * 0.65])
	for row: Array in rows:
		var from: Vector3 = row[0]
		var to: Vector3 = row[1]
		var posts := maxi(1, roundi(from.distance_to(to) / 0.26))
		for i in posts + 1:
			var at := from.lerp(to, i / float(posts))
			maker.box(at + Vector3(0, -0.1, 0), Vector3(0.05, 0.88 + i * 5 % 3 * 0.05, 0.05), TIMBER_DARK)
		var along := (to - from).normalized()
		for level: float in [0.04, 0.13, 0.22]:
			beam(maker, from + Vector3(0, level, 0) - along * 0.03, to + Vector3(0, level, 0) + along * 0.03, 0.055, REEDS * (0.8 + level))


## A counter under a canvas roof, with whatever was bought behind it.
func _well(maker: Maker, thatch: Maker, stage: int, is_stone := false) -> void:
	if stage < STAGES:  # The earth that comes out is heaped beside it.
		maker.tube([[0.0, 0.30 + stage * 0.07, 0.26 + stage * 0.05], [0.05 + stage * 0.06, 0.03, 0.03]], 9, MOUND, Basis(), Vector3(0.62, 0, 0.45))
	maker.box(Vector3(0, 0.022, 0), Vector3(0.70, 0.01, 0.70), Color(0.02, 0.016, 0.012))
	if stage < 3:
		_stakes(maker, Vector2(2, 2))
		return
	if is_stone:
		for row in 4:
			for i in 12:
				var angle := TAU * (i + row % 2 * 0.5) / 12.0
				maker.box(Vector3(cos(angle) * 0.42, 0.05 + row * 0.10, sin(angle) * 0.42), Vector3(0.13, 0.095, 0.215), STONE * (0.95 + (i * 5 + row * 3) % 5 * 0.10), Basis(Vector3.UP, -angle))
	for side: float in [-1.0, 1.0] if not is_stone else []:
		for i in 4:
			maker.box(Vector3(side * 0.38, 0.05 + i * 0.09, 0), Vector3(0.06, 0.082, 0.82), BOARDS * (0.8 + i % 2 * 0.2))
			maker.box(Vector3(0, 0.05 + i * 0.09, side * 0.38), Vector3(0.82, 0.082, 0.06), BOARDS * (0.9 + i % 2 * 0.15))
	if stage < STAGES:
		return
	maker.box(Vector3(0, 0.24, 0), Vector3(0.70, 0.01, 0.70), WATER)
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(side * 0.42, 0.52, 0), Vector3(0.06, 1.04, 0.06), TIMBER_DARK)
	maker.tube([[-0.44, 0.045, 0.045], [0.52, 0.045, 0.045]], 8, TIMBER, Basis(Vector3.BACK, PI / 2.0), Vector3(0, 0.70, 0))
	beam(maker, Vector3(-0.52, 0.70, 0), Vector3(-0.52, 0.52, 0), 0.025, BAND)
	beam(maker, Vector3(0, 0.70, 0), Vector3(0, 0.44, 0), 0.010, CANVAS)
	maker.tube([[0.33, 0.055, 0.055], [0.45, 0.070, 0.070]], 9, CUT_WOOD * 0.7)
	_roof(thatch, Vector2(0.44, 0.24), 0.98, 1.24, 0.08)


## Earth dug into small hills, as far as it has got.
func _field(maker: Maker, dug: int) -> void:
	const SIDE := 4
	for i in SIDE * SIDE:
		if i >= dug:
			break
		var x := i % SIDE - 1.5
		var z := i / SIDE - 1.5
		_fan(maker, Vector2(x - 0.5, z - 0.5), 0.02, EARTH, Vector2(x, z), Vector2.ONE)
		for hill in HILLS:
			maker.tube([[0.0, 0.19, 0.19], [0.055, 0.12, 0.12], [0.075, 0.02, 0.02]], 7, MOUND * (0.9 + (i * 5 + int(hill.x * 4)) % 4 * 0.06), Basis(), Vector3(x + hill.x, 0.01, z + hill.y))
	if dug < SIDE * SIDE:
		_stakes(maker, Vector2(SIDE, SIDE))
	else:
		_fence(maker, Vector2(SIDE, SIDE) * 0.485)


## The same on a steep slope: ridges that follow the hill, `along_z` if it falls away along x, each held up by a low
## bank of stones and turf.
func _hill_rows(maker: Maker, dug: int, along_z: bool) -> void:
	const SIDE := 4
	for i in mini(dug, SIDE * SIDE):
		var at := Vector2(i % SIDE - 1.5, i / SIDE - 1.5)
		_fan(maker, at - Vector2.ONE / 2.0, 0.02, EARTH, at, Vector2.ONE)
		for across: float in [-0.25, 0.25]:
			for part in 3:
				var along := (part - 1) / 3.0
				var spot := at + (Vector2(across, along) if along_z else Vector2(along, across))
				var long := Vector3(0.20, 0.10, 0.36) if along_z else Vector3(0.36, 0.10, 0.20)
				maker.box(Vector3(spot.x, 0.05, spot.y), long, MOUND * (0.9 + (i * 3 + part) % 4 * 0.06))
				if (i + part) % 2 == 0:
					var stone := spot + (Vector2(0.17, 0.05) if along_z else Vector2(0.05, 0.17))
					maker.box(Vector3(stone.x, 0.04, stone.y), Vector3(0.09, 0.08, 0.09), STONE * (0.8 + part * 0.12))
	if dug < SIDE * SIDE:
		_stakes(maker, Vector2(SIDE, SIDE))
	else:
		_fence(maker, Vector2(SIDE, SIDE) * 0.485)


## Up to three stacks, side by side.
func _stacked_log(maker: Maker, i: int) -> void:
	var stack := i / 6
	var in_row: int = [0, 1, 2, 0, 1, 0][i % 6]
	var row: int = [0, 0, 0, 1, 1, 2][i % 6]
	var across := (in_row - 1) * 0.17 + row * 0.085
	trunk(maker, Vector3(-0.25 + stack * 0.04, 0.085 + row * 0.148, -0.55 + stack * 0.55 + across), 1.15, 0.082)


## Where a crew sleeps by its work: on the bank by the nets, at the back of a hunter's camp or beside the logs.
func _cabin(mesh: ArrayMesh, kind: String) -> void:
	var place: Array = {
		Defs.FISHING_STAGE: [Vector3(-0.02, 0, -0.42), Vector2(1.10, 1.10)], Defs.HUNTING_CAMP: [Vector3(-0.15, 0, -0.55), Vector2(1.75, 1.25)],
	}.get(kind, [Vector3(0, 0, 0.48), Vector2(1.85, 1.25)])
	var maker := Maker.new()
	var thatch := Maker.new()
	var size: Vector2 = place[1]
	_house(maker, thatch, size, 0.46, 0.94, DAUB, STAGES, false)
	_window(maker, Vector3(0.16, 0.25, size.y / 2.0 - INSET), 1.0)
	for each: Maker in [maker, thatch]:
		for i in each.points.size():
			each.points[i] += place[0]
	maker.finish(mesh, wood)
	thatch.finish(mesh, _thatch)


## A straight piece of wood between two points.
static func beam(maker: Maker, from: Vector3, to: Vector3, thick: float, color: Color) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.UP).normalized()
	maker.box((from + to) / 2.0, Vector3(thick, from.distance_to(to), thick), color, Basis(side.cross(along) * -1.0, along, side))


func _basket(maker: Maker, at: Vector3, size := 1.0) -> void:
	maker.tube([[0.0, 0.09 * size, 0.09 * size], [0.20 * size, 0.135 * size, 0.135 * size]], 9, BASKET, Basis(), at)
	maker.tube([[0.18 * size, 0.12 * size, 0.12 * size], [0.235 * size, 0.05 * size, 0.05 * size]], 8, CORN, Basis(), at)


## Broad windows down each side of the chapel, with their shutters standing open.
func _chapel_windows(maker: Maker, half: Vector2, eave: float) -> void:
	const PANES := 3
	for side: float in [-1.0, 1.0]:
		var out := side * (half.y + 0.035)
		for i in PANES:
			var x := lerpf(-half.x, half.x, (i + 0.5) / PANES)
			maker.box(Vector3(x, eave * 0.56, out), Vector3(0.30, 0.19, 0.02), Color(0.03, 0.025, 0.02))
			maker.box(Vector3(x, eave * 0.56 + 0.11, out), Vector3(0.36, 0.035, 0.035), TIMBER)
			for leaf: float in [-1.0, 1.0]:
				maker.box(Vector3(x + leaf * 0.235, eave * 0.56, out + side * 0.01), Vector3(0.15, 0.19, 0.02), BOARDS * 1.45)


## Two bells hung side by side in a frame on the ridge, at the west end.
func _bells(maker: Maker, at: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		maker.box(at + Vector3(0, 0.22, side * 0.2), Vector3(0.05, 0.44, 0.05), TIMBER_DARK)
		maker.box(at + Vector3(0, 0.26, side * 0.1), Vector3(0.11, 0.12, 0.11), BELL)
	maker.box(at + Vector3(0, 0.45, 0), Vector3(0.09, 0.05, 0.5), TIMBER_DARK)
	# A little roof over them.
	for side: float in [-1.0, 1.0]:
		maker.box(at + Vector3(0, 0.52, side * 0.13), Vector3(0.16, 0.025, 0.3), BOARDS * 0.85, Basis(Vector3.RIGHT, side * 0.5))


## The ground before a meeting house, for whoever can't get in: log benches that face its door, a post to read from, and a low
## rail fence round it with a way in.
func _meeting_yard(maker: Maker, half: Vector2, to: float) -> void:
	const HIGH := 0.34
	const GATE := 0.34
	var left := -half.x
	var posts: Array[Vector2] = [Vector2(left, -half.y), Vector2(left, -GATE), Vector2(left, GATE), Vector2(left, half.y)]
	for side: float in [-1.0, 1.0]:
		posts.append_array([Vector2(lerpf(left, to, 0.5), side * half.y), Vector2(to, side * half.y)])
		for y: float in [0.15, 0.29]:
			beam(maker, Vector3(left, y, side * half.y), Vector3(to, y, side * half.y), 0.032, TIMBER * 1.1)
			beam(maker, Vector3(left, y, side * GATE), Vector3(left, y, side * half.y), 0.032, TIMBER * 1.1)
	for post in posts:
		maker.box(Vector3(post.x, HIGH / 2.0, post.y), Vector3(0.06, HIGH, 0.06), TIMBER)
	for row in 3:  # With a way up the middle.
		for side: float in [-1.0, 1.0]:
			trunk(maker, Vector3(left + 0.42 + row * 0.42, 0.09, side * 0.45), 0.52, 0.075, Basis(Vector3.UP, PI / 2.0))
	maker.box(Vector3(to - 0.38, 0.24, 0.40), Vector3(0.06, 0.48, 0.06), TIMBER)
	maker.box(Vector3(to - 0.38, 0.50, 0.40), Vector3(0.20, 0.035, 0.26), CUT_WOOD, Basis(Vector3.BACK, 0.35))


## A cross on a roof, seen from the front.
func _cross(maker: Maker, at: Vector3, tall: float) -> void:
	maker.box(at + Vector3(0, tall / 2.0, 0), Vector3(0.045, tall, 0.045), TIMBER_DARK)
	maker.box(at + Vector3(0, tall * 0.68, 0), Vector3(0.045, 0.045, tall * 0.62), TIMBER_DARK)


## `boards` makes it a barn of a place with a big door, and `clad` puts boards on the walls.
## `front` is 1 for the big door at the east end, or -1 for the west, as a church has it.
func _house(
	maker: Maker, thatch: Maker, size: Vector2, eave: float, ridge: float, wall: Color, stage: int, boards: bool, front := 1.0, clad := boards
) -> void:
	var half := size / 2.0 - Vector2(INSET, INSET)
	if stage == 0:
		_stakes(maker, size)
		return
	# The frame comes first: posts, then a wall plate, then rafters.
	var raised := eave * clampf(stage / 2.0, 0.4, 1.0)
	var posts := 4 if boards else 3
	for side: float in [-1.0, 1.0]:
		for i in posts:
			var x := lerpf(-half.x, half.x, float(i) / (posts - 1))
			maker.box(Vector3(x, raised / 2.0, side * half.y), Vector3(0.085, raised, 0.085), TIMBER_DARK)
		maker.box(Vector3(0, raised, side * half.y), Vector3(half.x * 2.0 + 0.08, 0.075, 0.09), TIMBER_DARK)
		maker.box(Vector3(side * half.x, raised, 0), Vector3(0.09, 0.075, half.y * 2.0), TIMBER_DARK)
		maker.box(Vector3(side * half.x, raised / 2.0, 0), Vector3(0.075, raised, 0.075), TIMBER_DARK)
	if stage < 3:
		return
	var slope := Vector2(half.y, ridge - eave)
	for i in 5 if boards else 4:
		var x := lerpf(-half.x, half.x, i / (4.0 if boards else 3.0))
		for side: float in [-1.0, 1.0]:
			var turn := Basis(Vector3.RIGHT, side * slope.angle())
			maker.box(Vector3(x, (eave + ridge) / 2.0, side * half.y / 2.0), Vector3(0.055, 0.055, slope.length()), TIMBER, turn)
	maker.box(Vector3(0, ridge, 0), Vector3(half.x * 2.0, 0.07, 0.07), TIMBER)
	if stage < 4:
		return
	_walls(maker, half, eave, ridge, wall, boards, front, clad)
	if stage < STAGES:
		return
	_roof(thatch, half, eave, ridge)
	if not boards:
		maker.box(Vector3(-half.x * 0.45, ridge + 0.02, 0.0), Vector3(0.22, 0.5, 0.22), Color(0.33, 0.27, 0.215))
		maker.box(Vector3(-half.x * 0.45, ridge + 0.27, 0.0), Vector3(0.14, 0.02, 0.14), BAND)


func _walls(maker: Maker, half: Vector2, eave: float, ridge: float, wall: Color, boards: bool, front := 1.0, clad := boards) -> void:
	const BOARD := 0.092
	var rows := ceili(ridge / BOARD) if clad else 1
	for row in rows:
		var low := row * BOARD if clad else 0.0
		var high := low + BOARD if clad else eave
		for side: float in [-1.0, 1.0]:
			var shade := 0.82 + hash(Vector2(row, side)) % 100 * 0.0038 if clad else 1.0
			if low < eave:
				var out := Vector3(0, 0, side)
				var lip := 0.022 if clad else 0.0
				var top := minf(high, eave)
				maker.quad([
					Vector3(-half.x, low, side * (half.y + lip)), Vector3(half.x, low, side * (half.y + lip)),
					Vector3(half.x, top, side * half.y), Vector3(-half.x, top, side * half.y),
				], out, wall * shade, [Vector2(-half.x, low), Vector2(half.x, low), Vector2(half.x, top), Vector2(-half.x, top)])
				if clad:
					maker.quad([
						Vector3(-half.x, low, side * (half.y + lip)), Vector3(half.x, low, side * (half.y + lip)),
						Vector3(half.x, low, side * half.y), Vector3(-half.x, low, side * half.y),
					], Vector3.DOWN, wall * 0.35)
			_gable_board(maker, half, eave, ridge, low, high, side, wall * shade * 1.08, clad)
	if not clad:  # The triangle over the wall, and braces across the daub.
		for side: float in [-1.0, 1.0]:
			_gable_board(maker, half, eave, ridge, eave, ridge, side, wall, false)
			if wall == BRICK:
				_courses(maker, half, eave, ridge, side)
				continue
			for end: float in [-1.0, 1.0] if eave < 0.9 else []:  # Upstairs has windows there.
				maker.box(
					Vector3(half.x * 0.62 * end, eave * 0.5, side * (half.y + 0.012)), Vector3(eave * 0.95, 0.05, 0.03),
					TIMBER_DARK, Basis(Vector3.BACK, 0.95 * end)
				)
			maker.box(Vector3(side * (half.x + 0.012), eave * 0.55, 0), Vector3(0.03, 0.05, half.y * 1.9), TIMBER_DARK)
	# A big door in the front gable, and a small one round the back.
	var tall := eave * 0.92 if boards else minf(eave * 0.80, 0.50)
	var wide := 0.50 if boards else 0.27
	for side: float in [front, -front]:
		var x := side * (half.x + 0.03)
		maker.box(Vector3(x, tall / 2.0, 0), Vector3(0.03, tall, wide), Color(0.022, 0.016, 0.012) if side == front else TIMBER_DARK)
		for jamb: float in [-1.0, 1.0]:
			maker.box(Vector3(x + side * 0.012, tall / 2.0, jamb * wide / 2.0), Vector3(0.05, tall, 0.05), TIMBER)
		maker.box(Vector3(x + side * 0.012, tall, 0), Vector3(0.055, 0.055, wide + 0.1), TIMBER)
	if boards:  # One leaf of the door stands open.
		maker.box(Vector3(front * (half.x + 0.17), tall / 2.0, wide / 2.0 + 0.07), Vector3(0.27, tall * 0.96, 0.03), BOARDS * 0.9, Basis(Vector3.UP, -0.5 * front))


## Lines of mortar along a long wall and up a gable.
func _courses(maker: Maker, half: Vector2, eave: float, ridge: float, side: float) -> void:
	const COURSE := 0.062
	const MORTAR := Color(0.40, 0.27, 0.19)
	for row in range(1, floori(ridge / COURSE)):
		var y := row * COURSE
		if y < eave:
			maker.box(Vector3(0, y, side * (half.y + 0.002)), Vector3(half.x * 2.0, 0.009, 0.008), MORTAR)
		var wide := half.y * clampf((ridge - y) / (ridge - eave), 0.0, 1.0) * 2.0
		maker.box(Vector3(side * (half.x + 0.002), y, 0), Vector3(0.008, 0.009, wide), MORTAR)


func _gable_board(
	maker: Maker, half: Vector2, eave: float, ridge: float, low: float, high: float, side: float, color: Color, lipped: bool
) -> void:
	var width := func(y: float) -> float: return half.y * clampf((ridge - y) / (ridge - eave), 0.0, 1.0)
	var top := minf(high, ridge)
	if low >= ridge:
		return
	var x := side * half.x
	var lip := side * (0.022 if lipped else 0.0)
	var a: float = width.call(low)
	var b: float = width.call(top)
	maker.quad([
		Vector3(x + lip, low, -a), Vector3(x + lip, low, a), Vector3(x, top, b), Vector3(x, top, -b),
	], Vector3(side, 0, 0), color, [Vector2(-a, low), Vector2(a, low), Vector2(b, top), Vector2(-b, top)])


## Thatch: thick, shaggy at the edges and a little uneven all over.
func _roof(maker: Maker, half: Vector2, eave: float, ridge: float, over := 0.17) -> void:
	const THICK := 0.10
	const ALONG := 14
	const DOWN := 5
	var fall := (ridge - eave) / half.y
	var place := func(i: int, j: int, side: float, lift: float) -> Vector3:
		var dice := hash(Vector3i(i, j, int(side)))
		var bump := (dice % 100 - 50) * 0.00028
		var across := j / float(DOWN) * (half.y + over)
		if j == DOWN:
			across += (dice % 100 - 50) * 0.0006
		return Vector3(lerpf(-half.x - over, half.x + over, i / float(ALONG)), ridge - across * fall + lift + bump, side * across)
	for side: float in [-1.0, 1.0]:
		var out := Vector3(0, half.y, side * (ridge - eave)).normalized()
		for i in ALONG:
			for j in DOWN:
				var at := [place.call(i, j, side, THICK), place.call(i + 1, j, side, THICK), place.call(i + 1, j + 1, side, THICK), place.call(i, j + 1, side, THICK)]
				var uv := at.map(func(point: Vector3) -> Vector2: return Vector2(point.z * 1.2, point.x))
				var shade := 0.90 + hash(Vector3i(i, j, 9)) % 100 * 0.0018 - j * 0.012
				maker.quad(at, out, THATCH * shade, uv)
			var rim := [place.call(i, DOWN, side, THICK), place.call(i + 1, DOWN, side, THICK), place.call(i + 1, DOWN, side, 0.0), place.call(i, DOWN, side, 0.0)]
			maker.quad(rim, Vector3(0, -0.3, side).normalized(), THATCH * 0.55, rim.map(func(point: Vector3) -> Vector2: return Vector2(point.y, point.x)))
			var under := [place.call(i, 0, side, 0.0), place.call(i + 1, 0, side, 0.0), place.call(i + 1, DOWN, side, 0.0), place.call(i, DOWN, side, 0.0)]
			maker.quad(under, -out, THATCH * 0.25)
		for end: int in [0, ALONG]:
			for j in DOWN:
				var verge := [place.call(end, j, side, THICK), place.call(end, j + 1, side, THICK), place.call(end, j + 1, side, 0.0), place.call(end, j, side, 0.0)]
				maker.quad(verge, Vector3(-1 if end == 0 else 1, 0, 0), THATCH * 0.72, verge.map(func(point: Vector3) -> Vector2: return Vector2(point.y, point.z)))
	for side: float in [-1.0, 1.0]:  # A second layer pegged over the ridge.
		var turn := Basis(Vector3.RIGHT, side * atan(fall))
		maker.box(Vector3(0, ridge + THICK - 0.035, side * 0.085), Vector3(half.x * 2.0 + over * 2.0 + 0.03, 0.05, 0.24), THATCH * 0.80, turn)


## A hearth big enough to brew at, windows with a red lattice, and a leafy bush hung out over the door, so that people know
## what the house is. Dale found men bowling in the streets in 1611, so there are some bowls on the grass too.
func _public_house(maker: Maker, thatch: Maker, size: Vector2, stage: int) -> void:
	const EAVE := 0.76
	const RIDGE := 1.52
	_house(maker, thatch, size, EAVE, RIDGE, DAUB, stage, false)
	var half := size / 2.0 - Vector2(INSET, INSET)
	if stage < 4:
		return
	const RED := Color(0.40, 0.035, 0.02)
	for side: float in [-1.0, 1.0]:
		for window in PUB_WINDOWS:
			var at := Vector3(window.x, window.y, side * half.y)
			_window(maker, at, side)
			for lean: float in [-1.0, 1.0]:
				for i in 3:
					maker.box(at + Vector3((i - 1) * 0.055, 0, side * 0.040), Vector3(0.012, WINDOW * 1.15, 0.008), RED, Basis(Vector3.BACK, lean * 0.6))
	if stage < STAGES:
		return
	var stone := Color(0.33, 0.27, 0.215)
	maker.box(Vector3(-half.x * 0.45, RIDGE + 0.12, 0.0), Vector3(0.34, 0.80, 0.34), stone)
	maker.box(Vector3(-half.x * 0.45, RIDGE + 0.50, 0.0), Vector3(0.40, 0.06, 0.40), stone * 0.8)
	maker.box(Vector3(-half.x * 0.45, RIDGE + 0.535, 0.0), Vector3(0.22, 0.02, 0.22), BAND)
	var end := Vector3(half.x + 0.82, 1.24, 0.0)
	beam(maker, Vector3(half.x - 0.10, 0.98, 0.0), end, 0.026, TIMBER_DARK)
	for i in 34:  # The bush.
		var dice := hash(Vector2i(i, 41))
		var out := Vector3(dice % 200 - 100, (dice >> 8) % 200 - 100, (dice >> 16) % 200 - 100).normalized()
		var leaf := Color(0.060, 0.135, 0.030) if i % 3 != 0 else Color(0.105, 0.195, 0.045)
		maker.box(end + Vector3(-0.05, -0.15, 0) + out * 0.14, Vector3(0.12, 0.09, 0.12), leaf, Basis(Vector3.UP, dice % 7) * Basis(Vector3.RIGHT, dice % 5))
	var ball := func(at: Vector2, wide: float, color: Color) -> void:
		var rings := []
		for i in 7:
			var turn := PI * i / 6.0
			rings.append([wide * (1.0 - cos(turn)), wide * sin(turn), wide * sin(turn)])
		maker.tube(rings, 10, color, Basis(), Vector3(at.x, 0.0, at.y))
	var lawn := size.y / 2.0
	ball.call(Vector2(1.10, lawn - 0.03), 0.030, Color(0.85, 0.80, 0.66))
	for at: Vector2 in [Vector2(0.98, lawn + 0.06), Vector2(1.24, lawn + 0.02), Vector2(0.86, lawn - 0.06)]:
		ball.call(at, 0.052, Color(0.20, 0.10, 0.04))


## An old sail, patched, slung from four trees that were left standing, with rails between them, logs
## to sit on, and a bar across two posts to preach from.
func _sail_church(maker: Maker, size: Vector2, stage: int) -> void:
	if stage == 0:
		_stakes(maker, size)
		return
	var half := size / 2.0 - Vector2(0.18, 0.16)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var foot := Vector3(x * half.x, 0.0, z * half.y)
			maker.tube([[0.0, 0.085, 0.085], [0.9, 0.062, 0.062], [1.42, 0.045, 0.045]], 7, TIMBER * 0.85, Basis(), foot)
			beam(maker, foot + Vector3(0, 1.10, 0), foot + Vector3(x * 0.16, 1.36, z * 0.10), 0.030, TIMBER * 0.85)  # A stub of a branch.
	if stage < 2:
		return
	for z: float in [-1.0, 1.0]:  # Rails down both sides.
		for y: float in [0.22, 0.42]:
			beam(maker, Vector3(-half.x, y, z * half.y), Vector3(half.x, y + 0.03, z * half.y), 0.035, TIMBER * 1.1)
	if stage < 3:
		return
	for row in 2:  # Two logs to a row, with a way between.
		for z: float in [-1.0, 1.0]:
			trunk(maker, Vector3(-half.x * 0.62 + row * 0.50, 0.10, z * half.y * 0.50), half.y * 0.72, 0.085, Basis(Vector3.UP, PI / 2.0))
	for z: float in [-0.20, 0.20]:
		maker.box(Vector3(half.x - 0.24, 0.27, z), Vector3(0.06, 0.54, 0.06), TIMBER)
	maker.box(Vector3(half.x - 0.24, 0.55, 0.0), Vector3(0.12, 0.05, 0.58), CUT_WOOD)
	_grave_cross(maker, Vector3(half.x - 0.02, 0.0, 0.0), 0.95, TIMBER, 0.0)
	if stage < STAGES:
		return
	const SPANS := 6  # The sail, which sags in the middle.
	var high := func(a: float, b: float) -> float: return 1.30 - sin(a * PI) * 0.15 - sin(b * PI) * 0.12
	for i in SPANS:
		for j in SPANS:
			var at := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)].map(func(corner: Vector2) -> Vector3:
				var part := corner / SPANS
				return Vector3(lerpf(-half.x, half.x, part.x), high.call(part.x, part.y), lerpf(-half.y, half.y, part.y))
			)
			var uv := at.map(func(point: Vector3) -> Vector2: return Vector2(point.z * 0.15, point.x * 0.9))
			var color := CANVAS * (0.80 if (i == 1 and j == 2) or (i == 4 and j == 4) else 0.96)
			maker.quad(at, Vector3.UP, color, uv)
			maker.quad(at, Vector3.DOWN, CANVAS * 0.45, uv)



## A long tent of sailcloth on a ridge pole, its front tied back, with pallets on the ground inside.
func _sick_tent(maker: Maker, size: Vector2, stage: int) -> void:
	if stage == 0:
		_stakes(maker, size)
		return
	const HIGH := 1.05
	const WALL := 0.42
	var half := size / 2.0 - Vector2(0.24, 0.22)
	for x: float in [-1.0, 0.0, 1.0]:
		beam(maker, Vector3(x * half.x, 0.0, 0.0), Vector3(x * half.x, HIGH + 0.06, 0.0), 0.035, TIMBER)
	if stage < 2:
		return
	beam(maker, Vector3(-half.x - 0.08, HIGH, 0.0), Vector3(half.x + 0.08, HIGH, 0.0), 0.030, TIMBER_DARK)
	for side: float in [-1.0, 1.0]:
		beam(maker, Vector3(-half.x, WALL, side * half.y), Vector3(half.x, WALL, side * half.y), 0.022, TIMBER_DARK)
		for x: float in [-1.0, 0.0, 1.0]:
			beam(maker, Vector3(x * half.x, 0.0, side * half.y), Vector3(x * half.x, WALL + 0.03, side * half.y), 0.025, TIMBER)
	if stage < 3:
		return
	for i in 3:  # The pallets, of which the ones by the front show.
		for side: float in [-1.0, 1.0]:
			var at := Vector3(half.x * (0.68 - i * 0.62), 0.0, side * half.y * 0.54)
			maker.box(at + Vector3(0.0, 0.06, 0.0), Vector3(0.28, 0.08, 0.60), Color(0.72, 0.70, 0.64))
			maker.box(at + Vector3(0.0, 0.12, -side * 0.21), Vector3(0.21, 0.06, 0.14), Color(0.88, 0.86, 0.81))
	if stage < STAGES:
		return
	var cloth := func(corners: Array, out: Vector3, shade: float) -> void:
		var uv := corners.map(func(point: Vector3) -> Vector2: return Vector2(point.y * 0.15, point.x * 0.9))
		maker.quad(corners, out, CANVAS * shade, uv)
		maker.quad(corners, -out, CANVAS * 0.45, uv)
	const PANELS := 4
	for side: float in [-1.0, 1.0]:
		var slope := Vector3(0.0, half.y, side * (HIGH - WALL)).normalized()
		for i in PANELS:
			var from := lerpf(-half.x, half.x, i / float(PANELS))
			var to := lerpf(-half.x, half.x, (i + 1) / float(PANELS))
			var shade := 0.96 if i % 2 == 0 else 0.90
			var eave := side * (half.y + 0.06)
			cloth.call([Vector3(from, HIGH, 0.0), Vector3(to, HIGH, 0.0), Vector3(to, WALL - 0.03, eave), Vector3(from, WALL - 0.03, eave)], slope, shade)
			if side < 0.0 or i in [0, 3]:  # The side is open in the middle, for the air.
				cloth.call([Vector3(from, WALL, side * half.y), Vector3(to, WALL, side * half.y), Vector3(to, 0.0, side * half.y), Vector3(from, 0.0, side * half.y)], Vector3(0.0, 0.0, side), shade * 0.92)
		var back := -half.x
		cloth.call([Vector3(back, HIGH, 0.0), Vector3(back, WALL, side * half.y), Vector3(back, 0.0, side * half.y), Vector3(back, 0.0, 0.0)], Vector3.LEFT, 0.84)
		cloth.call([Vector3(half.x, HIGH, 0.0), Vector3(half.x, WALL, side * half.y), Vector3(half.x, 0.0, side * half.y), Vector3(half.x, 0.0, side * half.y * 0.62)], Vector3.RIGHT, 0.88)
		for x: float in [-1.0, 0.0, 1.0]:  # Ropes to pegs.
			beam(maker, Vector3(x * half.x, WALL, side * half.y), Vector3(x * half.x, 0.02, side * (half.y + 0.24)), 0.008, Color(0.62, 0.56, 0.44))


## An alley of beaten earth between two logs, a backboard for the ball, and benches down one side. The pins are in nine_pins_view.gd.
func _nine_pins(maker: Maker, stage: int) -> void:
	if stage == 0:
		_stakes(maker, Vector2(5, 3))
		return
	maker.box(Vector3(0.1, 0.03, 0), Vector3(4.3, 0.06, 0.72), Color(0.30, 0.225, 0.14))
	if stage < 2:
		return
	for z: float in [-0.42, 0.42]:
		trunk(maker, Vector3(0.1, 0.07, z), 4.3, 0.07)
	maker.box(Vector3(2.28, 0.22, 0), Vector3(0.07, 0.44, 0.92), BOARDS)
	if stage < 3:
		return
	for row in 2:  # The one behind is higher.
		var z := -0.88 - row * 0.40
		var high := 0.22 + row * 0.20
		maker.box(Vector3(0, high, z), Vector3(4.2, 0.05, 0.24), CUT_WOOD * 0.8)
		for x: float in [-1.9, -0.65, 0.65, 1.9]:
			maker.box(Vector3(x, high / 2.0, z), Vector3(0.08, high, 0.18), TIMBER)
	if stage < STAGES:
		return
	for x: float in [-2.2, 2.2]:  # A pole at each end, with a pennant.
		beam(maker, Vector3(x, 0, -1.32), Vector3(x, 1.35, -1.32), 0.028, TIMBER_DARK)
		for side: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
			maker.quad([Vector3(x, 1.33, -1.32), Vector3(x + 0.42, 1.24, -1.30), Vector3(x + 0.42, 1.20, -1.30), Vector3(x, 1.08, -1.32)], side, Color(0.42, 0.07, 0.045), [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])


func _awning(maker: Maker, goods: int) -> void:
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.75, 0.75]:
			maker.box(Vector3(x, 0.38, z), Vector3(0.05, 0.76, 0.05), TIMBER)
		maker.box(Vector3(x, 0.53, 0), Vector3(0.05, 1.06, 0.05), TIMBER)
	const SPANS := 6
	for side: float in [-1.0, 1.0]:
		for i in SPANS:
			var sag := func(part: float) -> float: return sin(part * PI) * 0.07
			var a := float(i) / SPANS
			var b := float(i + 1) / SPANS
			var xa := lerpf(-0.92, 0.92, a)
			var xb := lerpf(-0.92, 0.92, b)
			var at := [
				Vector3(xa, 1.08 - sag.call(a), 0), Vector3(xb, 1.08 - sag.call(b), 0),
				Vector3(xb, 0.72 - sag.call(b), side * 0.9), Vector3(xa, 0.72 - sag.call(a), side * 0.9),
			]
			var out := Vector3(0, 0.9, side * 0.36).normalized()
			var uv := at.map(func(point: Vector3) -> Vector2: return Vector2(point.z * 0.15, point.x * 0.9))
			maker.quad(at, out, CANVAS, uv)
			maker.quad(at, -out, CANVAS * 0.45, uv)
	for i in goods:
		barrel(maker, Vector3((i % 4 - 1.5) * 0.36, i / 12 * 0.30, (i / 4 % 3 - 1) * 0.42))


static func barrel(maker: Maker, at: Vector3) -> void:
	maker.tube([[0.0, 0.105, 0.105], [0.15, 0.138, 0.138], [0.30, 0.105, 0.105]], 10, TIMBER * 1.15, Basis(), at)
	for y: float in [0.055, 0.225]:
		maker.tube([[y, 0.125, 0.125], [y + 0.025, 0.130, 0.130]], 10, BAND, Basis(), at)


static func trunk(maker: Maker, at: Vector3, long: float, thick: float, turned := Basis()) -> void:
	var turn := turned * Basis(Vector3.BACK, PI / 2.0)
	maker.tube([[-long / 2.0, thick, thick], [long / 2.0, thick * 0.92, thick * 0.92]], 8, TIMBER, turn, at)
	for end: float in [-1.0, 1.0]:
		maker.tube([[end * long / 2.0 - 0.003, thick * 0.84, thick * 0.84], [end * long / 2.0 + 0.004, thick * 0.84, thick * 0.84]], 8, CUT_WOOD, turn, at)


## A low stone wall round it with an arched gate in the middle of its front, a cross at the far
## end, and a mound and a marker for each grave, in rows.
func _graveyard(maker: Maker, earth: Maker, size: Vector2, stage: int, graves: int) -> void:
	if stage == 0:
		_stakes(maker, size)
		return
	var half := size / 2.0 - Vector2(0.10, 0.10)
	var courses := clampi(stage, 1, 3)
	const GAP := 0.34  # Half the way in.
	for side: float in [-1.0, 1.0]:
		_dry_wall(maker, Vector2(side * half.x, -half.y), Vector2(side * half.x, half.y), courses)
		_dry_wall(maker, Vector2(side * half.x, half.y), Vector2(side * GAP, half.y), courses)
	_dry_wall(maker, Vector2(-half.x, -half.y), Vector2(half.x, -half.y), courses)
	if stage < STAGES:
		return
	# The gate: two piers, and an arch of stones from one to the other.
	for side: float in [-1.0, 1.0]:
		for i in 5:
			maker.box(Vector3(side * GAP, 0.07 + i * 0.14, half.y), Vector3(0.18 - i % 2 * 0.02, 0.135, 0.20 - i % 2 * 0.02), STONE * (0.95 + i % 3 * 0.12))
	const STONES := 9
	for i in STONES:
		var angle := PI * (i + 0.5) / STONES
		var out := Vector3(cos(angle) * GAP, 0.70 + sin(angle) * GAP, half.y)
		maker.box(out, Vector3(0.15, 0.135, 0.18), STONE * (1.0 + i % 3 * 0.12), Basis(Vector3.BACK, angle))
	_grave_cross(maker, Vector3(0, 0.70 + GAP + 0.06, half.y), 0.20, STONE * 1.25, 0.0)
	# A tall cross for all of them, against the far wall.
	maker.box(Vector3(0, 0.05, -half.y + 0.20), Vector3(0.30, 0.10, 0.20), STONE * 0.9)
	_grave_cross(maker, Vector3(0, 0.08, -half.y + 0.20), 0.72, TIMBER, 0.0)
	var cells := Vector2i(size)
	for grave in mini(graves, cells.x * cells.y * 4):
		var cell := grave % (cells.x * cells.y)
		var row := grave / (cells.x * cells.y)
		var at := Vector3(cell % cells.x - (cells.x - 1) / 2.0, 0.0, cell / cells.x - (cells.y - 1) / 2.0) * 0.84
		at += Vector3(-0.2 + (row % 2) * 0.4, 0.0, -0.16 + (row / 2) * 0.38)
		earth.box(at + Vector3(0.03, 0.03, 0), Vector3(0.28, 0.06, 0.15), EARTH * 0.8)
		earth.box(at + Vector3(0.03, 0.07, 0), Vector3(0.20, 0.03, 0.09), EARTH)
		_marker(maker, at + Vector3(-0.14, 0.0, 0.0), grave * 5 % 7, sin(grave * 7.3))


## What stands at the head of one grave: a wooden cross, a slab with a round or a square head,
## a plain board, a stone cross, or a rough stone. `lean` is from -1 to 1.
func _marker(maker: Maker, at: Vector3, sort: int, lean: float) -> void:
	var turn := Basis(Vector3.RIGHT, lean * 0.12) * Basis(Vector3.BACK, lean * 0.08)
	var stone := STONE * (1.15 + lean * 0.2)
	match sort:
		0, 3:
			_grave_cross(maker, at, 0.25, TIMBER * 1.3, lean * 0.14)
		1:
			maker.box(at + Vector3(0, 0.09, 0), Vector3(0.045, 0.18, 0.15), stone, turn)
			for i in 5:  # Rounded off at the top.
				var angle := PI * (i + 0.5) / 5
				maker.box(at + Vector3(0, 0.175 + sin(angle) * 0.03, cos(angle) * 0.04), Vector3(0.045, 0.06, 0.05), stone, turn)
		2:
			maker.box(at + Vector3(0, 0.10, 0), Vector3(0.05, 0.20, 0.13), stone * 0.85, turn)
		4:
			maker.box(at + Vector3(0, 0.10, 0), Vector3(0.025, 0.20, 0.12), BOARDS, turn)
		5:
			_grave_cross(maker, at, 0.23, stone, lean * 0.10)
		_:
			maker.box(at + Vector3(0, 0.05, 0), Vector3(0.10, 0.11, 0.13), stone * 0.75, turn * Basis(Vector3.UP, lean))


## A cross that faces out along x, or for one as wide as the gate, along z.
func _grave_cross(maker: Maker, at: Vector3, tall: float, color: Color, lean: float) -> void:
	var turn := Basis(Vector3.RIGHT, lean)
	var thick := tall * 0.13
	maker.box(at + turn * Vector3(0, tall / 2.0, 0), Vector3(thick, tall, thick), color, turn)
	maker.box(at + turn * Vector3(0, tall * 0.68, 0), Vector3(thick, thick, tall * 0.62), color, turn)


## Rough stones laid without mortar, in so many courses, from one place to another.
func _dry_wall(maker: Maker, from: Vector2, to: Vector2, courses: int) -> void:
	const LONG := 0.20
	const HIGH := 0.085
	var way := to - from
	var turn := Basis(Vector3.UP, -way.angle())
	for course in courses:
		var count := maxi(1, roundi(way.length() / LONG))
		for i in count:
			var part := (i + (0.5 if course % 2 == 0 else 0.35)) / count
			var at := from + way * part
			var odd := sin(i * 12.9 + course * 7.1 + from.x * 3.0 + from.y * 5.0)
			maker.box(
				Vector3(at.x, HIGH * (course + 0.5), at.y), Vector3(way.length() / count * 0.97, HIGH * (0.96 + odd * 0.06), 0.14 - course * 0.015 + odd * 0.015),
				STONE * (1.0 + odd * 0.22), turn
			)


## Two pits with spoil thrown up round them, a plank to walk out on, and heaps of yellow ore.
func _diggings(maker: Maker, earth: Maker, size: Vector2, stage: int, heaps: int) -> void:
	_stakes(maker, size)
	for pit in 2 if stage == STAGES else 1:
		var at := Vector3(-0.42 + pit * 0.86, 0.0, -0.30 + pit * 0.42)
		earth.tube([[0.006, 0.34, 0.27], [0.012, 0.0, 0.0]], 11, Color(0.030, 0.021, 0.013), Basis(), at)
		for i in 9:
			var angle := i * TAU / 9.0 + pit
			var out := Vector3(cos(angle) * 0.42, 0.04, sin(angle) * 0.34)
			earth.box(at + out, Vector3(0.24, 0.10 + i % 3 * 0.03, 0.17), EARTH * (0.8 + i % 2 * 0.2), Basis(Vector3.UP, -angle + 0.4))
		maker.box(at + Vector3(0.20, 0.05, 0.10), Vector3(0.56, 0.025, 0.09), CUT_WOOD, Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, 0.12))
	for i in heaps:
		var at := Vector3(0.58 - i % 2 * 0.30, 0.0, -0.66 + i / 2 * 0.28)
		earth.tube([[0.0, 0.15, 0.13], [0.09, 0.09, 0.08], [0.14, 0.0, 0.0]], 8, Color(0.46, 0.31, 0.07), Basis(), at)
	if stage == STAGES:  # A sieve, leaning on its legs.
		maker.box(Vector3(-0.60, 0.30, 0.55), Vector3(0.34, 0.03, 0.26), CUT_WOOD * 0.8, Basis(Vector3.BACK, 0.45))
		for side: float in [-1.0, 1.0]:
			maker.box(Vector3(-0.50, 0.16, 0.55 + side * 0.11), Vector3(0.03, 0.34, 0.03), TIMBER)


## Rails round trodden mud, with a trough and a low shelter in one corner.
func _hog_pen(maker: Maker, thatch: Maker, earth: Maker, size: Vector2, stage: int) -> void:
	var half := size / 2.0 - Vector2(0.14, 0.14)
	if stage < STAGES:
		_stakes(maker, size)
	for i in 7:  # Wallows.
		var at := Vector3(sin(i * 2.4) * half.x * 0.62, 0.004 + i * 0.001, cos(i * 1.7) * half.y * 0.62)
		earth.tube([[0.0, 0.52 + i % 3 * 0.10, 0.42], [0.006, 0.0, 0.0]], 10, EARTH * (0.55 + i % 3 * 0.14), Basis(Vector3.UP, i), at)
	var sides := [[Vector2(-1, -1), Vector2(1, -1)], [Vector2(1, -1), Vector2(1, 1)], [Vector2(1, 1), Vector2(-1, 1)], [Vector2(-1, 1), Vector2(-1, -1)]]
	for side in sides.size():
		var from: Vector2 = sides[side][0] * half
		var to: Vector2 = sides[side][1] * half
		var along := Vector3(to.x - from.x, 0, to.y - from.y)
		var turn := Basis(Vector3.UP, atan2(-along.z, along.x))
		for i in 4:
			var at := from.lerp(to, i / 4.0)
			maker.box(Vector3(at.x, 0.20, at.y), Vector3(0.07, 0.42, 0.07), TIMBER * (0.9 + (i + side) % 3 * 0.12), turn)
			if stage * 2 <= side * 2 + 2 and stage < STAGES:
				continue
			var middle := from.lerp(to, (i + 0.5) / 4.0)
			for rail in 3:  # Split logs, no two quite level.
				maker.box(
					Vector3(middle.x, 0.10 + rail * 0.115, middle.y), Vector3(along.length() / 4.0 + 0.06, 0.045, 0.035),
					TIMBER.lerp(CUT_WOOD, 0.25 + (i * 3 + rail + side) % 4 * 0.10), turn * Basis(Vector3.BACK, ((i + rail * 2 + side) % 3 - 1) * 0.03)
				)
	if stage < STAGES:
		return
	var den := Vector3(-half.x + 0.46, 0.0, -half.y + 0.40)
	for x: float in [-0.38, 0.38]:
		maker.box(den + Vector3(x, 0.15, 0.0), Vector3(0.05, 0.30, 0.62), BOARDS * 0.8)
	maker.box(den + Vector3(0, 0.15, -0.30), Vector3(0.78, 0.30, 0.05), BOARDS * 0.8)
	thatch.box(den + Vector3(0, 0.37, 0.02), Vector3(0.96, 0.09, 0.84), THATCH, Basis(Vector3.RIGHT, 0.16))
	var trough := Vector3(half.x - 0.24, 0.0, 0.25)
	maker.box(trough + Vector3(0, 0.05, 0), Vector3(0.22, 0.10, 0.72), TIMBER_DARK)
	maker.box(trough + Vector3(0, 0.102, 0), Vector3(0.15, 0.01, 0.64), Color(0.24, 0.18, 0.09))


## An open patch with blocks to split on, bolts of oak set out by them, and boards stacked
## crosswise to dry.
func _clapboard_yard(maker: Maker, size: Vector2, stage: int, stacks: int) -> void:
	if stage < STAGES:
		_stakes(maker, size)
	for i in mini(stage, 3):  # The blocks, each with a bolt on it that has a wedge in it.
		var at := Vector3(-0.95 + i * 0.80, 0.0, 0.52 - i % 2 * 0.22)
		maker.tube([[0.0, 0.17, 0.17], [0.20, 0.155, 0.155]], 10, TIMBER, Basis(), at)
		maker.tube([[0.20, 0.09, 0.09], [0.46, 0.085, 0.085]], 8, CUT_WOOD * 0.85, Basis(Vector3.UP, i * 0.7), at)
		maker.box(at + Vector3(0.01, 0.47, 0.0), Vector3(0.03, 0.09, 0.07), BAND, Basis(Vector3.UP, i * 0.7))
		for j in 5:  # What has come off it.
			var angle := i * 1.9 + j * 1.27
			maker.box(at + Vector3(cos(angle) * 0.27, 0.012, sin(angle) * 0.24), Vector3(0.13, 0.014, 0.035), CUT_WOOD * (0.8 + j % 3 * 0.12), Basis(Vector3.UP, angle * 2.3))
	if stage < STAGES:
		return
	for i in 7:  # Bolts waiting to be split.
		trunk(maker, Vector3(1.05, 0.07 + i / 4 * 0.12, 0.62 - (i % 4 + i / 4 * 0.5) * 0.15), 0.42, 0.065)
	for stack in stacks:
		var at := Vector3(-1.10 + stack % 4 * 0.66, 0.0, -0.36 if stack < 4 else -0.76)
		for course in 6:
			var is_long := course % 2 == 0
			for j in 4:
				var off := (j - 1.5) * (0.085 if is_long else 0.15)
				maker.box(
					at + (Vector3(0, 0.03 + course * 0.045, off) if is_long else Vector3(off, 0.03 + course * 0.045, 0)),
					Vector3(0.56, 0.022, 0.072) if is_long else Vector3(0.072, 0.022, 0.34),
					CUT_WOOD * (0.84 + (j * 3 + course + stack) % 4 * 0.07)
				)


## What a fire leaves: burned ground, stumps of posts, and a beam or two.
func ashes(size: Vector2) -> ArrayMesh:
	var ground := Maker.new()
	var maker := Maker.new()
	var half := size / 2.0 - Vector2(0.18, 0.18)
	var black := Color(0.022, 0.019, 0.017)
	for i in int(size.x * size.y * 3.0):
		var at := Vector3(sin(i * 12.9) * half.x, 0.008 + i % 5 * 0.002, sin(i * 78.2 + 1.0) * half.y)
		ground.box(at, Vector3(0.62, 0.012, 0.50), black * (1.0 + i % 4 * 0.7), Basis(Vector3.UP, i * 1.3))
	for side: float in [-1.0, 1.0]:
		var posts := int(size.x) + 1
		for i in posts:
			var tall := 0.16 + absf(sin(i * 5.1 + side)) * 0.42
			maker.box(Vector3(lerpf(-half.x, half.x, float(i) / (posts - 1)), tall / 2.0, side * half.y), Vector3(0.09, tall, 0.09), black)
	for i in 3:
		maker.box(Vector3(sin(i * 4.0) * half.x * 0.5, 0.09, (i - 1) * half.y * 0.5), Vector3(half.x * 1.3, 0.07, 0.08), black * 1.6, Basis(Vector3.UP, i * 0.9) * Basis(Vector3.BACK, 0.10))
	var mesh := ArrayMesh.new()
	ground.finish(mesh, _leaf)
	maker.finish(mesh, wood)
	return mesh


func _stakes(maker: Maker, size: Vector2) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			maker.box(Vector3(x * (size.x / 2.0 - 0.1), 0.13, z * (size.y / 2.0 - 0.1)), Vector3(0.05, 0.26, 0.05), CUT_WOOD)


## The pegs that mark out where a building will go, with a line round them. `lift` is as
## for field_on().
func pegs(size: Vector2, lift: Callable) -> ArrayMesh:
	const ROPE := Color(0.55, 0.47, 0.33)
	var maker := Maker.new()
	_stakes(maker, size)
	var half := size / 2.0 - Vector2(0.1, 0.1)
	var corners := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]
	_raise_by(maker, lift)
	for i in 4:
		var from: Vector2 = corners[i]
		var to: Vector2 = corners[(i + 1) % 4]
		var parts := maxi(1, roundi(from.distance_to(to)))
		for part in parts:
			var a := from.lerp(to, float(part) / parts)
			var b := from.lerp(to, float(part + 1) / parts)
			beam(maker, Vector3(a.x, 0.2 + lift.call(a.x, a.y), a.y), Vector3(b.x, 0.2 + lift.call(b.x, b.y), b.y), 0.022, ROPE)
	var mesh := ArrayMesh.new()
	maker.finish(mesh, wood)
	return mesh


## A rope on posts round ground that the hogs are at work on, as they need no more than that to be kept out of the way.
func rope_fence(size: Vector2, lift: Callable) -> ArrayMesh:
	const ROPE := Color(0.72, 0.62, 0.43)
	const HIGH := 0.52
	var maker := Maker.new()
	var half := size / 2.0
	var corners := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]
	for i in 4:
		var from: Vector2 = corners[i]
		var to: Vector2 = corners[(i + 1) % 4]
		var parts := maxi(1, roundi(from.distance_to(to) / 1.35))
		for part in parts:
			var a := from.lerp(to, float(part) / parts)
			var b := from.lerp(to, float(part + 1) / parts)
			var foot := Vector3(a.x, lift.call(a.x, a.y), a.y)
			var next := Vector3(b.x, lift.call(b.x, b.y), b.y)
			maker.box(foot + Vector3.UP * HIGH / 2.0, Vector3(0.07, HIGH + 0.08, 0.07), CUT_WOOD)
			for high: float in [HIGH - 0.04, HIGH * 0.5]:
				var sag := (foot + next) / 2.0 + Vector3.UP * (high - 0.07)
				beam(maker, foot + Vector3.UP * high, sag, 0.032, ROPE)
				beam(maker, sag, next + Vector3.UP * high, 0.032, ROPE)
	var mesh := ArrayMesh.new()
	maker.finish(mesh, wood)
	return mesh


## Trodden earth under a building.
func patch(maker: Maker, size: Vector2) -> void:
	var half := size / 2.0 + Vector2(0.18, 0.18)
	maker.quad(
		[Vector3(-half.x, 0.012, -half.y), Vector3(half.x, 0.012, -half.y), Vector3(half.x, 0.012, half.y), Vector3(-half.x, 0.012, half.y)],
		Vector3.UP, Color.WHITE, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	)
