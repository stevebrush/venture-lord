extends RefCounted
## The colony's hogs. Newport leaves three sows behind as he sails, in June 1607. When they
## really came isn't known, but by the spring of 1609 three had "in eighteene moneths, increased 60 and od Piggs", John
## Smith wrote, which puts their first young in the autumn of 1607. They find their own food, and are left be or
## eaten: that is all there is to decide, and it is hardest when people are hungry.
##
## In a pen they breed, up to as many as it has room for. With none they stray, one after
## another. The hungry steal them, sooner if no watch guards the pen, and raiders who have had
## their way kill some.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")


static func pens(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.HOG_PEN and each.done and not each.broken and not each.dismantling)


## How many there is room for.
static func room(sim: Colony) -> int:
	return pens(sim).size() * B.HOGS_IN_PEN


## How many are in one pen, if they are shared out among them.
static func here(sim: Colony, pen: Building) -> int:
	var all := pens(sim)
	var which := all.find(pen)
	return 0 if which < 0 else (sim.hogs + all.size() - 1 - which) / all.size()


static func are_breeding(sim: Colony) -> bool:
	return sim.day() >= B.HOGS_BREED_FROM and sim.hogs >= 2 and sim.hogs < room(sim)


## About how many more there would be in a month.
static func a_month(sim: Colony) -> int:
	return mini(roundi(sim.hogs * B.HOGS_BREED * 30.0 / B.HOG_WHOLE), room(sim) - sim.hogs) if are_breeding(sim) else 0


static func new_day(sim: Colony) -> void:
	if sim.hogs == 0:
		return
	var all := pens(sim)
	if all.is_empty():
		sim.hog_growth = mini(0, sim.hog_growth) - B.HOG_WHOLE / B.HOG_STRAYS
		if sim.hog_growth <= -B.HOG_WHOLE:
			sim.hog_growth = 0
			_lose(sim, 1, "strayed")
			return
	else:
		sim.hog_growth = maxi(0, sim.hog_growth) + (sim.hogs * B.HOGS_BREED if are_breeding(sim) else 0)
		sim.hogs = mini(sim.hogs + sim.hog_growth / B.HOG_WHOLE, maxi(sim.hogs, room(sim)))
		sim.hog_growth %= B.HOG_WHOLE
	var odds := Food.count_hungry(sim) * B.HOG_THEFT / maxi(1, sim.settlers.size())
	if not all.is_empty() and all.all(func(pen: Building) -> bool: return Discipline.guard_of(sim, pen) != null):
		odds = odds * B.GUARDED_ODDS / 100
	if odds > 0 and sim.rng.randi_range(1, 100) <= odds:
		_lose(sim, 1, "stolen")


static func _lose(sim: Colony, count: int, why: String) -> void:
	sim.hogs -= count
	sim.tell({"kind": "hog_gone", "why": why, "left": sim.hogs})


## Raiders got to the town and did as they liked. Says how many hogs they killed.
static func raid(sim: Colony) -> int:
	var killed := ceili(sim.hogs * B.HOGS_RAIDED / 100.0)
	sim.hogs -= killed
	return killed


## Kills so many, and salts them down.
static func slaughter(sim: Colony, count: int) -> String:
	if count <= 0 or count > sim.hogs:
		return "There aren't that many."
	sim.hogs -= count
	var all := pens(sim)
	var where: Building = sim.buildings[0] if all.is_empty() else all[0]
	Hauling.take_in(sim, B.Good.FOOD, count * B.HOG_BARRELS, where.cell)
	sim.revision += 1
	return ""
