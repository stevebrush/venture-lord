extends RefCounted
## What the walls shut in. Any walls will do, whoever built them and whenever, as long as they
## join up with each other or with water or a bluff, and leave no gap: whatever nobody could
## walk to from the neighbors' town, with the gates shut, is inside. There can be several such
## yards, and one inside another, to fall back to. See palisade.gd for the walls themselves.

const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const OUTSIDE := 0
const NOT_GROUND := -1  ## A wall, water or a bluff, or a scrap of land too small to matter.
const ROUND: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1),
]


## Ground with a wall all round it.
class Yard:
	var id := 0
	var parent := OUTSIDE  ## What is beyond its wall: open country, or another yard.
	var depth := 1  ## How many walls there are between it and open country.
	var cells: Array[Vector2i] = []
	## Each post and gate between what is in it, other yards too, and whatever is not, with a cell just inside it and one just outside.
	var posts: Dictionary[Vector2i, Array] = {}
	var gates: Array[Vector2i] = []


## How it all lies. Buildings make no difference to it: only walls do.
class Lay:
	var region := PackedInt32Array()  ## For each cell, the yard it is in, OUTSIDE or NOT_GROUND.
	var yards: Dictionary[int, Yard] = {}
	var is_too_big := false  ## Whether something was shut in that is more country than fort.
	var cut_off: Dictionary[int, int] = {}  ## Which cells nobody can walk to from the town, though they are open country, by index. Those that people can walk between have the same number.

	func yard_at(cell: Vector2i) -> int:
		return maxi(OUTSIDE, region[WorldMap.index_of(cell)]) if WorldMap.WHOLE.has_point(cell) else OUTSIDE

	## Whether a cell is in this yard, or in another inside it.
	func holds(yard: int, cell: Vector2i) -> bool:
		var there := yard_at(cell)
		while there != OUTSIDE and there != yard:
			there = yards[there].parent
		return there != OUTSIDE

	## The yard farthest in from this one, which is itself if there is no other.
	func heart(yard: int) -> int:
		var best := yard
		for id in yards:
			if yards[id].depth > yards[best].depth and yards[id].cells.size() < yards[best].cells.size() and holds(yard, yards[id].cells[0]):
				best = id
		return best


## How it lies now. It is worked out again only when a wall or gate has changed.
static func lay(sim: Colony) -> Lay:
	if sim.war.lay == null:
		sim.war.lay = _work_out(sim, _parts(Palisade.standing(sim), false))
	return sim.war.lay


## How it would lie once this was up too, and whatever has been begun. `made` can be null.
static func lay_with(sim: Colony, made: Building) -> Lay:
	var walls := Palisade.standing(sim).filter(func(each: Building) -> bool: return not each.dismantling and (made == null or each.id != made.edits))
	if made != null and not walls.has(made):
		walls.append(made)
	var known := ""
	for wall in walls:
		known += "%s%s%d;" % [wall.corners, wall.gates, wall.posts.size()]
	if sim.war.ahead == null or sim.war.ahead_for != known:
		sim.war.ahead = _work_out(sim, _parts(walls, true))
		sim.war.ahead_for = known
	return sim.war.ahead


## Each cell of these walls, and whether it is a gate: as they are meant to be, or as far as they are up.
static func _parts(walls: Array[Building], is_ahead: bool) -> Dictionary[Vector2i, bool]:
	var found: Dictionary[Vector2i, bool] = {}
	for wall in walls:
		for cell: Vector2i in Palisade.cells(wall) if is_ahead else wall.up.keys():
			found[cell] = wall.gates.has(cell) if is_ahead else Palisade.is_up(wall, cell, Palisade.Part.GATE)
	return found


static func yard_at(sim: Colony, cell: Vector2i) -> int:
	return lay(sim).yard_at(cell) if sim.war.is_on else OUTSIDE


## The outermost yard that people live in, or OUTSIDE while there is none.
static func camp(sim: Colony) -> int:
	var land := lay(sim)
	if land.yards.is_empty():
		return OUTSIDE
	var most := 0
	var best := land.yard_at(Tasks.gathering_cell(sim))
	if best == OUTSIDE:  # The landing place needn't be inside.
		for each in sim.buildings:
			var worth := int(each.done) * (int(each.def()["homes"]) + int(each.is_food_store()) * 30)
			if worth > most and land.yard_at(each.cell) != OUTSIDE:
				most = worth
				best = land.yard_at(each.cell)
	while best != OUTSIDE and land.yards[best].parent != OUTSIDE:
		best = land.yards[best].parent
	return best


static func buildings_in(sim: Colony, land: Lay) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return not Palisade.is_part(each) and land.yard_at(each.cell) != OUTSIDE)


## Ground in a yard, and any inside it, that people can stand on.
static func ground(sim: Colony, yard: int) -> Array[Vector2i]:
	return lay(sim).yards[yard].cells.filter(func(cell: Vector2i) -> bool: return sim.map.is_walkable(cell))


## `walls` says of each cell of any wall whether it is a gate.
static func _work_out(sim: Colony, walls: Dictionary[Vector2i, bool]) -> Lay:
	var land := Lay.new()
	var count := WorldMap.SIZE * WorldMap.SIZE
	land.region.resize(count)
	var blocked: Array[Vector2i] = []
	blocked.assign(walls.keys())
	var gates: Dictionary[Vector2i, bool] = {}
	for cell in walls:
		if walls[cell]:
			gates[cell] = true
	if blocked.is_empty():
		return land
	var ground := sim.map.ground_regions([] as Array[Vector2i])
	var parts := sim.map.ground_regions(blocked)
	var home := ground[WorldMap.index_of(Tasks.gathering_cell(sim))]
	var sizes: Dictionary[int, int] = {}
	for i in count:
		if ground[i] == home and parts[i] >= 0:
			sizes[parts[i]] = sizes.get(parts[i], 0) + 1
	var beyond := parts[WorldMap.index_of(sim.map.town)]
	if not sizes.has(beyond):  # The town is across the water.
		beyond = -1
		for part in sizes:
			if beyond < 0 or sizes[part] > sizes[beyond]:
				beyond = part
	var facing := _wall_facing_out(parts, blocked, sizes, beyond)
	var camp := parts[WorldMap.index_of(Tasks.gathering_cell(sim))]
	var scraps := _scraps(sim, parts, sizes)
	var ids: Dictionary[int, int] = {}
	for i in count:
		var part := parts[i]
		if part < 0:
			land.region[i] = NOT_GROUND
		elif part == beyond or not sizes.has(part):
			land.region[i] = OUTSIDE
		elif sizes[part] > W.YARD_MOST:
			land.region[i] = OUTSIDE
			land.is_too_big = true
			land.cut_off[i] = part + 1
		elif sizes[part] < W.YARD_LEAST:
			land.region[i] = NOT_GROUND
		elif scraps.has(part) or part != camp and facing.get(part, 0) ** 2 < sizes[part]:
			land.region[i] = OUTSIDE
			land.cut_off[i] = part + 1
		else:
			if not ids.has(part):
				ids[part] = ids.size() + 1
				land.yards[ids[part]] = Yard.new()
				land.yards[ids[part]].id = ids[part]
			land.region[i] = ids[part]
			land.yards[ids[part]].cells.append(Vector2i(i % WorldMap.SIZE, i / WorldMap.SIZE))
	_nest(land, blocked)
	_join_keeps(land, gates.keys())
	for cell in blocked:
		var beside := _beside(land, cell)
		for id in land.yards:
			var inner := beside.keys().filter(func(there: int) -> bool: return there != OUTSIDE and _is_in(land, there, id))
			var outer := beside.keys().filter(func(there: int) -> bool: return there == OUTSIDE or there != id and _is_in(land, id, there))
			if not inner.is_empty() and not outer.is_empty():
				land.yards[id].posts[cell] = [beside[inner[0]], beside[OUTSIDE if outer.has(OUTSIDE) else outer[0]]]
				if gates.has(cell):
					land.yards[id].gates.append(cell)
	return land


## Bits of bank between a wall and the water, with nothing on them. They are no fort.
static func _scraps(sim: Colony, parts: PackedInt32Array, sizes: Dictionary[int, int]) -> Dictionary[int, bool]:
	var used: Dictionary[int, bool] = {parts[WorldMap.index_of(Tasks.gathering_cell(sim))]: true}
	for each in sim.buildings:
		if not Palisade.is_part(each):
			for cell in WorldMap.cells_in(each.rect()):
				if WorldMap.WHOLE.has_point(cell):
					used[parts[WorldMap.index_of(cell)]] = true
	var found: Dictionary[int, bool] = {}
	for i in parts.size():
		var part := parts[i]
		if part < 0 or found.has(part) or used.has(part) or sizes.get(part, W.SCRAP) >= W.SCRAP:
			continue
		var cell := Vector2i(i % WorldMap.SIZE, i / WorldMap.SIZE)
		for step in WorldMap.ORTHOGONAL:
			if WorldMap.WHOLE.has_point(cell + step) and sim.map.is_water(cell + step):
				found[part] = true
	return found


## How much wall each part of the land has against larger ones. A yard has a good deal for its size.
## Open country has next to none, though a wall may cut it off, such as the rest of the island at
## Jamestown when one goes round the camp and stops the way in at the neck.
static func _wall_facing_out(parts: PackedInt32Array, blocked: Array[Vector2i], sizes: Dictionary[int, int], beyond: int) -> Dictionary[int, int]:
	var found: Dictionary[int, int] = {}
	for cell in blocked:
		var beside: Dictionary[int, bool] = {}
		for step in ROUND:
			if WorldMap.WHOLE.has_point(cell + step) and sizes.has(parts[WorldMap.index_of(cell + step)]):
				beside[parts[WorldMap.index_of(cell + step)]] = true
		for part in beside:
			if beside.keys().any(func(other: int) -> bool: return other == beyond or sizes[other] > sizes[part]):
				found[part] = found.get(part, 0) + 1
	return found


## Whether one yard is the other, or somewhere inside it.
static func _is_in(land: Lay, yard: int, around: int) -> bool:
	var at := yard
	while at != OUTSIDE and at != around:
		at = land.yards[at].parent
	return at == around


## A yard that has a gate into a larger one beside it is the last place to fall back to there,
## though part of its own wall may face open country. So the larger one's wall goes round both.
static func _join_keeps(land: Lay, gates: Array) -> void:
	var best: Dictionary[int, int] = {}
	for gate: Vector2i in gates:
		var beside := _beside(land, gate)
		for id in beside:
			for other in beside:
				if id == other or id == OUTSIDE or other == OUTSIDE or land.yards[id].parent != land.yards[other].parent:
					continue
				if _is_larger(land, other, id) and (not best.has(id) or _is_larger(land, other, best[id])):
					best[id] = other
	for id in best:
		land.yards[id].parent = best[id]
	for id in land.yards:
		land.yards[id].depth = 1
		var at := land.yards[id].parent
		while at != OUTSIDE:
			land.yards[id].depth += 1
			at = land.yards[at].parent


static func _is_larger(land: Lay, one: int, other: int) -> bool:
	var sizes := [land.yards[one].cells.size(), land.yards[other].cells.size()]
	return sizes[0] > sizes[1] or sizes[0] == sizes[1] and one < other


## The yards on either side of a post, each with the cell there that is closest to it.
static func _beside(land: Lay, cell: Vector2i) -> Dictionary[int, Vector2i]:
	var found: Dictionary[int, Vector2i] = {}
	for step in ROUND:
		if WorldMap.WHOLE.has_point(cell + step):
			var there := land.region[WorldMap.index_of(cell + step)]
			if there != NOT_GROUND and not found.has(there):
				found[there] = cell + step
	return found


## Works out which yard is inside which, from the open country inward.
static func _nest(land: Lay, blocked: Array[Vector2i]) -> void:
	var next: Array[int] = [OUTSIDE]
	var known: Dictionary[int, bool] = {OUTSIDE: true}
	while not next.is_empty():
		var from: int = next.pop_front()
		for cell in blocked:
			var beside := _beside(land, cell)
			if not beside.has(from):
				continue
			for id in beside:
				if not known.has(id):
					known[id] = true
					land.yards[id].parent = from
					land.yards[id].depth = 1 if from == OUTSIDE else land.yards[from].depth + 1
					next.append(id)
