extends RefCounted
## The work of cooks: fetching food, firewood and water, and turning them into meals.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Water := preload("res://scripts/sim/water.gd")


## Whether a kitchen has run out of firewood, and nobody is bringing more.
static func lacks_wood(sim: Colony, kitchen: Building) -> bool:
	return (
		kitchen.job() == Defs.Job.COOK
		and kitchen.amount(B.Good.TIMBER) == 0
		and sim.on_the_way(kitchen, B.Good.TIMBER) == 0
	)


## The same for anything to cook.
static func lacks_food(sim: Colony, kitchen: Building) -> bool:
	if kitchen.job() != Defs.Job.COOK or kitchen.food() > 0:
		return false
	return not B.FOODS.any(func(good: B.Good) -> bool: return sim.on_the_way(kitchen, good) > 0)


## Cooks fetch firewood, water and food while the kitchen is low on them, and
## otherwise turn the food into meals.
static func find_kitchen_work(sim: Colony, settler: Settler, claims: Claims, kitchen: Building) -> bool:
	var load_size: int = B.LOAD[B.Good.FOOD]
	var raw := kitchen.food()
	var coming := Hauling.goods_coming(kitchen, claims)
	var room := kitchen.room() - coming
	var wood: int = kitchen.amount(B.Good.TIMBER)
	wood += claims.inbound.get(Vector2i(kitchen.id, B.Good.TIMBER), 0)
	if wood < B.LOW_FIREWOOD and _fetch_wood(sim, settler, claims, kitchen):
		return true
	var water: int = kitchen.amount(B.Good.WATER)
	water += claims.inbound.get(Vector2i(kitchen.id, B.Good.WATER), 0)
	if water < B.LOW_WATER and _fetch_water(sim, settler, kitchen):
		return true
	if room >= load_size and raw + coming < load_size * 2:
		if _fetch_food(sim, settler, claims, kitchen, room):
			return true
	if can_cook(kitchen):
		return Tasks.start_at(sim, settler, Settler.Task.COOK, kitchen.id)
	# Nothing to do at the fire, so lay in more of everything.
	if water < B.MOST_WATER and _fetch_water(sim, settler, kitchen):
		return true
	if wood < B.MOST_FIREWOOD and _fetch_wood(sim, settler, claims, kitchen):
		return true
	return room >= load_size and _fetch_food(sim, settler, claims, kitchen, room)


static func can_cook(kitchen: Building) -> bool:
	return (
		kitchen.food() > 0
		and kitchen.amount(B.Good.TIMBER) > 0
		and kitchen.amount(B.Good.WATER) > 0
		and not is_full(kitchen)
	)


## Whether it has all the meals ready that it can hold.
static func is_full(kitchen: Building) -> bool:
	return kitchen.cooked >= int(kitchen.def()["most_meals"]) * B.MEAL


## Whether it cooks more than people come for.
static func is_nearly_full(kitchen: Building) -> bool:
	return kitchen.cooked >= int(kitchen.def()["most_meals"]) * B.MEAL * 3 / 4


## Whether there is a well close enough for a kitchen here.
static func is_by_a_well(sim: Colony, rect: Rect2i) -> bool:
	return Water.wells(sim).any(func(well: Building) -> bool: return middle(rect).distance_to(middle(well.rect())) <= B.KITCHEN_REACH)


static func middle(rect: Rect2i) -> Vector2:
	return Vector2(rect.position) + Vector2(rect.size - Vector2i.ONE) / 2.0


## Whether a baker works here, and is well enough to. Only ovens are any use to one.
static func has_baker(sim: Colony, kitchen: Building) -> bool:
	return kitchen.kind == Defs.KITCHEN and sim.settlers.any(func(each: Settler) -> bool:
		return each.site == kitchen.id and each.skill == B.Skill.BAKER and each.sick == 0 and not each.refuses
	)


## How many meals a barrel makes here.
static func barrel_meals(sim: Colony, kitchen: Building) -> int:
	return int(kitchen.def()["barrel_meals"]) + (B.BAKER_MEALS if has_baker(sim, kitchen) else 0)


## How far a barrel goes in the colony: as far as where the cooks are makes it, or, with
## several places, about the middle of those.
static func barrel_lasts(sim: Colony) -> int:
	var total := 0
	var count := 0
	var has_place := false
	for each in sim.buildings:
		if each.job() == Defs.Job.COOK:
			has_place = true
			if not sim.workers_at(each.id).is_empty():
				total += barrel_meals(sim, each) * B.MEAL
				count += 1
	if count > 0:
		return total / count
	return B.BARREL if has_place else B.COLD_BARREL


## Sends a cook for water. There is always the shore, so they never go without.
static func _fetch_water(sim: Colony, settler: Settler, kitchen: Building) -> bool:
	var source := Water.water_for(sim, kitchen)
	if source.is_empty():
		return false
	var well: Building = source["well"]
	return Hauling.start_haul(
		sim, settler, B.Good.WATER, B.LOAD[B.Good.WATER], source["cell"],
		well.id if well != null else Settler.FROM_GROUND, kitchen.id
	)


## Firewood for a kitchen, if there is any that isn't set aside for building.
static func _fetch_wood(sim: Colony, settler: Settler, claims: Claims, kitchen: Building) -> bool:
	var spare := Construction.lumber_to_spare(sim)
	return spare > 0 and Hauling.fetch_timber(sim, settler, claims, kitchen, mini(spare, B.LOAD[B.Good.TIMBER]))


## Food for a kitchen: the ship's provisions and fish while there are any, corn after
## that, and what has gone bad only when there is nothing else.
static func _fetch_food(sim: Colony, settler: Settler, claims: Claims, kitchen: Building, room: int) -> bool:
	for good in B.FOODS:
		if Hauling.fetch(sim, settler, claims, kitchen, good, room):
			return true
	return false


static func cook(sim: Colony, settler: Settler) -> void:
	var kitchen := sim.building_by_id(settler.to_id)
	if not can_cook(kitchen):
		settler.clear_task()
		return
	kitchen.making += 1
	if kitchen.making >= int(kitchen.def()["cook_ticks"]):
		kitchen.making = 0
		var food := Food.first_food(kitchen)
		var made := barrel_meals(sim, kitchen) * B.MEAL
		kitchen.add(food, -1)
		Food.mix_in(kitchen, B.BAD_COOKED if food == B.Good.BAD else 0, kitchen.cooked, made)
		kitchen.burned += 1
		if kitchen.burned >= int(kitchen.def()["load_barrels"]):
			kitchen.burned = 0
			kitchen.add(B.Good.TIMBER, -1)
			sim.loads_burned += 1
		# A measure of the water goes in, as good or bad as all of it together.
		var bad := roundi(float(kitchen.foul) / kitchen.amount(B.Good.WATER))
		kitchen.foul = maxi(0, kitchen.foul - bad)
		kitchen.add(B.Good.WATER, -1)
		if kitchen.amount(B.Good.WATER) == 0:
			kitchen.foul = 0
		kitchen.taint = (kitchen.taint * kitchen.cooked + bad * 100 * made) / (kitchen.cooked + made)
		kitchen.cooked += made
		sim.barrels_cooked += 1
		settler.clear_task()
