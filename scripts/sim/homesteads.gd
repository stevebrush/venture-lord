extends RefCounted
## On trial, in Survival (`sim.picks_work`): a small house in a garden of its own, where one couple lives. They build it, move in for
## good, feed themselves and send what is left over to the stores each autumn. They take nothing else from the colony, and do
## nothing else for it, but they send only half as much if there is no church near. Planters bring the idea (see cards.gd). If raiders burn it, the couple builds it again.

const Tally := preload("res://scripts/sim/tally.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const War := preload("res://scripts/sim/war.gd")

const SPARES := 8  ## Barrels that they send in a year, from ordinary ground.
const GOOD_GROUND := 100  ## Soil from which its place is a good one: half of it dark earth.
const WITH_PLANTERS := 150  ## Percent of that, once planters off a ship have shown everyone how.
const NO_CHURCH := 50  ## Percent of that, if there is nowhere near to pray.
const PICKED_ON := Vector2i(10, 1)  ## The month and day that they send it.
const GROWS := 100  ## Days that it has to have stood by then.
const STINT := 60  ## Ticks in one part of the garden.
const RAIDERS_WANT := 20  ## What it is worth to raiders, as there is food in it. The town is worth more, if they can get at it.
const BURNED_KEEPS := 50  ## Percent of its lumber that can be used again.


## Whether a building belongs to a couple, so that nobody else works there. Anyone can take one down.
static func is_one(building: Building) -> bool:
	return building != null and building.kind == Defs.HOMESTEAD and not building.dismantling and not building.ruined


## Whether someone belongs to a homestead, finished or not.
static func is_planter(sim: Colony, settler: Settler) -> bool:
	return settler.site > 0 and is_one(sim.building_by_id(settler.site))


## Whether someone lives on one, and off it.
static func is_settled(sim: Colony, settler: Settler) -> bool:
	return is_planter(sim, settler) and sim.building_by_id(settler.site).done


## A couple who could have one, or [] if there are none: planters first, then those with no work just now.
static func couple_free(sim: Colony) -> Array[Settler]:
	var best: Array[Settler] = []
	var best_key := []
	for wife in sim.settlers:
		var husband := sim.settler_by_id(wife.spouse) if wife.is_woman and wife.spouse >= 0 else null
		if husband == null or [wife, husband].any(func(each: Settler) -> bool: return each.site < 0 or each.refuses or is_planter(sim, each) or War.has_hold_of(sim, each)):
			continue
		var key := [int(husband.trade != Cards.CARDS[Cards.Card.PLANTERS]["trade"]), int(husband.site != 0) + int(wife.site != 0), wife.id]
		if best.is_empty() or key < best_key:
			best = [husband, wife]
			best_key = key
	return best


## Finds a couple for each that has none, whether or not it is finished.
static func settle(sim: Colony) -> void:
	for place in sim.buildings:
		if not is_one(place) or not sim.workers_at(place.id).is_empty():
			continue
		for settler in couple_free(sim):
			Crews.send_home(sim, settler)
			settler.site = place.id
			settler.wait = 0
			settler.home = place.id if place.done else settler.home
			sim.revision += 1


static func move_in(sim: Colony, place: Building) -> void:
	for id in sim.workers_at(place.id):
		sim.settler_by_id(id).home = place.id


## Whoever is left alone goes back to town, and another couple can have the place.
static func new_day(sim: Colony) -> void:
	if not sim.picks_work:
		return
	for place in sim.buildings:
		if not is_one(place):
			continue
		var there := sim.workers_at(place.id)
		if there.size() == 1:
			var left := sim.settler_by_id(there[0])
			Crews.send_home(sim, left)
			left.home = 0
			sim.tell({"kind": "homestead_left", "name": left.name, "place": place.title()}, place)
		elif place.done:
			for id in there:
				live_well(sim.settler_by_id(id))
	settle(sim)
	var date := Calendar.date(sim.day())
	if Vector2i(date["month"], date["day"]) == PICKED_ON:
		_send_in(sim)


## They have all that they need.
static func live_well(settler: Settler) -> void:
	settler.hunger = 0
	settler.burned = 0
	settler.since_meal = 0
	settler.last_meal = Settler.Meal.GOOD
	for need: int in settler.needs.size():
		settler.needs[need] = Needs.FULL


## Whether there is somewhere to pray that they can walk to on Sundays. `planned` counts what is being built.
static func has_church(sim: Colony, place: Building, planned := false) -> bool:
	return JobRating.parts(sim, place.rect(), planned).has(JobRating.Part.FAITH)


## Barrels that they send in a year, by the ground that it is on. With no church near they have less heart for it.
static func a_year(sim: Colony, place: Building, planned := false) -> int:
	var percent := (100 if has_church(sim, place, planned) else NO_CHURCH) * (WITH_PLANTERS if Cards.has(sim, Cards.Card.PLANTERS) else 100) / 100
	return maxi(1, SPARES * place.crop.soil / B.SOIL_ORDINARY * percent / 100)


## Whether a place would be as good for one as could be asked: dark earth under half of it or more, and a church near.
static func is_good_place(sim: Colony, plan: Building) -> bool:
	return plan.crop.soil >= GOOD_GROUND and has_church(sim, plan, true)


static func _send_in(sim: Colony) -> void:
	var total := 0
	for place in sim.buildings:
		if is_one(place) and place.done and sim.day() - place.built_on >= GROWS and not sim.workers_at(place.id).is_empty():
			Hauling.take_in(sim, B.Good.CORN, a_year(sim, place), place.cell)
			total += a_year(sim, place)
			Tally.add(place, Tally.What.HARVEST, a_year(sim, place))
	if total > 0:
		sim.tell({"kind": "homestead_sends", "count": total})
		sim.revision += 1


## Raiders have burned it to the ground. The couple start again, with what lumber can still be used.
static func burn(sim: Colony, place: Building) -> void:
	place.done = false
	place.work = 0
	place.delivered = int(place.def()["timber"]) * BURNED_KEEPS / 100
	sim.map.unblock(place.house_rect())
	for settler in sim.settlers:
		if settler.home == place.id:
			settler.home = 0
			settler.clear_task()
	sim.tell({"kind": "homestead_burned", "name": place.title()}, place)
	sim.revision += 1


## They go from one part of the garden to another while anything grows, and keep indoors in winter.
static func find_work(sim: Colony, settler: Settler, place: Building) -> bool:
	var month := int(Calendar.date(sim.day())["month"])
	if settler.sick > 0 or month >= 11 or month <= 2:
		return false
	var garden := place.rect()
	for attempt in 8:
		var cell := garden.position + Vector2i(sim.rng.randi_range(0, garden.size.x - 1), sim.rng.randi_range(0, garden.size.y - 1))
		if sim.map.is_walkable(cell) and sim.map.reachable(settler.cell(), cell):
			settler.clear_task()
			settler.task = Settler.Task.TEND
			settler.to_id = place.id
			settler.target = cell
			return Tasks.set_off(sim, settler)
	return false


static func tend(settler: Settler) -> void:
	settler.load += 1
	if settler.load >= STINT:
		settler.clear_task()
