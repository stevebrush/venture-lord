extends RefCounted
## What people leave lying about their buildings: firewood, benches, washing. Made by code
## as stand-ins, like the buildings. Each fits in one cell, with the building behind it
## and its front at +Z, and stands on a bit of trodden earth.

const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const Maker := preload("res://scripts/view/map/maker.gd")

enum Thing { WOODPILE, BLOCK, BENCH, TABLE, BARRELS, CHESTS, WASHING, TROUGH, HIDE, SAWHORSE, CAT }

const HIDE_COLOR := Color(0.30, 0.19, 0.105)

var _models: BuildingModels
var _made: Dictionary[Thing, ArrayMesh] = {}


func _init(models: BuildingModels) -> void:
	_models = models


func mesh_of(thing: Thing) -> ArrayMesh:
	if not _made.has(thing):
		_made[thing] = _make(thing)
	return _made[thing]


func _make(thing: Thing) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var ground := Maker.new()
	_models.patch(ground, Vector2(0.72, 0.62))
	ground.finish(mesh, _models.bare)
	var maker := Maker.new()
	match thing:
		Thing.WOODPILE:
			_woodpile(maker)
		Thing.BLOCK:
			_block(maker)
		Thing.BENCH:
			_bench(maker, 0.0, 0.8)
		Thing.TABLE:
			_plank(maker, Vector3(0, 0.29, -0.02), Vector2(0.86, 0.26))
			for side: float in [-0.30, 0.28]:
				_bench(maker, side, 0.74)
		Thing.BARRELS:
			BuildingModels.barrel(maker, Vector3(-0.22, 0, -0.18))
			BuildingModels.barrel(maker, Vector3(0.10, 0, -0.20))
			BuildingModels.barrel(maker, Vector3(-0.02, 0, 0.12))
		Thing.CHESTS:
			_chest(maker, Vector3(-0.16, 0, -0.16), Vector3(0.44, 0.22, 0.26), 0.05)
			_chest(maker, Vector3(-0.12, 0.23, -0.16), Vector3(0.34, 0.17, 0.22), -0.12)
			_chest(maker, Vector3(0.28, 0, -0.06), Vector3(0.28, 0.20, 0.24), 0.3)
		Thing.WASHING:
			_washing(maker)
		Thing.TROUGH:
			_trough(maker)
		Thing.HIDE:
			_hide(maker)
		Thing.SAWHORSE:
			_sawhorse(maker)
		Thing.CAT:
			_cat(maker)
	maker.finish(mesh, _models.wood)
	return mesh


## Split wood between two stakes, its ends to the front.
func _woodpile(maker: Maker) -> void:
	var across := Basis(Vector3.UP, PI / 2.0)
	for row in 3:
		for i in 6 - row % 2:
			var x := (i - (5 - row % 2) / 2.0) * 0.125
			BuildingModels.trunk(maker, Vector3(x, 0.062 + row * 0.108, -0.16 + (i * 5 + row * 3) % 4 * 0.012), 0.36, 0.06, across)
	for side: float in [-0.41, 0.41]:
		maker.box(Vector3(side, 0.21, -0.16), Vector3(0.04, 0.42, 0.04), BuildingModels.TIMBER_DARK)


## A block for splitting wood on, with the axe left in it and chips all round.
func _block(maker: Maker) -> void:
	maker.tube([[0.0, 0.17, 0.17], [0.20, 0.15, 0.15]], 10, BuildingModels.TIMBER)
	maker.tube([[0.20, 0.135, 0.135], [0.204, 0.135, 0.135]], 10, BuildingModels.CUT_WOOD)
	BuildingModels.beam(maker, Vector3(0.02, 0.24, 0.0), Vector3(0.30, 0.46, 0.05), 0.024, BuildingModels.BOARDS)
	maker.box(Vector3(0.02, 0.23, 0.0), Vector3(0.05, 0.09, 0.025), BuildingModels.IRON)
	for i in 11:
		var angle := i * 2.4
		var out := 0.21 + i % 4 * 0.05
		maker.box(Vector3(cos(angle) * out, 0.022, sin(angle) * out), Vector3(0.07, 0.015, 0.03), BuildingModels.CUT_WOOD, Basis(Vector3.UP, i * 1.3))
	BuildingModels.trunk(maker, Vector3(-0.26, 0.05, -0.22), 0.34, 0.05, Basis(Vector3.UP, 0.4))
	BuildingModels.trunk(maker, Vector3(-0.20, 0.05, -0.09), 0.34, 0.05, Basis(Vector3.UP, -0.2))


func _plank(maker: Maker, middle: Vector3, size: Vector2) -> void:
	maker.box(middle, Vector3(size.x, 0.035, size.y), BuildingModels.BOARDS)
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(side * size.x * 0.4, middle.y / 2.0, middle.z), Vector3(0.045, middle.y, size.y * 0.8), BuildingModels.TIMBER_DARK)


func _bench(maker: Maker, z: float, long: float) -> void:
	_plank(maker, Vector3(0, 0.16, z), Vector2(long, 0.13))


func _chest(maker: Maker, at: Vector3, size: Vector3, turn: float) -> void:
	var basis := Basis(Vector3.UP, turn)
	maker.box(at + Vector3(0, size.y / 2.0, 0), size, BuildingModels.BOARDS, basis)
	for side: float in [-0.3, 0.3]:
		maker.box(at + Vector3(0, size.y / 2.0, 0) + basis * Vector3(side * size.x, 0, 0), size * Vector3(0, 1, 1) + Vector3(0.03, 0.012, 0.012), BuildingModels.BAND, basis)


## Shirts and a sheet on a line between two poles.
func _washing(maker: Maker) -> void:
	for side: float in [-0.44, 0.44]:
		BuildingModels.beam(maker, Vector3(side, 0, 0), Vector3(side * 1.04, 0.66, 0), 0.03, BuildingModels.TIMBER)
	maker.box(Vector3(0, 0.62, 0), Vector3(0.9, 0.008, 0.008), BuildingModels.CANVAS)
	maker.box(Vector3(-0.22, 0.47, 0), Vector3(0.28, 0.30, 0.012), BuildingModels.LINEN)
	for x: float in [0.09, 0.30]:  # Shirts.
		maker.box(Vector3(x, 0.50, 0), Vector3(0.11, 0.23, 0.014), BuildingModels.LINEN * 0.86)
		maker.box(Vector3(x, 0.585, 0), Vector3(0.19, 0.055, 0.014), BuildingModels.LINEN * 0.86)


## A hollowed log to wash in, and two buckets.
func _trough(maker: Maker) -> void:
	maker.box(Vector3(-0.08, 0.10, -0.12), Vector3(0.62, 0.17, 0.24), BuildingModels.TIMBER)
	maker.box(Vector3(-0.08, 0.187, -0.12), Vector3(0.52, 0.006, 0.16), BuildingModels.WATER)
	for at: Vector3 in [Vector3(0.24, 0, 0.14), Vector3(0.02, 0, 0.20)]:
		maker.tube([[0.0, 0.065, 0.065], [0.14, 0.085, 0.085]], 10, BuildingModels.BOARDS, Basis(), at)
		maker.tube([[0.141, 0.068, 0.068], [0.143, 0.068, 0.068]], 10, BuildingModels.WATER, Basis(), at)


## A deer's hide laced in a frame to dry.
func _hide(maker: Maker) -> void:
	var lean := Basis(Vector3.RIGHT, -0.22)
	var put := func(x: float, y: float) -> Vector3: return lean * Vector3(x, y, 0) + Vector3(0, 0, 0.06)
	for side: float in [-0.36, 0.36]:
		BuildingModels.beam(maker, put.call(side, 0.0), put.call(side, 0.86), 0.03, BuildingModels.TIMBER)
	for y: float in [0.10, 0.80]:
		BuildingModels.beam(maker, put.call(-0.42, y), put.call(0.42, y), 0.026, BuildingModels.TIMBER)
	maker.box(put.call(0.0, 0.45), Vector3(0.34, 0.50, 0.012), HIDE_COLOR, lean)
	for y: float in [0.25, 0.65]:  # Its legs, pulled out to the sides.
		maker.box(put.call(0.0, y), Vector3(0.62, 0.07, 0.012), HIDE_COLOR * 0.9, lean)
	maker.box(put.call(0.0, 0.74), Vector3(0.10, 0.12, 0.012), HIDE_COLOR * 0.9, lean)


## A log up on trestles, half sawn.
func _sawhorse(maker: Maker) -> void:
	for x: float in [-0.24, 0.24]:
		for side: float in [-1.0, 1.0]:
			BuildingModels.beam(maker, Vector3(x, 0, side * 0.16), Vector3(x, 0.42, side * -0.09), 0.035, BuildingModels.TIMBER_DARK)
	BuildingModels.trunk(maker, Vector3(0, 0.36, 0), 0.84, 0.07)
	maker.tube([[0.0, 0.16, 0.12], [0.03, 0.03, 0.03]], 9, BuildingModels.CUT_WOOD, Basis(), Vector3(0.04, 0.01, 0.02))


## A cat sitting on an upturned basket, watching for rats. A little bigger than life, like
## the rats.
func _cat(maker: Maker) -> void:
	const FUR := Color(0.055, 0.052, 0.05)
	const PALE := Color(0.62, 0.58, 0.52)
	maker.tube([[0.0, 0.17, 0.15], [0.13, 0.13, 0.115]], 12, BuildingModels.BASKET)
	maker.tube([[0.13, 0.085, 0.10], [0.20, 0.082, 0.095, 0, -0.01], [0.29, 0.055, 0.06, 0, 0.015], [0.33, 0.034, 0.036, 0, 0.03]], 9, FUR)
	maker.tube([[0.14, 0.03, 0.02, 0, 0.09], [0.29, 0.032, 0.02, 0, 0.06]], 7, PALE)
	maker.tube([[0.31, 0.030, 0.030, 0, 0.045], [0.345, 0.056, 0.052, 0, 0.05], [0.385, 0.050, 0.045, 0, 0.045], [0.41, 0.022, 0.022, 0, 0.04]], 9, FUR)
	maker.box(Vector3(0, 0.343, 0.10), Vector3(0.036, 0.026, 0.022), PALE)
	for side: float in [-1.0, 1.0]:
		maker.tube([[0.385, 0.018, 0.012, side * 0.032, 0.04], [0.44, 0.003, 0.003, side * 0.038, 0.04]], 5, FUR)
		maker.box(Vector3(side * 0.02, 0.365, 0.096), Vector3(0.012, 0.012, 0.008), Color(0.45, 0.42, 0.05))
		maker.tube([[0.13, 0.018, 0.022, side * 0.03, 0.10], [0.24, 0.016, 0.018, side * 0.03, 0.075]], 6, FUR)
	BuildingModels.beam(maker, Vector3(0.07, 0.15, -0.07), Vector3(0.17, 0.10, 0.05), 0.024, FUR)
	BuildingModels.beam(maker, Vector3(0.17, 0.10, 0.05), Vector3(0.16, 0.05, 0.13), 0.020, FUR)
