extends RefCounted
## Planning a palisade, or a change to one: a click for each corner, and then moving them about, and
## putting bulwarks and gates in. It only knows what is planned, and changes nothing in the colony. A
## plan is kept until it is built or begun again, so that the player can look at other things first.

const Approach := preload("res://scripts/sim/approach.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

enum Doing { LOOKING, DRAWING, MOVING }
enum Spot { NONE, CORNER, GATE, WALL }

const SNAPS := 1.6  ## Cells. Closer than this to a corner or another wall, it means that.
const TO_SHORE := 3.5  ## The same, for the shore from the water.

var corners: Array[Vector2i] = []  ## If the last is the first again, it goes right round.
var gates: Array[Vector2i] = []
var bulwarks: Array[Vector2i] = []
var edits := 0  ## The id of the wall that this would change, or 0.
var doing := Doing.LOOKING
var moving := -1  ## Which corner is following the mouse.

var made: Building = null  ## All of it as planned, with the mouse as the next corner, or null if there is nothing.
var problem := ""
var wrong: Dictionary[Vector2i, String] = {}  ## The parts that can't be where they are.
var covered: Dictionary[Vector2i, bool] = {}  ## Those that a bulwark would protect, or that nobody could get at to climb.
var in_trees: Dictionary[Vector2i, bool] = {}  ## Those that wait for a tree to be felled.

var does := {}  ## What it would do. See Approach.with_wall(). Empty while it is being drawn.

var _was := Vector2i.ZERO  ## Where the corner that is moving was,
var _gates_were: Array[Vector2i] = []  ## and the gates, and the bulwarks.
var _bulwarks_were: Array[Vector2i] = []
var _seen := []


func is_round() -> bool:
	return Palisade.is_round(corners)


## Forgets all of it.
func clear() -> void:
	corners.clear()
	gates.clear()
	bulwarks.clear()
	edits = 0
	doing = Doing.LOOKING
	moving = -1
	made = null
	problem = ""
	wrong.clear()
	covered.clear()
	in_trees.clear()
	does = {}
	_seen = []


## Goes on with what is planned already, or begins.
func open(sim: Colony) -> void:
	if edits != 0:
		clear()
	doing = Doing.DRAWING if corners.is_empty() else Doing.LOOKING
	work_out(sim)


## Begins on a change to a wall that stands, or is going up.
func change(sim: Colony, wall: Building) -> void:
	clear()
	edits = wall.id
	corners.assign(wall.corners)
	gates.assign(wall.gates)
	bulwarks.assign(wall.bulwarks)
	work_out(sim)


## The player has gone off to do something else. A change to a wall is dropped, and a new one is kept.
func put_down(sim: Colony) -> void:
	drop_corner()
	doing = Doing.LOOKING
	if edits != 0 or corners.size() < 2:
		clear()
	work_out(sim)


func has_changes(sim: Colony) -> bool:
	var wall := sim.building_by_id(edits)
	return wall == null or [corners, gates, bulwarks] != [wall.corners, wall.gates, wall.bulwarks]


# --- Where the mouse is ------------------------------------------------------


## Where someone means by pointing here: the first corner, another wall, or the shore and not the
## water.
func snap(sim: Colony, cell: Vector2i) -> Vector2i:
	if doing == Doing.DRAWING and corners.size() > 2 and WorldMap.distance(cell, corners[0]) < SNAPS:
		return corners[0]
	var best := cell
	var least := SNAPS
	for each in Palisade.standing(sim):
		if each.id == edits:
			continue
		for part: Vector2i in Palisade.cells(each):
			if WorldMap.distance(part, cell) < least:
				least = WorldMap.distance(part, cell)
				best = part
	if best != cell or not WorldMap.WHOLE.has_point(cell) or not sim.map.is_water(cell):
		return best
	least = TO_SHORE
	for spot in WorldMap.cells_in(Rect2i(cell, Vector2i.ONE).grow(int(TO_SHORE))):
		if WorldMap.WHOLE.has_point(spot) and not sim.map.is_water(spot) and WorldMap.distance(spot, cell) < least:
			least = WorldMap.distance(spot, cell)
			best = spot
	return best


## What is planned here: which "kind" of Spot, its "cell", and for a corner, which it is, as "index".
## `places` is the ground that someone may mean by pointing, the likeliest first, and `near` how close
## to it a corner has to be.
func spot_at(places: Array[Vector2i], near := 1.0) -> Dictionary:
	for cell in places:
		var best := -1
		for i in corners.size() - int(is_round()):
			if WorldMap.distance(corners[i], cell) <= near and (best < 0 or WorldMap.distance(corners[i], cell) < WorldMap.distance(corners[best], cell)):
				best = i
		if best >= 0:
			return {"kind": Spot.CORNER, "cell": corners[best], "index": best}
	if made != null:
		for part: Vector2i in made.gates + made.posts:
			for cell in places:
				if WorldMap.distance(part, cell) <= maxf(1.0, near - 0.5):
					return {"kind": Spot.GATE if made.gates.has(part) else Spot.WALL, "cell": part, "index": -1}
	return {"kind": Spot.NONE, "cell": Colony.NOWHERE, "index": -1}


## Works out the wall as it would be with the mouse here.
func hover(sim: Colony, cell: Vector2i) -> void:
	match doing:
		Doing.DRAWING:
			var to := snap(sim, cell)
			work_out(sim, to if WorldMap.WHOLE.has_point(to) and (corners.is_empty() or to != corners[-1]) else Colony.NOWHERE)
		Doing.MOVING:
			_put_corner(sim, moving, snap(sim, cell))
			work_out(sim)
		_:
			work_out(sim)


## `next` is a corner that isn't there yet.
func work_out(sim: Colony, next := Colony.NOWHERE) -> void:
	var line := corners.duplicate()
	if next != Colony.NOWHERE and not line.is_empty():
		line.append(next)
	var seen := [line, gates.duplicate(), bulwarks.duplicate(), edits, sim.revision, doing == Doing.DRAWING]
	if seen == _seen:
		return
	_seen = seen
	if line.size() < 2:
		made = null
		problem = ""
		wrong.clear()
		covered.clear()
		in_trees.clear()
		does = {}
		return
	made = Palisade.plan(sim, line, gates, bulwarks, edits)
	made.id = Building.PLANNED
	wrong = Palisade.wrong(sim, made)
	covered = Palisade.full_cover(made)
	in_trees.clear()
	for cell in Palisade.in_trees(sim, made):
		in_trees[cell] = true
	if doing != Doing.DRAWING:
		covered.merge(Palisade.beyond_reach(sim, made, Approach.lay_with(sim, made)))
	problem = Palisade.problem(sim, made)
	does = Approach.with_wall(sim, made) if doing != Doing.DRAWING else {}


# --- Drawing -----------------------------------------------------------------


## Puts the next corner here. At the last one again, as with a double click, or once it has come
## round or reached another wall, that is all of it.
func press(sim: Colony, cell: Vector2i) -> void:
	var to := snap(sim, cell)
	if not WorldMap.WHOLE.has_point(to):
		return
	if not corners.is_empty() and to == corners[-1]:
		if corners.size() > 1:
			doing = Doing.LOOKING
		return
	corners.append(to)
	if is_round() or corners.size() > 1 and Palisade.wall_at(sim, to, edits) != null:
		doing = Doing.LOOKING
	work_out(sim)


## Leaves it as it is, unless that is no more than a corner.
func stop() -> void:
	if corners.size() < 2:
		corners.clear()
	else:
		doing = Doing.LOOKING


## Goes on from the last corner.
func draw_on() -> void:
	if not is_round():
		doing = Doing.DRAWING


## Takes back the last corner. Returns false if there was none.
func back(sim: Colony) -> bool:
	if corners.is_empty():
		return false
	bulwarks.erase(corners.pop_back())
	doing = Doing.DRAWING
	work_out(sim)
	return true


# --- Changing it -------------------------------------------------------------


func take_corner(index: int) -> void:
	doing = Doing.MOVING
	moving = index
	_was = corners[index]
	_gates_were = gates.duplicate()
	_bulwarks_were = bulwarks.duplicate()


## Leaves the corner that was moving where it is now.
func set_corner() -> void:
	doing = Doing.LOOKING
	moving = -1


## Puts it back where it was.
func drop_corner() -> void:
	if doing != Doing.MOVING:
		return
	_set_at(moving, _was)
	gates = _gates_were
	bulwarks = _bulwarks_were
	set_corner()


func _set_at(index: int, to: Vector2i) -> void:
	var goes_round := is_round()
	corners[index] = to
	if goes_round and index == 0:
		corners[-1] = to


## Its bulwark goes with it, and gates keep their places along the stretches on each side.
func _put_corner(sim: Colony, index: int, to: Vector2i) -> void:
	if to == corners[index] or not WorldMap.WHOLE.has_point(to) or corners.has(to):
		return
	var line := corners.duplicate()
	line[index] = _was
	if is_round() and index == 0:
		line[-1] = _was
	var before := Palisade.pieces(line)
	_set_at(index, to)
	if _bulwarks_were.has(_was):
		bulwarks = _bulwarks_were.duplicate()
		bulwarks.erase(_was)
		bulwarks.append(to)
	var wall := Palisade.plan(sim, corners, [] as Array[Vector2i], bulwarks, edits)
	gates.clear()
	for gate in _gates_were:
		for piece in before:
			if piece.cell == gate:
				var from: Vector2i = line[piece.side]
				var along := WorldMap.distance(from, gate) / maxf(1.0, WorldMap.distance(from, line[piece.side + 1]))
				var spot := Palisade.gate_near(sim, wall, Vector2i(Vector2(corners[piece.side]).lerp(Vector2(corners[piece.side + 1]), along).round()), 4.0)
				if spot != Colony.NOWHERE:
					gates.append(spot)


## Puts a corner into a stretch. Returns which it is, or -1.
func add_corner(sim: Colony, cell: Vector2i) -> int:
	for piece in Palisade.pieces(corners):
		if piece.cell == cell and not corners.has(cell):
			corners.insert(piece.side + 1, cell)
			gates.erase(cell)
			work_out(sim)
			return piece.side + 1
	return -1


func remove_corner(sim: Colony, index: int) -> void:
	var goes_round := is_round()
	bulwarks.erase(corners[index])
	corners.remove_at(index)
	if goes_round and index == 0:
		corners[-1] = corners[0]
	if goes_round and corners.size() < 4:  # Two sides on top of each other are only one.
		corners.pop_back()
	if corners.size() < 2:
		clear()
	work_out(sim)


func turn_bulwark(sim: Colony, cell: Vector2i) -> void:
	if bulwarks.has(cell):
		bulwarks.erase(cell)
	else:
		bulwarks.append(cell)
	work_out(sim)


## Puts in a gate, or takes one out. If the wall shuts people in, it goes where they can get through.
## Returns what the player should know, or "".
func turn_gate(sim: Colony, cell: Vector2i) -> String:
	if gates.has(cell):
		gates.erase(cell)
	else:
		var spot := Palisade.gate_near(sim, made, cell)
		var through := Palisade.gate_through(sim, made, cell)
		if through != Colony.NOWHERE and (spot == Colony.NOWHERE or WorldMap.distance(through, cell) > WorldMap.distance(spot, cell)):
			gates.append(through)
			work_out(sim)
			return "A gate there would lead nowhere. This is the nearest place where people can get through." if WorldMap.distance(through, cell) > SNAPS * 2.0 else ""
		if spot == Colony.NOWHERE:
			return "There is no room for a gate so close to a corner, or so close to another gate."
		gates.append(spot)
	work_out(sim)
	return ""
