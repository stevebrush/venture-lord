extends RefCounted
## On trial, in Survival (`sim.picks_work`): people choose their own work. The player only builds, opens and
## closes places, and says how many may work in each. Four times a day whoever has nothing to do looks for
## the place that suits them best: how badly the colony wants it done, whether they like it, who is there
## already and how far it is. Once a day a few of the others leave for something that matters far more.

const Shifts := preload("res://scripts/sim/shifts.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const War := preload("res://scripts/sim/war.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const EVERY := B.TICKS_PER_DAY / 4  ## Ticks between looking round for work.
const CARRIERS := 15  ## The most who carry goods from one place to the stores.
const FELLERS := 12  ## The most at one lumber camp, as nobody needs an axe.
const MOVE_ON := 35  ## How much better other work has to be before anyone leaves theirs for it.
const MOVERS := 8  ## The most who do in a day.
const BAR := 25  ## What work has to come to before anyone goes to it.
const LOW_BAR := 70  ## The same for those in low spirits.
const RULED_BAR := 5  ## And for anyone, while whoever does not work shall not eat.
const TRADE := 30
const LIKES := 20
const HATES := -45
const HATES_HUNGRY := -10  ## Nobody is choosy about getting food when there is next to none.
const FRIEND := 8
const BY_HOME := 12  ## For work they can come home from.
const FAR := 20  ## The most that distance takes off.
const STARVED_FOR := 10.0  ## Days of food.
const FOOD_WORK: Array[Defs.Job] = [Defs.Job.COOK, Defs.Job.FISH, Defs.Job.HUNT, Defs.Job.FARM]

## Why someone works where they do, or has no work.
enum Why { TRADE, LIKES, FRIEND, HUNGER, NEEDED, MUST, NO_PLACES, NO_HEART, NOTHING_LIKED, OFF }


## Everything that has to do with it, each tick.
static func update(sim: Colony) -> void:
	if sim.picks_work and sim.tick_count % EVERY == 0:
		look_round(sim, sim.tick_count % B.TICKS_PER_DAY == 0)


static func look_round(sim: Colony, is_morning := false) -> void:
	if not sim.picks_work or sim.war.battle != null:
		return
	for camp in sim.buildings:
		if camp.kind == Defs.LUMBER_CAMP and camp.done and not camp.closed and Woodcutting.marked_count(sim, camp.id) == 0:
			Woodcutting.find_trees(sim, camp)
	_let_go(sim)
	var places := _places(sim)
	var days := Food.days_of_food(sim)
	if is_morning and not Shifts.is_on(sim):  # Whoever works in shifts looks round after each.
		_change_places(sim, places, days)
	var keepers := Crews.own_work(sim)
	if is_morning and not Shifts.is_on(sim):
		_make_way(sim, places, keepers, days)
	var order := sim.settlers.filter(func(each: Settler) -> bool: return each.skill != B.Skill.NONE)
	order.append_array(sim.settlers.filter(func(each: Settler) -> bool: return each.skill == B.Skill.NONE))
	for settler: Settler in order:  # Those with a trade choose first.
		if not settler.is_idle() or settler.refuses or keepers.has(settler.id) or Shifts.is_off(sim, settler):
			continue
		var best := _best_for(sim, settler, places, days)
		if not best.is_empty() and best["score"] >= _bar(sim, settler):
			_go(sim, settler, best["place"])


## Whoever is somewhere that has been shut, has no use for them now or has fewer places goes home, the last to have
## come first.
static func _let_go(sim: Colony) -> void:
	for building in sim.buildings:
		var there := sim.workers_at(building.id)
		if there.is_empty():
			continue
		for id in there.slice(limit(sim, building)):
			Crews.send_home(sim, sim.settler_by_id(id))
			sim.revision += 1


## Whether people would go somewhere if they liked to: it is open, and there is work.
static func is_wanted(sim: Colony, building: Building) -> bool:
	return limit(sim, building) > 0


## How many may work somewhere now.
static func limit(sim: Colony, building: Building) -> int:
	if building.closed or not Crews.has_use_for_people(sim, building):
		return 0
	var most := Crews.workers_max(sim, building)
	if building.job() == Defs.Job.MOVE:
		most = mini(CARRIERS, ceili((building.slots_taken() + (building.amount(B.Good.TIMBER) if building.is_ruin() else 0)) / 6.0) + 1)
	elif building.job() == Defs.Job.FELL or building.carting:
		most = FELLERS
	return mini(most, building.places) if building.places > 0 else most


## How many the player can let work there.
static func most_places(building: Building) -> int:
	if building.carting:
		return FELLERS
	match building.job():
		Defs.Job.MOVE:
			return CARRIERS
		Defs.Job.FELL:
			return FELLERS
	return building.workers_full()


static func _places(sim: Colony) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for building in sim.buildings:
		var most := limit(sim, building)
		if most > 0:
			var names: Dictionary[int, bool] = {}
			for id in sim.workers_at(building.id):
				names[id] = true
			found.append({"building": building, "most": most, "there": names.size(), "names": names, "need": need(sim, building)})
	return found


static func _best_for(sim: Colony, settler: Settler, places: Array[Dictionary], days: float, besides := 0) -> Dictionary:
	var best := {}
	for place in places:
		var building: Building = place["building"]
		if place["there"] >= place["most"] or building.id == besides:
			continue
		if building.job() == Defs.Job.GUARD and (not Militia.bears_arms(settler) or Militia.arms_free(sim) <= 0):
			continue
		var points := score(sim, settler, place, days)
		if best.is_empty() or points > best["score"]:
			best = {"place": place, "score": points}
	return best


## What someone makes of a place, with as many there as there are. The first few to come matter most.
static func score(sim: Colony, settler: Settler, place: Dictionary, days: float, is_there := false) -> int:
	var building: Building = place["building"]
	var others: int = place["there"] - int(is_there)
	var points: int = int(place["need"]) * (100 - 50 * others / maxi(1, place["most"])) / 100
	var likes := liking(settler, building, days)
	points += likes
	if Shifts.is_on(sim):
		points += Shifts.draw(settler, building, likes == TRADE, Repairs.works(building))
		if settler.home != 0 and building.done and WorldMap.distance(_from(sim, settler), building.cell) <= B.EATS_WITHIN:
			points += BY_HOME
	if _has_friend(settler, place["names"]):
		points += FRIEND
	return points - mini(FAR, int(WorldMap.distance(_from(sim, settler), building.cell) / 3.0))


static func _has_friend(settler: Settler, names: Dictionary) -> bool:
	return settler.friends.any(func(id: int) -> bool: return names.has(id))


static func _from(sim: Colony, settler: Settler) -> Vector2i:
	var home := sim.building_by_id(settler.home)
	return home.cell if home != null else Tasks.gathering_cell(sim)


## How much someone likes a kind of work. Hunger makes them less choosy.
static func liking(settler: Settler, building: Building, days: float) -> int:
	var work := building.work_kind()
	if building.skill() != B.Skill.NONE and settler.skill == building.skill() or settler.is_good_at(work):
		return TRADE
	if settler.dislikes(work):
		return HATES_HUNGRY if days < STARVED_FOR and building.job() in FOOD_WORK else HATES
	if settler.is_woman and work in Crews.MENS_WORK:
		return -LIKES
	return LIKES if work != Defs.Work.NONE and settler.prefers() == work else 0


static func _bar(sim: Colony, settler: Settler) -> int:
	if Shifts.is_on(sim):
		return Shifts.bar(settler)
	if sim.no_work_no_food:
		return RULED_BAR
	return BAR if settler.morale >= B.WILLING_FROM else LOW_BAR


## How badly the colony wants work done somewhere, as people see it: about 100 for what keeps them alive, and 30 for
## what can wait.
static func need(sim: Colony, building: Building) -> int:
	if building.dismantling:
		return 50
	if building.is_ruin():  # What is in it lies in the open.
		return 80
	if not building.done:
		return _need_of_site(sim, building)
	var days := Food.days_of_food(sim)
	var hunger := 120 if days < STARVED_FOR else 95 if days < 20.0 else 75 if days < 40.0 else 55 if days < 80.0 else 40
	if Shifts.is_on(sim):  # It takes days for people to come round to it, so they look farther ahead.
		hunger = 120 if days < 15.0 else 100 if days < 30.0 else 85 if days < 60.0 else 65 if days < 90.0 else 40
	match building.job():
		Defs.Job.BURY:
			return 110
		Defs.Job.COOK:
			return 100
		Defs.Job.FISH, Defs.Job.HUNT:
			return hunger
		Defs.Job.FARM:
			var is_urgent := building.crop.state == Crop.State.RIPE or building.crop.state == Crop.State.NONE and Farming.can_plant(sim, building)
			return maxi(90 if is_urgent else 55, hunger - 20)
		Defs.Job.WATER:
			return 75
		Defs.Job.FELL:
			var spare := Construction.lumber_to_spare(sim)
			return 85 if spare < 30 else 65 if spare < 80 else 45 if spare < 200 else 20
		Defs.Job.MOVE:
			return 65
		Defs.Job.SMOKE:
			return 60
		Defs.Job.DIG:
			return 60
		Defs.Job.PATROL:
			return 45
		Defs.Job.NURSE:
			return 100 if sim.settlers.any(func(each: Settler) -> bool: return each.sick > 0) else 55
		Defs.Job.BREW:
			return mini(95, 60 + 80 * Needs.short_of(sim)[Needs.Need.COMPANY] / maxi(1, sim.settlers.size()))
		Defs.Job.SERVE:  # The more of them long for it.
			return mini(100, 60 + 80 * Needs.short_of(sim)[Needs.Need.FAITH] / maxi(1, sim.settlers.size()))
		Defs.Job.BOARD:  # Before the cold, or in it.
			if building.carting or building.upgrading or building.fitting:
				return 85
			var month := int(Calendar.date(sim.day())["month"])
			return 90 if month >= 9 or month <= 3 else 65
		Defs.Job.MEND:
			return mini(95, 45 + Repairs.worst(sim, building) / 10)
		Defs.Job.GUARD:
			return 85 if War.is_at_war(sim) or sim.war.quarrel >= 0 or sim.war.next_raid >= 0 else 45
	return 35


static func _need_of_site(sim: Colony, building: Building) -> int:
	if building.kind == Defs.PALISADE:
		return 90 if War.has_begun(sim) else 60
	if int(building.def()["homes"]) > 0:
		var month := int(Calendar.date(sim.day())["month"])
		var is_roofless := sim.settlers.any(func(each: Settler) -> bool: return each.home == 0)
		return 90 if is_roofless and (month >= 9 or month <= 3) else 65
	if building.kind in [Defs.COOK_FIRE, Defs.KITCHEN, Defs.WELL, Defs.LUMBER_CAMP, Defs.WORKSHOP, Defs.GRAVEYARD, Defs.FISHING_STAGE, Defs.HUNTING_CAMP]:
		return 85
	if building.kind == Defs.STOREHOUSE:
		return 75
	return 65


## A few of those with work leave it for something that matters more. Nobody drops what they are carrying.
static func _change_places(sim: Colony, places: Array[Dictionary], days: float) -> void:
	var wishes := []
	for settler in sim.settlers:
		if settler.site <= 0 or settler.sick > 0 or settler.refuses or settler.carrying != B.Good.NONE:
			continue
		for place in places:
			if place["building"].id != settler.site:
				continue
			var best := _best_for(sim, settler, places, days, settler.site)
			if not best.is_empty():
				var gain: int = best["score"] - score(sim, settler, place, days, true)
				if gain >= MOVE_ON:
					wishes.append([-gain, settler.id])
			break
	wishes.sort()
	var moved := 0
	for wish: Array in wishes:
		var settler := sim.settler_by_id(wish[1])
		var best := _best_for(sim, settler, places, days, settler.site)
		if moved == MOVERS:
			return
		if best.is_empty():
			continue
		for place in places:  # Others have moved since, so it may not be worth it any more.
			if place["building"].id == settler.site and best["score"] - score(sim, settler, place, days, true) >= MOVE_ON:
				place["there"] -= 1
				place["names"].erase(settler.id)
				Crews.send_home(sim, settler)
				_go(sim, settler, best["place"])
				moved += 1
				break


## Where it is full, someone with no knack for the work makes way for an idle one whose trade it is.
static func _make_way(sim: Colony, places: Array[Dictionary], keepers: Dictionary[int, bool], days: float) -> void:
	for settler in sim.settlers:
		if settler.skill == B.Skill.NONE or not settler.is_idle() or settler.refuses or settler.morale < B.WILLING_FROM or keepers.has(settler.id):
			continue
		for place in places:
			var building: Building = place["building"]
			if place["there"] < place["most"] or liking(settler, building, days) != TRADE:
				continue
			var other: Settler = null
			for id: int in place["names"]:
				var there := sim.settler_by_id(id)
				if there.carrying == B.Good.NONE and there.sick == 0 and liking(there, building, days) != TRADE:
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
	var days := Food.days_of_food(sim)
	var site := sim.building_by_id(settler.site)
	if site != null:
		var likes := liking(settler, site, days)
		if likes == TRADE:
			return Why.TRADE
		if likes < 0:
			return Why.MUST
		if days < 20.0 and site.job() in FOOD_WORK:
			return Why.HUNGER
		if likes > 0:
			return Why.LIKES
		var has_friend := settler.friends.any(func(id: int) -> bool:
			var friend := sim.settler_by_id(id)
			return friend != null and friend.site == site.id
		)
		return Why.FRIEND if has_friend else Why.NEEDED
	if Shifts.is_off(sim, settler):
		return Why.OFF
	var free := _places(sim).filter(func(place: Dictionary) -> bool:
		return place["there"] < place["most"] and (place["building"].job() != Defs.Job.GUARD or Militia.bears_arms(settler))
	)
	if free.is_empty():
		return Why.NO_PLACES
	if settler.morale < B.WILLING_FROM:
		return Why.NO_HEART
	return Why.NOTHING_LIKED


## Of those with nothing to do, how many won't work at a place, by why: they can't stand it, or are too low.
static func unwilling(sim: Colony, building: Building) -> Dictionary[Why, int]:
	var found: Dictionary[Why, int] = {Why.NO_HEART: 0, Why.NOTHING_LIKED: 0, Why.OFF: 0}
	for id in sim.workers_at(0):
		var settler := sim.settler_by_id(id)
		if Shifts.is_off(sim, settler):
			found[Why.OFF] += 1
		elif settler.morale < B.WILLING_FROM:
			found[Why.NO_HEART] += 1
		elif settler.dislikes(building.work_kind()):
			found[Why.NOTHING_LIKED] += 1
	return found
