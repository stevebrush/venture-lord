extends RefCounted
## Finds somewhere that a palisade can go, for tests and tools, where nobody can draw one.

const Approach := preload("res://scripts/sim/approach.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const FAR := 1400  ## Cells, more than any wall would have in it.
const ROOM := 150  ## Cells inside, for a bunkhouse or two and the stores.

## A palisade with the camp in it, as large as it can be, with a bulwark at each corner and a gate
## or two, or null if there is nowhere for one. It is a square, or as much of one as is on dry
## land, down to the water at both ends. Trees that stand in its way are cut down for it.
static func round_the_camp(sim: Colony, largest := 20) -> Building:
	for size in range(largest, 7, -2):
		var made := _round_it(sim, Vector2i.ONE * size, 2)
		if made != null:
			return made
	return null


## The shortest that keeps the camp and some ground round it safe, going round what has been built.
static func round_the_town(sim: Colony) -> Building:
	var camp := sim.map.start
	var found: Array[Array] = []
	for wide in range(12, 37, 6):
		for deep in range(12, 37, 6):
			for across in range(1, wide - 1, 5):
				for down in range(1, deep - 1, 5):
					for line in _on_land(sim, corners(Rect2i(camp - Vector2i(across, down), Vector2i(wide, deep)))):
						found.append(line)
	found.sort_custom(func(a: Array, b: Array) -> bool: return _length(a) < _length(b))
	for line in found:
		if _is_clear(sim, line) and _shut_in(sim, line, camp) >= ROOM:
			var made := _if_it_will_do(sim, line, true)
			if made != null:
				return made
	return null


static func _round_it(sim: Colony, size: Vector2i, step: int) -> Building:
	var camp := sim.map.start
	for across in range(1, size.x - 1, step):
		for i in range(1, size.y - 1, step):
			# As far inland as it goes first, and not a strip along the shore.
			var down := size.y - 1 - i if sim.map.inland() == Vector2i.UP else i
			var lines := _on_land(sim, corners(Rect2i(camp - Vector2i(across, down), size)))
			if sim.map.inland() == Vector2i.UP and not lines.is_empty() and lines[0].size() > 4:
				continue  # An end that catches on a bit of the bank would want more men than there are guns.
			if lines.size() == 1 and _is_clear(sim, lines[0]):
				var made := _if_it_will_do(sim, lines[0])
				if made != null:
					return made
	return null


## With gates and bulwarks, or null if it can't stand there or the camp isn't in it.
static func _if_it_will_do(sim: Colony, line: Array[Vector2i], in_each_side := false) -> Building:
	var made := with_gates(sim, line, in_each_side)
	if Palisade.problem(sim, made) != "" or not Approach.lay_with(sim, made).is_behind(sim.map.start):
		return null
	clear(sim, made)
	return made if Palisade.problem(sim, made) == "" else null


## The parts of a ring that aren't in the water, each from one shore to another, the longest first. Any one
## of them may be enough.
static func _on_land(sim: Colony, ring: Array[Vector2i]) -> Array[Array]:
	var line := Palisade.pieces(ring).map(func(piece: Palisade.Piece) -> Vector2i: return piece.cell)
	if not line.all(sim.map.in_bounds):
		return []
	var parts: Array[Array] = []
	if not line.any(sim.map.is_water):
		parts.append(ring)
		return parts
	for first in line.size():
		if sim.map.is_water(line[first]) or not sim.map.is_water(line[first - 1]):
			continue
		var found: Array[Vector2i] = []
		var last := Colony.NOWHERE
		for i in line.size():
			var cell: Vector2i = line[(first + i) % line.size()]
			if sim.map.is_water(cell):
				break
			if i == 0 or ring.has(cell):
				found.append(cell)
			last = cell
		if found[-1] != last:
			found.append(last)
		if found.size() > 1:
			parts.append(found)
	parts.sort_custom(func(a: Array, b: Array) -> bool: return _length(a) > _length(b))
	return parts


## How many cells anyone could walk to from the camp without crossing it, or 0 if they could get right
## away. Quick to find out, where asking what raiders could walk to is not.
static func _shut_in(sim: Colony, line: Array[Vector2i], camp: Vector2i) -> int:
	var seen := {}
	for piece in Palisade.pieces(line):
		seen[piece.cell] = true
	if seen.has(camp):
		return 0
	seen[camp] = true
	var next: Array[Vector2i] = [camp]
	var i := 0
	while i < next.size():
		if i > FAR:
			return 0
		for step in WorldMap.ORTHOGONAL:
			var cell := next[i] + step
			if not seen.has(cell) and sim.map.in_bounds(cell) and sim.map.is_walkable(cell):
				seen[cell] = true
				next.append(cell)
		i += 1
	return next.size()


static func _length(line: Array) -> float:
	var total := 0.0
	for i in line.size() - 1:
		total += WorldMap.distance(line[i], line[i + 1])
	return total


## A wall through these corners, with a bulwark at each, and a gate in the middle of every other side, or of
## each, so that nobody has far to go round.
static func with_gates(sim: Colony, line: Array[Vector2i], in_each_side := false) -> Building:
	var made := Palisade.plan(sim, line, [] as Array[Vector2i], line)
	var gates: Array[Vector2i] = []
	for i in range(0, line.size() - 1, 1 if in_each_side else 2):
		var gate := Palisade.gate_near(sim, made, (line[i] + line[i + 1]) / 2, 6.0)
		if gate != Colony.NOWHERE:
			gates.append(gate)
	return Palisade.plan(sim, line, gates, line)


## Cuts down whatever trees are in the way.
static func clear(sim: Colony, made: Building) -> void:
	for cell in Palisade.cells(made):
		if sim.map.trees.has(cell):
			sim.map.fell_tree(cell)


## The corners of a wall right round the edge of an area.
static func corners(ring: Rect2i) -> Array[Vector2i]:
	var low := ring.position
	var high := ring.end - Vector2i.ONE
	return [low, Vector2i(high.x, low.y), high, Vector2i(low.x, high.y), low] as Array[Vector2i]


## Quick to find out, where the rest is not.
static func _is_clear(sim: Colony, line: Array[Vector2i]) -> bool:
	return Palisade.pieces(line).all(func(piece: Palisade.Piece) -> bool:
		return sim.map.in_bounds(piece.cell) and sim.map.is_explored(piece.cell) and sim.building_at(piece.cell) == null and not sim.map.is_water(piece.cell)
	)
