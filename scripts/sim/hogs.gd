extends RefCounted
## The colony's hogs. Newport leaves three sows behind as he sails, in June 1607. When they
## really came isn't known, but by the spring of 1609 three had "in eighteene moneths, increased 60 and od Piggs", John
## Smith wrote, which puts their first young in the autumn of 1607. They find their own food, and are left be or
## eaten: that is all there is to decide, and it is hardest when people are hungry.
##
## In a pen they breed, up to as many as it has room for. With none they stray, one after
## another. The hungry steal them, sooner if no watch guards the pen, and raiders who have had
## their way kill some.
##
## Where people choose their own work a swineherd brings them (see cards.gd), and they are kept for something else. The
## player sends those of a pen into a farm with nothing growing, and in some two months its worn soil is as good as it was
## at first, where rest takes a year. Then they come home by themselves. At home they forage, and a little
## pork goes to the stores. Somebody has to mind them, or nothing comes of either. As in early Virginia, they find their
## own food, and it is the crops that are kept from them.

const Tally := preload("res://scripts/sim/tally.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Food := preload("res://scripts/sim/food.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")


static func pens(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.HOG_PEN and each.done and not each.broken and not each.dismantling)


## How many there is room for.
static func room(sim: Colony) -> int:
	return pens(sim).size() * room_in_one(sim)


static func room_in_one(sim: Colony) -> int:
	return B.HOGS_IN_ONE_PEN if sim.picks_work else B.HOGS_IN_PEN


## How many are in one pen, if they are shared out among them.
static func here(sim: Colony, pen: Building) -> int:
	var all := pens(sim)
	var which := all.find(pen)
	return 0 if which < 0 else (sim.hogs + all.size() - 1 - which) / all.size()


static func are_breeding(sim: Colony) -> bool:
	return (sim.picks_work or sim.day() >= B.HOGS_BREED_FROM) and sim.hogs >= 2 and sim.hogs < room(sim) and not are_left_alone(sim)


## Whether nobody minds them, where somebody has to.
static func are_left_alone(sim: Colony) -> bool:
	return not pens(sim).any(func(pen: Building) -> bool: return is_kept(sim, pen))


static func is_kept(sim: Colony, pen: Building) -> bool:
	return not pen.has_keeper or sim.workers_at(pen.id).any(func(id: int) -> bool: return sim.settler_by_id(id).sick == 0)


## Those that are minded, and so have young.
static func _kept(sim: Colony) -> int:
	var total := 0
	for pen in pens(sim):
		total += here(sim, pen) if is_kept(sim, pen) else 0
	return total


## What each adds in a day, out of HOG_WHOLE.
static func _breeds(sim: Colony) -> int:
	return B.HOGS_BREED_OFTEN if sim.picks_work else B.HOGS_BREED


## About how many more there would be in a month.
static func a_month(sim: Colony) -> int:
	return mini(roundi(_kept(sim) * _breeds(sim) * 30.0 / B.HOG_WHOLE), room(sim) - sim.hogs) if are_breeding(sim) else 0


static func new_day(sim: Colony) -> void:
	if sim.hogs == 0:
		return
	var all := pens(sim)
	_send_to_work(sim)
	if all.is_empty():
		sim.hog_growth = mini(0, sim.hog_growth) - B.HOG_WHOLE / B.HOG_STRAYS
		if sim.hog_growth <= -B.HOG_WHOLE:
			sim.hog_growth = 0
			_lose(sim, 1, "strayed")
			return
	else:
		sim.hog_growth = maxi(0, sim.hog_growth) + (_kept(sim) * _breeds(sim) if are_breeding(sim) else 0)
		sim.hogs = mini(sim.hogs + sim.hog_growth / B.HOG_WHOLE, maxi(sim.hogs, room(sim)))
		sim.hog_growth %= B.HOG_WHOLE
	var odds := Food.count_hungry(sim) * B.HOG_THEFT / maxi(1, sim.settlers.size())
	if not all.is_empty() and all.all(func(pen: Building) -> bool: return Discipline.is_watched(sim, pen)):
		odds = odds * B.GUARDED_ODDS / 100
	if all.any(func(pen: Building) -> bool: return is_out(pen)):  # In the open, anyone can get at them.
		odds *= 2
	if odds > 0 and sim.rng.randi_range(1, 100) <= odds:
		_lose(sim, 1, "stolen")


static func _lose(sim: Colony, count: int, why: String) -> void:
	if sim.picks_work and sim.hogs - count < B.HOGS_FEWEST:
		return
	sim.hogs -= count
	sim.tell({"kind": "hog_gone", "why": why, "left": sim.hogs})


## Raiders got to the town and did as they liked. Says how many hogs they killed.
static func raid(sim: Colony) -> int:
	var killed := ceili(sim.hogs * B.HOGS_RAIDED / 100.0)
	if sim.picks_work:
		killed = clampi(killed, 0, maxi(0, sim.hogs - B.HOGS_FEWEST))
	sim.hogs -= killed
	return killed


## Kills so many, and salts them down.
static func slaughter(sim: Colony, count: int) -> String:
	if sim.picks_work:
		return "They are worth more alive."
	if count <= 0 or count > sim.hogs:
		return "There aren't that many."
	sim.hogs -= count
	var all := pens(sim)
	var where: Building = sim.buildings[0] if all.is_empty() else all[0]
	Hauling.take_in(sim, B.Good.FOOD, count * B.HOG_BARRELS, where.cell)
	sim.revision += 1
	return ""


# --- Sending them out, where people choose their own work ------------------------


static func is_out(pen: Building) -> bool:
	return pen.out_at > 0


## The farm that the hogs of a pen are in, or null.
static func farm_of(sim: Colony, pen: Building) -> Building:
	return sim.building_by_id(pen.out_at) if is_out(pen) else null


## The pen whose hogs are in a farm, or null. Nothing can be sown there until they are done.
static func in_farm(sim: Colony, farm: Building) -> Building:
	for each in sim.buildings:
		if each.kind == Defs.HOG_PEN and is_out(each) and each.out_at == farm.id:
			return each
	return null


## Why the hogs of a pen can't be let into a farm, or "" if they can.
static func farm_problem(sim: Colony, pen: Building, farm: Building) -> String:
	if farm == null or not farm.is_farm() or farm.dismantling:
		return "Click a field"
	if not farm.done or farm.is_ruin():
		return "The field isn't ready"
	if WorldMap.distance(pen.rect().get_center(), farm.field().get_center()) > B.HOGS_ROAM:
		return "Too far for them to find their way home"
	var others := in_farm(sim, farm)
	if others != null and others != pen:
		return "Other hogs are in it"
	if farm.crop.state != Crop.State.NONE:
		return "They would eat the crop"
	if farm.crop.soil >= farm.crop.natural:
		return "Its soil isn't worn"
	if not sim.map.cells_beside(pen.rect()).any(func(cell: Vector2i) -> bool: return sim.map.reachable(cell, farm.land.keys()[0])):
		return "They can't get there"
	return ""


## Days that it takes the hogs of a pen, as many as they are now, to mend the soil of a farm.
static func days_for(sim: Colony, pen: Building, done := 0) -> int:
	return ceili((B.HOGS_ROOT - done) / float(_pace(sim, pen)))


static func _pace(sim: Colony, pen: Building) -> int:
	return 4 + here(sim, pen) * 6 / B.HOGS_IN_ONE_PEN


static func send(sim: Colony, id: int, farm_id: int) -> String:
	var pen := sim.building_by_id(id)
	if not sim.picks_work or not pens(sim).has(pen) or pen.is_shut() or here(sim, pen) == 0:
		return "No hogs can be sent out from there."
	var farm := sim.building_by_id(farm_id)
	var problem := farm_problem(sim, pen, farm)
	if problem != "":
		return problem + "."
	pen.out_at = farm.id
	pen.rooted = 0
	pen.soil_found = farm.crop.soil
	Crops.clear(farm)
	_call_keeper(sim, pen)
	return ""


static func call_home(sim: Colony, id: int) -> String:
	var pen := sim.building_by_id(id)
	if pen == null or not is_out(pen):
		return "They are at home."
	_go_home(sim, pen)
	return ""


static func _go_home(sim: Colony, pen: Building) -> void:
	pen.out_at = 0
	pen.rooted = 0
	_call_keeper(sim, pen)


## Whoever minds them goes where they go.
static func _call_keeper(sim: Colony, pen: Building) -> void:
	for id in sim.workers_at(pen.id):
		var keeper := sim.settler_by_id(id)
		if keeper.task == Settler.Task.HERD:
			keeper.clear_task()
	sim.revision += 1


## A day of it for each pen: in a farm, or foraging near home.
static func _send_to_work(sim: Colony) -> void:
	for pen in sim.buildings:
		if pen.kind != Defs.HOG_PEN or not pen.done or not sim.picks_work:
			continue
		if is_out(pen) and (pen.is_shut() or pen.dismantling or farm_problem(sim, pen, farm_of(sim, pen)) != ""):
			_go_home(sim, pen)
		if pen.is_shut() or pen.dismantling or not is_kept(sim, pen):
			continue
		if is_out(pen):
			_root(sim, pen)
			continue
		pen.making += here(sim, pen)
		if pen.making >= B.HOGS_PORK:
			pen.making -= B.HOGS_PORK
			Hauling.take_in(sim, B.Good.FOOD, 1, pen.cell)
			Tally.add(pen, Tally.What.PORK)


## They dung it and turn it over, a little better each day. What they have done stays if they are called home.
static func _root(sim: Colony, pen: Building) -> void:
	var farm := farm_of(sim, pen)
	var crop := farm.crop
	pen.rooted = mini(B.HOGS_ROOT, pen.rooted + _pace(sim, pen))
	crop.soil = crop.natural - ceili((crop.natural - pen.soil_found) * (B.HOGS_ROOT - pen.rooted) / float(B.HOGS_ROOT))
	if pen.rooted >= B.HOGS_ROOT:
		sim.tell({"kind": "hogs_done"}, farm)
		_go_home(sim, pen)


# --- Minding them ---------------------------------------------------------------


## They walk about among them, or beside the pen.
static func find_work(sim: Colony, settler: Settler, pen: Building) -> bool:
	var around := farm_of(sim, pen).field() if farm_of(sim, pen) != null else pen.rect().grow(1)
	for attempt in 8:
		var cell := around.position + Vector2i(sim.rng.randi_range(0, around.size.x - 1), sim.rng.randi_range(0, around.size.y - 1))
		if sim.map.is_walkable(cell) and sim.map.reachable(settler.cell(), cell):
			settler.clear_task()
			settler.task = Settler.Task.HERD
			settler.to_id = pen.id
			settler.target = cell
			return Tasks.set_off(sim, settler)
	return false


static func mind(settler: Settler) -> void:
	settler.load += 1
	if settler.load >= B.PATROL_STINT:
		settler.clear_task()
