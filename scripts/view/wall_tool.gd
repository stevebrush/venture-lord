extends RefCounted
## Drawing a palisade: a click for each corner, until the player clicks the last one again, or
## the first one, or another wall. It only knows what is drawn, and changes nothing in the colony.

const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Forts := preload("res://scripts/sim/forts.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const SNAPS := 1.6  ## Cells. Closer than this to a corner or another wall, it means that.

var line: Array[Vector2i] = []  ## The corners so far.
var wall: Building = null  ## What is drawn, on to where the mouse is, or null before the first corner.
var problem := ""

var _seen := []


func clear() -> void:
	line.clear()
	wall = null
	problem = ""
	_seen = []


## Where someone means by pointing here.
func snap(sim: Colony, cell: Vector2i) -> Vector2i:
	if line.size() > 2 and WorldMap.distance(cell, line[0]) < SNAPS:
		return line[0]
	var best := cell
	var least := SNAPS
	for each in Palisade.standing(sim):
		for post in each.posts:
			if WorldMap.distance(post, cell) < least:
				least = WorldMap.distance(post, cell)
				best = post
	return best


## Puts a corner here. Returns whether the wall is finished: at the corner before, for
## a double click, or once it has come round or reached another wall.
func press(sim: Colony, cell: Vector2i) -> bool:
	var to := snap(sim, cell)
	var is_last := not line.is_empty() and to == line[-1]
	var is_done := is_last and line.size() > 1 or line.size() > 2 and to == line[0] or not line.is_empty() and not is_last and Palisade.wall_at(sim, to) != null
	if not is_last:
		line.append(to)
	draw(sim, to)
	if is_done and problem != "" and not is_last:  # It can't go that way, but the rest of it may.
		line.pop_back()
	return is_done


## Takes back the last corner. Returns false if there was none.
func back() -> bool:
	_seen = []
	if line.is_empty():
		return false
	line.pop_back()
	if line.is_empty():
		wall = null
	return true


## Works out the wall as far as the mouse, if anything has changed.
func draw(sim: Colony, cell: Vector2i) -> void:
	var to := snap(sim, cell)
	var seen := [to, line.size(), sim.revision]
	if line.is_empty() or seen == _seen:
		return
	_seen = seen
	var corners := line.duplicate()
	if to != corners[-1]:
		corners.append(to)
	wall = Palisade.plan(sim, corners)
	wall.id = Building.PLANNED
	problem = Palisade.problem(sim, wall)


## The wall itself, and the ground that it would help to shut in.
static func ground(sim: Colony, made: Building) -> Array[Vector2i]:
	var cells: Array[Vector2i] = made.posts + made.gates
	for yard in yards_of(sim, made):
		cells.append_array(yard.cells)
	return cells


## The yards that a wall is part of, standing or only drawn.
static func yards_of(sim: Colony, made: Building) -> Array[Forts.Yard]:
	var land := Forts.lay_with(sim, made)
	var found: Array[Forts.Yard] = []
	for id in land.yards:
		if (made.posts + made.gates).any(func(cell: Vector2i) -> bool: return land.yards[id].posts.has(cell)):
			found.append(land.yards[id])
	return found
