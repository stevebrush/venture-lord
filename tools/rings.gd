extends RefCounted
## Finds somewhere that a palisade can go, for tests and tools, where nobody can draw one.

const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")


## A square palisade with the camp in it, as large as it can be, or null if there is nowhere for one.
static func round_the_camp(sim: Colony, largest := 20) -> Building:
	var camp := sim.map.start
	for size in range(largest, 7, -2):
		for across in range(1, size - 1, 2):
			for down in range(1, size - 1, 2):
				var line := corners(Rect2i(camp - Vector2i(across, down), Vector2i.ONE * size))
				if not _is_clear(sim, line):
					continue
				var made := Palisade.plan(sim, line)
				if Palisade.problem(sim, made) == "":
					return made
	return null


## The corners of a wall right round the edge of an area.
static func corners(ring: Rect2i) -> Array[Vector2i]:
	var low := ring.position
	var high := ring.end - Vector2i.ONE
	return [low, Vector2i(high.x, low.y), high, Vector2i(low.x, high.y), low] as Array[Vector2i]


## Quick to find out, where the rest is not.
static func _is_clear(sim: Colony, line: Array[Vector2i]) -> bool:
	return Palisade.pieces(line).all(func(piece: Palisade.Piece) -> bool:
		return sim.map.in_bounds(piece.cell) and sim.map.is_explored(piece.cell) and sim.building_at(piece.cell) == null
	)
