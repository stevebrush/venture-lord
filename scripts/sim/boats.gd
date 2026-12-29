extends RefCounted
## The shallop: an open boat with oars and a sail, brought from England in pieces and put
## together on the shore. There is one, and it is the only way along the shore or up the
## river, so only one party can be out that way at a time. Where the colony lies on a great
## river, parties go to trade in it too, as the neighbors' town is not far from the bank.
##
## On the water a party has no paths of its own to walk. Everyone is where the boat is, and
## Expedition.front is the next cell of the leg that it is making for.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const GOALS: Array[Expedition.Goal] = [
	Expedition.Goal.LEFT, Expedition.Goal.RIGHT, Expedition.Goal.RIVER, Expedition.Goal.UP_RIVER,
]
const ALONG_SHORE := 6  ## Cells between the places it makes for on its way.
const OFF_SHORE := 2  ## Cells it keeps out from the land.
const MOORED_ASIDE: Array[int] = [3, 4, 5, -3, -4, -5, 2, -2, 0]  ## Along the shore from the landing place.
const MOORED_WITHIN := 10
const BANK_REACH := 9


## Whether parties go that way by water.
static func goes(sim: Colony, goal: Expedition.Goal) -> bool:
	return goal in GOALS or (goal == Expedition.Goal.TOWN and sim.map.upstream != Vector2i.ZERO)


## Whether there is a boat, put together, that nobody has taken.
static func is_free(sim: Colony) -> bool:
	return is_ready(sim) and party_in_it(sim) == null


## Whether there is any use for one. Where people choose their own work, nobody goes along the shore.
static func is_needed(sim: Colony) -> bool:
	return not sim.picks_work or sim.map.upstream != Vector2i.ZERO


static func is_ready(sim: Colony) -> bool:
	return is_needed(sim) and sim.boat_from >= 0 and sim.day() >= sim.boat_from


static func party_in_it(sim: Colony) -> Expedition:
	for party in sim.parties:
		if party.by_boat:
			return party
	return null


## Whether someone has gone off on the water, and is nowhere that people can walk.
static func is_afloat(sim: Colony, settler: Settler) -> bool:
	var party := party_in_it(sim) if settler.site < 0 else null
	return party != null and party.is_out() and party.site() == settler.site


## Why nobody can take it now, or "" if they can.
static func problem(sim: Colony) -> String:
	if sim.boat_from < 0:
		return "The shallop is lost. The next ship from England will bring another."
	if not is_ready(sim):
		return "The shallop is still being put together."
	if party_in_it(sim) != null:
		return "The shallop is out with another party."
	return ""


## Once a day.
static func new_day(sim: Colony) -> void:
	if sim.day() == sim.boat_from and is_needed(sim):
		sim.tell({"kind": "boat"})


## A ship from England has another in its hold, if the last was lost.
static func replace(sim: Colony) -> void:
	if sim.boat_from < 0:
		sim.boat_from = sim.day() + B.BOAT_BUILT


## Where it lies: in the water beside the landing place.
static func mooring(sim: Colony) -> Vector2i:
	var map := sim.map
	for aside in MOORED_ASIDE:
		var cell := map.water_out_from(map.landing + map.leftward() * aside)
		if map.in_bounds(cell) and WorldMap.distance(cell, map.landing) <= MOORED_WITHIN:
			var out := cell + map.seaward  # Clear of the sand, if there is water enough.
			return out if map.in_bounds(out) and map.is_water(out) else cell
	return map.water_out_from(map.landing)


## The dry ground beside it, where people get in and out.
static func bank(sim: Colony) -> Vector2i:
	var from := mooring(sim)
	var best := Tasks.gathering_cell(sim)
	var best_gap := INF
	for cell in WorldMap.cells_in(Rect2i(from, Vector2i.ONE).grow(BANK_REACH)):
		if sim.map.is_walkable(cell) and not sim.map.is_water(cell) and sim.map.reachable(sim.map.start, cell):
			var gap := WorldMap.distance(cell, from)
			if gap < best_gap:
				best = cell
				best_gap = gap
	return best


## The whole way out by water, or empty if there is none.
static func way_to(sim: Colony, goal: Expedition.Goal) -> Array[Vector2i]:
	var route: Array[Vector2i] = []
	if goes(sim, goal):
		var stops: Array[Vector2i] = []
		match goal:
			Expedition.Goal.TOWN:
				stops = _to_town(sim)
			Expedition.Goal.RIVER:
				stops = _up_river(sim)
			_:
				stops = _along_shore(sim, goal)
		var at := mooring(sim)
		for stop in stops:
			var next := sim.map.find_water_path(at, stop)
			if not next.is_empty():
				route.append_array(next)
				at = stop
	return route


static func _up_river(sim: Colony) -> Array[Vector2i]:
	var stops: Array[Vector2i] = []
	for i in range(0, sim.map.course.size(), ALONG_SHORE):
		stops.append(sim.map.course[i])
	if not sim.map.course.is_empty():
		stops.append(sim.map.course.back())
	return stops


## Along the shore to where the town comes closest to it.
static func _to_town(sim: Colony) -> Array[Vector2i]:
	var map := sim.map
	var by_town := map.water_out_from(map.town)
	var is_left := _step_along(by_town - map.landing, map.leftward()) > 0
	var way := map.leftward() * (1 if is_left else -1)
	var far := _step_along(by_town - map.landing, way)
	var stops := _along_shore(sim, Expedition.Goal.LEFT if is_left else Expedition.Goal.RIGHT)
	stops = stops.filter(func(stop: Vector2i) -> bool: return _step_along(stop - map.landing, way) < far)
	stops.append(by_town)
	return stops


static func _step_along(gap: Vector2i, way: Vector2i) -> int:
	return gap.x * way.x + gap.y * way.y


static func _along_shore(sim: Colony, goal: Expedition.Goal) -> Array[Vector2i]:
	var map := sim.map
	var way := map.leftward() * (1 if goal == Expedition.Goal.LEFT else -1)
	var stops: Array[Vector2i] = []
	for far in range(ALONG_SHORE, WorldMap.SIZE, ALONG_SHORE):
		if not map.in_bounds(map.landing + way * far):
			break
		var spot := map.water_out_from(map.landing + way * far)
		if not map.in_bounds(spot):  # The land has ended.
			break
		for i in OFF_SHORE:
			if map.in_bounds(spot + map.seaward) and map.is_water(spot + map.seaward):
				spot += map.seaward
		stops.append(spot)
	return stops


## Days on the water along a route, one way.
static func days_along(sim: Colony, route: Array[Vector2i]) -> float:
	var effort := 0.0
	var at := route[0] if not route.is_empty() else Vector2i.ZERO
	for cell in route:
		effort += sim.map.row_cost(cell) * Vector2(cell - at).length()
		at = cell
	return effort / B.BOAT_SPEED / B.TICKS_PER_DAY


## Everyone gets in.
static func board(sim: Colony, people: Array[Settler]) -> void:
	_put(people, Vector2(mooring(sim)))


## Everyone gets back in where it lies.
static func board_again(party: Expedition, people: Array[Settler]) -> void:
	if not party.leg.is_empty():
		_put(people, Vector2(party.leg.back()))


## Everyone gets out, back at the landing place.
static func go_ashore(sim: Colony, people: Array[Settler]) -> void:
	var spots := Tasks.cells_around(sim, Rect2i(bank(sim), Vector2i.ONE), people.size())
	for i in people.size():
		people[i].pos = Vector2(spots[i % spots.size()])


## One tick on the water. Returns true once they are at the end of the leg.
static func row(sim: Colony, party: Expedition, people: Array[Settler]) -> bool:
	var pos := people[0].pos
	var effort := B.BOAT_SPEED
	while effort > 0.0 and party.front < party.leg.size():
		var next := Vector2(party.leg[party.front])
		var cost := sim.map.row_cost(party.leg[party.front])
		var gap := pos.distance_to(next)
		if gap * cost > effort:
			pos = pos.move_toward(next, effort / cost)
			break
		pos = next
		party.front += 1
		effort -= gap * cost
	_put(people, pos)
	if party.front < party.leg.size():
		return false
	party.front = maxi(0, party.leg.size() - 1)
	return true


static func _put(people: Array[Settler], pos: Vector2) -> void:
	for settler in people:
		settler.pos = pos
		settler.path.clear()
		settler.task = Settler.Task.MARCH
