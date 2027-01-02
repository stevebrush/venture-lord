extends RefCounted
## On trial, in Survival (`sim.picks_work`): people choose their own work. The player only builds, opens and
## closes places, and says how many may work in each. Four times a day whoever has nothing to do goes to urgent work
## first, then to whatever is being built, then to the services, wherever they stand, and then to the best-rated work site, by what is near it (see job_rating.gd). A place counts for less the
## fuller it is, so the best get the most people and not all of them. Where there is nothing near, nobody goes unless it is urgent.
##
## The player has to be able to see why nobody comes to a place, so keep this to what its window can say in a line.

const Homesteads := preload("res://scripts/sim/homesteads.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exports := preload("res://scripts/sim/exports.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Fort := preload("res://scripts/sim/fort.gd")
const Food := preload("res://scripts/sim/food.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const NinePins := preload("res://scripts/sim/nine_pins.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Roads := preload("res://scripts/sim/roads.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const War := preload("res://scripts/sim/war.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Worship := preload("res://scripts/sim/worship.gd")

const EVERY := B.TICKS_PER_DAY / 4  ## Ticks between looking round for work.
const CARRIERS := 15  ## The most who carry goods from one place to the stores.
const TAKE_DOWN := 6  ## The most who take a building down.
const FITTERS := 12  ## The most who build carts at a lumber camp.
const MOVE_ON := 35  ## How much better other work has to be before anyone leaves theirs for it.
const MOVERS := 8  ## The most who do in a day.
const EACH := 25  ## Points for each of the three things near a place.
const ASKED := 3  ## What work that the player asked for counts as having, wherever it is: building, mending, carrying things off. As much as the best place.
const GOOD_FROM := 2  ## Things near a place, from which people think it a good one.
const URGENT := 1000  ## More than all the rest together.
const BUILDING := 700  ## For building, which comes before everything that can wait.
const SERVICE := 500  ## For the staff of a service, which comes before any work site.
const FULL := 50  ## What a place that is all but full loses, and one that is half full loses half of.
const TRADE := 25  ## For someone whose trade it is.
const LAST := 5  ## For where they worked last, which only decides between places that are as good.
const LOW_FOOD := 20.0  ## Days of it, below which getting more is urgent.
const LOW_LUMBER := 20  ## To spare, below which felling is urgent, so that a colony with none can always build a cook fire.
const FEEDS: Array[String] = [Defs.FISHING_STAGE, Defs.HUNTING_CAMP, Defs.FARM, Defs.COOK_FIRE, Defs.KITCHEN]
const PLENTY_OF_LUMBER := 200  ## To spare for building, on top of the firewood worth having, above which nobody fells any more.
const MISSED := 3  ## Days with nobody at a place before a sign says so.

## Why someone works where they do, or has no work.
enum Why { TRADE, URGENT, ASKED, GOOD, POOR, NO_PLACES, FAR, OFF, OWN, SERVICE }
## Why nobody else comes to a place.
enum Held { NOTHING, NOT_NEEDED, FAR, OFF, BUSY }


## Everything that has to do with it, each tick.
static func update(sim: Colony) -> void:
	if sim.picks_work and sim.tick_count % EVERY == 0:
		var is_morning := sim.tick_count % B.TICKS_PER_DAY == 0
		look_round(sim, is_morning)
		if is_morning:
			for building in sim.buildings:
				building.missed = building.missed + 1 if is_wanted(sim, building) and building.job() != Defs.Job.MOVE and sim.workers_at(building.id).is_empty() else 0


static func look_round(sim: Colony, is_morning := false) -> void:
	if not sim.picks_work or War.keeps_everyone(sim):
		return
	_let_go(sim)
	var places := _places(sim)
	if is_morning and not Shifts.is_on(sim):  # Whoever works in shifts looks round after each.
		_change_places(sim, places)
	var keepers := Crews.own_work(sim)
	if is_morning and not Shifts.is_on(sim):
		_make_way(sim, places, keepers)
	var order := sim.settlers.filter(func(each: Settler) -> bool: return each.skill != B.Skill.NONE)
	order.append_array(sim.settlers.filter(func(each: Settler) -> bool: return each.skill == B.Skill.NONE))
	for settler: Settler in order:  # Those with a trade choose first.
		if War.has_hold_of(sim, settler) or not settler.is_idle() or settler.refuses or keepers.has(settler.id) or Shifts.is_off(sim, settler):
			continue
		var best := _best_for(sim, settler, places)
		if _goes_to_a_road(sim, settler, best):
			continue
		if not best.is_empty():
			_go(sim, settler, best["place"])


## A road is something being built like any other, so it gets its people before the services do. They stay until it is done, unless
## there is urgent work.
static func _goes_to_a_road(sim: Colony, settler: Settler, best: Dictionary) -> bool:
	if not best.is_empty() and best["place"]["urgent"]:
		return false
	if settler.task == Settler.Task.ROAD:
		return true
	if not best.is_empty() and is_building(best["place"]["building"]) or settler.sick > 0 or Worship.rests(sim, settler):
		return false
	return Roads.find_work(sim, settler)


## Whoever is somewhere that has been shut, has no use for them now or has fewer places goes home, the last to have
## come first. So does whoever refuses to work, who would only keep others out.
static func _let_go(sim: Colony) -> void:
	for building in sim.buildings:
		var there := sim.workers_at(building.id)
		if there.is_empty() or Homesteads.is_one(building):
			continue
		var refuses := there.filter(func(id: int) -> bool: return sim.settler_by_id(id).refuses)
		for id: int in refuses + there.filter(func(id: int) -> bool: return not refuses.has(id)).slice(_keeps(sim, building)):
			if War.has_hold_of(sim, sim.settler_by_id(id)):
				continue
			Crews.send_home(sim, sim.settler_by_id(id))
			sim.revision += 1


## How many of those who are somewhere can stay. Where a place needs fewer than it did, they finish their shifts.
static func _keeps(sim: Colony, building: Building) -> int:
	var most := limit(sim, building)
	return Staff.places(building) if most > 0 and Staff.is_place(sim, building) else most


## Whether people would go somewhere if they liked to: it is open, and there is work.
static func is_wanted(sim: Colony, building: Building) -> bool:
	return limit(sim, building) > 0 and is_needed(sim, building)


## Whether the colony has any use for more of what is done there.
static func is_needed(sim: Colony, building: Building) -> bool:
	match building.job():
		Defs.Job.FELL:
			return Construction.lumber_to_spare(sim) < plenty_of_lumber(sim) and not Patience.spares_the_woods(sim)
		Defs.Job.HERD:
			return sim.hogs > 0
		Defs.Job.TAR:
			return not building.done or building.carting or not Exports.has_enough(sim) and not Exports.lacks_stumps(sim, building)
		Defs.Job.PINS:
			return NinePins.in_season(sim) or not building.done
		Defs.Job.MEND, Defs.Job.NURSE, Defs.Job.PATROL:
			return not Staff.is_place(sim, building) or Staff.wanted(sim, building) > 0
	return true


static func plenty_of_lumber(sim: Colony) -> int:
	return PLENTY_OF_LUMBER + Winter.worth_keeping(sim)


## Work that the player asked for, which people do wherever it is.
static func is_asked_for(building: Building) -> bool:
	return (
		not building.done or building.dismantling or building.is_ruin() or building.emptying or building.kind == Defs.PALISADE
		or building.boarding or building.carting or building.staking or building.upgrading or building.fitting or building.training or building.renewing
	)


## Whether something is being built there, or added. A wall waits for its lumber as it comes in, and would keep people standing about.
static func is_building(building: Building) -> bool:
	return building.kind != Defs.PALISADE and not building.dismantling and not building.is_ruin() and (
		not building.done or building.renewing or building.upgrading or building.fitting or building.training or building.boarding or building.carting or building.staking
	)


## Work that can't wait, whatever is near it.
static func is_urgent(sim: Colony, building: Building) -> bool:
	if building.dismantling:  # Soon done, and whoever asked for it is waiting for the ground.
		return true
	if Housing.is_urgent(sim, building) or is_food_wanted(sim, building) or Fort.is_race(sim, building):
		return true
	if is_asked_for(building) and building.job() != Defs.Job.GUARD:
		return false
	match building.job():
		Defs.Job.BURY, Defs.Job.COOK, Defs.Job.MOVE:  # Food left at the landing place spoils in the open.
			return true
		Defs.Job.FARM:
			return building.crop.state == Crop.State.RIPE or building.crop.state == Crop.State.NONE and Farming.can_plant(sim, building) or Crops.is_food(building.crop.kind) and Food.days_of_food(sim) < LOW_FOOD
		Defs.Job.FELL:
			return Construction.lumber_to_spare(sim) < LOW_LUMBER
		Defs.Job.FISH, Defs.Job.HUNT:
			return Food.days_of_food(sim) < LOW_FOOD
		Defs.Job.GUARD:
			return War.is_at_war(sim)  # Nothing here may hint that a raid is coming.
	return false


## Whether a place that brings in food, or cooks it, is being built or built anew while there is little left.
static func is_food_wanted(sim: Colony, building: Building) -> bool:
	return building.kind in FEEDS and (building.renewing or not building.done and not building.dismantling and not building.ruined) and Food.days_of_food(sim) < LOW_FOOD


## Whether a place's staff comes before any work site. Men at a bulwark or a watchtower only do in a war.
static func comes_first(building: Building) -> bool:
	return JobRating.is_service(building) and not is_asked_for(building) and building.job() != Defs.Job.GUARD


## How many of the three things there are near a place, or as many as a service or work that was asked for counts as.
static func rating(sim: Colony, building: Building) -> int:
	return ASKED if is_asked_for(building) or JobRating.is_service(building) else JobRating.parts_for(sim, building).size()


## Whether it is so far from everything that nobody goes there.
static func is_too_far(sim: Colony, building: Building) -> bool:
	return not is_urgent(sim, building) and rating(sim, building) == 0


## How many may work somewhere now.
static func limit(sim: Colony, building: Building) -> int:
	if building.closed or not Crews.has_use_for_people(sim, building):
		return 0
	if Staff.is_place(sim, building):
		return maxi(1, Staff.wanted(sim, building))
	var most := Crews.workers_max(sim, building) if not Fort.is_race(sim, building) else Fort.BUILDERS
	if building.dismantling:
		most = TAKE_DOWN
	elif building.job() == Defs.Job.MOVE:
		most = mini(CARRIERS, ceili((building.slots_taken() + (building.amount(B.Good.TIMBER) if building.is_ruin() else 0)) / 6.0) + 1)
	elif building.carting:
		most = FITTERS
	elif building.done and not building.dismantling and not building.is_ruin() and Defs.CREWS.has(building.kind):
		most = Defs.CREWS[building.kind]
	return mini(most, building.places) if building.places > 0 else most


## How many the player can let work there.
static func most_places(building: Building) -> int:
	if building.carting:
		return FITTERS
	if building.dismantling:
		return TAKE_DOWN
	if building.job() == Defs.Job.MOVE:
		return CARRIERS
	return Defs.CREWS[building.kind] if building.done and Defs.CREWS.has(building.kind) else building.workers_full()


static func _places(sim: Colony) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for building in sim.buildings:
		var most := limit(sim, building)
		if most <= 0 or not is_needed(sim, building):
			continue
		var is_first := is_urgent(sim, building)
		var good := rating(sim, building)
		if is_first or good > 0:
			var names: Dictionary[int, bool] = {}
			for id in sim.workers_at(building.id):
				names[id] = true
			found.append({"building": building, "most": most, "there": names.size(), "names": names, "urgent": is_first, "rating": good})
	return found


static func _best_for(sim: Colony, settler: Settler, places: Array[Dictionary], besides := 0) -> Dictionary:
	var best := {}
	for place in places:
		var building: Building = place["building"]
		if place["there"] >= place["most"] or building.id == besides:
			continue
		if building.job() in [Defs.Job.GUARD, Defs.Job.PATROL] and not Militia.bears_arms(settler):
			continue
		var points := score(sim, settler, place)
		if best.is_empty() or points > best["score"]:
			best = {"place": place, "score": points}
	return best


## What someone makes of a place, with as many there as there are.
static func score(sim: Colony, settler: Settler, place: Dictionary, is_there := false) -> int:
	var building: Building = place["building"]
	var others: int = place["there"] - int(is_there)
	var points: int = place["rating"] * EACH - FULL * others / maxi(1, place["most"])
	if place["urgent"]:
		points += URGENT
	elif is_building(building):
		points += BUILDING
	elif comes_first(building):
		points += SERVICE
	if is_trade(settler, building):
		points += TRADE
	if settler.last_site == building.id:
		points += LAST
	return points - mini(LAST, int(WorldMap.distance(_from(sim, settler), building.cell) / 10.0))


static func _from(sim: Colony, settler: Settler) -> Vector2i:
	var home := sim.building_by_id(settler.home)
	return home.cell if home != null else Tasks.gathering_cell(sim)


static func is_trade(settler: Settler, building: Building) -> bool:
	return building.skill() != B.Skill.NONE and settler.skill == building.skill() or settler.is_good_at(building.work_kind()) or Staff.is_trade(settler, building)


## A few of those with work leave it for something that matters more. Nobody drops what they are carrying.
static func _change_places(sim: Colony, places: Array[Dictionary]) -> void:
	var wishes := []
	for settler in sim.settlers:
		if settler.site <= 0 or settler.sick > 0 or settler.refuses or settler.carrying != B.Good.NONE:
			continue
		for place in places:
			if place["building"].id != settler.site:
				continue
			var best := _best_for(sim, settler, places, settler.site)
			if not best.is_empty():
				var gain: int = best["score"] - score(sim, settler, place, true)
				if gain >= MOVE_ON:
					wishes.append([-gain, settler.id])
			break
	wishes.sort()
	var moved := 0
	for wish: Array in wishes:
		var settler := sim.settler_by_id(wish[1])
		var best := _best_for(sim, settler, places, settler.site)
		if moved == MOVERS:
			return
		if best.is_empty():
			continue
		for place in places:  # Others have moved since, so it may not be worth it any more.
			if place["building"].id == settler.site and best["score"] - score(sim, settler, place, true) >= MOVE_ON:
				place["there"] -= 1
				place["names"].erase(settler.id)
				Crews.send_home(sim, settler)
				_go(sim, settler, best["place"])
				moved += 1
				break


## Where it is full, someone with no knack for the work makes way for an idle one whose trade it is.
static func _make_way(sim: Colony, places: Array[Dictionary], keepers: Dictionary[int, bool]) -> void:
	for settler in sim.settlers:
		if settler.skill == B.Skill.NONE or not settler.is_idle() or settler.refuses or keepers.has(settler.id):
			continue
		for place in places:
			var building: Building = place["building"]
			if place["there"] < place["most"] or not is_trade(settler, building):
				continue
			var other: Settler = null
			for id: int in place["names"]:
				var there := sim.settler_by_id(id)
				if there.carrying == B.Good.NONE and there.sick == 0 and not is_trade(there, building):
					other = there
			if other != null:
				Crews.send_home(sim, other)
				place["there"] -= 1
				place["names"].erase(other.id)
				_go(sim, settler, place)
				break


static func _go(sim: Colony, settler: Settler, place: Dictionary) -> void:
	settler.site = place["building"].id
	settler.wait = 0
	if settler.task in [Settler.Task.WANDER, Settler.Task.ROAD]:  # From where they are, and not only once they have got to bed or laid a cell of road.
		settler.clear_task()
	Shifts.begin(sim, settler, place["building"])
	place["there"] += 1
	place["names"][settler.id] = true
	sim.revision += 1


# --- What the player decides ---------------------------------------------------


static func open_place(sim: Colony, id: int, on: bool) -> String:
	var building := sim.building_by_id(id)
	if building == null:
		return "There's nothing there."
	building.closed = not on
	sim.revision += 1
	look_round(sim)
	return ""


## How many may work there, up to as many as it takes, which is 0.
static func set_places(sim: Colony, id: int, count: int) -> String:
	var building := sim.building_by_id(id)
	if building == null:
		return "There's nothing there."
	building.places = 0 if count >= most_places(building) else maxi(1, count)
	sim.revision += 1
	look_round(sim)
	return ""


# --- Why -----------------------------------------------------------------------


## Why someone is where they are, or has nothing to do.
static func why(sim: Colony, settler: Settler) -> Why:
	var site := sim.building_by_id(settler.site)
	if site != null:
		if Homesteads.is_one(site):
			return Why.OWN
		if is_urgent(sim, site):
			return Why.URGENT
		if is_trade(settler, site):
			return Why.TRADE
		if is_asked_for(site):
			return Why.ASKED
		if JobRating.is_service(site):
			return Why.SERVICE
		return Why.GOOD if rating(sim, site) >= GOOD_FROM else Why.POOR
	if Shifts.is_off(sim, settler):
		return Why.OFF
	return Why.FAR if sim.once(&"has_far_places", func() -> bool: return _has_far_places(sim)) else Why.NO_PLACES


static func _has_far_places(sim: Colony) -> bool:
	return sim.buildings.any(func(each: Building) -> bool:
		return is_wanted(sim, each) and is_too_far(sim, each) and sim.workers_at(each.id).size() < limit(sim, each)
	)


## Why there aren't more people at a place.
static func held(sim: Colony, building: Building) -> Held:
	if building.closed:
		return Held.NOTHING
	if sim.workers_at(building.id).size() >= limit(sim, building):
		return Held.NOTHING
	if not is_needed(sim, building):
		return Held.NOT_NEEDED
	if is_too_far(sim, building):
		return Held.FAR
	return Held.OFF if Shifts.idle_and_off(sim).y > 0 else Held.BUSY
