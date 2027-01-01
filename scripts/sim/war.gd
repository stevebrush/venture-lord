extends RefCounted
## War and peace with the people whose land this is. All of it can be turned off, or taken out:
## see W.ON in war_balance.gd, and the list of what belongs to it in docs/prototype-notes.md.
##
## At Jamestown it begins as it did. The first visit, on 18 May 1607, ended in anger over a stolen
## hatchet, and about the 26th some two hundred men of several peoples attacked the camp, until
## the ships' guns broke them up. For a few weeks after that arrows came out of the long grass. In truth they
## sent word in June that they wanted peace. Here the player has to send people to their town to ask for it.
##
## In Survival the player says what the neighbors are like (Place.Temper). Aggressive ones tell the
## colony to go in its second week, and come some days later with all their friends. Friendly ones never
## begin it.
##
## After that they only come for a reason: see causes(). The colony can march on their town for
## corn too, and has to live with what comes of it. Nobody can win outright, or destroy anyone.

const Training := preload("res://scripts/sim/training.gd")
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
const Fort := preload("res://scripts/sim/fort.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Place := preload("res://scripts/sim/place.gd")
const Story := preload("res://scripts/sim/story.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Town := preload("res://scripts/sim/town.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const WarState := preload("res://scripts/sim/war_state.gd")

## Why they are angry.
enum Cause { DISLIKE, OUTPOSTS, WOODS, BLOOD, WEAK, LAND, FIELDS, NUMBERS, SPREAD, BROKE_WORD, BUILDINGS, WALL }
enum Calm { FRIENDSHIP, WORD, GUARDS, WALL }  ## What weighs against that.


## Whether people think of walls yet: once there has been any trouble, or once they have met the
## neighbors, where there need never be any. Where people choose their own work it takes a raid, and nobody sees that
## coming, or a town that is worth a wall.
static func has_begun(sim: Colony) -> bool:
	return sim.war.is_on and (
		sim.war.quarrel >= 0 or sim.war.attacks > 0 or sim.war.next_raid >= 0 or sim.war.temper == Place.Temper.FRIENDLY and sim.neighbors.is_met and not sim.picks_work
		or Ranks.rank(sim) >= Ranks.Rank.TOWN
	)


## Whether anyone has thought of watchtowers yet. That takes a few arrows out of the grass, or a small raid. The
## great attack says nothing for them.
static func knows_towers(sim: Colony) -> bool:
	if sim.picks_work:  # A camp has no men to spare for one.
		return sim.war.is_on and (Ranks.rank(sim) >= Ranks.Rank.TOWN or sim.unlock_all)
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


## How angry they have to be for a raid. Where people choose their own work it takes less, and no war.
static func raids_at(sim: Colony) -> int:
	return mini(W.RAIDS_AT, comes_at(sim)) if sim.picks_work else comes_at(sim)


## Whether they are at war now, and won't come to trade.
static func is_at_war(sim: Colony) -> bool:
	if not sim.war.is_on or Town.is_gone(sim):
		return false
	return sim.war.quarrel >= 0 and not sim.war.is_truce or sim.war.blood >= comes_at(sim)


## Whether they have been paid to leave the colony alone, and do.
static func is_paid_off(sim: Colony) -> bool:
	return sim.war.peace_until >= sim.day()


## Whether they won't come near for now to trade.
static func keeps_away(sim: Colony) -> bool:
	if not sim.war.is_on:
		return false
	if not Town.stands(sim):
		return true
	return is_at_war(sim) or sim.war.next_raid >= 0 or sim.war.battle != null or is_hostile(sim)


## Whether they have raided, where people choose their own work, and would again. Then they don't come to trade until they have calmed down or
## been paid for peace. Before the first raid they do, as nothing may hint at that.
static func is_hostile(sim: Colony) -> bool:
	return sim.picks_work and sim.war.attacks > 0 and not Story.is_quiet(sim) and not is_paid_off(sim) and sim.once(&"is_hostile", func() -> bool: return anger(sim) >= raids_at(sim))


## Whether everything else waits while a fight goes on.
static func stops_the_clock(sim: Colony) -> bool:
	return sim.war.battle != null and not sim.war.battle.is_small()


## Whether nobody looks for work or sees to themselves until it is over. They do while a few raiders are about, but for those
## who are in it.
static func keeps_everyone(sim: Colony) -> bool:
	return stops_the_clock(sim)


## Whether someone has other things to think of than their work.
static func has_hold_of(sim: Colony, settler: Settler) -> bool:
	return sim.war.battle != null and sim.war.battle.man(settler.id) != null


# --- Day by day --------------------------------------------------------------


static func new_day(sim: Colony) -> void:
	var war := sim.war
	if not war.is_on or sim.settlers.is_empty():
		return
	if sim.day() % W.BLOOD_FADES == 0 and not is_at_war(sim):
		war.blood = maxi(0, war.blood - 1)
	Town.new_day(sim)
	if Town.is_gone(sim):
		return
	_begin(sim)
	if war.snipes > 0 and (Fort.is_closed_now(sim) if Fort.is_besieged(sim) else Approach.is_walled(sim)):  # There is little to be had by it then.
		war.snipes = 0
		war.next_snipe = -1
	Patience.new_day(sim)
	if war.peace_until >= 0 and not is_paid_off(sim):
		war.peace_until = -1
		sim.tell({"kind": "peace_over", "name": sim.neighbors.people()["name"]})
	if sim.picks_work and not is_at_war(sim) and (is_paid_off(sim) or anger(sim) < raids_at(sim)):  # Once they are angry again it takes them some days.
		war.due = maxi(war.due, sim.day() + W.COMES_AFTER.x)
	if war.battle != null or Ambush.new_day(sim):
		return
	if war.next_raid >= 0 and sim.day() >= war.next_raid:
		war.next_raid = -1
		raid(sim)
	elif war.next_snipe >= 0 and sim.day() >= war.next_snipe:
		var apart := Fort.SNIPES_APART if Fort.is_besieged(sim) else W.SNIPES_APART
		war.snipes -= 0 if Fort.is_besieged(sim) else 1  # There, only a wall ends it.
		war.next_snipe = sim.day() + sim.rng.randi_range(apart.x, apart.y) if war.snipes > 0 else -1
		Fighting.begin_sniping(sim)
	elif war.next_raid < 0 and may_raid(sim):
		if Patience.would_ask(sim):
			if sim.rng.randi_range(1, 100) <= W.ASKS_ODDS:
				Patience.ask(sim)
		elif war.demand.is_empty():
			if not sim.picks_work:
				_look_for_a_raid(sim)
			elif sim.day() >= war.due:
				raid(sim)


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


## The great attack at Jamestown was before the game began. They are still in the grass.
static func was_attacked(sim: Colony, quarrel: int, attack: int) -> void:
	sim.war.quarrel = quarrel
	sim.war.attacks = 1
	sim.war.last_raid = attack
	sim.war.due = sim.day() + sim.rng.randi_range(W.RAIDS_APART.x, W.RAIDS_APART.y)
	sim.war.snipes = W.SNIPES
	sim.war.next_snipe = sim.day() + sim.rng.randi_range(Fort.SNIPES_APART.x, Fort.SNIPES_APART.y)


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
	for points: int in calms(sim).values():
		total -= points
	return maxi(0, total)


## What makes them think again, and by how much.
static func calms(sim: Colony) -> Dictionary[Calm, int]:
	return {
		Calm.FRIENDSHIP: maxi(0, sim.neighbors.regard - W.FRIENDS_ABOVE) if sim.picks_work else maxi(0, sim.neighbors.regard - 55) / 2,
		Calm.WORD: W.WORD_CALMS if Patience.has_peace_of_mind(sim) else 0,
		Calm.GUARDS: W.GUARDS_PUT_OFF if Militia.guards(sim).size() >= 4 else 0,
		Calm.WALL: W.WALL_PUTS_OFF if Approach.way_to(sim, Approach.best_place(sim)) == Approach.Way.HELD else 0,
	}


static func main_cause(sim: Colony) -> Cause:
	var found := causes(sim)
	var worst := Cause.LAND if is_at_war(sim) else Cause.DISLIKE
	for cause in found:
		if found[cause] > found.get(worst, 0):
			worst = cause
	return worst


static func may_raid(sim: Colony) -> bool:
	var is_war := is_at_war(sim)
	if is_war and (sim.war.attacks == 0 or sim.war.snipes > 0) or Story.is_quiet(sim) or is_paid_off(sim):
		return false  # What comes then is set already.
	if Town.is_too_weak_to_raid(sim):
		return false
	if sim.picks_work and sim.war.temper == Place.Temper.AGGRESSIVE and sim.war.quarrel < 0:
		return false  # They tell the colony to go first.
	return (
		(sim.neighbors.is_met or is_war) and not sim.neighbors.is_about() and sim.day() - sim.war.last_raid >= W.APART
		and (is_war or anger(sim) >= raids_at(sim)) and not sim.parties.any(func(each: Expedition) -> bool: return each.goal == Expedition.Goal.TOWN)
	)


## The angrier they are, the sooner they come. Someone sees them about days before. Where people choose their own work it goes by
## `war.due` instead, and nobody does.
static func _look_for_a_raid(sim: Colony) -> void:
	var odds := maxi(2, (anger(sim) - raids_at(sim)) / 4)
	if sim.day() - sim.war.refused_on < W.REFUSED_LASTS:
		odds = maxi(odds, W.REFUSED_ODDS)
	if is_at_war(sim):
		odds = maxi(odds, W.WAR_ODDS)
	if sim.rng.randi_range(1, 100) > odds:
		return
	sim.war.next_raid = sim.day() + sim.rng.randi_range(W.SIGNS_FIRST.x, W.SIGNS_FIRST.y)
	sim.war.notice(WarState.Notice.STRANGERS, sim.day(), {"cause": main_cause(sim)})


## They come now. The first time it is with everyone they could call on.
static func raid(sim: Colony) -> void:
	sim.war.attacks += 1
	sim.war.last_raid = sim.day()
	var is_great := sim.war.quarrel >= 0 and not sim.war.is_truce and sim.war.attacks == 1 and (sim.ship.is_real or not sim.picks_work)
	if sim.picks_work and not is_great:
		_come_with_more(sim)
		return
	if is_great:
		if sim.picks_work:
			sim.war.due = sim.day() + sim.rng.randi_range(W.RAIDS_APART.x, W.RAIDS_APART.y)
		sim.war.snipes = W.SNIPES
		sim.war.next_snipe = sim.day() + sim.rng.randi_range(W.SNIPES_APART.x, W.SNIPES_APART.y)
		if sim.war.temper == Place.Temper.AGGRESSIVE:
			Fighting.begin(sim, Battle.Kind.ATTACK, W.AGGRESSIVE_SIZE, burns(W.AGGRESSIVE_SIZE))
		else:  # They burned nothing that time, with the ship's guns on them. They would have.
			Fighting.begin(sim, Battle.Kind.ATTACK, W.FIRST_SIZE, 0 if Approach.is_walled(sim) else W.GREAT_BURNS)
		return
	var size := Town.raiders(sim, clampi(W.RAID_SIZE.x + anger(sim) / 2, W.RAID_SIZE.x, W.RAID_SIZE.y))
	Fighting.begin(sim, _stores_or_fields(sim), size, burns(size))


static func _stores_or_fields(sim: Colony) -> Battle.Kind:
	var fields := sim.buildings.filter(func(each: Building) -> bool: return each.is_field() and each.crop.state in [Crop.State.GROWING, Crop.State.RIPE])
	return Battle.Kind.FIELDS if not fields.is_empty() and sim.rng.randi_range(0, 1) == 0 else Battle.Kind.STORES


# --- Where people choose their own work, each raid is bigger than the last ---


static func _come_with_more(sim: Colony) -> void:
	sim.war.due = sim.day() + sim.rng.randi_range(W.RAIDS_APART.x, W.RAIDS_APART.y)
	var size := raid_size(sim, sim.war.attacks - int(Fort.is_told(sim) and sim.war.quarrel >= 0))  # The great attack isn't among them.
	if size >= W.WATCHED_FROM:
		come_in_force(sim, size)
	else:
		Fighting.begin(sim, _stores_or_fields(sim), size, burns(size))


## How many come to the first raid (1), the second and so on. Others come along with them, so it isn't for the men they have left.
static func raid_size(sim: Colony, which: int) -> int:
	if which <= W.RAID_SIZES.size():
		return W.RAID_SIZES[maxi(0, which - 1)]
	return sim.rng.randi_range(W.RAIDS_IN_THE_END.x, W.RAIDS_IN_THE_END.y)


## All of them at once, with fire for the roofs and for any wall in their way.
static func come_in_force(sim: Colony, size: int) -> void:
	Fighting.begin(sim, Battle.Kind.ATTACK, size, size / W.GREAT_FIRES)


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
	for settler in Militia.guards(sim) + Militia.fighters(sim).filter(func(each: Settler) -> bool: return each.site == 0 or Crews.can_be_called(sim, each)):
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
	var problem := march_problem(sim, count) if aim not in [Expedition.Aim.TRADE, Expedition.Aim.PEACE] and W.MARCHERS.has(count) else "That can't be done."
	if problem != "":
		return problem
	_set_out(sim, aim, _marchers(sim, count))
	return ""


static func _set_out(sim: Colony, aim: Expedition.Aim, people: Array[int]) -> void:
	var count := people.size()
	var party := Expedition.new()
	party.goal = Expedition.Goal.TOWN
	party.aim = aim
	party.stage = Exploring.trips_done(sim, Expedition.Goal.TOWN)
	party.members = people
	party.trained.assign(people.filter(func(id: int) -> bool: return Training.has(sim, sim.settler_by_id(id))))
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
	if party.aim == Expedition.Aim.PEACE:
		party.is_bargaining = true
		return
	if party.aim == Expedition.Aim.DEMAND:
		_anger(sim, W.DEMAND_BLOOD, 18)
		var odds := 20 + men + Militia.average_skill(sim, sim.settlers.filter(func(each: Settler) -> bool: return each.site == party.site())) / 5 + near.regard / 5
		if sim.rng.randi_range(1, 100) <= odds:
			party.bought = mini(there / 2, party.room(men))
			sim.war.taken += party.bought
			near.food_gone += party.bought * 100
			return
	Fighting.begin_at_town(sim, party, there)


## What it costs to have threatened or robbed them. Word of it goes round.
static func _anger(sim: Colony, blood: int, regard: int) -> void:
	sim.war.blood += blood
	sim.war.peace_until = -1  # So much for what was paid.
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


## Peace is only ever made in their town, by a few people who go there under a white flag. Nobody in Virginia is
## known to have carried one, but Captain Newport went among the Kecoughtan in 1607 with his hand on his heart.
##
## What they might take: copper, half of it if they can be talked down, their own corn back, or the governor's word not to
## spread.
enum Terms { COPPER, HALF, CORN, WORD }


## Whether there is anything to make peace about. They won't hear of it before they have attacked.
## Where people choose their own work they raid without a war too, and can be paid to stop, and paid again before that ends.
static func wants_peace(sim: Colony) -> bool:
	if not sim.war.is_on or not Town.stands(sim) or sim.war.attacks == 0 or sim.war.peace_until - sim.day() > W.PEACE_AGAIN:
		return false
	if is_at_war(sim) or sim.war.blood > 0:
		return true
	return sim.picks_work and not Story.is_quiet(sim) and (is_paid_off(sim) or anger(sim) >= raids_at(sim))


## The first time that somebody could go, the player is told.
static func think_of_peace(sim: Colony) -> void:
	if wants_peace(sim) and is_at_war(sim) and not Story.is_opening(sim) and not sim.war.notices.any(func(given: Dictionary) -> bool: return given["kind"] == WarState.Notice.TALKS):
		sim.war.notice(WarState.Notice.TALKS, sim.day())


static func envoys_problem(sim: Colony) -> String:
	if Story.is_opening(sim):
		return "They are too angry to listen yet."
	if not wants_peace(sim):
		return "There is nothing to make peace about."
	if Exploring.party_to(sim, Expedition.Goal.TOWN) != null:
		return "A party has already gone there."
	if sim.neighbors.is_about():
		return "Some of them are on the way to you, or here."
	if sim.war.battle != null:
		return "There is fighting already."
	if goes_by_boat(sim, W.ENVOYS) and Boats.problem(sim) != "":
		return Boats.problem(sim)
	var fit := Exploring.pick(sim, W.ENVOYS).size()
	if fit < W.ENVOYS:
		return "Only %d can be spared, and fit to go." % fit
	if march_food(sim, W.ENVOYS) > Outposts.food_in_store(sim):
		return "There isn't that much food in store."
	return "" if not _way_there(sim, W.ENVOYS).is_empty() else "There is no way there."


static func send_envoys(sim: Colony) -> String:
	var problem := envoys_problem(sim)
	if problem != "":
		return problem
	_set_out(sim, Expedition.Aim.PEACE, Exploring.pick(sim, W.ENVOYS))
	return ""


## Those who stand in the town now and wait to be told what to offer, or null.
static func talks(sim: Colony) -> Expedition:
	for party in sim.parties:
		if party.aim == Expedition.Aim.PEACE and party.is_bargaining:
			return party
	return null


## Pieces of copper that it takes, or barrels of corn for CORN.
static func peace_price(sim: Colony, terms: Terms) -> int:
	var copper := W.PEACE_COPPER + (0 if sim.war.is_truce else W.WAR_COPPER) + sim.war.blood / 3 + (Patience.grown(sim) / W.PEACE_GROWTH if sim.picks_work else 0)
	return {Terms.COPPER: copper, Terms.HALF: (copper + 1) / 2, Terms.CORN: sim.war.taken, Terms.WORD: 0}[terms]


static func peace_problem(sim: Colony, terms: Terms) -> String:
	var party := talks(sim)
	if party == null:
		return "Nobody is there to talk to them."
	if terms == Terms.HALF and party.was_refused:
		return "They have said no to that already."
	if terms == Terms.CORN and sim.war.taken == 0:
		return "You have taken nothing from them."
	if terms == Terms.CORN and sim.total_stored(B.Good.CORN) < sim.war.taken:
		return "You don't have that much corn."
	if terms in [Terms.COPPER, Terms.HALF] and sim.copper < peace_price(sim, terms):
		return "You don't have enough copper."
	return ""


## Percent of the times that they would take half.
static func half_odds(sim: Colony) -> int:
	return clampi(W.HALF_ODDS + sim.neighbors.regard / 2, 0, 90)


static func offer_peace(sim: Colony, terms: Terms) -> String:
	var problem := peace_problem(sim, terms)
	if problem != "":
		return problem
	var party := talks(sim)
	if terms == Terms.HALF and sim.rng.randi_range(1, 100) > half_odds(sim):
		party.was_refused = true
		sim.revision += 1
		return ""
	var left := peace_price(sim, terms)
	match terms:
		Terms.CORN:
			for store in sim.buildings:
				var gone := mini(left, store.amount(B.Good.CORN))
				store.add(B.Good.CORN, -gone)
				left -= gone
		Terms.WORD:
			sim.war.word = {"asks": Patience.Asks.STAY, "id": 0, "until": sim.day() + W.WORD_LASTS}
		_:
			sim.copper -= left
			sim.neighbors.copper_had += left * 100
	party.made_peace = true
	settle(sim)
	if sim.picks_work and terms != Terms.WORD:
		sim.war.peace_until = maxi(sim.day(), sim.war.peace_until) + W.PEACE_LASTS
	leave_talks(sim)
	return ""


## There is peace from now on.
static func settle(sim: Colony) -> void:
	var war := sim.war
	war.is_truce = true
	war.blood = 0
	war.taken = 0
	war.snipes = 0
	war.next_snipe = -1
	war.next_raid = -1
	sim.neighbors.regard = maxi(sim.neighbors.regard, W.PEACE_REGARD)
	sim.neighbors.plan_visit(Vector2i(8, 16), sim.rng)
	sim.tell({"kind": "peace", "name": sim.neighbors.people()["name"]})


## The party starts for home, with peace or without it.
static func leave_talks(sim: Colony) -> String:
	var party := talks(sim)
	if party == null:
		return "Nobody is there to talk to them."
	party.is_bargaining = false
	party.stop = mini(party.stop, 1)
	sim.revision += 1
	return ""


# --- Orders ------------------------------------------------------------------


## Commands:
##   {"type": "raise_palisade", "corners": Array[Vector2i], "gates": Array[Vector2i], "bulwarks": Array[Vector2i], "workers": Array[int]}
##   {"type": "modify_palisade", "id": int, and the same}
##   {"type": "alarm", "order": Battle.Order}  what to do before their town
##   {"type": "march", "aim": Expedition.Aim, "count": int}  on their town, for corn
##   {"type": "send_envoys"}  to their town, to ask for peace
##   {"type": "offer_peace", "terms": War.Terms}  once they are there
##   {"type": "leave_talks"}  without any
##   {"type": "answer", "answer": Patience.Answer}  to what they have asked for
static func apply(sim: Colony, command: Dictionary) -> String:
	if not sim.war.is_on:
		return "Unknown command."
	match command["type"]:
		"raise_palisade":
			return Palisade.raise(sim, command["corners"], command["gates"], command["bulwarks"], command["workers"])
		"modify_palisade":
			return Palisade.modify(sim, command["id"], command["corners"], command["gates"], command["bulwarks"], command["workers"])
		"alarm":
			return Fighting.choose(sim, command["order"])
		"march":
			return march(sim, command["aim"], command["count"])
		"answer":
			return Patience.answer(sim, command["answer"])
		"send_envoys":
			return send_envoys(sim)
		"offer_peace":
			return offer_peace(sim, command["terms"])
		"leave_talks":
			return leave_talks(sim)
	return "Unknown command."


const COMMANDS: Array[String] = ["raise_palisade", "modify_palisade", "alarm", "march", "send_envoys", "offer_peace", "leave_talks", "answer"]
