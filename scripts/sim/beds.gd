extends RefCounted
## On trial, in Survival (`sim.picks_work`): nobody owns a bed. After a shift, people sleep in the nearest bunkhouse with
## one that nobody is using, or in their crew's cabin, if the place they work at has one. `Settler.home` is the bed that
## someone has for now. As many people have one as there are beds, and the rest are in tents.

const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Staff := preload("res://scripts/sim/staff.gd")


## Each day: crews into their cabins, and whoever has no bed into any that nobody has.
static func new_day(sim: Colony) -> void:
	_fill_cabins(sim)
	for settler in sim.settlers:
		if settler.home != 0 and not _still_has(sim, settler):
			settler.home = 0
	for settler in sim.settlers:
		if settler.home == 0:
			_take_spare(sim, settler)


## When a shift is over. Whoever had the bed that they take is at work, and is left with the one they had, if any.
static func after_shift(sim: Colony, settler: Settler) -> void:
	if Homesteads.is_settled(sim, settler):
		return
	var cabin := cabin_of(sim, settler)
	if cabin != null and (settler.home == cabin.id or _holders(sim, cabin).size() < cabin.homes()):
		_take(sim, settler, cabin.id)
		return
	var had := settler.home if _is_shared(sim.building_by_id(settler.home)) else 0
	settler.home = had
	var best: Building = null
	for place in sim.buildings:
		if _is_shared(place) and (place.id == had or _in_use(sim, place) < place.homes()) and (best == null or _far(settler, place) < _far(settler, best)):
			best = place
	if best == null or best.id == had:
		return
	var holders := _holders(sim, best)
	if holders.size() >= best.homes():
		var away: Settler = holders.filter(func(each: Settler) -> bool: return not _is_using(each))[0]
		away.home = had
		_take(sim, settler, best.id)
		if had == 0:
			_take_spare(sim, away)
	else:
		_take(sim, settler, best.id)


## The cabin of the crew that someone belongs to, or null. It is of no use while the place is shut.
static func cabin_of(sim: Colony, settler: Settler) -> Building:
	var work := Housing.usual_work(sim, settler)
	return work if work != null and work.has_cabin() and not work.is_shut() else null


static func _fill_cabins(sim: Colony) -> void:
	for cabin in sim.buildings:
		if not cabin.has_cabin():
			continue
		var crew := sim.settlers.filter(func(each: Settler) -> bool: return cabin_of(sim, each) == cabin and not Homesteads.is_settled(sim, each))
		crew.sort_custom(func(a: Settler, b: Settler) -> bool: return [int(a.site != cabin.id), int(a.home != cabin.id), a.id] < [int(b.site != cabin.id), int(b.home != cabin.id), b.id])
		var sleeps := crew.slice(0, cabin.homes())
		for settler in sim.settlers:
			if sleeps.has(settler):
				_take(sim, settler, cabin.id)
			elif settler.home == cabin.id:
				settler.home = 0


## Whether they still have the bed that they had. Whoever is hired has theirs where they work.
static func _still_has(sim: Colony, settler: Settler) -> bool:
	var home := sim.building_by_id(settler.home)
	return home != null and Staff.is_hired(sim, settler) and home.id == settler.site or home != null and home.homes() > 0 and (home.kind != Defs.HOMESTEAD or Homesteads.is_settled(sim, settler))


## The nearest bed that nobody has at all.
static func _take_spare(sim: Colony, settler: Settler) -> void:
	var best: Building = null
	for place in sim.buildings:
		if _is_shared(place) and _holders(sim, place).size() < place.homes() and (best == null or _far(settler, place) < _far(settler, best)):
			best = place
	if best != null:
		_take(sim, settler, best.id)


## Whether anyone can sleep there, and not only a couple or a crew.
static func _is_shared(place: Building) -> bool:
	return place != null and place.homes() > 0 and place.kind != Defs.HOMESTEAD and not place.has_cabin()


static func _holders(sim: Colony, place: Building) -> Array[Settler]:
	return sim.residents_of(place.id)


static func _in_use(sim: Colony, place: Building) -> int:
	return _holders(sim, place).filter(_is_using).size()


## Whether someone needs their bed now, and isn't at work, away, or lying in an infirmary.
static func _is_using(settler: Settler) -> bool:
	return not Needs.in_a_ward(settler) and (settler.site == 0 or settler.sick > 0)


static func _far(settler: Settler, place: Building) -> float:
	return Reach.middle(place.rect()).distance_to(Vector2(settler.cell()))


static func _take(sim: Colony, settler: Settler, id: int) -> void:
	settler.home = id
	if settler.moved_in == 0:  # A roof is only new to them once.
		settler.moved_in = sim.day()
