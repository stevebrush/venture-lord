extends Node3D
## The geese of winter: rafts of them on the water by the shore and in the creeks, and now
## and then a skein going over. They come and go with the season.

const Colony := preload("res://scripts/sim/colony.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Plenty := preload("res://scripts/sim/plenty.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const APART := 8  ## Cells: at most one raft in each square of this size.
const IN_A_RAFT := 9
const IN_A_SKEIN := 11
const SKEIN_EVERY := 40.0  ## Seconds.
const SKEIN_SPEED := 5.0  ## Cells a second.
const HIGH := 7.0
const BODY := Color(0.115, 0.085, 0.060)
const BREAST := Color(0.42, 0.36, 0.29)
const DARK := Color(0.012, 0.011, 0.010)
const CHEEK := Color(0.72, 0.70, 0.66)

var _rafts := MultiMeshInstance3D.new()
var _skein := Node3D.new()
var _time := 0.0


func setup(map: WorldMap) -> void:
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.roughness = 0.9
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _sitting(skin)
	var places := _places(map)
	many.instance_count = places.size() * IN_A_RAFT
	var count := 0
	for cell in places:
		var dice := RandomNumberGenerator.new()  # Only for looks, and the same each time.
		dice.seed = cell.x * 977 + cell.y
		var facing := dice.randf() * TAU
		for i in IN_A_RAFT:
			var off := Vector2(i % 3 - 1, i / 3 - 1) * 0.55 + Vector2(dice.randf_range(-0.2, 0.2), dice.randf_range(-0.2, 0.2))
			var at := Vector3(cell.x + off.x, LandView.SEA_LEVEL, cell.y + off.y)
			many.set_instance_transform(count, Transform3D(Basis(Vector3.UP, facing + dice.randf_range(-0.7, 0.7)), at))
			count += 1
	_rafts.multimesh = many
	add_child(_rafts)
	var flying := _flying(skin)
	for i in IN_A_SKEIN:
		var goose := MeshInstance3D.new()
		goose.mesh = flying
		var row := (i + 1) / 2
		goose.position = Vector3((-1.0 if i % 2 == 0 else 1.0) * row * 0.75, 0, -row * 0.7)
		_skein.add_child(goose)
	add_child(_skein)
	hide()


## `speed` is 0 while the game is paused, when they stay where they are.
func show_state(sim: Colony, delta: float, speed: float) -> void:
	visible = Hunting.is_fowl_season(sim)
	if not visible:
		return
	var all := _rafts.multimesh.instance_count
	_rafts.multimesh.visible_instance_count = all / 3 if Plenty.geese(sim, sim.day()).size == Plenty.Size.FEW else all
	if speed > 0.0:
		_time += delta
	_rafts.position.y = sin(_time * 1.1) * 0.012
	var part := fmod(_time, SKEIN_EVERY)
	var turn := int(_time / SKEIN_EVERY)
	var gone := part * SKEIN_SPEED - 30.0
	_skein.visible = gone < WorldMap.SIZE + 30.0
	# Across the middle of the country, one way or the other.
	var side := sim.map.landing.y + (turn * 37) % 50 - 25
	_skein.position = Vector3(gone, HIGH, side)
	_skein.rotation.y = PI / 2.0
	for i in _skein.get_child_count():
		var goose: Node3D = _skein.get_child(i)
		goose.scale.y = 1.0 + sin(_time * 9.0 + i * 0.8) * 1.4  # Beating their wings.


## Water with land or marsh close by, spread out along every shore and creek.
static func _places(map: WorldMap) -> Array[Vector2i]:
	var taken: Dictionary[Vector2i, bool] = {}
	var found: Array[Vector2i] = []
	for y in range(3, WorldMap.SIZE - 3):
		for x in range(3, WorldMap.SIZE - 3):
			var cell := Vector2i(x, y)
			if taken.has(cell / APART) or (x * 7 + y * 13) % 11 != 0 or map.fish.has(cell):
				continue
			var around := WorldMap.cells_in(Rect2i(cell, Vector2i.ONE).grow(1))
			if not around.all(func(near: Vector2i) -> bool: return map.is_water(near)):
				continue
			if WorldMap.cells_in(Rect2i(cell, Vector2i.ONE).grow(3)).all(func(near: Vector2i) -> bool: return map.is_water(near)):
				continue
			taken[cell / APART] = true
			found.append(cell)
	return found


static func _sitting(skin: Material) -> ArrayMesh:
	var maker := Maker.new()
	var along := Basis(Vector3.RIGHT, PI / 2.0)
	maker.tube([[-0.17, 0.010, 0.010], [-0.08, 0.055, 0.045], [0.05, 0.065, 0.055], [0.13, 0.030, 0.030]], 7, BODY, along, Vector3(0, 0.045, 0))
	maker.box(Vector3(0, 0.03, 0.10), Vector3(0.075, 0.06, 0.05), BREAST)
	maker.box(Vector3(0, 0.05, -0.16), Vector3(0.05, 0.025, 0.05), CHEEK)
	maker.box(Vector3(0, 0.13, 0.135), Vector3(0.026, 0.15, 0.028), DARK)
	maker.box(Vector3(0, 0.205, 0.155), Vector3(0.034, 0.036, 0.075), DARK)
	maker.box(Vector3(0, 0.195, 0.140), Vector3(0.040, 0.026, 0.022), CHEEK)
	var made := ArrayMesh.new()
	maker.finish(made, skin)
	return made


static func _flying(skin: Material) -> ArrayMesh:
	var maker := Maker.new()
	maker.tube([[-0.17, 0.012, 0.012], [-0.06, 0.045, 0.045], [0.08, 0.040, 0.040], [0.14, 0.014, 0.014], [0.32, 0.014, 0.014]], 7, BODY, Basis(Vector3.RIGHT, PI / 2.0))
	maker.box(Vector3(0, 0, 0.27), Vector3(0.032, 0.032, 0.12), DARK)
	for side: float in [-1.0, 1.0]:
		var lift := Basis(Vector3.BACK, side * 0.18)
		maker.box(lift * Vector3(side * 0.21, 0, 0), Vector3(0.36, 0.014, 0.12), BODY, lift)
		maker.box(lift * Vector3(side * 0.40, 0, -0.02), Vector3(0.12, 0.012, 0.08), DARK, lift)
	var made := ArrayMesh.new()
	maker.finish(made, skin)
	return made
