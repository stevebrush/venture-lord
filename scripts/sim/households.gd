extends RefCounted
## Families, and the houses they share with a few lodgers. Each house has a loft for corn,
## which is the household's own: the governor can't ration it, trade it or send it anywhere.
## They eat at home when no kitchen is close, and everyone does when rations are cut or the
## stores run low.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Water := preload("res://scripts/sim/water.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Worship := preload("res://scripts/sim/worship.gd")


## Whether any woman has ever come to the colony, and with her a family to build for.
static func have_come(sim: Colony) -> bool:
	return (
		sim.settlers.any(func(each: Settler) -> bool: return each.is_woman)
		or sim.ship.landings.any(func(each: Dictionary) -> bool: return each["wives"] > 0)
	)


## The women who keep house, by id: one for each house, who starts when she has no other
## work, and stops when she is given some. She can be sent anywhere, like the idle.
static func keepers(sim: Colony) -> Dictionary[int, int]:
	var found: Dictionary[int, int] = {}
	var seen: Dictionary[int, bool] = {}
	for settler in sim.settlers:
		if not settler.is_woman or settler.home == 0 or not settler.is_idle() or settler.refuses or seen.has(settler.home):
			continue
		var home := sim.building_by_id(settler.home)
		if home != null and home.done and home.kind == Defs.HOUSE:
			seen[settler.home] = true
			found[settler.id] = settler.home
	return found


static func keeps_house(sim: Colony, settler: Settler) -> bool:
	return settler.is_woman and settler.is_idle() and keepers(sim).has(settler.id)


## Whoever keeps a house, or null.
static func keeper_of(sim: Colony, house: Building) -> Settler:
	for id: int in keepers(sim):
		var keeper := sim.settler_by_id(id)
		if keeper.home == house.id:
			return keeper
	return null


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


## Whether someone's next meal will be at home, if they go on as they are.
static func eats_at_home(sim: Colony, settler: Settler) -> bool:
	if settler.site < 0 or not loft_feeds(sim, settler):
		return false
	var work := sim.building_by_id(settler.site) if settler.site > 0 else null
	var home := Kitchens.middle(house_of(sim, settler).rect())
	var here := Kitchens.middle(work.rect()) if work != null else home
	if here.distance_to(home) > B.EATS_WITHIN:
		return false
	if work != null and work.done and work.job() in Food.LIVE_OFF_THE_LAND and work.food() > 0:
		return false
	return lives_off_loft(sim, settler) or not has_cooks_near(sim, here)


static func has_cooks_near(sim: Colony, here: Vector2) -> bool:
	return sim.buildings.any(func(each: Building) -> bool:
		return each.job() == Defs.Job.COOK and Kitchens.middle(each.rect()).distance_to(here) <= B.EATS_WITHIN and not Kitchens.is_unmanned(sim, each)
	)


static func eating_at(sim: Colony, house: Building) -> int:
	return sim.settlers.filter(func(each: Settler) -> bool: return each.home == house.id and eats_at_home(sim, each)).size()


## Whether people eat here and drink foul water with it, though a well would put that right.
static func needs_a_well(sim: Colony, house: Building) -> bool:
	if house.kind != Defs.HOUSE or not house.done or house.food() == 0:
		return false
	var source := Water.drunk_at(sim, house)
	return source["water"] >= B.Water.FOUL and source["well"] == null and eating_at(sim, house) > 0


## The farmer's own house, if it is close to the field and has room for a load of the
## harvest, or null. They see to themselves before the colony.
static func harvest_home(sim: Colony, settler: Settler, claims: Claims, field: Building) -> Building:
	var house := house_of(sim, settler)
	if house == null or Kitchens.middle(house.rect()).distance_to(Kitchens.middle(field.rect())) > B.EATS_WITHIN:
		return null
	return house if B.LOFT - house.food() - Hauling.goods_coming(house, claims) >= B.LOAD[B.Good.CORN] else null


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
	if Hauling.goods_coming(house, claims) > 0 or Food.days_of_food(sim) < B.LOFT_OPENS or sim.ration != B.Ration.FULL:
		return false
	for good: B.Good in [B.Good.CORN, B.Good.FOOD]:
		if Hauling.fetch(sim, settler, claims, house, good, room):
			return true
	return false
