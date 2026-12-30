extends RefCounted
## Rats, which come ashore with the first ship from England and live where food is stored.
## They breed until there are as many as the food there can keep, which is far more in one
## full store than in two that are half full, and leave when it is gone. The loft of a house
## holds too little to keep any.

const Tally := preload("res://scripts/sim/tally.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Coopering := preload("res://scripts/sim/coopering.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Reach := preload("res://scripts/sim/reach.gd")

## What they go for first. Seed corn is kept out of their reach.
const EATEN: Array[B.Good] = [B.Good.CORN, B.Good.WHEAT, B.Good.VEGETABLES, B.Good.FOOD, B.Good.CATCH, B.Good.BAD_CORN, B.Good.BAD, B.Good.BAD_CATCH]


static func are_ashore(sim: Colony) -> bool:
	return sim.rats_from >= 0


## Whether they can live somewhere. They keep to the colony, and don't follow food into the
## country.
static func can_live_in(building: Building) -> bool:
	return building.done and building.kind in [Defs.LANDING, Defs.STOREHOUSE]


static func come_ashore(sim: Colony) -> void:
	if not are_ashore(sim):
		sim.rats_from = sim.day()


## How many the food in a place can keep, in time.
static func most(building: Building) -> int:
	var food := building.food()
	return food * mini(food, B.RATS_CROWD) / B.RATS_CROWD


## How much they eat or foul in one place in a day, out of B.RATS_EAT_OUT_OF barrels. They
## get at less of what is in tight casks.
static func _eaten(sim: Colony, building: Building) -> int:
	var eaten := building.rats * B.RATS_EAT
	return eaten * B.TIGHT_GNAWED / 100 if eaten > 0 and Coopering.keeps_tight(sim, building) else eaten


## The same in barrels a week, times ten.
static func weekly(sim: Colony, building: Building) -> int:
	return _eaten(sim, building) * 70 / B.RATS_EAT_OUT_OF


## Whether there are enough of them in a store near here to run about it at night.
static func bother(sim: Colony, place: Building) -> bool:
	if sim.picks_work:
		return sim.buildings.any(func(store: Building) -> bool:
			return store.rats >= B.RATS_BOTHER and Reach.touches(store.rect(), B.RATS_ROAM, place.rect())
		)
	return sim.buildings.any(func(store: Building) -> bool:
		return store.rats >= B.RATS_BOTHER and store.middle().distance_to(place.middle()) <= B.RATS_ROAM
	)


static func new_day(sim: Colony) -> void:
	if not are_ashore(sim) or sim.needs_off:
		return
	for building in sim.buildings:
		if not can_live_in(building):
			continue
		var room := most(building)
		var was := building.rats
		if building.rats <= room:
			building.rats = mini(room, building.rats + (B.OFTEN_RATS + ceili(building.rats * B.OFTEN_RATS / 100.0) if sim.ship.is_often else B.RATS_COME + building.rats * B.RATS_BREED / 100))
		else:
			building.rats -= ceili((building.rats - room) * B.RATS_LEAVE / 100.0)
		if sim.picks_work and building.rats >= B.RATS_BOTHER and sim.day() >= building.rats_told + B.RATS_TOLD_EVERY:
			if was < B.RATS_BOTHER:
				building.rats_told = sim.day()
				sim.tell({"kind": "rats", "name": building.title(), "weekly": weekly(sim, building)}, building)
		building.gnawed += _eaten(sim, building)
		while building.gnawed >= B.RATS_EAT_OUT_OF:
			building.gnawed -= B.RATS_EAT_OUT_OF
			_eat_one(sim, building)


## What someone is on their way for is left alone.
static func _eat_one(sim: Colony, building: Building) -> void:
	var claims := Claims.of(sim)
	for good in EATEN:
		if building.amount(good) > int(claims.stock.get(Vector2i(building.id, good), 0)):
			building.add(good, -1)
			sim.barrels_gnawed += 1
			Tally.add(building, Tally.What.GNAWED)
			return
