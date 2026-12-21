extends Node3D
## Buildings, made by code as stand-ins for models from Blender.

const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Land := preload("land.gd")
const Maker := preload("maker.gd")

const INSET := 0.22
const TIMBER := Color(0.255, 0.165, 0.095)
const TIMBER_DARK := Color(0.125, 0.078, 0.045)
const BOARDS := Color(0.33, 0.225, 0.135)
const DAUB := Color(0.62, 0.52, 0.375)
const THATCH := Color(0.47, 0.35, 0.165)
const CUT_WOOD := Color(0.62, 0.44, 0.235)
const CANVAS := Color(0.56, 0.49, 0.37)
const BAND := Color(0.075, 0.07, 0.065)
const STEPS_SHOWN := 5  ## How many stages of building there are pictures for.

var _land: Land
var _wood := ShaderMaterial.new()
var _thatch := ShaderMaterial.new()
var _bare := ShaderMaterial.new()
var _shown: Dictionary[int, MeshInstance3D] = {}
var _looks: Dictionary[int, Vector3i] = {}


func setup(land: Land, noise: Texture2D) -> void:
	_land = land
	for material: ShaderMaterial in [_wood, _thatch]:
		material.shader = preload("grain.gdshader")
		material.set_shader_parameter("noise", noise)
	_thatch.set_shader_parameter("streak", Vector2(0.55, 7.0))
	_thatch.set_shader_parameter("strength", 0.95)
	_bare.shader = preload("bare.gdshader")
	_bare.set_shader_parameter("noise", noise)


func show_state(sim: Colony) -> void:
	var there: Dictionary[int, bool] = {}
	for building in sim.buildings:
		there[building.id] = true
		var stage := STEPS_SHOWN if building.done else int(building.progress() * STEPS_SHOWN)
		var goods := building.amount(1) + building.food()
		var look := Vector3i(stage, mini(goods / 6, 12), int(building.done))
		if _looks.get(building.id) == look:
			continue
		_looks[building.id] = look
		if not _shown.has(building.id):
			var made := MeshInstance3D.new()
			var middle := Vector2(building.rect().position) + Vector2(building.rect().size - Vector2i.ONE) / 2.0
			made.position = _land.place(middle)
			add_child(made)
			_shown[building.id] = made
		_shown[building.id].mesh = make(building.kind, look.x, look.y)
	for id: int in _shown.keys():
		if not there.has(id):
			_shown[id].queue_free()
			_shown.erase(id)
			_looks.erase(id)


## `stage` is how far it has got, up to STEPS_SHOWN. `goods` is how full to look.
func make(kind: String, stage := STEPS_SHOWN, goods := 3) -> ArrayMesh:
	var size := Vector2(Defs.DEFS[kind]["size"])
	var mesh := ArrayMesh.new()
	var maker := Maker.new()
	_patch(maker, size)
	maker.finish(mesh, _bare)
	var thatch := Maker.new()
	match kind:
		Defs.STOREHOUSE:
			_house(maker, thatch, size, 0.74, 1.46, BOARDS, stage, true)
		Defs.COTTAGE:
			_house(maker, thatch, size, 0.58, 1.22, DAUB, stage, false)
		Defs.LANDING:
			_awning(maker, goods)
		_:
			_stakes(maker, size)
			for i in mini(goods, 6):
				_log(maker, Vector3(-0.1, 0.09 + i / 3 * 0.15, (i % 3 - 1) * 0.18 + i / 3 * 0.09), 1.1, 0.085)
	if not maker.points.is_empty():
		maker.finish(mesh, _wood)
	if not thatch.points.is_empty():
		thatch.finish(mesh, _thatch)
	return mesh


func _house(
	maker: Maker, thatch: Maker, size: Vector2, eave: float, ridge: float, wall: Color, stage: int, boards: bool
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
	_walls(maker, half, eave, ridge, wall, boards)
	if stage < STEPS_SHOWN:
		return
	_roof(thatch, half, eave, ridge)
	if not boards:
		maker.box(Vector3(-half.x * 0.45, ridge + 0.02, 0.0), Vector3(0.22, 0.5, 0.22), Color(0.33, 0.27, 0.215))
		maker.box(Vector3(-half.x * 0.45, ridge + 0.27, 0.0), Vector3(0.14, 0.02, 0.14), BAND)


func _walls(maker: Maker, half: Vector2, eave: float, ridge: float, wall: Color, boards: bool) -> void:
	const BOARD := 0.092
	var rows := ceili(ridge / BOARD) if boards else 1
	for row in rows:
		var low := row * BOARD if boards else 0.0
		var high := low + BOARD if boards else eave
		for side: float in [-1.0, 1.0]:
			var shade := 0.82 + hash(Vector2(row, side)) % 100 * 0.0038 if boards else 1.0
			if low < eave:
				var out := Vector3(0, 0, side)
				var lip := 0.022 if boards else 0.0
				var top := minf(high, eave)
				maker.quad([
					Vector3(-half.x, low, side * (half.y + lip)), Vector3(half.x, low, side * (half.y + lip)),
					Vector3(half.x, top, side * half.y), Vector3(-half.x, top, side * half.y),
				], out, wall * shade, [Vector2(-half.x, low), Vector2(half.x, low), Vector2(half.x, top), Vector2(-half.x, top)])
				if boards:
					maker.quad([
						Vector3(-half.x, low, side * (half.y + lip)), Vector3(half.x, low, side * (half.y + lip)),
						Vector3(half.x, low, side * half.y), Vector3(-half.x, low, side * half.y),
					], Vector3.DOWN, wall * 0.35)
			_gable_board(maker, half, eave, ridge, low, high, side, wall * shade * 1.08, boards)
	if not boards:  # The triangle over the wall, and braces across the daub.
		for side: float in [-1.0, 1.0]:
			_gable_board(maker, half, eave, ridge, eave, ridge, side, wall, false)
			for end: float in [-1.0, 1.0]:
				maker.box(
					Vector3(half.x * 0.62 * end, eave * 0.5, side * (half.y + 0.012)), Vector3(eave * 0.95, 0.05, 0.03),
					TIMBER_DARK, Basis(Vector3.BACK, 0.95 * end)
				)
			maker.box(Vector3(side * (half.x + 0.012), eave * 0.55, 0), Vector3(0.03, 0.05, half.y * 1.9), TIMBER_DARK)
	# A big door in the front gable, and a small one round the back.
	var tall := eave * (0.92 if boards else 0.80)
	var wide := 0.50 if boards else 0.27
	for side: float in [1.0, -1.0]:
		var x := side * (half.x + 0.03)
		maker.box(Vector3(x, tall / 2.0, 0), Vector3(0.03, tall, wide), Color(0.022, 0.016, 0.012) if side > 0.0 else TIMBER_DARK)
		for jamb: float in [-1.0, 1.0]:
			maker.box(Vector3(x + side * 0.012, tall / 2.0, jamb * wide / 2.0), Vector3(0.05, tall, 0.05), TIMBER)
		maker.box(Vector3(x + side * 0.012, tall, 0), Vector3(0.055, 0.055, wide + 0.1), TIMBER)
	if boards:  # One leaf of the door stands open.
		maker.box(Vector3(half.x + 0.17, tall / 2.0, wide / 2.0 + 0.07), Vector3(0.27, tall * 0.96, 0.03), BOARDS * 0.9, Basis(Vector3.UP, -0.5))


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
func _roof(maker: Maker, half: Vector2, eave: float, ridge: float) -> void:
	const OVER := 0.17
	const THICK := 0.10
	const ALONG := 14
	const DOWN := 5
	var fall := (ridge - eave) / half.y
	var place := func(i: int, j: int, side: float, lift: float) -> Vector3:
		var dice := hash(Vector3i(i, j, int(side)))
		var bump := (dice % 100 - 50) * 0.00028
		var across := j / float(DOWN) * (half.y + OVER)
		if j == DOWN:
			across += (dice % 100 - 50) * 0.0006
		return Vector3(lerpf(-half.x - OVER, half.x + OVER, i / float(ALONG)), ridge - across * fall + lift + bump, side * across)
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
		maker.box(Vector3(0, ridge + THICK - 0.035, side * 0.085), Vector3(half.x * 2.0 + OVER * 2.0 + 0.03, 0.05, 0.24), THATCH * 0.80, turn)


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
		barrel(maker, Vector3((i % 4 - 1.5) * 0.36, i / 8 * 0.30, (i / 4 % 2 - 0.5) * 0.44))


static func barrel(maker: Maker, at: Vector3) -> void:
	maker.tube([[0.0, 0.105, 0.105], [0.15, 0.138, 0.138], [0.30, 0.105, 0.105]], 10, TIMBER * 1.15, Basis(), at)
	for y: float in [0.055, 0.225]:
		maker.tube([[y, 0.125, 0.125], [y + 0.025, 0.130, 0.130]], 10, BAND, Basis(), at)


static func _log(maker: Maker, at: Vector3, long: float, thick: float) -> void:
	var turn := Basis(Vector3.BACK, PI / 2.0)
	maker.tube([[-long / 2.0, thick, thick], [long / 2.0, thick * 0.92, thick * 0.92]], 8, TIMBER, turn, at)
	for end: float in [-1.0, 1.0]:
		maker.tube([[end * long / 2.0 - 0.003, thick * 0.84, thick * 0.84], [end * long / 2.0 + 0.004, thick * 0.84, thick * 0.84]], 8, CUT_WOOD, turn, at)


func _stakes(maker: Maker, size: Vector2) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			maker.box(Vector3(x * (size.x / 2.0 - 0.1), 0.13, z * (size.y / 2.0 - 0.1)), Vector3(0.05, 0.26, 0.05), CUT_WOOD)


## Trodden earth under a building.
func _patch(maker: Maker, size: Vector2) -> void:
	var half := size / 2.0 + Vector2(0.18, 0.18)
	maker.quad(
		[Vector3(-half.x, 0.012, -half.y), Vector3(half.x, 0.012, -half.y), Vector3(half.x, 0.012, half.y), Vector3(-half.x, 0.012, half.y)],
		Vector3.UP, Color.WHITE, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	)
