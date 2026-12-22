extends RefCounted
## Outposts: a small party sent to live farther out, with a roof, a fire and food of its
## own. They look round the country, a little farther each day, and are near at hand for
## whatever is built there. The food is all they have: when it is gone they come home,
## unless there is fishing, hunting or a field nearby to fill the outpost again.
##
## Whoever belongs to one has its id as their `post`, whatever work they are doing.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## Where someone lives and eats, or null if that is with everyone else.
static func of(sim: Colony, settler: Settler) -> Building:
	return sim.building_by_id(settler.post) if settler.post != 0 else null


static func members(sim: Colony, id: int) -> Array[Settler]:
	return sim.settlers.filter(func(each: Settler) -> bool: return each.post == id)


## The outpost whose people are at hand for a place, or null: the closest one, unless the
## landing place is closer. An outpost is its own.
static func near(sim: Colony, place: Building) -> Building:
	if place.kind == Defs.OUTPOST:
		return place
	var best: Building = null
	var middle := place.rect().get_center()
	var best_gap := minf(B.OUTPOST_REACH + 0.5, WorldMap.distance(middle, sim.map.landing))
	for post in sim.buildings:
		if post.kind == Defs.OUTPOST:
			var gap := WorldMap.distance(middle, post.rect().get_center())
			if gap < best_gap:
				best = post
				best_gap = gap
	return best


## Whether what is kept at a store can be used at a place, or put there from it. Only the
## work around an outpost has the use of it.
static func shares(sim: Colony, store: Building, place: Building) -> bool:
	return store.kind != Defs.OUTPOST or near(sim, place) == store


# --- Starting one ------------------------------------------------------------


## Why one can't go here, or "" if it can, as far as other places go.
static func distance_problem(sim: Colony, rect: Rect2i) -> String:
	if WorldMap.distance(rect.get_center(), sim.map.landing) < B.OUTPOST_APART:
		return "Too close to home. An outpost is for the country farther out."
	for other in sim.buildings:
		if other.kind == Defs.OUTPOST and WorldMap.distance(rect.get_center(), other.rect().get_center()) < B.OUTPOST_APART:
			return "Too close to another outpost."
	return ""


## Provisions at home that nobody is on their way to fetch.
static func food_at_home(sim: Colony) -> int:
	var claims := Claims.of(sim)
	var total := 0
	for store in sim.buildings:
		if store.is_food_store() and store.kind != Defs.OUTPOST:
			for good in B.FRESH:
				total += store.amount(good) - int(claims.stock.get(Vector2i(store.id, good), 0))
	return total


## Takes provisions from the stores at home, and returns how much of each good it was.
static func take_food(sim: Colony, count: int) -> Dictionary[B.Good, int]:
	var claims := Claims.of(sim)
	var taken: Dictionary[B.Good, int] = {}
	for good in B.FRESH:
		for store in sim.buildings:
			if store.is_food_store() and store.kind != Defs.OUTPOST:
				var there := store.amount(good) - int(claims.stock.get(Vector2i(store.id, good), 0))
				var some := clampi(there, 0, count)
				if some > 0:
					store.add(good, -some)
					taken[good] = taken.get(good, 0) + some
					count -= some
	return taken


static func food_problem(sim: Colony) -> String:
	var there := food_at_home(sim)
	return "You need %d barrels of food in store, and have %d." % [B.OUTPOST_FOOD, there] if there < B.OUTPOST_FOOD else ""


## Its people clear the ground they build on, and take their food with them.
static func found(sim: Colony, post: Building) -> void:
	for cell in WorldMap.cells_in(post.rect()):
		if sim.map.trees.has(cell):
			sim.map.fell_tree(cell)
	var food := take_food(sim, B.OUTPOST_FOOD)
	for good in food:
		post.add(good, food[good])


# --- Who belongs to one ------------------------------------------------------


## Someone has been sent to work somewhere. They live where that is, if there is a bed.
static func settle(sim: Colony, settler: Settler, place: Building) -> void:
	var post := near(sim, place)
	if post == null:
		settler.post = 0
	elif settler.post != post.id:
		settler.post = post.id if members(sim, post.id).size() < int(post.def()["homes"]) else 0


## For choosing people: 0 for those at hand, 1 for those at home, 2 for those who would
## have to come in from an outpost.
static func how_far(settler: Settler, post: Building) -> int:
	if settler.post == 0:
		return 1
	return 0 if post != null and settler.post == post.id else 2


## Everyone there belongs at home again. What work they have goes on.
static func call_home(sim: Colony, id: int) -> String:
	var people := members(sim, id)
	if people.is_empty():
		return "There's nobody there."
	for settler in people:
		_leave(settler)
	sim.revision += 1
	return ""


static func _leave(settler: Settler) -> void:
	settler.post = 0
	settler.home = 0  # They find another bunk that night, if there is one.
	if settler.task == Settler.Task.WANDER or settler.task == Settler.Task.NONE:
		settler.clear_task()


# --- What is kept there ------------------------------------------------------


static func is_lived_in(sim: Colony, post: Building) -> bool:
	return post.kind == Defs.OUTPOST and not post.emptying and not members(sim, post.id).is_empty()


## The barrels that stay at one for its people when the rest is moved to a storehouse.
static func kept(sim: Colony, post: Building) -> int:
	return members(sim, post.id).size() * B.OUTPOST_KEEPS if is_lived_in(sim, post) else 0


## The fresh food that could be moved out of the landing place, a storehouse or an outpost.
static func fresh_to_spare(sim: Colony, from: Building) -> int:
	return maxi(0, from.fresh() - kept(sim, from))


## Whether its people have less food than they should, counting what is on the way.
static func is_short(sim: Colony, post: Building, claims: Claims) -> bool:
	var food := post.fresh()
	for good in B.FRESH:
		food += claims.inbound.get(Vector2i(post.id, good), 0)
	return food < kept(sim, post)


## A storehouse near one with food in it, which its people can live on, or null.
static func larder(sim: Colony, post: Building) -> Building:
	for store in sim.buildings:
		if store.kind == Defs.STOREHOUSE and store.done and store.food() > 0 and near(sim, store) == post:
			return store
	return null


# --- Living there ------------------------------------------------------------


## Whether nothing is left to eat where its people live. They go home, unless there is a
## larder.
static func is_out_of_food(post: Building) -> bool:
	return post.food() == 0 and post.opened == 0


## Whether someone eats from what the colony has in common, and not at an outpost.
static func eats_in_common(sim: Colony, settler: Settler) -> bool:
	var post := of(sim, settler)
	return post == null or is_out_of_food(post)


## Nobody can live on an empty outpost. The first to go is news.
static func give_up_on(sim: Colony, settler: Settler, post: Building) -> void:
	_leave(settler)
	if not post.spent:
		post.spent = true
		sim.tell({"kind": "outpost_hungry", "name": post.title()})


## Once a day, they see a little more of the country, and what fish there are.
static func new_day(sim: Colony) -> void:
	for post in sim.buildings:
		if post.kind != Defs.OUTPOST or not post.done:
			continue
		if post.food() > 0:
			post.spent = false
		var fit := members(sim, post.id).any(func(each: Settler) -> bool: return each.sick == 0)
		if fit and post.scouted < B.OUTPOST_SEES.y:
			look_round(sim, post, mini(post.scouted + B.OUTPOST_SCOUTS, B.OUTPOST_SEES.y))


static func look_round(sim: Colony, post: Building, reach: int) -> void:
	post.scouted = reach
	var middle := post.rect().get_center()
	sim.map.explore(middle, reach)
	var fish := 0
	for spot in sim.map.fish:
		if not sim.map.known_fish.has(spot) and WorldMap.distance(spot, middle) <= reach:
			sim.map.known_fish[spot] = true
			fish += 1
	if fish > 0:
		sim.tell({"kind": "outpost_fish", "name": post.title(), "count": fish})
	if reach >= B.OUTPOST_SEES.y:
		sim.tell({"kind": "outpost_done", "name": post.title()})
	sim.revision += 1


## Barrels in all of them, and the people who live on it.
static func food_out(sim: Colony) -> int:
	var total := 0
	for post in sim.buildings:
		if post.kind == Defs.OUTPOST:
			total += post.fresh()
	return total


## How many more days the food at one would last its people, as they are.
static func days_left(sim: Colony, post: Building) -> float:
	var daily := 0.0
	for settler in members(sim, post.id):
		daily += settler.effort() * B.TICKS_PER_DAY
	daily *= mini(100, B.RATIONS[sim.ration]) / 100.0
	return (post.food() * B.BARREL + post.opened) / daily if daily > 0.0 else 0.0


## Before one is given up, its food goes back to the closest store at home.
static func bring_back(sim: Colony, post: Building) -> void:
	for good: int in post.stock.keys():
		if post.amount(good) > 0:
			Hauling.take_in(sim, good as B.Good, post.amount(good), post.cell)
	post.stock.clear()
