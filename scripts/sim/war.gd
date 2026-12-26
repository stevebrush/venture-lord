extends RefCounted
## War and peace with the people whose land this is. All of it can be turned off, or taken out:
## see W.ON in war_balance.gd, and the list of what belongs to it in docs/prototype-notes.md.
##
## At Jamestown it begins as it did. The first visit, on 18 May 1607, ended in anger over a stolen
## hatchet, and about the 26th some two hundred men of several peoples attacked the camp, until
## the ships' guns broke them up. For a few weeks after that arrows came out of the long grass,
## and then in June they sent word that they wanted peace, and came to trade.
##
## In Survival the player says what the neighbors are like (Place.Temper). Aggressive ones tell the
## colony to go in its second week, and come some days later with all their friends. Friendly ones never
## begin it.
##
## After that they only come for a reason: see causes(). The colony can march on their town for
## corn too, and has to live with what comes of it. Nobody can win outright, or destroy anyone.

const Ambush := preload("res://scripts/sim/ambush.gd")
const Approach := preload("res://scripts/sim/approach.gd")
const B := preload("res://scripts/sim/balance.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Place := preload("res://scripts/sim/place.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Town := preload("res://scripts/sim/town.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WarState := preload("res://scripts/sim/war_state.gd")

## Why they are angry.
enum Cause { DISLIKE, OUTPOSTS, WOODS, BLOOD, WEAK, PAID, LAND, FIELDS, NUMBERS, SPREAD, BROKE_WORD }


## Whether people think of walls yet: once there has been any trouble, or once they have met the
## neighbors, where there need never be any.
static func has_begun(sim: Colony) -> bool:
	return sim.war.is_on and (
		sim.war.quarrel >= 0 or sim.war.attacks > 0 or sim.war.next_raid >= 0 or sim.war.temper == Place.Temper.FRIENDLY and sim.neighbors.is_met
	)


## Whether anyone has thought of watchtowers yet. That takes a few arrows out of the grass, or a small raid. The
## great attack says nothing for them.
static func knows_towers(sim: Colony) -> bool:
	return sim.war.is_on and sim.war.notices.any(func(given: Dictionary) -> bool: return given["kind"] == WarState.Notice.TOWER)


## How they begin the game, once it is known what they are like.
static func set_out(sim: Colony, place: Place) -> void:
	sim.war.is_on = place.fighting
	if sim.war.is_on:
		sim.war.temper = place.temper
		Town.set_out(sim)
		if place.temper == Place.Temper.FRIENDLY:
			sim.neighbors.regard += W.FRIENDLY_REGARD


## How angry they have to be to come.
static func comes_at(sim: Colony) -> int:
	return W.FRIENDLY_FROM if sim.war.temper == Place.Temper.FRIENDLY else W.ANGRY_FROM


## Whether they are at war now, and won't come to trade.
static func is_at_war(sim: Colony) -> bool:
	if not sim.war.is_on or Town.is_gone(sim):
		return false
	return sim.war.quarrel >= 0 and not sim.war.is_truce or sim.war.blood >= comes_at(sim)


## Whether they won't come near for now, not even to make peace.
static func keeps_away(sim: Colony) -> bool:
	if not sim.war.is_on:
		return false
	if not Town.stands(sim):
		return true
	if sim.war.quarrel >= 0 and not sim.war.is_truce:
		return sim.war.next_raid >= 0 or sim.war.next_snipe >= 0 or sim.war.battle != null
	return sim.war.blood >= comes_at(sim) or sim.war.next_raid >= 0 or sim.war.battle != null


## Whether everything else waits while a fight goes on.
static func stops_the_clock(sim: Colony) -> bool:
	return sim.war.battle != null and not sim.war.battle.is_small()


## Whether someone has other things to think of than their work.
static func has_hold_of(sim: Colony, settler: Settler) -> bool:
	return sim.war.battle != null and sim.war.battle.man(settler.id) != null


# --- Day by day --------------------------------------------------------------


static func new_day(sim: Colony) -> void:
	var war := sim.war
	if not war.is_on or sim.settlers.is_empty():
		return
	Militia.new_day(sim)
	if sim.day() % W.BLOOD_FADES == 0:
		war.blood = maxi(0, war.blood - 1)
	if war.paid > 0 and sim.day() % 60 == 0:
		war.paid -= 1
	Town.new_day(sim)
	if Town.is_gone(sim):
		return
	_begin(sim)
	_make_truce(sim)
	_see_the_wall(sim)
	Patience.new_day(sim)
	if war.battle != null or Ambush.new_day(sim):
		return
	if war.next_raid >= 0 and sim.day() >= war.next_raid:
		war.next_raid = -1
		raid(sim)
	elif war.next_snipe >= 0 and sim.day() >= war.next_snipe:
		war.snipes -= 1
		war.next_snipe = sim.day() + sim.rng.randi_range(W.SNIPES_APART.x, W.SNIPES_APART.y) if war.snipes > 0 else -1
		Fighting.begin_sniping(sim)
	elif war.next_raid < 0 and may_raid(sim):
		if Patience.would_ask(sim):
			if sim.rng.randi_range(1, 100) <= W.ASKS_ODDS:
				Patience.ask(sim)
		elif war.demand.is_empty():
			_look_for_a_raid(sim)


## The first visit ends badly, and the great attack follows it.
static func _begin(sim: Colony) -> void:
	var near := sim.neighbors
	if sim.war.temper == Place.Temper.AGGRESSIVE:
		_warn_off(sim)
		return
	if sim.war.quarrel >= 0 or not near.bargains_hard or near.visits != 1 or near.visit in [Neighbors.Visit.COMING, Neighbors.Visit.HERE]:
		return
	sim.war.quarrel = sim.day()
	sim.war.next_raid = maxi(sim.day() + W.FIRST_AFTER, sim.rng.randi_range(W.FIRST_ATTACK.x, W.FIRST_ATTACK.y))
	sim.war.notice(WarState.Notice.QUARREL, sim.day())


## Some of them come to the edge of the trees, and say that the colony has to go.
static func _warn_off(sim: Colony) -> void:
	if sim.war.quarrel >= 0 or sim.day() < W.WARNS.x or sim.neighbors.is_about():
		return
	if sim.day() < W.WARNS.y and sim.rng.randi_range(0, 1) == 0:
		return
	warn_off(sim)


static func warn_off(sim: Colony) -> void:
	sim.war.quarrel = sim.day()
	sim.war.next_raid = sim.day() + sim.rng.randi_range(W.COMES_AFTER.x, W.COMES_AFTER.y)
	sim.war.notice(WarState.Notice.WARNING, sim.day())


## When they come again after that, it is in peace.
static func _make_truce(sim: Colony) -> void:
	var near := sim.neighbors
	if sim.war.quarrel < 0 or sim.war.is_truce or sim.war.attacks == 0 or near.visit != Neighbors.Visit.COMING:
		return
	sim.war.is_truce = true
	sim.war.blood = 0  # That is over and done with.
	sim.war.snipes = 0
	sim.war.next_snipe = -1
	sim.war.notice(WarState.Notice.TRUCE, sim.day())


## Once there is a palisade there is little to be had by shooting out of the grass, and they
## come to terms. At Jamestown it was finished, and peace offered, in the same week.
##
## With no wall they have had enough of it in the end, at Jamestown. Whoever came to look at the
## colony has to be home again first, as that is when their next visit is planned.
static func _see_the_wall(sim: Colony) -> void:
	if sim.war.quarrel < 0 or sim.war.is_truce or sim.war.attacks == 0 or sim.neighbors.visit != Neighbors.Visit.AWAY:
		return
	if sim.ship.is_real and sim.day() - sim.war.last_raid >= W.PEACE_BY:
		sim.neighbors.ticks_left = mini(sim.neighbors.ticks_left, 1)
	if not Approach.is_walled(sim) or sim.war.snipes == 0:
		return
	sim.war.snipes = 0
	sim.war.next_snipe = -1
	sim.neighbors.ticks_left = mini(sim.neighbors.ticks_left, W.SUES_AFTER * B.TICKS_PER_DAY)


## What they have against the colony, each with how much it weighs.
static func causes(sim: Colony) -> Dictionary[Cause, int]:
	var found: Dictionary[Cause, int] = {}
	var war := sim.war
	if Town.is_gone(sim):
		return found
	var points := {
		Cause.DISLIKE: W.DISLIKED_BELOW - sim.neighbors.regard,
		Cause.BROKE_WORD: war.broke * W.BROKE_ANGERS,
		Cause.BLOOD: war.blood,
		Cause.WEAK: W.WEAK_TEMPTS if Militia.fighters(sim).size() < W.WEAK_BELOW else 0,
		Cause.PAID: W.PAID_TEMPTS * war.paid,
		Cause.LAND: _wants_us_gone(sim),
	}
	points.merge(Patience.growth(sim))
	for cause: Cause in points:
		if points[cause] > 0:
			found[cause] = points[cause]
	return found


## Aggressive neighbors need no other reason, until they have come to like the colony.
static func _wants_us_gone(sim: Colony) -> int:
	if sim.war.temper != Place.Temper.AGGRESSIVE:
		return 0
	return W.LAND_ANGERS - W.LAND_ANGERS * maxi(0, sim.neighbors.regard - W.LAND_REGARD) / (100 - W.LAND_REGARD)


## How angry they are, all told. Friendship, a promise, guards, and a wall with no way over it make them
## think again.
static func anger(sim: Colony) -> int:
	var total := 0
	for points: int in causes(sim).values():
		total += points
	total -= maxi(0, sim.neighbors.regard - 55) / 2
	total -= W.WORD_CALMS if Patience.has_peace_of_mind(sim) else 0
	total -= W.GUARDS_PUT_OFF if Militia.guards(sim).size() >= 4 else 0
	total -= W.WALL_PUTS_OFF if Approach.way_to(sim, Approach.best_place(sim)) == Approach.Way.HELD else 0
	return maxi(0, total)


static func main_cause(sim: Colony) -> Cause:
	var found := causes(sim)
	var worst := Cause.DISLIKE
	for cause in found:
		if found[cause] > found.get(worst, 0):
			worst = cause
	return worst


static func may_raid(sim: Colony) -> bool:
	if sim.war.quarrel >= 0 and not sim.war.is_truce:
		return false  # What comes then is set already.
	if Town.is_too_weak_to_raid(sim):
		return false
	return (
		sim.neighbors.is_met and not sim.neighbors.is_about() and sim.day() - sim.war.last_raid >= W.APART
		and anger(sim) >= comes_at(sim) and not sim.parties.any(func(each: Expedition) -> bool: return each.goal == Expedition.Goal.TOWN)
	)


## The angrier they are, the sooner they come. Someone sees them about days before.
static func _look_for_a_raid(sim: Colony) -> void:
	var odds := maxi(2, (anger(sim) - comes_at(sim)) / 4)
	if sim.day() - sim.war.refused_on < W.REFUSED_LASTS:
		odds = maxi(odds, W.REFUSED_ODDS)
	if sim.rng.randi_range(1, 100) > odds:
		return
	sim.war.next_raid = sim.day() + sim.rng.randi_range(W.SIGNS_FIRST.x, W.SIGNS_FIRST.y)
	sim.war.notice(WarState.Notice.STRANGERS, sim.day(), {"cause": main_cause(sim)})


## They come now. The first time it is with everyone they could call on.
static func raid(sim: Colony) -> void:
	sim.war.attacks += 1
	sim.war.last_raid = sim.day()
	if sim.war.quarrel >= 0 and not sim.war.is_truce:
		sim.war.snipes = W.SNIPES
		sim.war.next_snipe = sim.day() + sim.rng.randi_range(W.SNIPES_APART.x, W.SNIPES_APART.y)
		if sim.war.temper == Place.Temper.AGGRESSIVE:
			Fighting.begin(sim, Battle.Kind.ATTACK, W.AGGRESSIVE_SIZE, burns(W.AGGRESSIVE_SIZE))
		else:  # They burned nothing that time, with the ship's guns on them. They would have.
			Fighting.begin(sim, Battle.Kind.ATTACK, W.FIRST_SIZE, 0 if Approach.is_walled(sim) else W.GREAT_BURNS)
		if not sim.neighbors.is_met:  # They have been to the colony now, and may come in peace.
			sim.neighbors.plan_visit(W.PEACE_AFTER, sim.rng)
		return
	var fields := sim.buildings.filter(func(each: Building) -> bool: return each.is_field() and each.crop.state in [Crop.State.GROWING, Crop.State.RIPE])
	var kind := Battle.Kind.FIELDS if not fields.is_empty() and sim.rng.randi_range(0, 1) == 0 else Battle.Kind.STORES
	var size := Town.raiders(sim, clampi(W.RAID_SIZE.x + anger(sim) / 2, W.RAID_SIZE.x, W.RAID_SIZE.y))
	Fighting.begin(sim, kind, size, burns(size))


## Buildings that so many of them would set alight.
static func burns(size: int) -> int:
	return 2 if size >= W.BURNS_TWO_FROM else 1


# --- Marching on their town --------------------------------------------------


## Why nobody can march on their town, or "" if they can.
static func march_problem(sim: Colony, count: int) -> String:
	if Militia.guards(sim).size() < W.MARCHERS[0]:
		return "It takes %d men from the bulwarks to lead them." % W.MARCHERS[0]
	if not sim.neighbors.is_met:
		return "Nobody knows the way."
	if not Town.stands(sim):
		return "There is nothing left there."
	if Exploring.party_to(sim, Expedition.Goal.TOWN) != null:
		return "A party has already gone there."
	if sim.neighbors.is_about():
		return "Some of them are on the way to you, or here."
	if sim.war.battle != null:
		return "There is fighting already."
	if goes_by_boat(sim, count) and Boats.problem(sim) != "":
		return Boats.problem(sim)
	var fit := _marchers(sim, count).size()
	if fit < count:
		return "Only %d %s fit to go, of the guards and the idle." % [fit, "man is" if fit == 1 else "men are"]
	if march_food(sim, count) > Outposts.food_in_store(sim):
		return "There isn't that much food in store."
	return "" if not _way_there(sim, count).is_empty() else "There is no way there."


## By water if they can, as when they go to trade, unless there are too many for the shallop.
static func goes_by_boat(sim: Colony, count: int) -> bool:
	return Boats.goes(sim, Expedition.Goal.TOWN) and count <= B.BOAT_HOLDS


static func _way_there(sim: Colony, count: int) -> Array[Vector2i]:
	if goes_by_boat(sim, count):
		return Boats.way_to(sim, Expedition.Goal.TOWN)
	return sim.map.find_path(Tasks.gathering_cell(sim), sim.map.town)


## The guards go first, and then whoever is idle.
static func _marchers(sim: Colony, count: int) -> Array[int]:
	var ids: Array[int] = []
	for settler in Militia.guards(sim) + Militia.fighters(sim).filter(func(each: Settler) -> bool: return each.site == 0):
		if ids.size() < count:
			ids.append(settler.id)
	return ids


static func march_days(sim: Colony, count: int) -> int:
	var way := _way_there(sim, count)
	var days := Boats.days_along(sim, way) if goes_by_boat(sim, count) else Exploring.days_along(sim, way)
	return maxi(1, ceili(days * 2.0 + B.TURN_TICKS / float(B.TICKS_PER_DAY)))


static func march_food(sim: Colony, count: int) -> int:
	return ceili(float(count * march_days(sim, count) * B.TOIL * B.TICKS_PER_DAY) / B.COLD_BARREL)


static func march(sim: Colony, aim: Expedition.Aim, count: int) -> String:
	var problem := march_problem(sim, count) if aim != Expedition.Aim.TRADE and W.MARCHERS.has(count) else "That can't be done."
	if problem != "":
		return problem
	var party := Expedition.new()
	party.goal = Expedition.Goal.TOWN
	party.aim = aim
	party.stage = Exploring.trips_done(sim, Expedition.Goal.TOWN)
	party.members = _marchers(sim, count)
	party.went = count
	party.by_boat = goes_by_boat(sim, count)
	party.route = _way_there(sim, count)
	party.days = march_days(sim, count)
	party.knew = sim.map.explored_count
	Outposts.take_food(sim, march_food(sim, count))
	sim.parties.append(party)
	for id in party.members:
		var settler := sim.settler_by_id(id)
		Crews.send_home(sim, settler)
		settler.site = party.site()
	sim.revision += 1
	return ""


## Barrels of corn in their houses.
static func corn_in_town(sim: Colony) -> int:
	return maxi(W.TOWN_KEEPS_LEAST, sim.neighbors.food_to_spare(sim.day(), sim.rng) * W.TOWN_KEEPS)


## They stand before the town. Those who only demand corn may be given some, to be rid of them.
static func reach_town(sim: Colony, party: Expedition) -> void:
	var near := sim.neighbors
	var men := sim.workers_at(party.site()).size()
	var there := corn_in_town(sim)
	near.is_met = true
	sim.map.explore(sim.map.town, B.TOWN_SIZE + party.sees())
	if party.aim == Expedition.Aim.DEMAND:
		_anger(sim, W.DEMAND_BLOOD, 18)
		var odds := 20 + men + Militia.average_skill(sim) / 5 + near.regard / 5
		if sim.rng.randi_range(1, 100) <= odds:
			party.bought = mini(there / 2, party.room(men))
			sim.war.taken += party.bought
			near.food_gone += party.bought * 100
			return
	Fighting.begin_at_town(sim, party, there)


## What it costs to have threatened or robbed them. Word of it goes round.
static func _anger(sim: Colony, blood: int, regard: int) -> void:
	sim.war.blood += blood
	sim.neighbors.regard = maxi(0, sim.neighbors.regard - regard)
	sim.neighbors.ticks_left = maxi(sim.neighbors.ticks_left, B.STAYS_AWAY_DAYS * B.TICKS_PER_DAY)
	for goal in sim.others:
		sim.others[goal].regard = maxi(0, sim.others[goal].regard - W.ALLIES_CARE)


## The town was taken, for as long as it takes to carry off what is there.
static func sack(sim: Colony, party: Expedition) -> void:
	var men := sim.workers_at(party.site()).size()
	party.bought = mini(corn_in_town(sim), party.room(men))
	sim.war.taken += party.bought
	sim.neighbors.food_gone += party.bought * 100


## They came to burn the town, and thought better of it.
static func turned_back(sim: Colony) -> void:
	_anger(sim, W.DEMAND_BLOOD, 18)


static func stormed(sim: Colony) -> void:
	_anger(sim, W.SEIZE_BLOOD + (W.BURN_BLOOD if sim.war.battle.burns_town else 0), 45)


# --- Peace -------------------------------------------------------------------


## Whether there is anything to make peace about.
static func wants_peace(sim: Colony) -> bool:
	return sim.war.is_on and not Town.is_gone(sim) and sim.war.attacks > 0 and sim.war.blood > 0 and (sim.war.quarrel < 0 or sim.war.is_truce)


## Pieces of copper that it takes, or barrels of corn, which have to be what was taken.
static func peace_price(sim: Colony, in_corn: bool) -> int:
	return sim.war.taken if in_corn else W.PEACE_COPPER + sim.war.blood / 3


static func peace_problem(sim: Colony, in_corn: bool) -> String:
	if sim.war.blood == 0:
		return "They have nothing against you."
	if sim.war.battle != null:
		return "There is fighting already."
	var price := peace_price(sim, in_corn)
	if in_corn and price == 0:
		return "You have taken nothing from them."
	if in_corn and sim.total_stored(B.Good.CORN) < price:
		return "You don't have that much corn."
	if not in_corn and sim.copper < price:
		return "You don't have enough copper."
	return ""


static func make_peace(sim: Colony, in_corn: bool) -> String:
	var problem := peace_problem(sim, in_corn)
	if problem != "":
		return problem
	var left := peace_price(sim, in_corn)
	if in_corn:
		for store in sim.buildings:
			var gone := mini(left, store.amount(B.Good.CORN))
			store.add(B.Good.CORN, -gone)
			left -= gone
	else:
		sim.copper -= left
	sim.war.blood = 0
	sim.war.taken = 0
	sim.war.next_raid = -1
	sim.neighbors.regard = maxi(sim.neighbors.regard, W.PEACE_REGARD)
	sim.neighbors.plan_visit(Vector2i(8, 16), sim.rng)
	sim.tell({"kind": "peace", "name": sim.neighbors.people()["name"]})
	return ""


# --- Orders ------------------------------------------------------------------


## Commands:
##   {"type": "raise_palisade", "corners": Array[Vector2i], "gates": Array[Vector2i], "bulwarks": Array[Vector2i], "workers": Array[int]}
##   {"type": "modify_palisade", "id": int, and the same}
##   {"type": "clear_for_palisade", "id": int}  has a lumber camp fell the trees in its way
##   {"type": "drill", "on": bool}  the men at the bulwarks, on Saturdays
##   {"type": "alarm", "order": Battle.Order}  what to do, when they come
##   {"type": "march", "aim": Expedition.Aim, "count": int}  on their town, for corn
##   {"type": "make_peace", "in_corn": bool}  or in copper
##   {"type": "answer", "answer": Patience.Answer}  to what they have asked for
static func apply(sim: Colony, command: Dictionary) -> String:
	if not sim.war.is_on:
		return "Unknown command."
	match command["type"]:
		"raise_palisade":
			return Palisade.raise(sim, command["corners"], command["gates"], command["bulwarks"], command["workers"])
		"modify_palisade":
			return Palisade.modify(sim, command["id"], command["corners"], command["gates"], command["bulwarks"], command["workers"])
		"clear_for_palisade":
			return Palisade.clear_trees(sim, command["id"])
		"drill":
			return Militia.rule_drill(sim, command["on"])
		"alarm":
			return Fighting.choose(sim, command["order"])
		"march":
			return march(sim, command["aim"], command["count"])
		"answer":
			return Patience.answer(sim, command["answer"])
		"make_peace":
			return make_peace(sim, command["in_corn"])
	return "Unknown command."


const COMMANDS: Array[String] = ["raise_palisade", "modify_palisade", "clear_for_palisade", "drill", "alarm", "march", "make_peace", "answer"]
