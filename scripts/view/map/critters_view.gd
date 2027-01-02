extends Node3D
## What comes to eat the crops: crows over a field with no scarecrow, and deer at the fence of one with no dog. A dog runs round the field
## that it guards. They only show what the sim counts as part of the harvest (`Crop.guarded()`), and change nothing.

const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const CROWS := 5
const DEER := 2
const COMES_UP := 8  ## Days after sowing, before which there is nothing to eat.
const HIGH := 2.2  ## How far up crows circle,
const PERCH := 0.42  ## and how far above the ground they land, among the stalks.
const STRETCH := 13.0  ## Cells that a dog runs before it rests.
const WOODS := 5  ## Cells from the fence that deer go back to.
const BLACK := Color(0.022, 0.022, 0.028)
const COAT := Color(0.34, 0.195, 0.095)
const WHITE := Color(0.70, 0.66, 0.58)
const DOG := Color(0.43, 0.29, 0.145)
const MUZZLE := Color(0.06, 0.045, 0.035)

var _land: LandView
var _herds: Dictionary[String, MultiMeshInstance3D] = {}
var _places: Dictionary[String, Array] = {}
var _time := 0.0
var _spots: Dictionary[int, Dictionary] = {}  ## By field: the way "round" it, the cells "beside" its fence, and some in the "woods".
var _spots_at := -1  ## The state of the map that those were worked out for.


func setup(land: LandView) -> void:
	_land = land
	_add("flying", _crow(true))
	_add("perched", _crow(false))
	_add("deer", _deer())
	_add("dog", _dog())


## `speed` is 0 while the game is paused, when they stay where they are.
func show_state(sim: Colony, delta: float, speed: float) -> void:
	if speed > 0.0:
		_time += delta
	if _spots_at != sim.revision:
		_spots_at = sim.revision
		_spots.clear()
	for kind in _places:
		_places[kind].clear()
	for field in sim.buildings:
		if not field.is_farm() or not field.done or field.dismantling or field.is_ruin():
			continue
		if field.crop.has_dog and not _spots_of(sim, field)["round"].is_empty():
			_places["dog"].append(_run(_spots_of(sim, field)["round"], field.id * 31))
		if not has_something_to_eat(field):
			continue
		if not field.crop.has_scarecrow:
			for i in CROWS:
				_add_crow(field, i)
		var spots := _spots_of(sim, field)
		if not field.crop.has_dog and not spots["beside"].is_empty() and not spots["woods"].is_empty():
			for i in DEER:
				_places["deer"].append(_graze(spots, field, field.id * 17 + i))
	for kind in _places:
		var many := _herds[kind].multimesh
		if many.instance_count < _places[kind].size():
			many.instance_count = _places[kind].size() + 8
		many.visible_instance_count = _places[kind].size()
		for i in _places[kind].size():
			many.set_instance_transform(i, _places[kind][i])


static func has_something_to_eat(field: Building) -> bool:
	return Crops.is_food(field.crop.kind) and not field.sown.is_empty() and field.alight.is_empty() and (field.crop.state == Crop.State.RIPE or field.crop.state == Crop.State.GROWING and field.crop.days >= COMES_UP)


## Each circles for a while, comes down among the corn, pecks, and goes up again.
func _add_crow(field: Building, i: int) -> void:
	var lasts := 13.0 + i * 1.7
	var since := _time / lasts + i * 0.23 + field.id * 0.37
	var turn := floori(since)
	var t := since - turn
	var down := smoothstep(0.48, 0.58, t) * (1.0 - smoothstep(0.90, 1.0, t))
	var all := Rect2(field.field())
	var middle := all.get_center() - Vector2.ONE / 2.0
	var angle := _time * (0.75 - i * 0.05) + i * TAU / CROWS
	var wide := 2.0 + i * 0.35
	var above := middle + Vector2(cos(angle), sin(angle)) * wide
	var cells := field.sown.keys()
	var spot := Vector2(cells[absi(hash(Vector3i(field.id, i, turn))) % cells.size()])
	var at := above.lerp(spot, down)
	var place := _land.place(at)
	if down >= 1.0:
		var facing := Basis(Vector3.UP, i * 1.9 + turn) * Basis(Vector3.RIGHT, maxf(0.0, sin(_time * 4.0 + i * 2.0)) * 0.6)
		_places["perched"].append(Transform3D(facing, place + Vector3.UP * PERCH))
		return
	var ahead := Vector2(-sin(angle), cos(angle)) if down <= 0.0 else (spot - above) * (1.0 if t < 0.7 else -1.0)
	var high := lerpf(HIGH + i * 0.22 + sin(_time * 0.9 + i) * 0.12, PERCH, down)
	var flaps := 1.0 + sin(_time * 13.0 + i * 2.0) * 0.22  # Seen from so far up, the wings only seem to shorten.
	_places["flying"].append(Transform3D(Basis(Vector3.UP, atan2(ahead.x, ahead.y)) * Basis(Vector3.BACK, -0.2 * (1.0 - down)) * Basis.from_scale(Vector3(flaps, 1.0, 1.0)), place + Vector3.UP * high))


## Up to the fence, where it eats, and back to the trees.
func _graze(spots: Dictionary, field: Building, who: int) -> Transform3D:
	var lasts := 15.0 + who % 4 * 2.0
	var since := _time / lasts + who * 0.41
	var leg := floori(since)
	var t := since - leg
	var spot := func(of: int) -> Vector2:
		var among: Array = spots["beside"] if of % 2 == 0 else spots["woods"]
		return Vector2(among[absi(hash(Vector2i(who, of))) % among.size()])
	var from: Vector2 = spot.call(leg)
	var to: Vector2 = spot.call(leg + 1)
	var is_walking := t < 0.35
	var at := from.lerp(to, smoothstep(0.0, 0.35, t))
	var ahead := to - from
	if not is_walking and (leg + 1) % 2 == 0:  # Its nose to the corn.
		ahead = Vector2(at.clamp(Vector2(field.field().position), Vector2(field.field().end - Vector2i.ONE))) - at
	var turn := Basis(Vector3.UP, atan2(ahead.x, ahead.y))
	turn = turn * (Basis(Vector3.BACK, sin(_time * 9.0 + who) * 0.03) if is_walking else Basis(Vector3.RIGHT, 0.10 + sin(_time * 1.6 + who) * 0.06))
	return Transform3D(turn.scaled(Vector3.ONE * (0.92 + who % 3 * 0.06)), _land.place(at))


## Round the outside of the fence, where it isn't hidden by the corn, with a rest now and then. It turns back where the way is blocked.
func _run(round_it: Array, who: int) -> Transform3D:
	var since := _time / 5.5 + who * 0.31
	var leg := floori(since)
	var t := since - leg
	var far := (leg + smoothstep(0.0, 0.66, t)) * STRETCH
	var at := _along(round_it, far)
	var ahead := _along(round_it, far + 0.4) - at
	if ahead.is_zero_approx():
		ahead = at - _along(round_it, far - 0.4)
	var turn := Basis(Vector3.UP, atan2(ahead.x, ahead.y))
	var bounds := 0.0
	if t < 0.66:
		turn = turn * Basis(Vector3.RIGHT, sin(_time * 15.0) * 0.16)
		bounds = absf(sin(_time * 7.5)) * 0.09
	else:  # It looks about.
		turn = turn * Basis(Vector3.UP, sin(_time * 1.7 + who) * 0.5)
	return Transform3D(turn, _land.place(at) + Vector3.UP * bounds)


## A place so many cells along a way, which goes round and round if its ends meet, and else there and back.
static func _along(way: Array, far: float) -> Vector2:
	var last := way.size() - 1
	var is_whole := last > 0 and WorldMap.distance(way[0], way[last]) < 1.5
	var on := fposmod(far, way.size()) if is_whole else pingpong(far, float(last)) if last > 0 else 0.0
	var i := int(on)
	return Vector2(way[i]).lerp(Vector2(way[(i + 1) % way.size()] if is_whole else way[mini(i + 1, last)]), on - i)


## The longest stretch round a field, just outside its fence, that nothing is in the way of.
static func _way_round(all: Rect2i, is_free: Callable) -> Array[Vector2i]:
	var ring: Array[Vector2i] = []
	var out := all.grow(1)
	for x in range(out.position.x, out.end.x - 1):
		ring.append(Vector2i(x, out.position.y))
	for y in range(out.position.y, out.end.y - 1):
		ring.append(Vector2i(out.end.x - 1, y))
	for x in range(out.end.x - 1, out.position.x, -1):
		ring.append(Vector2i(x, out.end.y - 1))
	for y in range(out.end.y - 1, out.position.y, -1):
		ring.append(Vector2i(out.position.x, y))
	var best: Array[Vector2i] = []
	var now: Array[Vector2i] = []
	for i in ring.size() * 2:  # Twice round, as a stretch may go past where it begins.
		if not is_free.call(ring[i % ring.size()]):
			now = []
			continue
		now.append(ring[i % ring.size()])
		if now.size() > best.size():
			best = now.duplicate()
		if best.size() == ring.size():
			break
	return best


func _spots_of(sim: Colony, field: Building) -> Dictionary:
	if not _spots.has(field.id):
		var is_free := func(cell: Vector2i) -> bool:
			return sim.map.in_bounds(cell) and sim.map.is_walkable(cell) and not sim.map.is_water(cell) and not sim.map.walled.has(cell) and sim.building_at(cell) == null
		var all := field.field()
		var ring := func(out: int) -> Array:
			return WorldMap.cells_in(all.grow(out)).filter(func(cell: Vector2i) -> bool: return not all.grow(out - 1).has_point(cell) and is_free.call(cell))
		_spots[field.id] = {"round": _way_round(all, is_free), "beside": ring.call(1), "woods": ring.call(WOODS)}
	return _spots[field.id]


# --- Models --------------------------------------------------------------------


func _add(kind: String, mesh: ArrayMesh) -> void:
	var herd := MultiMeshInstance3D.new()
	herd.multimesh = MultiMesh.new()
	herd.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	herd.multimesh.mesh = mesh
	herd.custom_aabb = AABB(Vector3(-1000, -100, -1000), Vector3(3000, 300, 3000))
	add_child(herd)
	_herds[kind] = herd
	_places[kind] = []


func _finish(maker: Maker) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	maker.finish(mesh, material)
	return mesh


func _crow(is_flying: bool) -> ArrayMesh:
	var maker := Maker.new()
	maker.tube([[-0.16, 0.015, 0.012], [-0.06, 0.055, 0.050], [0.06, 0.055, 0.050], [0.15, 0.040, 0.040], [0.19, 0.012, 0.012]], 7, BLACK, Basis(Vector3.RIGHT, PI / 2.0))
	maker.box(Vector3(0, 0, 0.22), Vector3(0.022, 0.022, 0.07), BLACK * 2.5)
	maker.box(Vector3(0, 0, -0.21), Vector3(0.10, 0.012, 0.13), BLACK)
	for side: float in [-1.0, 1.0]:
		if is_flying:
			var lift := Basis(Vector3.BACK, side * 0.18)
			maker.box(lift * Vector3(side * 0.20, 0, 0.01), Vector3(0.34, 0.014, 0.16), BLACK, lift)
			maker.box(lift * Vector3(side * 0.40, 0, -0.03), Vector3(0.12, 0.012, 0.11), BLACK, lift)
		else:
			maker.box(Vector3(side * 0.052, 0.012, -0.05), Vector3(0.022, 0.07, 0.24), BLACK * 1.6)
	return _finish(maker)


func _deer() -> ArrayMesh:
	var maker := Maker.new()
	var lying := Basis(Vector3.RIGHT, PI / 2.0)
	maker.tube([[-0.30, 0.03, 0.04], [-0.25, 0.10, 0.12], [0.0, 0.105, 0.120], [0.22, 0.10, 0.13], [0.30, 0.04, 0.06]], 9, COAT, lying, Vector3(0, 0.56, 0))
	maker.box(Vector3(0, 0.60, -0.31), Vector3(0.06, 0.13, 0.04), WHITE, Basis(Vector3.RIGHT, 0.3))  # The tail that gives it its name.
	maker.box(Vector3(0, 0.72, 0.32), Vector3(0.085, 0.34, 0.10), COAT, Basis(Vector3.RIGHT, 0.55))
	maker.box(Vector3(0, 0.87, 0.47), Vector3(0.085, 0.09, 0.20), COAT * 1.08)
	maker.box(Vector3(0, 0.855, 0.575), Vector3(0.055, 0.05, 0.03), MUZZLE)
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(side * 0.085, 0.93, 0.40), Vector3(0.10, 0.045, 0.02), COAT * 0.9, Basis(Vector3.BACK, side * 0.4))
		for prong: Array in [[0.05, 0.96, 0.02, 0.2], [0.10, 1.06, 0.05, 0.6]]:
			maker.box(Vector3(side * prong[0], prong[1], 0.39 + prong[2]), Vector3(0.018, 0.14, 0.018), WHITE * 0.75, Basis(Vector3.BACK, -side * prong[3]))
		for z: float in [-0.22, 0.20]:
			maker.box(Vector3(side * 0.06, 0.24, z), Vector3(0.038, 0.48, 0.045), COAT * 0.72)
	return _finish(maker)


## A mastiff, as they brought over: big, tan and dark in the face.
func _dog() -> ArrayMesh:
	var maker := Maker.new()
	var lying := Basis(Vector3.RIGHT, PI / 2.0)
	maker.tube([[-0.25, 0.03, 0.03], [-0.21, 0.075, 0.085], [0.0, 0.080, 0.090], [0.17, 0.095, 0.115], [0.24, 0.05, 0.06]], 9, DOG, lying, Vector3(0, 0.36, 0))
	maker.box(Vector3(0, 0.45, 0.25), Vector3(0.11, 0.15, 0.12), DOG, Basis(Vector3.RIGHT, 0.6))
	maker.box(Vector3(0, 0.53, 0.33), Vector3(0.135, 0.13, 0.13), DOG * 1.06)
	maker.box(Vector3(0, 0.50, 0.42), Vector3(0.085, 0.075, 0.09), MUZZLE)
	maker.box(Vector3(0, 0.46, -0.30), Vector3(0.03, 0.03, 0.20), DOG, Basis(Vector3.RIGHT, 0.7))
	for side: float in [-1.0, 1.0]:
		maker.box(Vector3(side * 0.078, 0.55, 0.31), Vector3(0.025, 0.08, 0.05), MUZZLE)
		for z: float in [-0.17, 0.15]:
			maker.box(Vector3(side * 0.055, 0.15, z), Vector3(0.045, 0.30, 0.05), DOG * 0.85)
	return _finish(maker)
