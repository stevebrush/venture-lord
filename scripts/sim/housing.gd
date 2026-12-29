extends RefCounted
## Who lives in which bunkhouse or house.

const Homesteads := preload("res://scripts/sim/homesteads.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")


## How many people the finished bunkhouses and houses have beds for.
static func homes(sim: Colony) -> int:
	var total := 0
	for building in sim.buildings:
		total += building.homes()
	return total


## Finds everyone a home. Those with work near a house go into it first, and whoever has none
## there makes way. Then come the other couples, who always stay together. Whoever is left goes where there
## is room, the unhappiest first. People move by themselves, and stay unless they can live
## closer to their work, get off the marsh, or get out of a bunkhouse into a house.
static func house_people(sim: Colony) -> void:
	var in_cabins := _fill_cabins(sim)
	var room: Dictionary[int, int] = {}
	for building in sim.buildings:
		if building.homes() > 0 and building.kind != Defs.HOMESTEAD and not building.has_cabin():  # Those have their own. See homesteads.gd.
			room[building.id] = building.homes()
	for settler in sim.settlers:
		if in_cabins.has(settler.id):
			continue
		if room.has(settler.home):
			room[settler.home] -= 1
		elif not Homesteads.is_settled(sim, settler):
			settler.home = 0
	if room.is_empty():
		return
	var is_house := func(id: int) -> bool: return sim.building_by_id(id).kind == Defs.HOUSE
	var is_boggy := func(id: int) -> bool: return sim.building_by_id(id).boggy
	var houses := room.keys().filter(is_house)
	if not houses.is_empty():
		_settle_near_work(sim, houses, room)

	for settler in _unhappiest(sim, func(each: Settler) -> bool: return each.home == 0):
		var best := _best(room.keys().filter(func(id: int) -> bool: return room[id] > 0), func(id: int) -> Array:
			return [int(_is_too_far(sim, settler, id)), int(not is_house.call(id)), int(is_boggy.call(id)), _far(sim, settler, id), id]
		)
		if best == 0:
			break
		_move_in(sim, settler, best, room)
	# Out of the bunkhouses, and off the marsh.
	for settler in _unhappiest(sim, func(each: Settler) -> bool: return room.has(each.home) and not houses.has(each.home)):
		var better := room.keys().filter(func(id: int) -> bool:
			if room[id] <= 0 or is_boggy.call(id) or (is_house.call(id) and _is_too_far(sim, settler, id)):
				return false
			return is_house.call(id) or is_boggy.call(settler.home)
		)
		var best := _best(better, func(id: int) -> Array: return [int(not is_house.call(id)), _far(sim, settler, id), id])
		if best != 0:
			_move_in(sim, settler, best, room)
	_move_near_work(sim, houses, room)


## Whoever works where there is a cabin sleeps in it, until they work somewhere else. Gives their ids.
static func _fill_cabins(sim: Colony) -> Dictionary[int, bool]:
	var found: Dictionary[int, bool] = {}
	for cabin in sim.buildings:
		if not cabin.has_cabin():
			continue
		var crew := sim.settlers.filter(func(each: Settler) -> bool: return usual_work(sim, each) == cabin)
		crew.sort_custom(func(a: Settler, b: Settler) -> bool: return [int(a.site != cabin.id), int(a.home != cabin.id), a.id] < [int(b.site != cabin.id), int(b.home != cabin.id), b.id])
		for settler: Settler in crew.slice(0, cabin.homes()):
			if settler.home != cabin.id:
				settler.home = cabin.id
				settler.moved_in = sim.day()
			found[settler.id] = true
	return found


## Whether a home is being built while people lie out in the cold, so that it comes before other work.
static func is_urgent(sim: Colony, building: Building) -> bool:
	if building.done or building.dismantling or building.ruined or building.kind != Defs.BUNKHOUSE:
		return false
	var month := int(Calendar.date(sim.day())["month"])
	return (month >= 10 or month <= 3) and sim.settlers.any(func(each: Settler) -> bool: return each.home == 0 and each.site >= 0)


## Moves those whose bunkhouse is too far from their work to one that isn't, if there is
## a bed there, or someone with no work near it to change places with. The sick stay put.
static func _move_near_work(sim: Colony, houses: Array, room: Dictionary[int, int]) -> void:
	var stays := func(each: Settler) -> bool: return each.sick > 0 or sim.settler_by_id(each.spouse) != null
	for settler in sim.settlers:
		if not room.has(settler.home) or houses.has(settler.home) or stays.call(settler) or not _is_too_far(sim, settler, settler.home):
			continue
		var near := room.keys().filter(func(id: int) -> bool:
			return not houses.has(id) and not sim.building_by_id(id).boggy and not _is_too_far(sim, settler, id)
		)
		var best := _best(near, func(id: int) -> Array: return [int(room[id] <= 0), _far(sim, settler, id), id])
		if best == 0:
			continue
		if room[best] <= 0:
			var others := sim.settlers.filter(func(each: Settler) -> bool:
				return each.home == best and not stays.call(each) and (usual_work(sim, each) == null or _is_too_far(sim, each, best))
			)
			if others.is_empty():
				continue
			_move_in(sim, others.back(), settler.home, room)
		_move_in(sim, settler, best, room)


## Puts those who work near a house into it, couples first, and then the other couples
## wherever there is room for both.
static func _settle_near_work(sim: Colony, houses: Array, room: Dictionary[int, int]) -> void:
	var couples: Array[Array] = []
	var singles: Array[Array] = []
	for settler in sim.settlers:
		if Homesteads.is_settled(sim, settler):
			continue
		var spouse := sim.settler_by_id(settler.spouse)
		if spouse == null:
			singles.append([settler])
		elif settler.is_woman:
			couples.append([settler, spouse])
	for unit: Array in couples + singles:
		if unit.any(func(each: Settler) -> bool: return usual_work(sim, each) != null):
			_settle(sim, unit, 1, houses, room)
	for unit: Array in couples:
		_settle(sim, unit, 0, houses, room)


## Moves someone, or a couple, to the house that suits them best, if it is better than what
## they have and at least so many of them work near it.
static func _settle(sim: Colony, unit: Array, least: int, houses: Array, room: Dictionary[int, int]) -> void:
	var now: int = unit[0].home if houses.has(unit[0].home) and unit.all(func(each: Settler) -> bool: return each.home == unit[0].home) else 0
	if now != 0:
		least = maxi(least, _works_near(sim, unit, now) + 1)
	var fits := houses.filter(func(id: int) -> bool:
		var near := _works_near(sim, unit, id)
		return id != now and near >= least and _missing(unit, id) <= room[id] + _lodgers(sim, unit, id, near > 0).size()
	)
	var best := _best(fits, func(id: int) -> Array:
		var far := 0.0
		for each: Settler in unit:
			far += _far(sim, each, id)
		return [-_works_near(sim, unit, id), maxi(0, _missing(unit, id) - room[id]), _families_in(sim, id), int(sim.building_by_id(id).boggy), far, id]
	)
	if best == 0:
		return
	var lodgers := _lodgers(sim, unit, best, _works_near(sim, unit, best) > 0)
	while room[best] < _missing(unit, best):
		var lodger: Settler = lodgers.pop_front()
		for each: Settler in [lodger, sim.settler_by_id(lodger.spouse)]:
			if each != null and each.home == best:  # Couples go together.
				each.home = 0
				room[best] += 1
	for each: Settler in unit:
		if each.home != best:
			_move_in(sim, each, best, room)


## Where someone works for good: not a building that will soon be done.
static func work_of(sim: Colony, settler: Settler) -> Building:
	var site := sim.building_by_id(settler.site) if settler.site > 0 else null
	return site if site != null and (site.done or site.is_field()) else null


## The same, or for those between shifts, where they last worked, so that they keep the home that is near it.
static func usual_work(sim: Colony, settler: Settler) -> Building:
	if settler.site == 0 and Shifts.is_on(sim):
		var last := sim.building_by_id(settler.last_site)
		return last if last != null and last.done and last.takes_workers() else null
	return work_of(sim, settler)


## How far a home is from someone's work, or 0 for those who have none.
static func _far(sim: Colony, settler: Settler, id: int) -> float:
	var work := usual_work(sim, settler)
	return Kitchens.middle(work.rect()).distance_to(Kitchens.middle(sim.building_by_id(id).rect())) if work != null else 0.0


## Whether it is too far to come home from work to eat.
static func _is_too_far(sim: Colony, settler: Settler, id: int) -> bool:
	if sim.picks_work:  # As for the rating of a place: see job_rating.gd.
		var work := usual_work(sim, settler)
		return work != null and not Reach.touches(sim.building_by_id(id).rect(), Reach.daily(sim), work.rect())
	return _far(sim, settler, id) > Reach.daily(sim)


static func work_near(sim: Colony, settler: Settler, house: Building) -> bool:
	return usual_work(sim, settler) != null and not _is_too_far(sim, settler, house.id)


## How many of them have work close enough to live there.
static func _works_near(sim: Colony, unit: Array, id: int) -> int:
	return unit.filter(func(each: Settler) -> bool: return usual_work(sim, each) != null and not _is_too_far(sim, each, id)).size()


static func _missing(unit: Array, id: int) -> int:
	return unit.filter(func(each: Settler) -> bool: return each.home != id).size()


## Those who live there with no work near, and would make way for these: the last to have
## come first, and couples only after the rest, and only for someone who does work there.
static func _lodgers(sim: Colony, unit: Array, id: int, and_couples: bool) -> Array[Settler]:
	var single: Array[Settler] = []
	var married: Array[Settler] = []
	for i in range(sim.settlers.size() - 1, -1, -1):
		var settler := sim.settlers[i]
		if settler.home != id or unit.has(settler):
			continue
		var spouse := sim.settler_by_id(settler.spouse)
		var household := [settler] if spouse == null or spouse.home != id else [settler, spouse]
		if _works_near(sim, household, id) == 0:
			(single if spouse == null else married).append(settler)
	return single + married if and_couples else single


static func _families_in(sim: Colony, id: int) -> int:
	return sim.settlers.filter(func(each: Settler) -> bool: return each.is_woman and each.home == id).size()


## The one of these with the lowest key, or 0 if there are none.
static func _best(ids: Array, key_of: Callable) -> int:
	var best := 0
	var best_key := []
	for id: int in ids:
		var key: Array = key_of.call(id)
		if best == 0 or key < best_key:
			best = id
			best_key = key
	return best


## How many people have work close enough to a house here to live in it.
static func workers_near(sim: Colony, house: Building) -> int:
	var here := Kitchens.middle(house.rect())
	return sim.settlers.filter(func(each: Settler) -> bool:
		var work := usual_work(sim, each)
		return work != null and Kitchens.middle(work.rect()).distance_to(here) <= Reach.daily(sim)
	).size()


static func _unhappiest(sim: Colony, wanted: Callable) -> Array[Settler]:
	var found: Array[Settler] = []
	found.assign(sim.settlers.filter(wanted))
	found.sort_custom(func(a: Settler, b: Settler) -> bool:
		return a.morale < b.morale or (a.morale == b.morale and a.id < b.id)
	)
	return found


static func _move_in(sim: Colony, settler: Settler, id: int, room: Dictionary[int, int]) -> void:
	if room.has(settler.home):
		room[settler.home] += 1
	room[id] -= 1
	settler.home = id
	settler.moved_in = sim.day()


## How many people have a roof over them.
static func housed(sim: Colony) -> int:
	var count := 0
	for settler in sim.settlers:
		count += int(settler.home != 0)
	return count
