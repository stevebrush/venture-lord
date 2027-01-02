extends RefCounted
## How the neighbors take it that the colony grows. They can see fields dug, woods felled, outposts
## put up in their country and more people come with every ship, when they were told that nobody
## meant to stay. In 1608 Powhatan said as much to John Smith.
##
## It goes a step at a time. When it begins to trouble them, whoever comes to trade says so. When it
## is too much, they come with a demand: to give up an outpost, or to grow no more for a while. The
## governor can give their word, or pay for the land, or refuse. Raids come of refusing, of a broken
## word, and of what no promise would mend: see War.causes(). Each time they ask for more.
##
## Part of the fighting, and gone when that is turned off.

const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Fort := preload("res://scripts/sim/fort.gd")
const Story := preload("res://scripts/sim/story.gd")
const Town := preload("res://scripts/sim/town.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const War := preload("res://scripts/sim/war.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

## To take down an outpost, or to stay as they are: no new fields or outposts, and nothing built far out. Where people choose
## their own work also to fell no trees for a while, or to give them food.
enum Asks { LEAVE, STAY, WOODS, FOOD }
enum Answer { AGREE, PAY, REFUSE }

## The causes that come of growing, out of all that they can have against the colony.
const GROWTH: Array[War.Cause] = [War.Cause.OUTPOSTS, War.Cause.WOODS, War.Cause.FIELDS, War.Cause.NUMBERS, War.Cause.SPREAD, War.Cause.BUILDINGS, War.Cause.WALL]


# --- What they see -----------------------------------------------------------


## How much each part of the colony's growth weighs with them.
## Where people choose their own work there is no most to any of it.
static func growth(sim: Colony) -> Dictionary[War.Cause, int]:
	var fields := 0
	var outposts := 0
	var far := 0
	var built := 0
	var wall := 0
	var cannon := 0
	for each in sim.buildings:
		if each.kind == Defs.OUTPOST:
			outposts += 1
		elif each.is_field():
			fields += maxi(1, each.land.size() / Crops.SEED_CELLS)
		elif each.kind == Defs.PALISADE:
			wall += each.up.size()
		elif each.kind == Defs.BULWARK:
			cannon += W.CANNON_ANGERS if each.fitted else 0
		elif each.kind != Defs.LANDING:
			built += 1
			far += int(is_far_out(sim, each.kind, each.cell))
			if each.kind == Defs.HOG_PEN and each.out_at > 0 and sim.building_by_id(each.out_at) != null:  # Soon they are in their corn too.
				far += int(is_far_out(sim, each.kind, sim.building_by_id(each.out_at).cell))
	return {
		War.Cause.OUTPOSTS: outposts * W.OUTPOST_ANGERS,
		War.Cause.WOODS: _up_to(sim, W.TREES_MOST, (sim.trees_felled - W.TREES_BEFORE) / W.TREES_A_POINT),
		War.Cause.FIELDS: _up_to(sim, W.FIELDS_MOST, fields * W.FIELD_ANGERS),
		War.Cause.NUMBERS: _up_to(sim, W.SHIPS_MOST, sim.ship.landings.size() * (W.SHIP_ANGERS_OFTEN if sim.ship.is_often else W.SHIP_ANGERS)),
		War.Cause.SPREAD: _up_to(sim, W.FAR_MOST, far * W.FAR_ANGERS),
		War.Cause.BUILDINGS: built * W.BUILDING_ANGERS if sim.picks_work else 0,
		War.Cause.WALL: ceili(maxi(0, wall - _fort_round(sim)) / float(W.WALL_EVERY)) + cannon if sim.picks_work else 0,
	}


## Cells of wall that the fort of 1607 takes. They know what that was built for, as they had just attacked.
static func _fort_round(sim: Colony) -> int:
	var along := 0.0
	for i in sim.map.fort.size():
		along += WorldMap.distance(sim.map.fort[i], sim.map.fort[(i + 1) % sim.map.fort.size()])
	return ceili(along) if Story.is_told(sim) else 0


static func _up_to(sim: Colony, most: int, points: int) -> int:
	return points if sim.picks_work else mini(most, points)


## All of it together.
static func grown(sim: Colony) -> int:
	return growth(sim).values().reduce(func(total: int, points: int) -> int: return total + maxi(0, points), 0)


## Whether a building is out in their country, and not in the camp.
static func is_far_out(sim: Colony, kind: String, cell: Vector2i) -> bool:
	return kind not in [Defs.LANDING, Defs.PALISADE, Defs.BULWARK] and (
		WorldMap.distance(cell, sim.map.landing) > W.FAR_OUT if sim.map.fort.is_empty() else Vector2(cell).distance_to(Fort.middle_of(sim)) > W.FAR_FROM_FORT
	)


## The part of it that troubles them most.
static func worst(sim: Colony) -> War.Cause:
	var seen := growth(sim)
	var most := GROWTH[0]
	for cause in GROWTH:
		if seen[cause] > seen[most]:
			most = cause
	return most


## Whether it is enough for whoever comes to trade to speak of it.
static func is_uneasy(sim: Colony) -> bool:
	if not sim.war.is_on or not Town.stands(sim) or War.is_at_war(sim) or has_peace_of_mind(sim):
		return false
	return growth(sim)[worst(sim)] >= W.SPEAKS_FROM and War.anger(sim) * 100 >= War.raids_at(sim) * W.UNEASY_AT


## Whether the colony has given its word, or has paid.
static func has_peace_of_mind(sim: Colony) -> bool:
	return not sim.war.word.is_empty() or sim.war.settled_until >= sim.day()


# --- What they ask -----------------------------------------------------------


static func new_day(sim: Colony) -> void:
	var war := sim.war
	if war.broke > 0 and sim.day() % W.FORGIVES == 0:
		war.broke -= 1
	if not Town.stands(sim):
		war.demand = {}
		war.word = {}
		return
	if sim.picks_work and sim.day() % W.FADES_EVERY == 0:
		_think_better(sim, -(grown(sim) / W.FADES_BY))
	_hold_to_it(sim)
	if not war.demand.is_empty() and sim.day() - int(war.demand["day"]) >= W.WAITS_FOR_ANSWER:
		answer(sim, Answer.REFUSE)


## Whether they would sooner ask for something than come to fight: if they haven't lately, and it would be enough.
static func would_ask(sim: Colony) -> bool:
	var war := sim.war
	if War.is_at_war(sim) or not war.demand.is_empty() or has_peace_of_mind(sim) or war.asked > 0 and sim.day() - war.asked_on < W.ASKS_AGAIN:
		return false
	return growth(sim)[worst(sim)] > 0 and War.anger(sim) - W.WORD_CALMS < War.raids_at(sim)


static func ask(sim: Colony) -> void:
	var cause := worst(sim)
	var outpost := _closest_outpost(sim)
	var asks := Asks.LEAVE if cause == War.Cause.OUTPOSTS and outpost != null else Asks.STAY
	if sim.picks_work and cause == War.Cause.WOODS:
		asks = Asks.WOODS
	elif sim.picks_work and cause in [War.Cause.BUILDINGS, War.Cause.NUMBERS, War.Cause.WALL]:
		asks = Asks.FOOD
	sim.war.asked += 1
	sim.war.asked_on = sim.day()
	sim.war.demand = {"asks": asks, "cause": cause, "id": outpost.id if asks == Asks.LEAVE else 0, "day": sim.day(), "copper": W.LAND_COPPER + W.LAND_COPPER_MORE * (sim.war.asked - 1), "food": W.FOOD_ASKED + W.FOOD_ASKED_MORE * (sim.war.asked - 1) if asks == Asks.FOOD else 0}


static func _closest_outpost(sim: Colony) -> Building:
	var best: Building = null
	for each in sim.buildings:
		if each.kind == Defs.OUTPOST and not each.dismantling:
			if best == null or WorldMap.distance(each.cell, sim.map.town) < WorldMap.distance(best.cell, sim.map.town):
				best = each
	return best


## Why an answer can't be given, or "" if it can.
static func answer_problem(sim: Colony, given: Answer) -> String:
	if sim.war.demand.is_empty():
		return "They have asked for nothing."
	if given == Answer.PAY and sim.copper < int(sim.war.demand["copper"]):
		return "You don't have enough copper."
	if given == Answer.AGREE and Outposts.food_in_store(sim) < int(sim.war.demand["food"]):
		return "You don't have enough food in store."
	return ""


static func answer(sim: Colony, given: Answer) -> String:
	var problem := answer_problem(sim, given)
	if problem != "":
		return problem
	var war := sim.war
	var asked := war.demand
	war.demand = {}
	match given:
		Answer.AGREE:
			if asked["asks"] == Asks.FOOD:
				Outposts.take_food(sim, int(asked["food"]))
				war.settled_until = sim.day() + W.WORD_LASTS
			else:
				var days: int = {Asks.LEAVE: W.TIME_TO_LEAVE, Asks.WOODS: W.WOODS_REST}.get(int(asked["asks"]), W.WORD_LASTS)
				war.word = {"asks": asked["asks"], "id": asked["id"], "until": sim.day() + days}
			_think_better(sim, W.AGREED_PLEASES)
		Answer.PAY:
			sim.copper -= int(asked["copper"])
			sim.neighbors.copper_had += int(asked["copper"]) * 100
			war.settled_until = sim.day() + W.WORD_LASTS
			_think_better(sim, W.AGREED_PLEASES)
		Answer.REFUSE:
			war.refused_on = sim.day()
			_think_better(sim, -W.REFUSED_ANGERS)
	sim.revision += 1
	return ""


static func _think_better(sim: Colony, change: int) -> void:
	sim.neighbors.regard = clampi(sim.neighbors.regard + change, 0, 100)


# --- The governor's word -----------------------------------------------------


## Whether the colony has said that it will fell no trees for now. Nobody does then.
static func spares_the_woods(sim: Colony) -> bool:
	return not sim.war.word.is_empty() and int(sim.war.word["asks"]) == Asks.WOODS


## Whether building this would break the governor's word to them.
static func breaks_word(sim: Colony, kind: String, cell: Vector2i) -> bool:
	if not sim.war.is_on or sim.war.word.is_empty() or spares_the_woods(sim):
		return false
	if kind == Defs.OUTPOST:
		return true
	return sim.war.word["asks"] == Asks.STAY and (kind in [Defs.FIELD, Defs.FARM] or is_far_out(sim, kind, cell))


## Something is about to be built.
static func note_begun(sim: Colony, kind: String, cell: Vector2i) -> void:
	if breaks_word(sim, kind, cell):
		_break_it(sim)


## They come to look. An outpost has to be gone by the day that was agreed, and then they are content for as
## long as with any other promise.
static func _hold_to_it(sim: Colony) -> void:
	var war := sim.war
	if war.word.is_empty():
		return
	var is_late := sim.day() >= int(war.word["until"])
	var asks := int(war.word["asks"])
	if asks in [Asks.STAY, Asks.WOODS]:
		if is_late:
			war.word = {}
			sim.tell({"kind": "word_kept", "name": sim.neighbors.people()["name"], "asks": asks})
			_think_better(sim, W.KEPT_PLEASES)
		return
	if sim.building_by_id(int(war.word["id"])) == null:
		war.word = {}
		war.settled_until = sim.day() + W.WORD_LASTS
		sim.tell({"kind": "word_kept", "name": sim.neighbors.people()["name"], "asks": Asks.LEAVE})
		_think_better(sim, W.KEPT_PLEASES)
	elif is_late:
		_break_it(sim)


static func _break_it(sim: Colony) -> void:
	sim.war.word = {}
	sim.war.broke += 1
	sim.war.refused_on = sim.day()
	_think_better(sim, -W.BROKE_COSTS)
	sim.war.notice(WarState.Notice.BROKE_WORD, sim.day())
