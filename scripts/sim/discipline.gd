extends RefCounted
## Theft, desertion, and the watch house that keeps them down.
##
## Someone hungry and unhappy enough may steal a barrel of food: from the landing place
## sooner than a storehouse, and sooner from a store nobody guards. They go and take it,
## carry it off somewhere quiet and eat their fill, dressed for the while as a bandit (a
## joke the design asks for). A watch house's patrolmen guard the stores near it, which
## puts thieves off, and catch most of those who try. Those caught are whipped, which
## puts the rest off for a while. Keeping the Sabbath makes all of it rarer.

const Story := preload("res://scripts/sim/story.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Tally := preload("res://scripts/sim/tally.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Crime := preload("res://scripts/sim/crime.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Town := preload("res://scripts/sim/town.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Worship := preload("res://scripts/sim/worship.gd")


const SEES := 9.0  ## Cells that a watchman sees a thief from, where they go round the whole town,
const SEES_WITH_CONSTABLE := 14.0  ## The same once a constable has come.
const LATELY := 3  ## and days that a place is the quieter for one having been there.


## The chance, in 10,000, that someone sets out to steal today.
static func theft_odds(sim: Colony, settler: Settler) -> int:
	if settler.site < 0 or settler.sick > 0 or settler.skill == B.Skill.CHAPLAIN or Story.is_told(sim) and sim.day() < Crime.FROM_AT_JAMESTOWN or sim.picks_work and sim.day() < sim.stolen_on + Crime.APART:
		return 0
	var odds := B.THEFT_ODDS * maxi(0, B.STEALS_BELOW - settler.morale) / B.STEALS_BELOW + Crime.odds(sim, settler)
	if odds == 0:
		return 0
	if settler.hunger_state() != Settler.Hunger.FED:
		odds = odds * B.HUNGRY_STEALS / 100
	if sim.keeps_sabbath and not Worship.churches(sim).is_empty():
		odds = odds * B.SABBATH_STEADIES / 100
	if sim.day() < sim.deterred_until:
		odds = odds * B.DETERRED / 100
	return odds


## A staffed watch house close enough to a store to guard it, or null.
## Where people choose their own work it is one whose man is close by just now, as they walk round the whole town.
static func guard_of(sim: Colony, store: Building) -> Building:
	if sim.picks_work:
		return _man_near(sim, store)
	for house in sim.buildings:
		if house.kind != Defs.WATCH_HOUSE or not house.done:
			continue
		var on_watch := sim.workers_at(house.id).any(func(id: int) -> bool: return sim.settler_by_id(id).sick == 0)
		if on_watch and WorldMap.distance(house.rect().get_center(), store.rect().get_center()) <= B.WATCH_REACH:
			return house
	return null


static func sees(sim: Colony) -> float:
	return SEES_WITH_CONSTABLE if Cards.has(sim, Cards.Card.CONSTABLE) else SEES


static func _man_near(sim: Colony, store: Building) -> Building:
	for house in sim.buildings:
		if house.kind != Defs.WATCH_HOUSE or not Staff.is_place(sim, house) or house.broken:
			continue
		for id in sim.workers_at(house.id):
			var man := sim.settler_by_id(id)
			if man.sick == 0 and not man.refuses and Vector2(man.cell()).distance_to(store.middle()) <= sees(sim):
				return house
	return null


## Whether the watch keeps an eye on a building, or where they go round the whole town, whether they have been there lately.
static func is_watched(sim: Colony, building: Building) -> bool:
	if sim.picks_work:
		return sim.tick_count - building.watched_on <= LATELY * B.TICKS_PER_DAY
	return guard_of(sim, building) != null


## The store a thief would go for: one with food, unguarded if there is one, the landing
## place sooner than a storehouse, the closest of those.
static func _store_to_rob(sim: Colony, settler: Settler) -> Building:
	var best: Building = null
	var best_score := INF
	for store in sim.buildings:
		if not store.is_food_store() or store.food() == 0:
			continue
		var score := WorldMap.distance(settler.cell(), store.cell)
		if sim.picks_work and score > Crime.WALKS:
			continue
		if store.kind == Defs.LANDING:
			score /= 2.0
		if guard_of(sim, store) != null:
			score += 1000.0
		if score < best_score and sim.map.reachable(settler.cell(), Food.seat(sim, settler, store.id)):
			best = store
			best_score = score
	return best


## Once a day for each person: whether they set out to steal, or run off.
static func update(sim: Colony, settler: Settler) -> void:
	settler.idle_days = settler.idle_days + 1 if settler.is_idle() and settler.task != Settler.Task.ROAD and not Crews.has_own_work(sim, settler) else 0
	settler.low_days = settler.low_days + 1 if settler.morale < B.DESERTS_BELOW else 0
	if _may_desert(sim, settler):
		return
	var odds := theft_odds(sim, settler)
	if odds == 0 or settler.carrying != B.Good.NONE:
		return
	var store := _store_to_rob(sim, settler)
	if sim.picks_work and store != null and Crime.why(sim, settler) != Crime.Why.NEED and sim.rng.randi_range(1, 100) <= Crime.VANDALS and Crime.to_smash(sim, settler) != null:
		store = Crime.to_smash(sim, settler)
	if store == null:
		return
	if guard_of(sim, store) != null:
		odds = odds * B.GUARDED_ODDS / 100
	if sim.rng.randi_range(1, 10000) > odds:
		return
	set_out(sim, settler, store)


## Sends somebody off to steal, if there is anything to be had.
## Off to a store, or in Survival to anything they would smash.
static func set_out(sim: Colony, settler: Settler, what: Building = null) -> bool:
	var store := what if what != null else _store_to_rob(sim, settler)
	if store == null:
		return false
	settler.clear_task()
	settler.task = Settler.Task.STEAL
	settler.to_id = store.id
	settler.path = sim.map.find_path(settler.cell(), Food.seat(sim, settler, store.id))
	return true


## Once they get there: caught, or away with a barrel; and once they are somewhere quiet,
## they eat their fill of it, and leave the rest.
static func steal(sim: Colony, settler: Settler) -> void:
	var store := sim.building_by_id(settler.to_id)
	if settler.carrying == B.Good.FOOD:
		settler.carrying = B.Good.NONE
		settler.hunger = 0
		settler.burned = 0
		settler.since_meal = 0
		settler.last_meal = Settler.Meal.COLD
		settler.drank = 0  # They minded the water of the meal before.
		settler.clear_task()
		sim.wrecks.append(Vector3i(settler.cell().x, settler.cell().y, sim.day() + (Crime.LIES if sim.picks_work else B.WRECK_DAYS)))
		sim.revision += 1
		return
	var is_to_smash := sim.picks_work and store != null and not store.is_food_store()
	if store == null or store.food() == 0 and not is_to_smash:
		settler.clear_task()
		return
	var guard := guard_of(sim, store)
	if guard != null and sim.rng.randi_range(1, 100) <= B.CAUGHT:
		settler.clear_task()
		settler.punished_until = sim.day() + B.PUNISHED_DAYS
		sim.deterred_until = sim.day() + B.DETERRED_DAYS
		sim.thieves_caught += 1
		Tally.add(guard, Tally.What.CAUGHT)
		sim.tell({"kind": "caught", "name": settler.name, "store": store.title(), "why": Crime.why(sim, settler) if sim.picks_work else -1, "smashed": is_to_smash}, store)
		_lead_to_stocks(sim, settler, guard)
		return
	if is_to_smash:
		settler.clear_task()
		Crime.smash(sim, store)
		return
	store.add(Food.first_food(store), -1)
	if sim.picks_work:
		Crime.shake(sim)
	sim.thefts += 1
	sim.stolen_on = sim.day()
	Tally.add(store, Tally.What.STOLEN)
	sim.tell({"kind": "theft", "store": store.title()}, store)
	settler.carrying = B.Good.FOOD
	settler.load = 1
	settler.bandit_until = sim.tick_count + B.BANDIT_TICKS
	settler.path = sim.map.find_path(settler.cell(), _hideout(sim, settler, store))


## This month's thieves, and how many of them were caught.
static func this_month(sim: Colony) -> Vector2i:
	var got_away := 0
	var caught := 0
	for building in sim.buildings:
		got_away += Tally.of(building, Tally.What.STOLEN, Tally.When.THIS_MONTH)
		caught += Tally.of(building, Tally.What.CAUGHT, Tally.When.THIS_MONTH)
	return Vector2i(got_away + caught, caught)


## The watch house takes the thief to its stocks, or its whipping post, to be seen there.
static func _lead_to_stocks(sim: Colony, settler: Settler, house: Building) -> void:
	# The stocks stand before it, on the side away from the lookout.
	var front := house.middle() + house.turned_round(Vector2(0, 1.5))
	var beside := Colony.NOWHERE
	for cell in sim.map.cells_beside(house.rect()):
		if sim.map.is_walkable(cell) and sim.map.reachable(settler.cell(), cell):
			if beside == Colony.NOWHERE or Vector2(cell).distance_to(front) < Vector2(beside).distance_to(front):
				beside = cell
	if beside == Colony.NOWHERE:
		return
	settler.task = Settler.Task.STOCKS
	settler.to_id = house.id
	settler.held_until = 0
	settler.path = sim.map.find_path(settler.cell(), beside)


static func sit_in_stocks(sim: Colony, settler: Settler) -> void:
	if sim.building_by_id(settler.to_id) == null:
		settler.held_until = 0
		settler.clear_task()
	elif settler.held_until == 0:
		settler.held_until = sim.tick_count + B.STOCKS_TICKS
	elif sim.tick_count >= settler.held_until:
		settler.held_until = 0
		settler.clear_task()


## Whether someone is held in the stocks now, and not still on the way.
static func in_stocks(settler: Settler) -> bool:
	return settler.task == Settler.Task.STOCKS and settler.path.is_empty() and settler.held_until > 0


## Clears away the broken barrels that have lain long enough.
static func new_day(sim: Colony) -> void:
	var before := sim.wrecks.size()
	sim.wrecks.assign(sim.wrecks.filter(func(wreck: Vector3i) -> bool: return wreck.z > sim.day()))
	if sim.wrecks.size() != before:
		sim.revision += 1


## Somewhere a little way off from the store, out of the way.
static func _hideout(sim: Colony, settler: Settler, store: Building) -> Vector2i:
	for attempt in 20:
		var way := Vector2.from_angle(sim.rng.randf() * TAU) * B.HIDEOUT
		var cell := store.rect().get_center() + Vector2i(way.round())
		if sim.map.in_bounds(cell) and sim.map.is_walkable(cell) and sim.map.reachable(settler.cell(), cell):
			return cell
	return settler.cell()


## Patrolmen walk round the stores their watch house guards, stopping at each a while. What thieves have left lying comes first.
static func find_patrol_work(sim: Colony, settler: Settler, house: Building) -> bool:
	var mess := Crime.to_clear(sim, settler)
	if mess != Colony.NOWHERE:
		_patrol_to(sim, settler, house, mess)
		return true
	if sim.picks_work:
		return _go_the_rounds(sim, settler, house)
	var rounds: Array[Building] = []
	for store in sim.buildings:
		if store.is_food_store() and WorldMap.distance(house.rect().get_center(), store.rect().get_center()) <= B.WATCH_REACH:
			rounds.append(store)
	var at := house if rounds.is_empty() else rounds[sim.rng.randi_range(0, rounds.size() - 1)]
	var around := at.rect().grow(1)
	for attempt in 8:
		var cell := around.position + Vector2i(sim.rng.randi_range(0, around.size.x - 1), sim.rng.randi_range(0, around.size.y - 1))
		if sim.map.is_walkable(cell) and sim.map.reachable(settler.cell(), cell):
			_patrol_to(sim, settler, house, cell)
			return true
	return false


## All that the watch keeps an eye on.
static func stops(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(place: Building) -> bool:
		return place.done and not place.dismantling and place.kind != Defs.OUTPOST and (place.is_food_store() and place.food() > 0 or place.kind in [Defs.PUBLIC_HOUSE, Defs.HOG_PEN])
	)


## Whether the watch will keep an eye on it once it is finished and has something in it.
static func will_be_watched(place: Building) -> bool:
	return place.kind in [Defs.STOREHOUSE, Defs.PUBLIC_HOUSE, Defs.HOG_PEN]


## They go wherever none of them has been for longest, of what is closer to their watch house than to another.
static func _go_the_rounds(sim: Colony, settler: Settler, house: Building) -> bool:
	var order: Array = []
	for place in Staff.served(sim, house):
		if not sim.settlers.any(func(each: Settler) -> bool: return each != settler and each.task == Settler.Task.PATROL and each.from_id == place.id):
			order.append([place.watched_on, WorldMap.distance(settler.cell(), place.cell), place.id])
	order.sort()
	order.append([0, 0.0, house.id])
	for stop: Array in order:
		if stop[2] != house.id and not Staff.has_time(sim, settler, sim.building_by_id(stop[2])):
			continue
		var beside := sim.map.cells_beside(sim.building_by_id(stop[2]).rect()).filter(func(cell: Vector2i) -> bool: return sim.map.is_walkable(cell) and sim.map.reachable(settler.cell(), cell))
		if not beside.is_empty():
			_patrol_to(sim, settler, house, beside[sim.rng.randi_range(0, beside.size() - 1)])
			settler.from_id = stop[2]
			return true
	return false


static func _patrol_to(sim: Colony, settler: Settler, house: Building, cell: Vector2i) -> void:
	settler.task = Settler.Task.PATROL
	settler.to_id = house.id
	settler.target = cell
	settler.path = sim.map.find_path(settler.cell(), cell)


static func patrol(sim: Colony, settler: Settler) -> void:
	settler.load += 1
	if sim.picks_work and settler.from_id > 0:
		var place := sim.building_by_id(settler.from_id)
		if place != null:
			place.watched_on = sim.tick_count
	if settler.load >= B.PATROL_STINT:
		if sim.picks_work:
			Crime.clear(sim, settler.target)
		settler.clear_task()


## The chance, in 10,000, that someone runs off today.
static func desert_odds(sim: Colony, settler: Settler) -> int:
	if settler.site < 0 or settler.low_days < B.LOW_DAYS or not sim.neighbors.is_met or settler.skill == B.Skill.CHAPLAIN:
		return 0
	var odds := B.DESERT_ODDS
	if sim.keeps_sabbath and not Worship.churches(sim).is_empty():
		odds = odds * B.SABBATH_STEADIES / 100
	if sim.buildings.any(func(house: Building) -> bool: return house.kind == Defs.WATCH_HOUSE and house.done and not sim.workers_at(house.id).is_empty()):
		odds = odds * B.WATCH_KEEPS / 100
	return odds


static func _may_desert(sim: Colony, settler: Settler) -> bool:
	if settler.task == Settler.Task.DESERT:
		return true
	var odds := desert_odds(sim, settler)
	if odds == 0 or sim.rng.randi_range(1, 10000) > odds:
		return false
	var to := sim.map.town
	if Town.is_gone(sim) or not sim.map.reachable(settler.cell(), to):
		return false
	Tasks.give_up(sim, settler)
	settler.site = 0
	settler.task = Settler.Task.DESERT
	settler.path = sim.map.find_path(settler.cell(), to)
	return true


## On the way: once out of sight of the colony, they are gone, with whatever they took.
static func desert(sim: Colony, settler: Settler) -> void:
	if WorldMap.distance(settler.cell(), sim.map.landing) < B.GONE_AT and not settler.path.is_empty():
		return
	sim.settlers.erase(settler)
	sim.deserted.append({"name": settler.name, "day": sim.day(), "took": settler.tool})
	sim.neighbors.regard = maxi(0, sim.neighbors.regard - B.DESERTER_TELLS)
	sim.tell({"kind": "deserted", "name": settler.name, "took": settler.tool, "to": sim.neighbors.people()["name"]})
	sim.revision += 1


static func has_watch(sim: Colony) -> bool:
	return sim.buildings.any(func(house: Building) -> bool: return house.kind == Defs.WATCH_HOUSE and house.done)


## Whether someone is on starvation rations under that rule: they won't work, or have had
## nothing to do for so long that it can't be put down to the governor, who has a while
## to find other work for people whose building is finished or whose fish are gone.
static func goes_without(sim: Colony, settler: Settler) -> bool:
	if not sim.no_work_no_food or settler.site < 0 or settler.sick > 0:
		return false
	return settler.refuses or (settler.is_idle() and settler.idle_days >= B.IDLE_FED and not Crews.has_own_work(sim, settler))


## John Smith's rule, which needs a watch to see it kept.
static func rule_idle(sim: Colony, on: bool) -> String:
	if on and sim.picks_work:
		return "People eat what they earn."
	if on and not has_watch(sim):
		return "Build a watch house first, to see it kept."
	sim.no_work_no_food = on
	return ""

