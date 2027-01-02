extends RefCounted
## On trial, where people choose their own work: the walk between a building and those that it is there for, along the way that people
## would really take. A workshop's and a watch house's people set out from there at the start of a shift, and walking uses it up. The sick
## walk the other way, from their beds to a sick tent. Cooks go from their fire to the closest food, lumber and water. It only asks, and changes nothing.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Camp := preload("res://scripts/sim/camp.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Staff := preload("res://scripts/sim/staff.gd")

const SICK_NEAR := 2.0  ## Days that the sick may take with nothing wrong, and B.WARD_FAR is too many.
const COOKS := Vector2(0.4, 0.8)  ## Days for the two limits of a cook's walk: about 5 cells, and 10, by when each cook feeds half as many.
const COOKING: Array[String] = [Defs.COOK_FIRE, Defs.KITCHEN]
const AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]


static func has_any(sim: Colony, kind: String) -> bool:
	return sim.picks_work and (kind in Defs.WARDS or kind in COOKING or kind in [Defs.WORKSHOP, Defs.WATCH_HOUSE])


## Days from which a walk is a drawback, and from which it is too long.
static func limits(kind: String) -> Vector2:
	if kind in COOKING:
		return COOKS
	return Vector2(SICK_NEAR, B.WARD_FAR) if kind in Defs.WARDS else Vector2(Staff.NEAR, Staff.TOO_FAR)


## Where they go from it, or come to it from, what is still being built included. Of two alike, each building has to do with the closer one.
static func _ends(sim: Colony, place: Building) -> Array[Rect2i]:
	if place.kind in COOKING:
		return Kitchens.fetches_from(sim, place)
	var found: Array[Rect2i] = []
	if place.kind not in Defs.WARDS:
		for each in Staff.will_serve(sim, place):
			if each.kind != Defs.PALISADE:  # It goes all round, so there is no one way to it.
				found.append(each.rect())
		return found
	for home in sim.buildings:
		if home.kind in Defs.SHARED_HOMES and not home.dismantling and not home.is_ruin():
			found.append(home.rect())
	for tent: Vector2i in Camp.tents(sim):  # They stand together.
		found.append(Rect2i(tent, Vector2i.ONE))
		break
	var others := Needs.open_wards(sim).filter(func(each: Building) -> bool: return each.id != place.id)
	if not place.done:
		others.append_array(Staff.rising(sim, place, Defs.WARDS))
	var closest := found.filter(func(home: Rect2i) -> bool:
		return not others.any(func(other: Building) -> bool: return _gap(home, other) < _gap(home, place))
	)
	return found if closest.is_empty() else closest  # It takes the sick from anywhere once the closer ones are full.


static func _gap(rect: Rect2i, place: Building) -> float:
	return (Vector2(rect.position) + Vector2(rect.size - Vector2i.ONE) / 2.0).distance_to(place.middle())


## The same for a building that isn't finished, by the roads that are only planned too, as they may well be there by then.
static func planned(sim: Colony, place: Building) -> Dictionary:
	return sim.map.as_if_laid(func() -> Dictionary: return of(sim, place), true)


## All the walks, which run together where they can. "days" has how far each cell on them is from the place, "ways" which way people
## head there, and "trips" the days to each building, or -1 if nobody can get there.
static func of(sim: Colony, place: Building) -> Dictionary:
	var days: Dictionary[Vector2i, float] = {}
	var ways: Dictionary[Vector2i, Vector2] = {}
	var trips: Array[float] = []
	var rect := place.rect()
	var doors := sim.map.cells_beside(rect)
	var is_ward := place.kind in Defs.WARDS
	var slower := 100.0 / B.SICK_WALKS if is_ward else 1.0
	var ends := _ends(sim, place)
	ends.sort_custom(func(a: Rect2i, b: Rect2i) -> bool:
		var gaps := [_gap(a, place), _gap(b, place)]
		return gaps[0] < gaps[1] or gaps[0] == gaps[1] and (a.position.y * 1000 + a.position.x) < (b.position.y * 1000 + b.position.x)
	)
	for end in ends:
		var beside: Array[Vector2i] = sim.map.cells_beside(end)
		var from := _closest(beside, place.middle())
		var door := _closest(doors, Vector2(from))
		if beside.is_empty() or doors.is_empty() or not sim.map.reachable(from, door):
			trips.append(-1.0)
			continue
		# From the far end to where it comes upon a walk that is there already.
		var steps: Array[Vector2i] = [from]
		steps.append_array(sim.map.find_path(from, door))
		var fresh: Array[Vector2i] = []
		var joins := door
		for step in steps:
			if rect.has_point(step):  # It only isn't in the way yet.
				continue
			var near := _walked_near(days, step)
			if near != Colony.NOWHERE:
				joins = near
				if near != step:
					fresh.append(step)
				break
			fresh.append(step)
		var at := joins if days.has(joins) else Colony.NOWHERE
		var far: float = days.get(joins, 0.0)
		for i in range(fresh.size() - 1, -1, -1):
			var step := fresh[i]
			if at != Colony.NOWHERE:
				far += Exploring.days_along(sim, [at, step] as Array[Vector2i]) * slower
			var onward := Vector2(step - at) if at != Colony.NOWHERE else Vector2(fresh[i - 1] - step) if i > 0 else Vector2(step) - place.middle()
			days[step] = far
			ways[step] = (-onward if is_ward else onward).normalized()
			at = step
		trips.append(days.get(from, far))
	return {"days": days, "ways": ways, "trips": trips}


static func _closest(cells: Array[Vector2i], to: Vector2) -> Vector2i:
	var best := Colony.NOWHERE
	for cell in cells:
		if best == Colony.NOWHERE or Vector2(cell).distance_squared_to(to) < Vector2(best).distance_squared_to(to):
			best = cell
	return best


## The cell itself or one beside it that a walk goes through already, so that two never run side by side.
static func _walked_near(days: Dictionary[Vector2i, float], cell: Vector2i) -> Vector2i:
	if days.has(cell):
		return cell
	for way in AROUND:
		if days.has(cell + way):
			return cell + way
	return Colony.NOWHERE


## How long the walks are: "average" days, how many are "far", or too long, and how many there are in "all".
static func sum_up(trips: Array[float], kind: String) -> Dictionary:
	var total := 0.0
	var far := 0
	var count := 0
	for trip in trips:
		far += int(trip < 0.0 or trip > limits(kind).y)
		if trip >= 0.0:
			total += trip
			count += 1
	return {"average": total / maxi(1, count), "far": far, "all": trips.size()}
