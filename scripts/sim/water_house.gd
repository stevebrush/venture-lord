extends RefCounted
## The water house: a small shed over a row of great casks, which its people keep full from the best water that anyone
## knows of. Cooks, and those who eat at home or cold, draw from it if it is close by, sooner than drink from a foul
## river. When it is dry they go back to that.
##
## It is no better than the way to the water. There is one spring that runs all year, ten days off, so that a well is still
## worth all the trouble of digging it. The carriers can be shot at from
## the trees all along it: see ambush.gd. There is nothing to say that Jamestown had one. The casks are those of a
## ship, and every English town had men who carried water from its conduit to people's doors.

const Ambush := preload("res://scripts/sim/ambush.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Town := preload("res://scripts/sim/town.gd")
const Water := preload("res://scripts/sim/water.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


# --- Springs -----------------------------------------------------------------


## Where someone can stand to fill a cask at the spring, or NOWHERE if nobody can get to it.
static func bank_of_spring(sim: Colony) -> Vector2i:
	var from := Tasks.gathering_cell(sim)
	for step: Vector2i in WorldMap.ORTHOGONAL:
		var cell := sim.map.spring + step
		if sim.map.is_walkable(cell) and sim.map.reachable(from, cell) and not sim.map.rill.has(cell):
			return cell
	return Colony.NOWHERE


static func knows_a_spring(sim: Colony) -> bool:
	return sim.map.is_explored(sim.map.spring) and bank_of_spring(sim) != Colony.NOWHERE


## Where a party that looks for good water would come upon it, if nobody has seen it yet.
static func spring_to_find(sim: Colony) -> Vector2i:
	return Colony.NOWHERE if sim.map.is_explored(sim.map.spring) else bank_of_spring(sim)


# --- What is in it -----------------------------------------------------------


static func is_one(place: Building) -> bool:
	return place != null and place.kind == Defs.WATER_HOUSE


## Whether a place is close enough to a water house that covers `rect` for its people to draw from it.
static func reaches(rect: Rect2i, place: Building) -> bool:
	return Kitchens.middle(rect).distance_to(Kitchens.middle(place.rect())) <= B.WATER_HOUSE_REACH


## Water there that nobody is on the way to draw.
static func left(sim: Colony, house: Building) -> int:
	var there := house.amount(B.Good.WATER)
	return maxi(0, there - int(Claims.of(sim).stock.get(Vector2i(house.id, B.Good.WATER), 0))) if there > 0 else 0


## How good it is, all of it together.
static func quality(house: Building) -> B.Water:
	return roundi(float(house.foul) / maxi(1, house.amount(B.Good.WATER))) as B.Water


static func draw(house: Building, count: int) -> void:
	house.foul = maxi(0, house.foul - quality(house) * count)
	house.add(B.Good.WATER, -count)
	if house.amount(B.Good.WATER) <= 0:
		house.foul = 0


## Someone drinks with a meal that nobody cooked, which comes out of a water house if they are close to one.
static func drink(sim: Colony, place: Building, meal: int) -> void:
	var house: Building = Water.drunk_at(sim, place)["well"]
	if not is_one(house):
		return
	house.making += meal
	if house.making >= B.BARREL:
		house.making -= B.BARREL
		draw(house, 1)


# --- Carrying it -------------------------------------------------------------


## Where its people fetch water now: the cleanest that anyone knows of, and the easiest and safest of that to get to. The "cell", how good
## the "water" is, the "well" or null, and whether it "is_spring" or the "is_shore". Empty if all there is is foul.
static func source(sim: Colony, house: Building) -> Dictionary:
	var all: Array[Dictionary] = []
	if knows_a_spring(sim):
		all.append({"cell": bank_of_spring(sim), "water": B.Water.SWEET, "well": null, "is_spring": true, "is_shore": false})
	for well in Water.wells(sim):
		all.append({"cell": well.cell, "water": Water.well_water(sim, well), "well": well, "is_spring": false, "is_shore": false})
	for is_river: bool in [false, true]:
		var bank := Water.bank_by(sim, house, is_river)
		if bank != Colony.NOWHERE:
			all.append({"cell": bank, "water": Water.water_at(sim, bank), "well": null, "is_spring": false, "is_shore": not is_river})
	var best := {}
	var least := INF
	for each in all:
		var score := int(each["water"]) * 100000.0 + _toil(sim, house, each)
		if each["water"] < B.Water.FOUL and score < least:
			least = score
			best = each
	return best


## What it costs to go there: the steps, more for those where someone could be shot at, and most of all if the way goes
## through the neighbors' town.
static func _toil(sim: Colony, house: Building, from: Dictionary) -> float:
	var way := _way_to(sim, house, from)
	if way.is_empty():
		return WorldMap.distance(from["cell"], house.cell)
	var toil := float(way.size())
	if Ambush.is_possible(sim):
		toil += Ambush.open_part(sim, way).size() * B.OPEN_WAY_COSTS
	if Town.stands(sim) and way.any(func(cell: Vector2i) -> bool: return WorldMap.distance(cell, sim.map.town) <= B.TOWN_KEEPS):
		toil += B.THROUGH_TOWN_COSTS
	return toil


## Its people fetch water until the casks are full.
static func find_work(sim: Colony, settler: Settler, claims: Claims, house: Building) -> bool:
	var coming: int = claims.inbound.get(Vector2i(house.id, B.Good.WATER), 0)
	if house.amount(B.Good.WATER) + coming + int(B.LOAD[B.Good.WATER]) > B.WATER_HOUSE_HOLDS:
		return false
	var from := source(sim, house)
	if from.is_empty():
		return false
	var well: Building = from["well"]
	return Hauling.start_haul(sim, settler, B.Good.WATER, B.LOAD[B.Good.WATER], from["cell"], well.id if well != null else Settler.FROM_GROUND, house.id)


## Whoever goes a long way for it takes some food along, out of the stores, and eats it by the water.
static func eat_on_the_way(sim: Colony, settler: Settler) -> void:
	var house := sim.building_by_id(settler.to_id)
	if not is_one(house) or settler.burned < B.EATS_ON_THE_WAY or sim.needs_off:
		return
	var wanted := Food.portion(sim, settler)
	while house.opened < wanted and Outposts.food_in_store(sim) > 0:
		Outposts.take_food(sim, 1)
		house.opened += B.COLD_BARREL
	var served := mini(wanted, house.opened)
	if served > 0:
		house.opened -= served
		settler.eat(served, wanted)
		settler.last_meal = Settler.Meal.COLD


# --- How it does -------------------------------------------------------------


## The way its people go, from the house to the water. Empty if they have nowhere to go.
static func route(sim: Colony, house: Building) -> Array[Vector2i]:
	var from := source(sim, house)
	var nowhere: Array[Vector2i] = []
	return nowhere if from.is_empty() else _way_to(sim, house, from)


## The same to any of the places that source() weighs up.
static func _way_to(sim: Colony, house: Building, from: Dictionary) -> Array[Vector2i]:
	var nowhere: Array[Vector2i] = []
	var well: Building = from["well"]
	var start := _beside(sim, house, from["cell"])
	var goal: Vector2i = from["cell"] if well == null else _beside(sim, well, house.cell)
	if start == Colony.NOWHERE or goal == Colony.NOWHERE or not sim.map.reachable(start, goal):
		return nowhere
	return sim.map.find_path(start, goal)


## The closest place beside a building to somewhere else.
static func _beside(sim: Colony, place: Building, to: Vector2i) -> Vector2i:
	var best := Colony.NOWHERE
	for cell in sim.map.cells_beside(place.rect()):
		if best == Colony.NOWHERE or WorldMap.distance(cell, to) < WorldMap.distance(best, to):
			best = cell
	return best


## Days that one of them is gone for a load.
static func trip_days(sim: Colony, way: Array[Vector2i]) -> float:
	return maxf(0.1, Exploring.days_along(sim, way) * 2.0)


## Water that the people there bring in a day, as well as they are.
static func brought_a_day(sim: Colony, house: Building, way: Array[Vector2i]) -> float:
	if way.is_empty():
		return 0.0
	var hands := 0.0
	for settler in sim.settlers:
		if settler.site == house.id and not settler.refuses:
			hands += B.SICK_WALKS / 100.0 if settler.sick > 0 else 1.0
	return hands * int(B.LOAD[B.Good.WATER]) / trip_days(sim, way)


## The cooks who would draw from it, if it had water.
static func cooks_near(sim: Colony, house: Building) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return each.job() == Defs.Job.COOK and reaches(house.rect(), each))


## Water that those cooks use in a day, going by their share of all the cooks there are.
static func used_a_day(sim: Colony, house: Building) -> float:
	var near := 0.0
	var all := 0.0
	for each in sim.buildings:
		if each.job() == Defs.Job.COOK and not Kitchens.is_unmanned(sim, each):
			all += Kitchens.feeds(sim, each)
			if reaches(house.rect(), each):
				near += Kitchens.feeds(sim, each)
	return Food.eaten_a_day(sim) / Kitchens.barrel_lasts(sim) * near / all if all > 0.0 else 0.0


## How many people it takes to bring all that those cooks use, or -1 if they use nothing.
static func hands_wanted(sim: Colony, house: Building, way: Array[Vector2i]) -> int:
	var used := used_a_day(sim, house)
	if used <= 0.0 or way.is_empty():
		return -1
	return ceili(used * trip_days(sim, way) / int(B.LOAD[B.Good.WATER]))
