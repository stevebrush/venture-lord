extends RefCounted
## A ship that won't sail home empty. Newport lay fourteen weeks at Jamestown in the winter of
## 1608, waiting for what his men took for gold, while they ate the colony's food.
##
## She goes when her hold is full, of ore from the diggings, lumber or clapboard, or else when it is
## too late in the year to wait. Until then her sailors eat from the stores every day.
##
## The Phoenix waits too, for cedar, but Captain Nelson had wintered his men so well that they
## lived on what he had with him, and "freely imparted" it. It costs nothing to send her off empty.

const B := preload("res://scripts/sim/balance.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Food := preload("res://scripts/sim/food.gd")
const Mining := preload("res://scripts/sim/mining.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Story := preload("res://scripts/sim/story.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")


## Whether there is a ship at the landing place that is waiting to be filled.
static func is_loading(sim: Colony) -> bool:
	var ship := sim.ship
	return ship.at == Ship.At.HERE and ship.hold > 0 and aboard(sim) < ship.hold and sim.day() < ship.sails_by


## Whether Newport stays on with a full hold. Where the winter is told as a story he sails on the day it ends, and a full ship only
## has his sailors eat what is theirs.
static func stays_on(sim: Colony) -> bool:
	return Story.is_told(sim) and sim.ship.at == Ship.At.HERE and sim.ship.hold > 0 and wants_gold(sim) and sim.day() < sim.ship.sails_by


## Whether there is one that takes ore from the diggings, now that her refiners have found some. Where people choose their own
## work she only wants lumber, and the gold is a page of the journal.
static func takes_ore(sim: Colony) -> bool:
	return is_loading(sim) and wants_gold(sim) and not sim.picks_work and sim.ship.has_reached(Voyages.Step.GOLD)


## Whether she is the one that came for gold.
static func wants_gold(sim: Colony) -> bool:
	return sim.ship.landings.size() == 1


## Loads in her hold.
static func aboard(sim: Colony) -> int:
	return sim.ship.cedar if not wants_gold(sim) else sim.ship.ore + sim.ship.lumber + sim.ship.boards


static func room(sim: Colony) -> int:
	return maxi(0, sim.ship.hold - aboard(sim)) if is_loading(sim) else 0


## Puts lumber aboard, out of what isn't set aside for building.
static func load_lumber(sim: Colony, count: int) -> String:
	if not is_loading(sim):
		return "There is no ship waiting to be loaded."
	count = mini(count, room(sim))
	if count <= 0 or Construction.lumber_in_hand(sim) < count:
		return "There isn't that much lumber to spare."
	count = Construction.take_lumber(sim, count)
	if wants_gold(sim):
		sim.ship.lumber += count
	else:
		sim.ship.cedar += count
	sim.revision += 1
	look_if_full(sim)
	return ""


## Ore from the diggings goes straight aboard.
static func load_ore(sim: Colony) -> void:
	sim.ship.ore += 1
	look_if_full(sim)


static func look_if_full(sim: Colony) -> void:
	if aboard(sim) >= sim.ship.hold:
		sim.tell({"kind": "ship_full"})
		Mining.close(sim)


## Once a day, her sailors help themselves.
static func new_day(sim: Colony) -> void:
	if sim.needs_off or not is_loading(sim) or not wants_gold(sim):
		return
	var claims := Claims.of(sim)
	for i in B.SAILORS_EAT:
		for store in sim.buildings:
			var good := Food.first_food(store) if store.is_food_store() else B.Good.NONE
			if good in B.FRESH and store.amount(good) > int(claims.stock.get(Vector2i(store.id, good), 0)):
				store.add(good, -1)
				sim.ship.eaten += 1
				break


## She sails, and nobody is left to dig for.
static func sail(sim: Colony) -> void:
	sim.ship.hold = 0
	Mining.close(sim)
