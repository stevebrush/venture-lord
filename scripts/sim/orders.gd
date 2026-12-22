extends RefCounted
## What the Council in London has told the governor to see to, and whether it is
## done. Each ship brings a new list, and is told how the last one went. The more
## of it was done, the more the next ship brings.

enum Order { STOREHOUSE, COUNTRY, FISHERY, HOUSES, WELL, FIELDS, FRIENDS, HARVEST, STORES, SABBATH }

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Housing := preload("res://scripts/sim/housing.gd")

## What to do before each ship. The last list is for every one after it too.
const LISTS: Array[Array] = [
	[Order.STOREHOUSE, Order.COUNTRY, Order.FISHERY, Order.HOUSES],
	[Order.HOUSES, Order.WELL, Order.FIELDS, Order.FRIENDS, Order.SABBATH],
	[Order.HOUSES, Order.HARVEST, Order.STORES, Order.FRIENDS, Order.SABBATH],
]


## The orders to be carried out before the next ship.
static func current(sim: Colony) -> Array[Order]:
	var list: Array[Order] = []
	list.assign(LISTS[mini(sim.ship.landings.size(), LISTS.size() - 1)])
	return list


static func is_met(sim: Colony, order: Order) -> bool:
	var count := progress(sim, order)
	return count.x >= count.y


## How much of an order is done, out of how much there is to do.
static func progress(sim: Colony, order: Order) -> Vector2i:
	match order:
		Order.STOREHOUSE:
			return Vector2i(_count(sim, Defs.STOREHOUSE), 1)
		Order.COUNTRY:
			return Vector2i(int(Exploring.has_explored(sim, Expedition.Goal.TOWN)), 1)
		Order.FISHERY:
			return Vector2i(_count(sim, Defs.FISHING_STAGE), 1)
		Order.HOUSES:
			return Vector2i(Housing.housed(sim), maxi(1, sim.settlers.size()))
		Order.WELL:
			return Vector2i(_count(sim, Defs.WELL), 1)
		Order.FIELDS:
			return Vector2i(_count(sim, Defs.FIELD), B.ORDER_FIELDS)
		Order.FRIENDS:
			return Vector2i(int(sim.neighbors.regard >= B.ORDER_REGARD), 1)
		Order.HARVEST:
			return Vector2i(Farming.season_corn(sim), B.ORDER_HARVEST)
		Order.STORES:
			return Vector2i(sim.total_food(), B.ORDER_STORES)
		Order.SABBATH:  # A church built, and the Sabbath kept.
			return Vector2i(int(_count(sim, Defs.CHAPEL) > 0) + int(sim.keeps_sabbath), 2)
	return Vector2i(0, 1)


static func _count(sim: Colony, kind: String) -> int:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind == kind and each.done).size()
