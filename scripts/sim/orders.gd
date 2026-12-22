extends RefCounted
## What the Council in London has told the governor to see to, and whether it is
## done. Each ship brings a new list, and is told how the last one went. The more
## of it was done, the more the next ship brings.
##
## The first year's follow the Company's instructions of 1606: a storehouse and houses
## set in order, a watch kept and the river above discovered; then corn sown, trade with
## the people of the country, and freight sent home to pay for it all.

enum Order { STOREHOUSE, COUNTRY, HOUSES, WELL, FIELDS, FRIENDS, HARVEST, STORES, SABBATH, WATCH, RIVER, FREIGHT }

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Housing := preload("res://scripts/sim/housing.gd")

## What to do before each ship. The last list is for every one after it too.
const LISTS: Array[Array] = [
	[Order.STOREHOUSE, Order.HOUSES, Order.WATCH, Order.RIVER],
	[Order.HOUSES, Order.FIELDS, Order.FRIENDS, Order.FREIGHT, Order.SABBATH],
	[Order.HOUSES, Order.WELL, Order.HARVEST, Order.STORES, Order.FRIENDS, Order.SABBATH],
]


## The orders to be carried out before the next ship.
static func current(sim: Colony) -> Array[Order]:
	var list: Array[Order] = []
	list.assign(LISTS[mini(sim.ship.landings.size(), LISTS.size() - 1)])
	var river := list.find(Order.RIVER)
	if river >= 0 and sim.map.course.is_empty() and sim.map.upstream == Vector2i.ZERO:  # There is none to discover, so the country instead.
		list[river] = Order.COUNTRY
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
		Order.WATCH:
			return Vector2i(_count(sim, Defs.WATCH_HOUSE), 1)
		Order.RIVER:
			return Vector2i(int(Exploring.has_explored(sim, Exploring.river_goal(sim))), 1)
		Order.FREIGHT:  # Lumber to spare, for the ship to take home.
			return Vector2i(maxi(0, Construction.lumber_to_spare(sim)), B.ORDER_FREIGHT)
		Order.SABBATH:  # A church built, and the Sabbath kept.
			return Vector2i(int(_count(sim, Defs.CHAPEL) > 0) + int(sim.keeps_sabbath), 2)
	return Vector2i(0, 1)


static func _count(sim: Colony, kind: String) -> int:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind == kind and each.done).size()
