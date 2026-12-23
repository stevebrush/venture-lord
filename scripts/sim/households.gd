extends RefCounted
## Families, and the houses they share with a few lodgers. Each house has a loft for corn,
## which is the household's own: the governor can't ration it, trade it or send it anywhere.
## They fill it while the colony has plenty, and live off it when the stores run low.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Worship := preload("res://scripts/sim/worship.gd")


## Whether any woman has ever come to the colony, and with her a family to build for.
static func have_come(sim: Colony) -> bool:
	return (
		sim.settlers.any(func(each: Settler) -> bool: return each.is_woman)
		or sim.ship.landings.any(func(each: Dictionary) -> bool: return each["wives"] > 0)
	)


## The family house someone lives in, or null.
static func house_of(sim: Colony, settler: Settler) -> Building:
	if settler.home == 0:
		return null
	var home := sim.building_by_id(settler.home)
	return home if home != null and home.kind == Defs.HOUSE else null


## Whether someone has food of their own at home.
static func loft_feeds(sim: Colony, settler: Settler) -> bool:
	var house := house_of(sim, settler)
	return house != null and (house.food() > 0 or house.opened > 0)


## Whether they eat that now, and not the colony's: when rations are cut, or there is little
## left in the stores.
static func lives_off_loft(sim: Colony, settler: Settler) -> bool:
	if not loft_feeds(sim, settler):
		return false
	return Food.ration_for(sim, settler) != B.Ration.FULL or Food.days_of_food(sim) < B.LOFT_OPENS


## Barrels in all the lofts.
static func in_lofts(sim: Colony) -> int:
	var total := 0
	for building in sim.buildings:
		if building.done and building.kind == Defs.HOUSE:
			total += building.food()
	return total


## Sends someone who has nothing in hand to fetch corn for their loft, or whatever else will
## keep, if it has room and there is plenty. One goes at a time.
static func fill_loft(sim: Colony, settler: Settler) -> bool:
	var house := house_of(sim, settler)
	if house == null or settler.site < 0 or settler.sick > 0 or settler.refuses:
		return false
	var room := B.LOFT - house.food()
	if room < B.LOAD[B.Good.CORN] or (sim.keeps_sabbath and Worship.is_sabbath(sim)):
		return false
	if settler.site != 0 and WorldMap.distance(settler.cell(), house.cell) > B.LOFT_WALK:
		return false
	var claims := Claims.of(sim)
	if Hauling.goods_coming(house, claims) > 0 or Food.days_of_food(sim) < B.LOFT_FILLS:
		return false
	for good: B.Good in [B.Good.CORN, B.Good.FOOD]:
		if Hauling.fetch(sim, settler, claims, house, good, room):
			return true
	return false
