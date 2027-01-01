extends RefCounted
## What the Council in London has told the governor to see to, and whether it is
## done. Each ship brings a new list, and is told how the last one went. The more
## of it was done, the more the next ship brings.
##
## The first year's follow the Company's instructions of 1606: a storehouse and houses
## set in order, and the river discovered; then a watch kept, corn sown, trade with
## the people of the country, and clapboard and barrel staves sent home to pay for it all.

enum Order { STOREHOUSE, COUNTRY, HOUSES, FIELDS, FRIENDS, HARVEST, STORES, SABBATH, WATCH, RIVER, STAVES, GOLD, SURVIVORS, CLAPBOARD, TAR, LUMBER_CAMPS, FORT, COOK_FIRE, WELL, SPRING, LOAD }

const Worship := preload("res://scripts/sim/worship.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Chapter := preload("res://scripts/sim/chapter.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exports := preload("res://scripts/sim/exports.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Fort := preload("res://scripts/sim/fort.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Story := preload("res://scripts/sim/story.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Town := preload("res://scripts/sim/town.gd")
const Housing := preload("res://scripts/sim/housing.gd")

## What to do before each ship. The last list is for every one after it too.
const LISTS: Array[Array] = [
	[Order.STOREHOUSE, Order.HOUSES, Order.RIVER, Order.SURVIVORS],
	[Order.HOUSES, Order.WATCH, Order.FIELDS, Order.FRIENDS, Order.CLAPBOARD, Order.STAVES, Order.SABBATH],
	[Order.HOUSES, Order.HARVEST, Order.STORES, Order.FRIENDS, Order.CLAPBOARD, Order.STAVES, Order.SABBATH],
]


## The same for Jamestown, whose ships come when the real ones did. The first supply wanted
## gold, and its orders stand until the autumn, as the Phoenix brings none.
const JAMESTOWN_LISTS: Array[Array] = [
	[Order.STOREHOUSE, Order.HOUSES, Order.RIVER, Order.SURVIVORS],
	[Order.GOLD, Order.HOUSES, Order.CLAPBOARD, Order.SABBATH],
	[Order.HOUSES, Order.HARVEST, Order.STORES, Order.FRIENDS, Order.WATCH, Order.STAVES],
]


## The same where people choose their own work, and there are no trips along the river, coopers or clapboard. While a chapter is on
## CHAPTER has the first two instead. The second supply brought men from Germany and Poland to make pitch and tar.
const CORE_LISTS: Array[Array] = [
	[Order.COOK_FIRE, Order.STOREHOUSE, Order.HOUSES, Order.SURVIVORS],
	[Order.HOUSES, Order.FIELDS, Order.STORES],
	[Order.HOUSES, Order.HARVEST, Order.STORES, Order.FRIENDS, Order.WATCH, Order.TAR],
]


## While the first chapter is on: before the first supply comes, and then before Newport sails again. The first of each is the one
## that the chapter is lost by.
const CHAPTER: Array[Array] = [
	[Order.SURVIVORS, Order.COOK_FIRE, Order.WELL, Order.STOREHOUSE, Order.HOUSES],
	[Order.SPRING, Order.HOUSES, Order.FIELDS, Order.LOAD],
]
const CHAPTER_FIELDS := 2


## What there is to do there before Newport sails. Nobody in London judges it: what comes of the wall is his cannon.
const OPENING: Array[Order] = [Order.LUMBER_CAMPS, Order.FORT]
const LUMBER_CAMPS := 2
const ALIVE := 38  ## As many as really were. Settlers when the first ship from England comes, which also tells the player to wait for her.


## Whether London gives any. In Survival there is only what the next rank takes. See ranks.gd.
static func are_given(sim: Colony) -> bool:
	return sim.ship.is_real or not sim.picks_work


static func lists(sim: Colony) -> Array[Array]:
	if not are_given(sim):
		return [[]]
	if sim.picks_work:
		return CORE_LISTS
	return JAMESTOWN_LISTS if sim.ship.is_real else LISTS


## The building that each of these takes. The ship that brings the order brings the means to
## make it too, so that the engineer can be asked to work it out. See research.gd.
const TAKES := {Order.WATCH: Defs.WATCH_HOUSE, Order.STAVES: Defs.COOPERAGE, Order.SABBATH: Defs.CHAPEL}


## Every building that London has ordered so far.
static func asked_for(sim: Colony) -> Array[String]:
	var kinds: Array[String] = []
	var all := lists(sim)
	for i in mini(sim.ship.with_letters().size() + 1, all.size()):
		for order: Order in all[i]:
			if TAKES.has(order) and not kinds.has(TAKES[order]):
				kinds.append(TAKES[order])
	return kinds


## Those that the last letter was the first to ask for.
static func newly_asked(sim: Colony) -> Array[String]:
	var kinds: Array[String] = []
	var all := lists(sim)
	var now := mini(sim.ship.with_letters().size(), all.size() - 1)
	for order: Order in TAKES:
		if all[now].has(order) and not all.slice(0, now).any(func(list: Array) -> bool: return list.has(order)):
			kinds.append(TAKES[order])
	return kinds


## The orders to be carried out before the next ship.
static func current(sim: Colony) -> Array[Order]:
	var list: Array[Order] = []
	if Story.is_opening(sim):
		list.assign(OPENING.filter(func(order: Order) -> bool: return order != Order.FORT or Fort.is_told(sim)))
		return list
	if Chapter.is_on(sim):
		list.assign(CHAPTER[mini(sim.ship.landings.size(), 1)])
		return list
	var all := lists(sim)
	var letters := sim.ship.with_letters().size()
	list.assign(all[mini(letters, all.size() - 1)])
	var river := list.find(Order.RIVER)
	if river >= 0 and sim.map.course.is_empty() and sim.map.upstream == Vector2i.ZERO:  # There is none to discover, so the country instead.
		list[river] = Order.COUNTRY
	if Town.is_gone(sim) and sim.others.is_empty():  # There is nobody left to be friends with.
		list.erase(Order.FRIENDS)
	return list


## Loads of clapboard ready for the first ship, out of what would please London. It isn't an
## order, so nothing is lost by leaving it: but whoever sends it is thought better of, and the
## next ship brings more, as for an order. (0, 0) when there is no such thing to be had.
static func bonus(sim: Colony) -> Vector2i:
	return Vector2i(sim.clapboard, B.BONUS_CLAPBOARD) if Clapboard.is_bonus(sim) else Vector2i.ZERO


## More than half of those who landed, or a round number where people choose their own work.
static func survivors_wanted(sim: Colony) -> int:
	return ALIVE if sim.picks_work else sim.landed / 2 + 1


## Whether nobody can say that it is done until the ship is here.
static func waits_for_ship(order: Order) -> bool:
	return order in [Order.SURVIVORS, Order.SPRING]


## Whether the chapter is lost without it.
static func is_vital(sim: Colony, order: Order) -> bool:
	return Chapter.is_on(sim) and order in [Order.SURVIVORS, Order.SPRING]


static func is_met(sim: Colony, order: Order) -> bool:
	var count := progress(sim, order)
	return count.x >= count.y


## Whether it is too late to carry one out before the next ship: the ship that wanted gold has sailed, or is full of something else, or
## too few are alive, as nobody else comes before she does.
static func is_failed(sim: Colony, order: Order) -> bool:
	if is_met(sim, order):
		return false
	match order:
		Order.GOLD:
			return not sim.ship.landings.is_empty() and not (Lading.is_loading(sim) and Lading.wants_gold(sim))
		Order.SURVIVORS:  # Until she is here, which is when it counts.
			return sim.ship.landings.is_empty()
		Order.SPRING:
			return true
	return false


## How much of an order is done, out of how much there is to do.
static func progress(sim: Colony, order: Order) -> Vector2i:
	match order:
		Order.STOREHOUSE:
			return Vector2i(_count(sim, Defs.STOREHOUSE), 1)
		Order.LUMBER_CAMPS:
			return Vector2i(_count(sim, Defs.LUMBER_CAMP), LUMBER_CAMPS)
		Order.FORT:
			return Vector2i(int(Palisade.standing(sim).any(Fort.is_closed)), 1)
		Order.COOK_FIRE:
			return Vector2i(mini(1, _count(sim, Defs.COOK_FIRE) + _count(sim, Defs.KITCHEN)), 1)
		Order.COUNTRY:
			return Vector2i(int(Exploring.has_explored(sim, Expedition.Goal.TOWN)), 1)
		Order.HOUSES:
			return Vector2i(Housing.housed(sim), maxi(1, sim.settlers.size()))
		Order.FIELDS:
			return Vector2i(_count(sim, Defs.FIELD), CHAPTER_FIELDS if Chapter.is_on(sim) else B.ORDER_FIELDS)
		Order.FRIENDS:
			var best := sim.neighbors.regard
			if Town.is_gone(sim):  # It is those farther off who matter then.
				for goal in sim.others:
					best = maxi(best, sim.others[goal].regard if sim.others[goal].is_met else 0)
			return Vector2i(int(best >= B.ORDER_REGARD), 1)
		Order.HARVEST:
			return Vector2i(Farming.season_corn(sim), B.ORDER_HARVEST)
		Order.STORES:
			return Vector2i(sim.total_food(), B.ORDER_STORES)
		Order.WATCH:
			return Vector2i(_count(sim, Defs.WATCH_HOUSE), 1)
		Order.RIVER:
			var up := int(Exploring.has_explored(sim, Exploring.river_goal(sim)))
			if sim.map.upstream == Vector2i.ZERO:
				return Vector2i(up, 1)
			return Vector2i(up + int(Exploring.trips_done(sim, Exploring.down_goal(sim)) > 0), 2)
		Order.SURVIVORS:
			return Vector2i(sim.settlers.size(), survivors_wanted(sim))
		Order.SPRING:
			return Vector2i(sim.settlers.size(), Chapter.WANTED)
		Order.WELL:
			return Vector2i(mini(1, _count(sim, Defs.WELL)), 1)
		Order.LOAD:
			return Vector2i(Lading.aboard(sim), sim.ship.hold)
		Order.STAVES:  # For the ship to take home.
			return Vector2i(sim.staves, B.ORDER_STAVES)
		Order.TAR:
			return Vector2i(sim.tar, Exports.CARGO)
		Order.CLAPBOARD:  # With what is aboard already, if a ship is waiting to be filled.
			return Vector2i(sim.clapboard + Clapboard.sent(sim), B.ORDER_CLAPBOARD)
		Order.GOLD:  # As far as anyone here can tell.
			return Vector2i(sim.ship.ore, B.ORDER_ORE)
		Order.SABBATH:  # A church built, and the Sabbath kept.
			return Vector2i(int(_count(sim, Defs.CHAPEL) > 0) + int(Worship.keeps(sim) if sim.picks_work else sim.keeps_sabbath), 2)
	return Vector2i(0, 1)


static func _count(sim: Colony, kind: String) -> int:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind == kind and each.done).size()
