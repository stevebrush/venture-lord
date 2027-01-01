extends RefCounted
## On trial, in Survival (`sim.picks_work`): the watch house, the workshop and the sick house, whose people go wherever they are
## needed in the town, so that only the walk holds them back. Their shift starts at the building, and walking uses it up, so what is
## far off gets less of them, and nobody goes where they couldn't get to before it ends. Each building is looked after from the closest
## of its kind. The game works out how many people that takes, and they come by themselves, as they do anywhere else.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")

const KINDS: Array[String] = [Defs.WATCH_HOUSE, Defs.WORKSHOP, Defs.SICK_HOUSE]
const STOPS_EACH := 2  ## Places that one watchman keeps an eye on.
const SICK_EACH := 4  ## Beds with someone in them, for each nurse.
const AN_INSPECTION := 1.3  ## Days that one takes a carpenter, with the walk from the last,
const MOST_WALK := 2.0  ## and the most days of a shift that count as gone on getting to the first.
const NEAR := 1.0  ## Days' walk from the building that take little out of a shift,
const TOO_FAR := 3.0  ## and those that take all of one. See Shifts.LENGTH.
const LATE_EACH := 4  ## Buildings waiting, for one carpenter more,
const BROKEN_TAKES := 2  ## and how many more for each that has broken down.


## Whether a building is one of these, now that it stands. It goes on being one while it is broken down.
static func is_place(sim: Colony, building: Building) -> bool:
	return sim.picks_work and building != null and building.kind in KINDS and building.done and not building.dismantling and not building.ruined and not building.renewing


## The most who can work there.
static func places(building: Building) -> int:
	return Defs.CREWS.get(building.kind, building.workers_full())


## Whether it is someone's own trade: a constable, a wheelwright or a surgeon.
static func is_trade(settler: Settler, place: Building) -> bool:
	return settler.trade != "" and place.kind in KINDS and Cards.CARDS.values().any(func(card: Dictionary) -> bool:
		return card["trade"] == settler.trade and place.kind in [card.get("opens", ""), card.get("makes", "")]
	)


# --- How many it takes ---------------------------------------------------------


## What a place looks after: whatever has no other of its kind closer that is open. One that is only planned counts too.
static func served(sim: Colony, place: Building) -> Array[Building]:
	return sim.once([&"served", place.id, place.cell], func() -> Array[Building]:
		return _closest_to(place, Discipline.stops(sim) if place.kind == Defs.WATCH_HOUSE else Repairs.looked_after(sim), _alike(sim, place))
	)


## The same once all that is being built stands, for where to put one and how far its people will walk. While the place itself isn't
## finished, others of its kind that are being built count as well.
static func will_serve(sim: Colony, place: Building) -> Array[Building]:
	var all := (Discipline.stops(sim) if place.kind == Defs.WATCH_HOUSE else Repairs.looked_after(sim)).duplicate()
	for each in sim.buildings:
		if each.id != place.id and not all.has(each) and not each.dismantling and not each.is_ruin():
			if place.kind == Defs.WATCH_HOUSE and Discipline.will_be_watched(each) or place.kind == Defs.WORKSHOP and not each.done and Repairs.WEARS.has(each.kind):
				all.append(each)
	var others := _alike(sim, place)
	if not place.done:
		others.append_array(rising(sim, place, [place.kind]))
	return _closest_to(place, all, others)


## Others of some kinds that are being built.
static func rising(sim: Colony, place: Building, kinds: Array) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind in kinds and each.id != place.id and not each.done and not each.dismantling)


## Those that are closer to a place than to any other of its kind.
static func _closest_to(place: Building, all: Array[Building], alike: Array[Building]) -> Array[Building]:
	var others := alike.filter(func(each: Building) -> bool: return each.id != place.id)
	return all.filter(func(each: Building) -> bool:
		var gap := each.middle().distance_squared_to(place.middle())
		return not others.any(func(other: Building) -> bool:
			var theirs := each.middle().distance_squared_to(other.middle())
			return theirs < gap or theirs == gap and other.id < place.id
		)
	)


## How many people the work at one place takes. Nurses are only for those in its own beds.
static func _work(sim: Colony, place: Building) -> int:
	return sim.once([&"staff work", place.id], func() -> int:
		match place.kind:
			Defs.SICK_HOUSE:
				return ceili(Needs.visitors(sim, place).size() / float(SICK_EACH))
			Defs.WATCH_HOUSE:
				return maxi(1, ceili(served(sim, place).size() / float(STOPS_EACH)))
		return maxi(1, _inspecting(sim, place))
	)


## Carpenters for the inspections as they fall due, the more the farther off they are, and for those that are late.
static func _inspecting(sim: Colony, place: Building) -> int:
	var each_day := 0.0
	var late := 0
	for building in served(sim, place):
		if not building.broken and building.inspect_every != Repairs.NEVER and int(Repairs.WEARS[building.kind]) > 0:
			var walk := building.middle().distance_to(place.middle()) / Repairs.A_DAYS_WALK
			each_day += TOO_FAR / (TOO_FAR - minf(walk, MOST_WALK)) / building.inspect_every
			late += int(walk < TOO_FAR and Repairs.overdue(sim, building) >= Repairs.LATE)
	return ceili(each_day * AN_INSPECTION + late / float(LATE_EACH))


static func _alike(sim: Colony, place: Building) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind == place.kind and is_place(sim, each) and not each.closed and not each.broken)


## How many are wanted at one place now.
static func wanted(sim: Colony, place: Building) -> int:
	var count := _work(sim, place)
	if place.kind == Defs.WORKSHOP:
		count += BROKEN_TAKES * served(sim, place).filter(func(each: Building) -> bool: return each.broken and not each.renewing).size()
	return mini(count, places(place))


## Whether there is more for a place to do than it could manage with everyone it has room for. Something that has only just broken
## down doesn't count.
static func is_overrun(sim: Colony, place: Building) -> bool:
	if not is_place(sim, place) or place.closed or place.broken or place.kind == Defs.SICK_HOUSE:  # What that lacks is beds.
		return false
	return _work(sim, place) > places(place)


# --- Their shifts -----------------------------------------------------------------


## Whoever has just taken up work there goes to the building first. Whether they still have to.
static func sets_out(sim: Colony, settler: Settler, place: Building) -> bool:
	if settler.reported or not is_place(sim, place):
		return false
	settler.reported = true
	if place.rect().grow(1).has_point(settler.cell()):
		return false
	var door := Tasks._cell_beside_building(sim, settler, place.id)
	if door == Colony.NOWHERE:
		return false
	settler.clear_task()
	settler.task = Settler.Task.REPORT
	settler.to_id = place.id
	settler.path = sim.map.find_path(settler.cell(), door)
	return true


## Whether someone could get to a building before their shift is over, with so many ticks of it left when they do.
static func has_time(sim: Colony, settler: Settler, to: Building, left := 0) -> bool:
	if not Shifts.is_on(sim):
		return true
	var time := settler.shift - left
	var straight := Vector2(settler.cell()).distance_to(to.middle()) - to.rect().size.length()
	if straight * B.COST_ROAD / B.WALK_SPEED > time:  # Not even by road.
		return false
	var door := Tasks._cell_beside_building(sim, settler, to.id)
	if door == Colony.NOWHERE:
		return false
	var way: Array[Vector2i] = [settler.cell()]
	way.append_array(sim.map.find_path(settler.cell(), door))
	return Exploring.days_along(sim, way) * B.TICKS_PER_DAY <= time
