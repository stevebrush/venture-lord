extends RefCounted
## On trial, in Survival (`sim.picks_work`): a house with benches, a hearth and somebody to serve, where those who live near
## go for a treat, which lifts their spirits for a week. Once a brewer has come off a ship, its keepers brew ale out of wheat, and it lifts them more with ale than without. Whoever drinks
## that is better off when the water is foul. There is none at Jamestown.
##
## While one brews, the stores keep the wheat for it: the player says whether it is to be ale or bread. The colony lands
## with a few casks, and each ship brings more.

const Tally := preload("res://scripts/sim/tally.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")

const WITH_ALE := 15  ## Morale that an evening there is worth,
const WITHOUT := 8  ## and with nothing to drink.
const DRINKS := 40  ## From a barrel of wheat, or a cask out of a ship.
const HOLDS := 120  ## Drinks, before nobody brews any more.
const BREW_TICKS := 80
const KEEPS := 3  ## Barrels of wheat by the hearth.
const BREWS_PER_LOAD := 2  ## Barrels brewed over a load of lumber.
const CASKS_FROM_ENGLAND := 8  ## That they land with.
const CASKS_BY_SHIP := 2  ## They come often.
const DOES_GOOD := 7  ## Days that ale goes on doing someone good.
const WATER_HARMS := 50  ## What bad water then does to them, as a percentage.


## Whether there can be any in this game, or ale, or a nine-pin court. Jamestown had none by 1610.
static func are_there(sim: Colony) -> bool:
	return not sim.ship.is_real


static func is_one(building: Building) -> bool:
	return building.kind == Defs.PUBLIC_HOUSE


static func has_ale(sim: Colony, house: Building) -> bool:
	return house.ale > 0 or sim.casks > 0


## How much good an evening there does now. With nobody to open the door it is none.
static func gives(sim: Colony, house: Building) -> int:
	if not Needs.is_kept(sim, house):
		return 0
	return WITH_ALE if has_ale(sim, house) else WITHOUT


## Someone sits down there, and has some ale if there is any.
static func drink(sim: Colony, settler: Settler, house: Building) -> void:
	if not Needs.is_kept(sim, house):
		return
	if house.ale == 0 and sim.casks > 0:
		sim.casks -= 1
		house.ale += DRINKS
	if house.ale == 0:
		return
	house.ale -= 1
	Tally.add(house, Tally.What.DRINKS)
	settler.ale_until = sim.day() + DOES_GOOD


## What is left of the harm in the water that someone drinks.
static func harm_left(sim: Colony, settler: Settler, harm: int) -> int:
	return harm * WATER_HARMS / 100 if sim.day() < settler.ale_until else harm


## Whether anyone knows how to brew. Until a brewer has come, there are only the casks from England.
static func can_brew(sim: Colony) -> bool:
	return Cards.has(sim, Cards.Card.BREWER)


## Whether the stores keep their wheat for brewing, and the cooks use it only when there is nothing else.
static func wants_wheat(sim: Colony) -> bool:
	return sim.picks_work and can_brew(sim) and sim.buildings.any(func(each: Building) -> bool: return is_one(each) and each.done and not each.is_shut() and not each.is_dry)


static func is_full(house: Building) -> bool:
	return house.ale > HOLDS - DRINKS


## Whether there is no wheat to brew with, there or anywhere.
static func lacks_wheat(sim: Colony, house: Building) -> bool:
	return house.amount(B.Good.WHEAT) == 0 and sim.total_stored(B.Good.WHEAT) == 0


## Its keepers fetch what they need and brew while there is room for more. The rest of the time they serve.
static func find_work(sim: Colony, settler: Settler, claims: Claims, house: Building) -> bool:
	if house.is_dry or is_full(house) or not can_brew(sim):
		return false
	var wheat := house.amount(B.Good.WHEAT)
	if wheat == 0:
		return Hauling.goods_coming(house, claims) == 0 and Hauling.fetch(sim, settler, claims, house, B.Good.WHEAT, KEEPS)
	if house.amount(B.Good.TIMBER) == 0:
		return int(claims.inbound.get(Vector2i(house.id, B.Good.TIMBER), 0)) == 0 and Kitchens.fetch_wood(sim, settler, claims, house)
	if house.amount(B.Good.WATER) == 0:
		return int(claims.inbound.get(Vector2i(house.id, B.Good.WATER), 0)) == 0 and Kitchens.fetch_water(sim, settler, house)
	return Tasks.start_at(sim, settler, Settler.Task.BREW, house.id)


## One tick of it. The water is boiled, so it doesn't matter how foul it was.
static func brew(sim: Colony, settler: Settler) -> void:
	var house := sim.building_by_id(settler.to_id)
	if house == null or house.is_dry or is_full(house) or [B.Good.WHEAT, B.Good.TIMBER, B.Good.WATER].any(func(good: B.Good) -> bool: return house.amount(good) == 0):
		settler.clear_task()
		return
	house.making += 1
	if house.making < BREW_TICKS:
		return
	house.making = 0
	house.add(B.Good.WHEAT, -1)
	Tally.add(house, Tally.What.WHEAT)
	house.add(B.Good.WATER, -1)
	if house.amount(B.Good.WATER) == 0:
		house.foul = 0
	house.burned += 1
	if house.burned >= BREWS_PER_LOAD:
		house.burned = 0
		house.add(B.Good.TIMBER, -1)
		sim.loads_burned += 1
		Tally.add(house, Tally.What.WOOD)
	house.ale += DRINKS
	settler.clear_task()


## What the player decides: whether ale is brewed there.
static func set_brewing(sim: Colony, id: int, on: bool) -> String:
	var house := sim.building_by_id(id)
	if house == null or not is_one(house) or not house.done:
		return "Nobody can brew there."
	house.is_dry = not on
	sim.revision += 1
	return ""
