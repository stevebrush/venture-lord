extends RefCounted
## Eating, how long the food will last, and food going bad.
##
## People go to a kitchen when they are hungry, eat what the rations allow, and go
## back to what they were doing. If no meals are to be had, they eat cold food from
## the stores, which uses it up faster. Whoever works far from both takes cold food along, and
## comes back when it is gone.

const Tally := preload("res://scripts/sim/tally.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Coopering := preload("res://scripts/sim/coopering.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Health := preload("res://scripts/sim/health.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Households := preload("res://scripts/sim/households.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Meals := preload("res://scripts/sim/meals.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Water := preload("res://scripts/sim/water.gd")
const Burial := preload("res://scripts/sim/burial.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const SEATS := 40  ## Places to eat around a kitchen.
## Where nothing goes bad: at the stage or camp, in the smoke, and at cook fires and kitchens, which use it within
## days. Food only spoils in stores, and what was bad when the cooks fetched it stays so.
const KEEP_IT_FRESH: Array[Defs.Job] = [Defs.Job.HUNT, Defs.Job.FISH, Defs.Job.SMOKE, Defs.Job.COOK, Defs.Job.BREW]


## How many more days the colony's food would last if everyone went on as they
## are and nothing spoiled.
static func days_of_food(sim: Colony) -> float:
	return sim.once(&"days_of_food", func() -> float: return _days_of_food(sim))


static func _days_of_food(sim: Colony) -> float:
	var food := sim.total_food() * Kitchens.barrel_lasts(sim)
	for building in sim.buildings:
		food += building.cooked + building.opened
	for settler in sim.settlers:
		food += settler.packed
	var daily := eaten_a_day(sim)
	return food / daily if daily > 0.0 else 0.0


## Whole meals ready to eat, in all the kitchens.
static func meals_ready(sim: Colony) -> int:
	var total := 0
	for building in sim.buildings:
		total += building.cooked
	return total / B.MEAL


## How many days the meals that are ready would feed everyone.
static func days_of_meals(sim: Colony) -> float:
	var cooked := 0
	for building in sim.buildings:
		cooked += building.cooked
	var daily := eaten_a_day(sim)
	return cooked / daily if daily > 0.0 else 0.0


## What everyone eats in a day on these rations, if they go on as they are.
static func eaten_a_day(sim: Colony) -> float:
	var daily := 0.0
	for settler in sim.settlers:
		if settler.site >= 0 and not Homesteads.is_settled(sim, settler) and not Staff.is_hired(sim, settler):  # Explorers eat what they took with them.
			daily += settler.effort() * B.TICKS_PER_DAY
	return daily * mini(100, B.RATIONS[sim.ration]) / 100.0 + Staff.all(sim) * Kitchens.barrel_lasts(sim) / float(Staff.WEEK)


static func count_hungry(sim: Colony) -> int:
	var count := 0
	for settler in sim.settlers:
		count += int(settler.hunger_state() != Settler.Hunger.FED)
	return count


## Fresh food that goes bad here in a day, out of every 10,000 barrels.
static func spoil_rate(sim: Colony, building: Building) -> int:
	var rate := place_rate(sim, building) * spread(building) / 100
	if is_by_the_dead(sim, building):
		rate = rate * B.BODY_SPOILS / 100
	return rate * B.TIGHT_SPOILS / 100 if Coopering.keeps_tight(sim, building) else rate


static func is_by_the_dead(sim: Colony, building: Building) -> bool:
	return not sim.bodies.is_empty() and Burial.lying_near(sim, building.rect().get_center(), B.BODY_FOULS) > 0


## The same if none of it were bad already: only the place and the weather count.
static func place_rate(sim: Colony, building: Building) -> int:
	var rate := B.SPOIL_OPEN * (2 if sim.weather.raining and not Winter.is_snowing(sim) else 1)
	if building.def()["covered"] and not building.is_ruin() and not building.broken:
		rate = B.SPOIL_STORED + (B.SPOIL_DAMP - B.SPOIL_STORED) * building.damp / B.DAMPEST
	return rate


## Barrels of fresh fish and meat (`of_catch`), or else of other food, that go bad here in a day as things are.
static func lost_a_day(sim: Colony, building: Building, of_catch: bool) -> float:
	if sim.day() < B.SPOIL_FROM or building.job() in KEEP_IT_FRESH:
		return 0.0
	var fresh: int = building.amount(B.Good.CATCH)
	return float(fresh * _catch_rate(sim) if of_catch else (building.fresh() - fresh) * spoil_rate(sim, building)) / B.SPOIL_OUT_OF


## What fresh fish and meat lose in a day.
static func _catch_rate(sim: Colony) -> int:
	return B.CATCH_LOSES if sim.picks_work else B.SPOIL_CATCH


## Why a store loses food.
enum Loss { CATCH, PLACE, DEAD, RATS, LEAKS }


## Barrels that a store loses in a week as things are, by why.
static func losses(sim: Colony, store: Building) -> Dictionary[Loss, float]:
	var found: Dictionary[Loss, float] = {Loss.CATCH: 0.0, Loss.PLACE: 0.0, Loss.DEAD: 0.0, Loss.RATS: Rats.weekly(sim, store) / 10.0, Loss.LEAKS: 0.0}
	if not store.is_food_store():
		return found
	found[Loss.CATCH] = lost_a_day(sim, store, true) * 7.0
	found[Loss.PLACE] = lost_a_day(sim, store, false) * 7.0
	if is_by_the_dead(sim, store):
		found[Loss.DEAD] = found[Loss.PLACE] * (B.BODY_SPOILS - 100) / B.BODY_SPOILS
		found[Loss.PLACE] -= found[Loss.DEAD]
	if store.broken:  # Then it is as good as in the open.
		found[Loss.LEAKS] = found[Loss.PLACE]
		found[Loss.PLACE] = 0.0
	return found


## All that the stores lose in a week.
static func lost_a_week(sim: Colony) -> float:
	var total := 0.0
	for store in sim.buildings:
		for each: float in losses(sim, store).values():
			total += each
	return total


## How fast the bad barrels make the others turn, as a percentage: 100 without any.
static func spread(building: Building) -> int:
	return 100 + B.SPOIL_SPREADS * building.bad() / maxi(1, building.food())


## Has someone see to a meal, if they want one: they walk to it. Returns whether they have set off, and so have nothing else to do for now.
static func see_to_meal(sim: Colony, settler: Settler) -> bool:
	if not can_stop_to_eat(sim, settler):
		return false
	return not Militia.must_stay(sim, settler) and go_to_eat(sim, settler)


static func wants_meal(sim: Colony, settler: Settler) -> bool:
	return Shifts.wants_meal(settler) if Shifts.is_on(sim) else settler.wants_meal()


## What someone will be given, and at their own table (`at_home`) what they like.
static func portion(sim: Colony, settler: Settler, at_home := false) -> int:
	if Shifts.is_on(sim):
		return Shifts.portion(settler)
	return settler.portion(B.Ration.FULL if at_home else ration_for(sim, settler))


## Whether someone could stop for a meal now. Whoever is carrying something, or on
## the way to fetch it, sees to that first.
static func can_stop_to_eat(sim: Colony, settler: Settler) -> bool:
	if not wants_meal(sim, settler) or settler.site < 0 or settler.carrying != B.Good.NONE:
		return false
	if settler.task == Settler.Task.HUNT and not settler.is_starving():  # They finish the day's hunting first.
		return false
	if settler.task == Settler.Task.VISIT and settler.sick == 0 and not settler.is_starving():  # It is soon over.
		return false
	if settler.task in [Settler.Task.DESERT, Settler.Task.STEAL, Settler.Task.STOCKS]:
		return false
	return settler.task not in [Settler.Task.EAT, Settler.Task.HAUL]


## Sets off for the closest kitchen with a meal to spare, or else for cold food. Those who
## are far from any kitchen eat what is close to them.
## Returns false if there is neither, and then they go on with whatever they were doing.
static func go_to_eat(sim: Colony, settler: Settler) -> bool:
	var home := _own_table(sim, settler)
	var kitchen := home if home != null and Households.lives_off_loft(sim, settler) else null
	if kitchen == null:
		kitchen = _kitchen_for(sim, settler)
		# A hot meal at home is better than a long walk to another.
		if home != null and (kitchen == null or _gap(sim, settler, kitchen) > B.EATS_WITHIN) and not _waits_for_cooks(sim, settler):
			kitchen = home
	if kitchen == null or _is_far(sim, settler, kitchen):
		var store := _cold_store_for(sim, settler)
		if store != null and (kitchen == null or not _is_far(sim, settler, store)):
			kitchen = store
	if kitchen == null and Households.loft_feeds(sim, settler):
		kitchen = Households.house_of(sim, settler)
	if settler.packed > 0 and (kitchen == null or _gap(sim, settler, kitchen) > B.EATS_WITHIN or not _works_far_off(sim, settler)):
		_eat_what_they_brought(sim, settler)
		return true
	if kitchen == null:
		return false
	settler.clear_task()
	settler.task = Settler.Task.EAT
	settler.to_id = kitchen.id
	return Tasks.set_off(sim, settler)


# --- Taking food along -------------------------------------------------------


## Whether there is nothing to eat near a place, hot or cold.
static func is_far_from_food(sim: Colony, place: Building) -> bool:
	var here := Kitchens.middle(place.rect())
	return not Households.has_cooks_near(sim, here) and not sim.buildings.any(func(each: Building) -> bool:
		return each.is_food_store() and each.done and each.fresh() > 0 and Kitchens.middle(each.rect()).distance_to(here) <= B.EATS_WITHIN
	)


static func _works_far_off(sim: Colony, settler: Settler) -> bool:
	var site := sim.building_by_id(settler.site) if settler.site > 0 else null
	return site != null and is_far_from_food(sim, site)


## Before they set off for work that is far from any food, people eat, unless they have just done so, and take
## some along from the closest store. Those who are already far from the stores go on without. Returns
## whether someone is seeing to that.
static func pack_first(sim: Colony, settler: Settler) -> bool:
	# Whoever works in shifts eats between them.
	if Shifts.is_on(sim) or settler.packed > 0 or settler.site <= 0 or settler.refuses or sim.needs_off or Militia.must_stay(sim, settler) or not _works_far_off(sim, settler):
		return false
	var store := _store_to_pack_from(sim, settler)
	if store == null:
		return false
	if settler.burned >= B.EAT_AFTER / 2 and go_to_eat(sim, settler):
		return true
	settler.clear_task()
	settler.task = Settler.Task.EAT
	settler.to_id = store.id
	return Tasks.set_off(sim, settler)


## The closest store near them, sooner one with something in it that hasn't gone bad, or null.
static func _store_to_pack_from(sim: Colony, settler: Settler) -> Building:
	var claims := Claims.of(sim)
	for foods: Array[B.Good] in [B.FRESH, B.FOODS]:
		var best: Building = null
		for store in sim.buildings:
			if not store.is_food_store() or not store.done or _cold_food(store, claims) not in foods or _gap(sim, settler, store) > B.EATS_WITHIN:
				continue
			if (best == null or _gap(sim, settler, store) < _gap(sim, settler, best)) and sim.map.reachable(settler.cell(), seat(sim, settler, store.id)):
				best = store
		if best != null:
			return best
	return null


static func _pack(sim: Colony, settler: Settler, store: Building) -> void:
	_open_barrels(sim, store, B.PACKS)
	settler.packed = mini(B.PACKS, store.opened)
	settler.packed_bad = store.rancid
	store.opened -= settler.packed


## They sit down where they are.
static func _eat_what_they_brought(sim: Colony, settler: Settler) -> void:
	var place := sim.building_by_id(settler.site) if settler.site > 0 else sim.buildings[0]
	settler.clear_task()
	settler.task = Settler.Task.EAT
	settler.to_id = place.id
	settler.meal = B.EAT_TICKS
	_use_up_packed(sim, settler, place)


## `place` is where they get their water.
static func _use_up_packed(sim: Colony, settler: Settler, place: Building) -> void:
	settler.last_meal = Settler.Meal.COLD
	var wanted := portion(sim, settler)
	var served := mini(wanted, settler.packed)
	settler.packed -= served
	_swallow(sim, settler, served, wanted, Water.harm(sim, Water.water_near(sim, place)), settler.packed_bad, place)


## What they eat and drink, and the harm that it does.
static func _swallow(sim: Colony, settler: Settler, served: int, wanted: int, drank: int, ate: int, place: Building) -> void:
	settler.drank = drank
	settler.ate = ate
	var harm := (drank + ate) * served / B.MEAL
	var from_food := ate * served / B.MEAL
	Health.taint(settler, Settler.Cause.WATER, PublicHouse.harm_left(sim, settler, harm - from_food), place.id)
	Health.taint(settler, Settler.Cause.FOOD, from_food, place.id)
	settler.eat(served, wanted)


# --- Where to eat ------------------------------------------------------------


## Someone's house, if they have food there and are close enough to go home for it, or null.
static func _own_table(sim: Colony, settler: Settler) -> Building:
	if not Households.loft_feeds(sim, settler):
		return null
	var home := Households.house_of(sim, settler)
	return home if not _is_far(sim, settler, home) and sim.map.reachable(settler.cell(), seat(sim, settler, home.id)) else null


## Whether cooks close by will soon have a meal for someone who isn't really hungry yet.
static func _waits_for_cooks(sim: Colony, settler: Settler) -> bool:
	return settler.hunger < B.HUNGRY_AT and sim.buildings.any(func(each: Building) -> bool:
		return each.job() == Defs.Job.COOK and not sim.workers_at(each.id).is_empty() and Kitchens.can_cook(each) and _gap(sim, settler, each) <= B.EATS_WITHIN
	)


## Rations are cut or they aren't, once there is a storehouse to give them out from.
static func cut_rations(sim: Colony, on: bool) -> String:
	if on and sim.picks_work:
		return "People eat what they earn. Pay them less instead."
	if on and not can_cut_rations(sim):
		return "Build a storehouse first, to give them out from."
	sim.ration = B.Ration.SHORT if on else B.Ration.FULL
	return ""


static func can_cut_rations(sim: Colony) -> bool:
	return not sim.picks_work and sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.STOREHOUSE and each.done)


## What someone is given: the colony's rations, or starvation rations for anyone with
## no work, or who won't do it, once the governor has said he who does not work shall not
## eat.
static func ration_for(sim: Colony, settler: Settler) -> B.Ration:
	if Discipline.goes_without(sim, settler):
		return B.Ration.STARVATION
	return sim.ration


## The closest kitchen with enough for this one after feeding all those already on
## their way there.
static func _kitchen_for(sim: Colony, settler: Settler) -> Building:
	var promised: Dictionary[int, int] = {}
	for other in sim.settlers:
		if other.task == Settler.Task.EAT and other.meal == 0:
			promised[other.to_id] = promised.get(other.to_id, 0) + portion(sim, other)
	var least := mini(portion(sim, settler), Shifts.LEAST_EATEN if Shifts.is_on(sim) else B.MEAL)
	var best: Building = null
	var best_gap := INF
	for kitchen in sim.buildings:
		if kitchen.job() != Defs.Job.COOK:
			continue
		if kitchen.cooked - promised.get(kitchen.id, 0) < maxi(1, least):
			continue
		var gap := _gap(sim, settler, kitchen) - (kitchen.grade * Meals.WORTH_WALKING if sim.picks_work else 0.0)
		if gap < best_gap and sim.map.reachable(settler.cell(), seat(sim, settler, kitchen.id)):
			best = kitchen
			best_gap = gap
	return best


static func _is_far(sim: Colony, settler: Settler, place: Building) -> bool:
	return _gap(sim, settler, place) > (goes_to_eat(settler) if settler.hunger < B.HUNGRY_AT else B.EATS_WITHIN)


## How far someone will walk to a hot meal, sooner than eat cold food that is closer. The
## hungry don't go so far out of their way.
static func goes_to_eat(settler: Settler) -> float:
	return B.IDLE_EATS_WITHIN if settler.site == 0 else B.EATS_WITHIN


static func _gap(sim: Colony, settler: Settler, place: Building) -> float:
	return Reach.for_someone(sim, settler, place)


## The closest store with something to eat as it comes, or null. Nobody settles for
## that while cooks are at work near them, unless they are really hungry, nor walks far for
## it while they are at work anywhere. Nobody
## eats what has gone bad while there is anything else.
static func _cold_store_for(sim: Colony, settler: Settler) -> Building:
	var cooking: Array[Building] = []
	if Shifts.is_on(sim):
		if settler.hunger < B.WAITS_UNTIL:
			cooking = sim.buildings.filter(Kitchens.is_at_work.bind(sim))
	elif settler.hunger < B.HUNGRY_AT:
		cooking = sim.buildings.filter(func(each: Building) -> bool:
			return each.job() == Defs.Job.COOK and not sim.workers_at(each.id).is_empty() and Kitchens.can_cook(each)
		)
	if cooking.any(func(each: Building) -> bool: return not _is_far(sim, settler, each)):
		return null
	var claims := Claims.of(sim)
	for foods: Array[B.Good] in [B.FRESH, B.FOODS]:
		var best: Building = null
		var best_gap := INF
		for store in sim.buildings:
			if not (store.is_food_store() or Kitchens.is_unmanned(sim, store)) or (store.opened == 0 and _cold_food(store, claims) not in foods):
				continue
			var gap := WorldMap.distance(settler.cell(), store.cell)
			if gap < best_gap and sim.map.reachable(settler.cell(), seat(sim, settler, store.id)):
				best = store
				best_gap = gap
		if best != null:
			return best if cooking.is_empty() or not _is_far(sim, settler, best) else null
	return null


## What there is to open here that nobody is on their way to fetch, or NONE.
static func _cold_food(store: Building, claims: Claims) -> B.Good:
	for good in B.FOODS:
		if store.amount(good) > claims.stock.get(Vector2i(store.id, good), 0):
			return good
	return B.Good.NONE


## Opens barrels until there is enough for someone, or no more to open.
static func _open_barrels(sim: Colony, store: Building, wanted: int) -> void:
	var claims := Claims.of(sim)
	var lasts := B.COLD_BARREL
	if store.kind == Defs.HOUSE:
		lasts = B.HOME_BARREL if Households.keeper_of(sim, store) == null else B.KEPT_BARREL
	while store.opened < wanted:
		var good := _cold_food(store, claims)
		if good == B.Good.NONE:
			return
		store.add(good, -1)
		mix_in(store, B.BAD_COLD if good not in B.FRESH else 0, store.opened, lasts)
		store.opened += lasts
		sim.barrels_eaten_cold += 1


## Works out how bad the food is once a barrel has been added to what there was.
static func mix_in(building: Building, badness: int, there_was: int, more: int) -> void:
	building.rancid = (building.rancid * there_was + badness * more) / (there_was + more)


## Where someone sits down to eat, or NOWHERE if there is no way to it. Diners spread out
## around the kitchen.
static func seat(sim: Colony, settler: Settler, kitchen_id: int) -> Vector2i:
	var seats := Tasks.cells_around(sim, sim.building_by_id(kitchen_id).rect(), SEATS)
	return seats[settler.id % seats.size()] if not seats.is_empty() else Colony.NOWHERE


static func eat(sim: Colony, settler: Settler) -> void:
	if settler.meal == 0:
		var kitchen := sim.building_by_id(settler.to_id)
		if kitchen.is_food_store() and not Shifts.is_on(sim) and settler.packed == 0 and not sim.needs_off and _works_far_off(sim, settler):
			_pack(sim, settler, kitchen)
			if settler.burned < B.EAT_AFTER / 2 and settler.packed > 0:
				settler.clear_task()
				return
		if not _serve(sim, settler, kitchen):
			settler.clear_task()  # All gone. They go back to work for now.
			return
		settler.meal = B.EAT_TICKS
	settler.meal -= 1
	if settler.meal == 0:
		settler.clear_task()


## Gives someone a meal from a kitchen, store or loft. Returns false if there was nothing left.
static func _serve(sim: Colony, settler: Settler, kitchen: Building) -> bool:
	var wanted := portion(sim, settler, kitchen.kind == Defs.HOUSE)
	var is_cold := kitchen.job() != Defs.Job.COOK or (kitchen.cooked == 0 and Kitchens.is_unmanned(sim, kitchen))
	var is_home := kitchen.kind == Defs.HOUSE  # Where they have a fire of their own.
	if is_cold:
		_open_barrels(sim, kitchen, wanted)
	var served := mini(wanted, kitchen.opened if is_cold else kitchen.cooked)
	if served <= 0:
		return false
	settler.last_meal = Settler.Meal.COLD if is_cold and not is_home else Settler.Meal.HOT
	if kitchen.kind == Defs.KITCHEN and not is_cold:
		settler.last_meal = Settler.Meal.BAKED
	var harm := Water.harm(sim, Water.water_near(sim, kitchen)) if is_cold else kitchen.taint
	if sim.picks_work and not is_cold:
		settler.last_meal = Meals.SERVED[kitchen.grade]
		harm = harm * Meals.HARMS[kitchen.grade] / 100
	_swallow(sim, settler, served, wanted, harm, kitchen.rancid, kitchen)
	if kitchen.job() == Defs.Job.COOK and kitchen.is_bad_on_marsh(sim.picks_work):
		Health.taint(settler, Settler.Cause.MARSH, B.MARSH_AIR * B.MARSH_MEALS / 100 * served / B.TICKS_PER_DAY, kitchen.id)
	if kitchen.job() == Defs.Job.COOK and Nuisance.is_at(sim, kitchen, Nuisance.Kind.HOGS):
		Health.taint(settler, Settler.Cause.HOGS, B.HOG_AIR * B.HOG_MEALS / 100 * served / B.TICKS_PER_DAY, Nuisance.source_of(sim, kitchen, Nuisance.Kind.HOGS))
	if is_cold:
		kitchen.opened -= served
		WaterHouse.drink(sim, kitchen, served)
	else:
		kitchen.cooked -= served
		Tally.welcome(kitchen, settler.id)
	return true


## Whichever food a building has that is used up first.
static func first_food(building: Building) -> B.Good:
	for good in B.FOODS:
		if building.amount(good) > 0:
			return good
	return B.Good.NONE


## Fresh food goes bad a little at a time, and bad food is lost in the end. What someone
## is on their way for is left alone.
static func spoil(sim: Colony, building: Building) -> void:
	if building.food() == 0 or sim.day() < B.SPOIL_FROM or building.job() in KEEP_IT_FRESH:
		return
	var a_barrel := B.SPOIL_OUT_OF * B.TICKS_PER_DAY
	_turn_catch(sim, building, a_barrel)
	building.rot += (building.fresh() - building.amount(B.Good.CATCH)) * spoil_rate(sim, building)
	building.ruin += building.bad() * B.SPOIL_BAD
	if building.rot >= a_barrel:
		building.rot -= a_barrel
		var good := B.Good.CORN
		for each: B.Good in [B.Good.FOOD, B.Good.VEGETABLES, B.Good.CORN, B.Good.WHEAT]:
			if building.amount(each) > 0:
				good = each
				break
		if _is_unclaimed(sim, building, good):
			_turn(sim, building, good)
			sim.barrels_gone_bad += 1
			if sim.barrels_gone_bad == B.WARN_ROT:
				sim.tell({"kind": "food_bad", "at": building.title()}, building)
	if building.ruin >= a_barrel:
		building.ruin -= a_barrel
		for bad: B.Good in B.ROTTEN.values():
			if _is_unclaimed(sim, building, bad):
				building.add(bad, -1)
				sim.barrels_spoiled += 1
				break


## A barrel of something goes bad. Where people choose their own work it is simply gone.
static func _turn(sim: Colony, building: Building, good: B.Good) -> void:
	building.add(good, -1)
	if sim.picks_work:
		sim.barrels_spoiled += 1
		Tally.add(building, Tally.What.SPOILED)
		return
	building.add(B.ROTTEN.get(good, B.Good.BAD), 1)


## Fish and venison go bad in days, whatever roof they are under.
static func _turn_catch(sim: Colony, building: Building, a_barrel: int) -> void:
	building.turned += building.amount(B.Good.CATCH) * _catch_rate(sim)
	if building.turned < a_barrel:
		return
	building.turned -= a_barrel
	if _is_unclaimed(sim, building, B.Good.CATCH):
		_turn(sim, building, B.Good.CATCH)
		sim.catch_gone_bad += 1
		if sim.picks_work:
			sim.catch_lost += 1
			if sim.catch_lost < B.WARN_ROT or sim.day() < sim.catch_told + B.CATCH_TOLD_EVERY:
				return
			sim.catch_told = sim.day()
		if sim.picks_work or sim.catch_gone_bad == B.WARN_ROT:
			sim.tell({"kind": "catch_bad", "has_smokehouse": sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.SMOKEHOUSE)})


## Whether more fish and venison is coming in than the cooks can use, where people choose their own work.
static func wastes_catch(sim: Colony) -> bool:
	return sim.picks_work and maxi(sim.catch_lost, sim.catch_lost_before) >= B.WARN_ROT


## The stage or hunter's camp to have fewer people at when it is, or null: the one with the most.
static func most_wasteful(sim: Colony) -> Building:
	if not wastes_catch(sim):
		return null
	var best: Building = null
	var most := 0
	for building in sim.buildings:
		if building.kind in [Defs.FISHING_STAGE, Defs.HUNTING_CAMP] and building.done and not building.is_shut():
			var there := sim.workers_at(building.id).size()
			if there > most:
				most = there
				best = building
	return best


## Bad barrels in a store, or among what the cooks have, that nobody is on the way to fetch, so
## that they can be cleared out.
static func bad_to_clear(sim: Colony, store: Building) -> int:
	if not (store.is_food_store() or store.job() == Defs.Job.COOK):
		return 0
	var total := 0
	for bad: B.Good in B.ROTTEN.values():
		total += _to_clear(sim, store, bad)
	return total


static func _to_clear(sim: Colony, store: Building, bad: B.Good) -> int:
	return maxi(0, store.amount(bad) - int(Claims.of(sim).stock.get(Vector2i(store.id, bad), 0))) if store.amount(bad) > 0 else 0


## Once a day people throw out by themselves what has gone bad, so that it doesn't turn the rest. When little food is
## left they keep it, as they may have to eat it, and the player can still have it cleared out.
static func new_day(sim: Colony) -> void:
	if sim.day() % 7 == 0:
		sim.catch_lost_before = sim.catch_lost
		sim.catch_lost = 0
	for store in sim.buildings:
		if bad_to_clear(sim, store) > 0:
			clear_bad(sim, store.id)


static func clear_bad(sim: Colony, id: int) -> String:
	var store := sim.building_by_id(id)
	var count := bad_to_clear(sim, store) if store != null else 0
	if count == 0:
		return "Nothing there has spoiled."
	for bad: B.Good in B.ROTTEN.values():
		store.add(bad, -_to_clear(sim, store, bad))
	sim.barrels_spoiled += count
	sim.revision += 1
	return ""


static func _is_unclaimed(sim: Colony, building: Building, good: B.Good) -> bool:
	return building.amount(good) > Claims.of(sim).stock.get(Vector2i(building.id, good), 0)
