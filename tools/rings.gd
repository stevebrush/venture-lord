extends RefCounted
## Finds somewhere that a palisade can go, for tests and tools, where nobody can draw one.

const Colony := preload("res://scripts/sim/colony.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")


## An area with the camp in it that a palisade can go round, or one with no size if there is none.
static func round_the_camp(sim: Colony, largest := 20) -> Rect2i:
	var camp := sim.map.start
	for size in range(largest, 7, -2):
		for across in range(1, size - 1, 2):
			for down in range(1, size - 1, 2):
				var ring := Rect2i(camp - Vector2i(across, down), Vector2i.ONE * size)
				if Palisade.problem(sim, ring) == "":
					return ring
	return Rect2i()
