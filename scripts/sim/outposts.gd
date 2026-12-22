extends RefCounted
## Outposts: a small store of food in the wilderness. Putting one up shows the country
## round it, and people who work near it can eat there and not walk home. The
## barrels lie in the open and spoil as they do at the landing place, and nobody lives
## there. Once there is a storehouse near it, it has done its work.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## The outpost that a place is near enough to use for a store, or null: the closest one,
## unless the landing place is closer.
static func near(sim: Colony, place: Building) -> Building:
	var best: Building = null
	var middle := place.rect().get_center()
	var best_gap := minf(B.OUTPOST_REACH + 0.5, WorldMap.distance(middle, sim.map.landing))
	for post in sim.buildings:
		if post.kind == Defs.OUTPOST and post != place:
			var gap := WorldMap.distance(middle, post.rect().get_center())
			if gap < best_gap:
				best = post
				best_gap = gap
	return best


## Why one can't go here, or "" if it can, as far as other places go.
static func distance_problem(sim: Colony, rect: Rect2i) -> String:
	if WorldMap.distance(rect.get_center(), sim.map.landing) < B.OUTPOST_APART:
		return "Too close to home. An outpost is for the country farther out."
	for other in sim.buildings:
		if other.kind == Defs.OUTPOST and WorldMap.distance(rect.get_center(), other.rect().get_center()) < B.OUTPOST_APART:
			return "Too close to another outpost."
	return ""


# --- Its food ----------------------------------------------------------------


## Fresh food in all the stores that nobody is on their way to fetch.
static func food_in_store(sim: Colony) -> int:
	var claims := Claims.of(sim)
	var total := 0
	for store in sim.buildings:
		if store.is_food_store():
			for good in B.FRESH:
				total += store.amount(good) - int(claims.stock.get(Vector2i(store.id, good), 0))
	return total


## Takes food out of the stores for people who are leaving, from other outposts last.
## Returns how much of each good it was.
static func take_food(sim: Colony, count: int) -> Dictionary[B.Good, int]:
	var claims := Claims.of(sim)
	var taken: Dictionary[B.Good, int] = {}
	for is_outpost: bool in [false, true]:
		for good in B.FRESH:
			for store in sim.buildings:
				if store.is_food_store() and (store.kind == Defs.OUTPOST) == is_outpost:
					var there := store.amount(good) - int(claims.stock.get(Vector2i(store.id, good), 0))
					var some := clampi(there, 0, count)
					if some > 0:
						store.add(good, -some)
						taken[good] = taken.get(good, 0) + some
						count -= some
	return taken


static func food_problem(sim: Colony) -> String:
	var there := food_in_store(sim)
	return "You need %d barrels of food in store, and have %d." % [B.OUTPOST_FOOD, there] if there < B.OUTPOST_FOOD else ""


# --- Putting one up ----------------------------------------------------------


## The builders clear the ground, and bring the food with them.
static func found(sim: Colony, post: Building) -> void:
	for cell in WorldMap.cells_in(post.rect()):
		if sim.map.trees.has(cell):
			sim.map.fell_tree(cell)
	var food := take_food(sim, B.OUTPOST_FOOD)
	for good in food:
		post.add(good, food[good])


## If it is given up before it is finished, the food goes back.
static func bring_back(sim: Colony, post: Building) -> void:
	for good: int in post.stock.keys():
		if post.amount(good) > 0:
			Hauling.take_in(sim, good as B.Good, post.amount(good), post.cell)
	post.stock.clear()


## Once it is up, the country round it is known, and what fish there are.
static func look_round(sim: Colony, post: Building) -> void:
	var middle := post.rect().get_center()
	sim.map.explore(middle, B.OUTPOST_SEES)
	var fish := 0
	for spot in sim.map.fish:
		if not sim.map.known_fish.has(spot) and WorldMap.distance(spot, middle) <= B.OUTPOST_SEES:
			sim.map.known_fish[spot] = true
			fish += 1
	sim.tell({"kind": "outpost", "name": post.title(), "fish": fish})
	sim.revision += 1
