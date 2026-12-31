extends RefCounted
## On trial, in Survival (`sim.picks_work`): people that the player hires. A watch house, a workshop and a sick house have a few
## places each, and nobody comes to them unasked. Whoever is hired lives there, eats there and does nothing else until the player lets
## them go, and it costs a barrel of food a week for each. They go anywhere in the town, so only the time that it takes to walk
## there holds them back. If the stores can't pay for them, they go back to town.

const B := preload("res://scripts/sim/balance.gd")
const Beds := preload("res://scripts/sim/beds.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tally := preload("res://scripts/sim/tally.gd")
const War := preload("res://scripts/sim/war.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const KINDS: Array[String] = [Defs.WATCH_HOUSE, Defs.WORKSHOP, Defs.SICK_HOUSE]
const WEEK := 7  ## Days that one of them works for a barrel.
const STEP := 100  ## What walking over a cell once counts for,
const STAYS := 90  ## the percent of it that is left a day later,
const FAINT := 30  ## and the least that shows, which is about eleven days after they were there once.


## Whether a building's people are hired, now that it stands. It goes on being one while it is broken down.
static func is_place(sim: Colony, building: Building) -> bool:
	return sim.picks_work and building != null and building.kind in KINDS and building.done and not building.dismantling and not building.ruined and not building.renewing


static func is_hired(sim: Colony, settler: Settler) -> bool:
	return settler.site > 0 and is_place(sim, sim.building_by_id(settler.site))


## How many can be hired there.
static func places(building: Building) -> int:
	return Defs.CREWS.get(building.kind, building.workers_full())


static func all(sim: Colony) -> int:
	return sim.buildings.reduce(func(total: int, each: Building) -> int: return total + (sim.workers_at(each.id).size() if is_place(sim, each) else 0), 0)


# --- Hiring --------------------------------------------------------------------


## Whoever would be hired next, or null: someone whose trade it is, wherever they work, and then the idle.
static func next(sim: Colony, place: Building) -> Settler:
	var trades := Cards.CARDS.values().filter(func(card: Dictionary) -> bool: return place.kind in [card.get("opens", ""), card.get("makes", "")]).map(func(card: Dictionary) -> String: return card["trade"])
	var best: Settler = null
	var best_key := []
	for settler in sim.settlers:
		if settler.site < 0 or settler.sick > 0 or settler.refuses or settler.skill == B.Skill.CHAPLAIN or War.has_hold_of(sim, settler):
			continue
		if not Crews.can_be_called(sim, settler) or place.kind == Defs.WATCH_HOUSE and not Militia.bears_arms(settler):
			continue
		var is_trade := settler.trade in trades or place.skill() != B.Skill.NONE and settler.skill == place.skill()
		var key := [int(not is_trade), int(settler.site != 0), int(settler.skill != B.Skill.NONE), settler.id]
		if best == null or key < best_key:
			best = settler
			best_key = key
	return best


static func problem(sim: Colony, place: Building) -> String:
	if not is_place(sim, place):
		return "Nobody is hired there."
	if place.broken:
		return "It has to be fixed first."
	if sim.workers_at(place.id).size() >= places(place):
		return "It is full. Build another to hire more."
	return "" if next(sim, place) != null else "There is nobody free to hire."


static func hire(sim: Colony, id: int) -> String:
	var place := sim.building_by_id(id)
	var why_not := problem(sim, place)
	if why_not != "":
		return why_not
	var settler := next(sim, place)
	Crews.send_home(sim, settler)
	settler.site = id
	settler.wait = 0
	settler.last_site = id
	settler.home = id
	if settler.moved_in == 0:
		settler.moved_in = sim.day()
	if settler.task == Settler.Task.WANDER:
		settler.clear_task()
	Homesteads.live_well(settler)
	place.was_staffed = true
	place.manned = sim.workers_at(id).size()
	sim.revision += 1
	return ""


## Lets one of them go: the last to be hired whom it isn't the trade of, if there is one.
static func let_go(sim: Colony, id: int) -> String:
	var place := sim.building_by_id(id)
	if not is_place(sim, place):
		return "Nobody is hired there."
	var last: Settler = null
	for who in sim.workers_at(id):
		var settler := sim.settler_by_id(who)
		if not War.has_hold_of(sim, settler) and (last == null or settler.skill != place.skill() or last.skill == place.skill()):
			last = settler
	if last == null:
		return "There is nobody to let go."
	_send_back(sim, last)
	place.manned = sim.workers_at(id).size()
	return ""


static func _send_back(sim: Colony, settler: Settler) -> void:
	Crews.send_home(sim, settler)
	settler.home = 0
	Beds.after_shift(sim, settler)
	sim.revision += 1


## Everyone goes, as the place is no use any more.
static func close(sim: Colony, place: Building) -> void:
	if not is_place(sim, place):
		return
	for id in sim.workers_at(place.id):
		_send_back(sim, sim.settler_by_id(id))
	place.manned = 0
	place.was_staffed = false


# --- Day by day ----------------------------------------------------------------


static func new_day(sim: Colony) -> void:
	for place in sim.buildings:
		if not is_place(sim, place):
			continue
		_fade(place)
		var there := sim.workers_at(place.id)
		if there.size() < place.manned:  # They died, or ran off.
			place.manned = there.size()
			place.was_staffed = not there.is_empty()
			sim.tell({"kind": "staff_lost", "place": place.title(), "left": there.size(), "of": places(place)}, place)
		for id in there:
			Homesteads.live_well(sim.settler_by_id(id))
			sim.settler_by_id(id).home = place.id
		place.board_owed += there.size()
		while place.board_owed >= WEEK:
			if not _pay(sim, place):
				close(sim, place)
				place.board_owed = 0
				sim.tell({"kind": "staff_unpaid", "place": place.title()}, place)
				break
			place.board_owed -= WEEK


## Takes a barrel for them out of the fullest store, from an outpost only if there is no other, and from the cooks last of all.
static func _pay(sim: Colony, place: Building) -> bool:
	var best: Building = null
	var best_key := []
	for store in sim.buildings:
		if store.food() == 0:
			continue
		var key := [0 if not store.is_food_store() else 1 if store.kind == Defs.OUTPOST else 2, store.food()]
		if best == null or key > best_key:
			best = store
			best_key = key
	if best == null:
		return false
	best.add(Food.first_food(best), -1)
	Tally.add(place, Tally.What.FOOD)
	sim.revision += 1
	return true


# --- Where they walk -------------------------------------------------------------


static func tread(sim: Colony, settler: Settler) -> void:
	if is_hired(sim, settler):
		var trod := sim.building_by_id(settler.site).trod
		var at := WorldMap.index_of(settler.cell())
		trod[at] = trod.get(at, 0) + STEP


static func _fade(place: Building) -> void:
	for at: int in place.trod.keys():
		place.trod[at] = place.trod[at] * STAYS / 100
		if place.trod[at] < FAINT:
			place.trod.erase(at)


## The cells that a building's people have walked over lately, and how much.
static func rounds(place: Building) -> Dictionary[Vector2i, float]:
	var found: Dictionary[Vector2i, float] = {}
	for at: int in place.trod:
		found[Vector2i(at % WorldMap.SIZE, at / WorldMap.SIZE)] = place.trod[at] / float(STEP)
	return found
