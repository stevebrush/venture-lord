extends RefCounted
## Parties sent out to explore. There is one trip to be had each way at a time, with a set
## price in people, days and food, which is paid when they leave. They go to the end of it
## and back by the same way, and see the country as they go. They can be set upon on the way
## home, at a chance that is known beforehand, but not for now: see B.EXPLORING_RISK.
##
## They stay in the colony's `settlers` all the while, with a `site` of less than 0. On
## the march, a settler's `to_id` is the next cell of the party's leg they are to walk to.

const B := preload("res://scripts/sim/balance.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Health := preload("res://scripts/sim/health.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Sight := preload("res://scripts/sim/sight.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Town := preload("res://scripts/sim/town.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const War := preload("res://scripts/sim/war.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Story := preload("res://scripts/sim/story.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")

const SHORE_TRIPS := 2  ## The near half of a shore, and then all of it. A great river takes one each way: see shore_trips().
const LOOKS_EVERY := 8  ## Ticks between looking out to sea for fish.
const FALL_IN := 14  ## How far along a leg people may start from.
const FAR_ENOUGH := 100000  ## Ticks, for a party that is hurried home.


# --- What there is to explore ------------------------------------------------


static func party_to(sim: Colony, goal: Expedition.Goal) -> Expedition:
	for party in sim.parties:
		if party.goal == goal:
			return party
	return null


static func party_of(sim: Colony, settler: Settler) -> Expedition:
	return party_to(sim, (Expedition.FIRST_SITE - settler.site) as Expedition.Goal) if settler.site < 0 else null


## How many parties have been that way and come back.
static func trips_done(sim: Colony, goal: Expedition.Goal) -> int:
	return sim.reports.filter(func(report: Dictionary) -> bool: return report["goal"] == goal and report["end"]).size()


## Whether there is nothing more to find that way. Where people choose their own work there never is along the shore or up a
## river: people find what is there by building near it.
static func has_explored(sim: Colony, goal: Expedition.Goal) -> bool:
	if sim.picks_work and (Expedition.is_shore(goal) or goal == Expedition.Goal.RIVER):
		return true
	match goal:
		Expedition.Goal.TOWN:
			return sim.neighbors.is_met
		Expedition.Goal.UP_RIVER:
			return not sim.others.has(goal) or sim.others[goal].is_met or not knows_far_towns(sim)
		Expedition.Goal.RIVER:  # Those who go to whoever lives up it see all of it on their way.
			return sim.map.course.is_empty() or sim.others.has(Expedition.Goal.UP_RIVER) or trips_done(sim, goal) > 0
		Expedition.Goal.SPRING:
			return WaterHouse.spring_to_find(sim) == Colony.NOWHERE
	return trips_done(sim, goal) >= shore_trips(sim)


## Which way London means by the river above the colony: up the great river it lies on, as
## the James is, or else up the one that comes out along the shore.
static func river_goal(sim: Colony) -> Expedition.Goal:
	if sim.map.upstream == Vector2i.ZERO:
		return Expedition.Goal.RIVER
	return Expedition.Goal.LEFT if sim.map.upstream == sim.map.leftward() else Expedition.Goal.RIGHT


## The other way from that along the shore.
static func down_goal(sim: Colony) -> Expedition.Goal:
	return Expedition.Goal.RIGHT if river_goal(sim) == Expedition.Goal.LEFT else Expedition.Goal.LEFT


## How many trips it takes to see all of a shore. London asks for the James up and down, so each way is one trip.
static func shore_trips(sim: Colony) -> int:
	return SHORE_TRIPS if sim.map.upstream == Vector2i.ZERO else 1


## Whether anyone has thought of looking for better water. An adviser brings it up, when the river goes foul.
static func looks_for_water(sim: Colony) -> bool:
	return not sim.picks_work and (sim.unlock_all or Warnings.was_said(sim, Warnings.Kind.WATER))  # Nobody could carry it home there.


## Whether people would go to the closest neighbors to trade. Where they come first, that is once they have been here
## to trade and gone home again.
static func trades_in_town(sim: Colony) -> bool:
	var near := sim.neighbors
	return near.is_met and (not near.bargains_hard or near.visits > 2 or near.visits == 2 and near.visit in [Neighbors.Visit.AWAY, Neighbors.Visit.COMING])


## Whether anyone has seen the smoke of the towns past the edge of the map. That is only some
## weeks after the first ship from England came in (see arrival.gd), so that until then there are only the closest
## neighbors to deal with. Nobody does where the winter is told as a story: there is a town to build again.
static func knows_far_towns(sim: Colony) -> bool:
	return not sim.others.is_empty() and sim.ship.has_reached(Voyages.Step.SMOKE) and not Story.is_told(sim)


## Where the way to each of those towns leaves the map, once anyone has seen their smoke.
static func far_smoke(sim: Colony) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	if knows_far_towns(sim):
		for goal in sim.others:
			var way := way_to(sim, goal as Expedition.Goal)
			if not way.is_empty():
				found.append(way.back())
	return found


## Whether that way is up a great river, and not along the sea.
static func is_upstream(sim: Colony, goal: Expedition.Goal) -> bool:
	return sim.map.upstream != Vector2i.ZERO and goal == river_goal(sim)


## Whether anyone has seen any of the river yet, or been up the great one to its mouth.
static func knows_river(sim: Colony) -> bool:
	if sim.map.upstream != Vector2i.ZERO and has_explored(sim, river_goal(sim)):
		return true
	return sim.map.course.any(sim.map.is_explored)


## The whole way out for the next party to go there. Empty if there is nowhere to go.
static func way_to(sim: Colony, goal: Expedition.Goal) -> Array[Vector2i]:
	if Expedition.is_far(goal):
		return Boats.way_to(sim, Expedition.Goal.RIVER)
	if goal == Expedition.Goal.SPRING:
		var spring := WaterHouse.spring_to_find(sim)
		var nowhere: Array[Vector2i] = []
		return sim.map.find_path(Tasks.gathering_cell(sim), spring) if spring != Colony.NOWHERE else nowhere
	if not Boats.goes(sim, goal):
		return sim.map.find_path(Tasks.gathering_cell(sim), sim.map.town)
	var way := Boats.way_to(sim, goal)
	if Expedition.is_shore(goal) and not is_upstream(sim, goal):
		way = way.slice(0, way.size() * mini(trips_done(sim, goal) + 1, shore_trips(sim)) / shore_trips(sim))
	return way


## The one trip there is to be had that way now: which "stage" of it, how many "people" it
## takes, for about how many "days", and the barrels of "food" they eat; the "risk" in
## percent, and the "muskets" they take to lower it; whether it goes by "boat", and its
## "route". Empty if there is none.
static func offer(sim: Colony, goal: Expedition.Goal) -> Dictionary:
	var is_trade := goal == Expedition.Goal.TOWN and sim.neighbors.is_met or sim.others.has(goal) and sim.others[goal].is_met
	if goal == Expedition.Goal.TOWN and (Trading.comes_first(sim) or sim.neighbors.is_met and not trades_in_town(sim) or not Town.stands(sim)):
		return {}
	if goal == Expedition.Goal.SPRING and not looks_for_water(sim):
		return {}
	if (has_explored(sim, goal) and not is_trade) or (goal == Expedition.Goal.RIVER and not knows_river(sim)):
		return {}
	var route := way_to(sim, goal)
	if route.is_empty():
		return {}
	var by_boat := Boats.goes(sim, goal)
	var way := Boats.days_along(sim, route) if by_boat else days_along(sim, route)
	var stage := trips_done(sim, goal)
	var is_near := Expedition.is_shore(goal) and stage < shore_trips(sim) - 1
	var people := B.FEW_GO if is_trade or is_near or goal == Expedition.Goal.SPRING else B.MANY_GO
	if is_trade and by_boat:
		people = B.TRADERS_GO
	var days := maxi(1, ceili(way * 2.0 + (B.BEYOND_TICKS if Expedition.is_far(goal) else B.TURN_TICKS) / float(B.TICKS_PER_DAY)))
	# Whoever they go to in the boat for corn feeds them, so that those with nothing left can go.
	var food := 0 if is_trade and by_boat else ceili(float(people * days * B.TOIL * B.TICKS_PER_DAY) / B.COLD_BARREL)
	var risk := _risk(sim, goal, stage) * B.EXPLORING_RISK / 100
	var muskets := B.MUSKETS_TAKEN if risk > 0 and Tools.to_give(sim, B.Good.MUSKET) >= B.MUSKETS_TAKEN else 0
	return {
		"goal": goal, "stage": stage, "people": people, "days": days, "boat": by_boat, "route": route,
		"food": food,
		"risk": risk * (B.ARMED_RISK if muskets > 0 else 100) / 100, "muskets": muskets,
	}


static func _risk(sim: Colony, goal: Expedition.Goal, stage: int) -> int:
	if goal == Expedition.Goal.SPRING:
		return 0
	if goal == Expedition.Goal.TOWN:  # Nobody harms those who come for the first time.
		return B.HOSTILE_RISK if sim.neighbors.is_met and sim.neighbors.regard < B.HOSTILE_BELOW else 0
	if Expedition.is_far(goal):
		return B.HOSTILE_RISK if sim.others[goal].regard < B.HOSTILE_BELOW else 0
	if goal == Expedition.Goal.RIVER:
		return B.RIVER_RISK
	return B.UPSTREAM_RISK if is_upstream(sim, goal) else B.SHORE_RISK[mini(stage + SHORE_TRIPS - shore_trips(sim), SHORE_TRIPS - 1)]


# --- Getting ready -----------------------------------------------------------


## The people who would go, as many as are wanted: idle, with no trade that is wanted at home, and the most
## cheerful and best fed of those. Women go last, and last of all those with work of their own.
static func pick(sim: Colony, wanted: int) -> Array[int]:
	var order := []
	var busy := Crews.own_work(sim)
	for settler in sim.settlers:
		if Crews.can_be_called(sim, settler) and not settler.is_starving():
			order.append([int(not settler.is_idle()), int(busy.has(settler.id)), int(settler.is_woman), int(settler.skill != B.Skill.NONE), -settler.morale, settler.burned, settler.id])
	order.sort()
	var ids: Array[int] = []
	for entry: Array in order.slice(0, wanted):
		ids.append(entry[-1])
	return ids


## Days of walking along a route, one way.
static func days_along(sim: Colony, route: Array[Vector2i]) -> float:
	var effort := 0.0
	var at := route[0] if not route.is_empty() else Vector2i.ZERO
	for cell in route:
		effort += sim.map.move_cost(cell) * Vector2(cell - at).length()
		at = cell
	return effort / B.WALK_SPEED / B.TICKS_PER_DAY


## Why nobody can be sent on a trip that offer() gave, or "" if they can.
static func explore_problem(sim: Colony, goal: Expedition.Goal, trip: Dictionary) -> String:
	if party_to(sim, goal) != null:
		return "A party has already gone that way."
	if trip.is_empty():
		if goal == Expedition.Goal.RIVER and not knows_river(sim):
			return "Nobody knows of a river yet."
		if goal == Expedition.Goal.TOWN and Trading.comes_first(sim):
			return "Whoever lives there is on the way to you."
		if goal == Expedition.Goal.TOWN and not Town.stands(sim):
			return "There is nobody there now."
		if goal == Expedition.Goal.TOWN:
			return "They have not come to trade yet."
		if Expedition.is_far(goal):
			return "Nobody has been there yet."
		if goal == Expedition.Goal.SPRING and not looks_for_water(sim):
			return "Nobody has thought of looking for water."
		if goal == Expedition.Goal.SPRING:
			return "You know of clean water already."
		return "That way has been explored already."
	if goal == Expedition.Goal.TOWN and sim.neighbors.visit in [Neighbors.Visit.COMING, Neighbors.Visit.HERE]:
		return "Some of them are on the way to you."
	if goal == Expedition.Goal.TOWN and War.is_at_war(sim):
		return "They are at war with you. Make peace first."
	var no_boat := Boats.problem(sim) if trip["boat"] else ""
	if no_boat != "":
		return no_boat
	var fit := pick(sim, trip["people"]).size()
	if fit < trip["people"]:
		if sim.picks_work:
			return "Only %d can be spared, and fit to go." % fit
		return "Only %d %s idle and fit to go." % [fit, "person is" if fit == 1 else "people are"]
	if trip["food"] > Outposts.food_in_store(sim):
		return "There isn't that much food in store."
	return ""


static func explore(sim: Colony, goal: Expedition.Goal) -> String:
	var trip := offer(sim, goal)
	var problem := explore_problem(sim, goal, trip)
	if problem != "":
		return problem
	var party := Expedition.new()
	party.goal = goal
	party.stage = trip["stage"]
	party.by_boat = trip["boat"]
	party.members = pick(sim, trip["people"])
	party.went = party.members.size()
	party.route = trip["route"]
	party.days = trip["days"]
	party.risk = trip["risk"]
	party.muskets = trip["muskets"]
	party.knew = sim.map.explored_count
	party.knew_fields = _seen_of(sim, sim.map.fields)
	party.knew_greens = _seen_of(sim, sim.map.greens)
	Outposts.take_food(sim, trip["food"])
	Tools.hand_over(sim, B.Good.MUSKET, party.muskets)
	sim.parties.append(party)
	for settler in _people(sim, party):
		Crews.send_home(sim, settler)
		settler.site = party.site()
	sim.revision += 1
	return ""


static func _seen_of(sim: Colony, middles: Array[Vector2i]) -> int:
	return middles.filter(sim.map.is_explored).size()


# --- On the way --------------------------------------------------------------


## Whether someone has left, and lives on what the party took.
static func is_away(sim: Colony, settler: Settler) -> bool:
	return settler.site < 0 and party_of(sim, settler).is_out()


static func _people(sim: Colony, party: Expedition) -> Array[Settler]:
	var found: Array[Settler] = []
	for id in party.members:
		var settler := sim.settler_by_id(id)
		if settler != null:
			found.append(settler)
	return found


static func update_parties(sim: Colony) -> void:
	for party: Expedition in sim.parties.duplicate():
		_update(sim, party)


static func _update(sim: Colony, party: Expedition) -> void:
	var people := _people(sim, party)
	if people.is_empty():
		_finish(sim, party, people)
		return
	if party.phase == Expedition.Phase.MUSTER:
		if people.all(func(each: Settler) -> bool: return each.task == Settler.Task.MARCH and each.path.is_empty()):
			_set_out(sim, party, people)
		return
	party.ticks += 1
	if party.ticks % LOOKS_EVERY == 0:
		_look_for_fish(sim, party, people[0])
	if party.phase == Expedition.Phase.THERE:
		party.stop -= 1
		if party.is_beyond() and party.stop == B.BEYOND_TICKS / 2:
			_reach_the_far_town(sim, party, people)
		if party.stop <= 0:
			_start_back(sim, party, people)
	else:
		_march(sim, party, people)


## Joins the rest of a party where it is to leave from.
static func muster(sim: Colony, settler: Settler) -> void:
	var party := party_of(sim, settler)
	settler.clear_task()
	settler.task = Settler.Task.MARCH
	if party.is_out():
		return
	var from := Boats.bank(sim) if party.by_boat else Tasks.gathering_cell(sim)
	var spots := Tasks.cells_around(sim, Rect2i(from, Vector2i.ONE), party.members.size())
	settler.path = sim.map.find_path(settler.cell(), spots[party.members.find(settler.id) % spots.size()])


static func _set_out(sim: Colony, party: Expedition, people: Array[Settler]) -> void:
	party.phase = Expedition.Phase.OUT
	party.leg = party.route.duplicate()
	for settler in people:
		settler.to_id = 0
		settler.hunger = 0  # They have eaten, and their food is paid for.
		settler.burned = 0
	if party.by_boat:
		Boats.board(sim, people)
	_mend(sim, party)
	sim.revision += 1


## Whoever leads goes a cell at a time, and the rest follow a few abreast.
static func _march(sim: Colony, party: Expedition, people: Array[Settler]) -> void:
	if party.by_boat:
		if Boats.row(sim, party, people):
			_arrive(sim, party, people)
		return
	var leader := people[0]
	var is_last := party.front >= party.leg.size() - 1
	if is_last and leader.path.is_empty() and (leader.to_id > party.front or party.leg.is_empty()):
		_arrive(sim, party, people)
		return
	if not is_last and leader.to_id > party.front and leader.path.size() < 2:
		party.front += 1
	for i in people.size():
		var settler := people[i]
		settler.task = Settler.Task.MARCH
		if settler.to_id == 0 and settler.path.is_empty():  # They fall in where it comes closest.
			settler.to_id = _closest_in(party, settler.cell())
		while settler.to_id <= party.front - i / B.ABREAST and settler.path.size() < 2:
			var next := _place_in_line(sim, party, settler.to_id, i % B.ABREAST)
			var last := settler.path[-1] if not settler.path.is_empty() else settler.cell()
			if _is_a_step(sim, last, next):
				settler.path.append(next)
			else:
				settler.path.append_array(sim.map.find_path(last, next))
			settler.to_id += 1


## Whether someone can go straight from one cell to another.
static func _is_a_step(sim: Colony, from: Vector2i, to: Vector2i) -> bool:
	var way := to - from
	if maxi(absi(way.x), absi(way.y)) > 1:
		return false
	return sim.map.is_walkable(from + Vector2i(way.x, 0)) and sim.map.is_walkable(from + Vector2i(0, way.y))


## The place in the first part of the leg that is closest to a cell.
static func _closest_in(party: Expedition, cell: Vector2i) -> int:
	var best := 0
	for i in mini(party.leg.size(), FALL_IN):
		if (party.leg[i] - cell).length_squared() < (party.leg[best] - cell).length_squared():
			best = i
	return best


static func _place_in_line(sim: Colony, party: Expedition, at: int, lane: int) -> Vector2i:
	var cell := party.leg[at]
	if lane == 0:
		return cell
	var way := party.leg[mini(at + 1, party.leg.size() - 1)] - party.leg[maxi(at - 1, 0)]
	var beside := cell + Vector2i(-signi(way.y), signi(way.x)) * (1 if lane == 1 else -1)
	return beside if sim.map.is_walkable(beside) and sim.map.reachable(cell, beside) else cell


static func _arrive(sim: Colony, party: Expedition, people: Array[Settler]) -> void:
	if party.phase == Expedition.Phase.BACK:
		_finish(sim, party, people)
		return
	if party.aim != Expedition.Aim.TRADE:
		War.reach_town(sim, party)
	elif party.goal == Expedition.Goal.TOWN:
		if sim.neighbors.is_met:
			_bargain(sim, party)
			Trading.give_relief(sim, party)
			if party.by_boat:  # They are taken up to the town from the bank.
				sim.map.explore(sim.map.town, B.TOWN_SIZE + party.sees())
		else:
			party.is_first = true
			sim.meetings.append({"who": sim.neighbors.who, "went": people.size(), "day": sim.day()})
			Trading.meet(sim)
	party.gone += party.front
	party.phase = Expedition.Phase.THERE
	party.stop = B.TURN_TICKS
	if party.is_beyond():
		party.stop = B.BEYOND_TICKS


## Whether they carry the white flag of those who go to ask for peace.
static func holds_the_flag(sim: Colony, settler: Settler) -> bool:
	return sim.parties.any(func(each: Expedition) -> bool: return each.aim == Expedition.Aim.PEACE and each.members.front() == settler.id)


## Out of sight, past the edge of the map. The first who go there only say who they are.
static func _reach_the_far_town(sim: Colony, party: Expedition, people: Array[Settler]) -> void:
	var near := Trading.whose_town(sim, party)
	if near.is_met:
		_bargain(sim, party)
		return
	near.is_met = true
	party.is_first = true
	sim.meetings.append({"who": near.who, "went": people.size(), "day": sim.day()})
	sim.revision += 1


## They say what they have to sell, and wait to hear what the party wants.
static func _bargain(sim: Colony, party: Expedition) -> void:
	var near := Trading.whose_town(sim, party)
	Trading.size_up(sim, near)
	party.offered.x = sim.rng.randi_range(B.TOWN_SEED.x, B.TOWN_SEED.y)
	party.offered.y = near.food_to_spare(sim.day(), sim.rng) * (B.TOWN_FOOD_BY_BOAT if party.by_boat else B.TOWN_FOOD) / 100
	party.offered.y = party.offered.y * int(near.people().get("spares", 100)) / 100
	party.is_bargaining = true
	if near != sim.neighbors:
		near.last_visit = sim.day()
		var asks := Trading.quote(sim, party, 0, 1, 0)
		near.last_food = asks["copper"]


## Back the way they came, or round whatever has been built there since. This is where it
## is settled whether they come to grief.
static func _start_back(sim: Colony, party: Expedition, people: Array[Settler]) -> void:
	party.is_bargaining = false
	party.phase = Expedition.Phase.BACK
	party.leg = party.route.slice(0, party.gone + 1)
	party.leg.reverse()
	party.leg.append(Boats.mooring(sim) if party.by_boat else Tasks.gathering_cell(sim))
	party.front = 0
	if sim.rng.randi_range(1, 100) <= party.risk:
		_come_to_grief(sim, party, people)
	for settler in people:
		settler.to_id = 0
	_mend(sim, party)


## Finds another way on if something stands in this one.
static func _mend(sim: Colony, party: Expedition) -> void:
	if party.by_boat or party.leg.slice(party.front).all(sim.map.is_walkable):
		return
	var from := Colony.NOWHERE
	for settler in _people(sim, party):
		from = settler.cell()
		break
	var to: Vector2i = party.leg.back()
	if not sim.map.is_walkable(to):
		to = Tasks.gathering_cell(sim)
	if party.phase == Expedition.Phase.OUT:
		party.gone += party.front
		party.route = party.route.slice(0, party.gone) + sim.map.find_path(from, to)
	party.leg = sim.map.find_path(from, to)
	party.front = 0
	for settler in _people(sim, party):
		settler.to_id = 0
		settler.path.clear()


## Call whenever something has been built.
static func mend_ways(sim: Colony) -> void:
	for party in sim.parties:
		if party.phase in [Expedition.Phase.OUT, Expedition.Phase.BACK]:
			_mend(sim, party)


## Someone whose path has been built on goes round it.
static func replan(sim: Colony, settler: Settler) -> void:
	var party := party_of(sim, settler)
	if settler.task == Settler.Task.HAUL:  # Putting something away before they leave.
		Tasks.set_off(sim, settler)
	elif party == null or not party.is_out():
		settler.clear_task()
		return
	if party.by_boat:
		return
	var to := party.leg[clampi(settler.to_id - 1, 0, party.leg.size() - 1)] if not party.leg.is_empty() else settler.cell()
	settler.path = sim.map.find_path(settler.cell(), to)


static func _look_for_fish(sim: Colony, party: Expedition, from: Settler) -> void:
	for spot in sim.map.fish:
		if not sim.map.known_fish.has(spot) and WorldMap.distance(spot, from.cell()) <= B.SIGHT + party.sees():
			sim.map.known_fish[spot] = true
			party.fish += 1
			sim.revision += 1


## Set upon on the way home.
static func _come_to_grief(sim: Colony, party: Expedition, people: Array[Settler]) -> void:
	var count := mini(sim.rng.randi_range(1, B.MOST_LOST), people.size() - 1)
	for i in count:
		var unlucky := people[sim.rng.randi_range(0, people.size() - 1)]
		people.erase(unlucky)
		party.members.erase(unlucky.id)
		party.lost.append(unlucky.name)
		sim.settlers.erase(unlucky)
		sim.dead.append({"name": unlucky.name, "day": sim.day(), "of": "exploring"})
		Health.mourn(sim, unlucky)
	if count > 0:
		sim.tell({"kind": "set_upon", "goal": party.goal, "lost": count})
	sim.revision += 1


static func _finish(sim: Colony, party: Expedition, people: Array[Settler]) -> void:
	sim.parties.erase(party)
	if party.by_boat and party.is_out():
		if people.is_empty():
			sim.boat_from = -1  # Nobody was left to bring it home.
		else:
			Boats.go_ashore(sim, people)
	for settler in people:
		settler.clear_task()
		settler.site = 0
	if not people.is_empty():
		Trading.bring_in(sim, B.Good.CORN, party.bought + party.given)
		Trading.bring_in(sim, B.Good.SEED, party.seed)
		Hauling.take_in(sim, B.Good.MUSKET, party.muskets, sim.map.landing)
	if not party.is_out():  # They died before they could leave.
		return
	sim.reports.append({
		"goal": party.goal, "stage": party.stage, "boat": party.by_boat, "went": party.went, "back": people.size(),
		"lost": party.lost.duplicate(), "end": not people.is_empty(), "day": sim.day(),
		"days": party.ticks / B.TICKS_PER_DAY, "seen": sim.map.explored_count - party.knew, "fish": party.fish,
		"fields": _seen_of(sim, sim.map.fields) - party.knew_fields,
		"greens": _seen_of(sim, sim.map.greens) - party.knew_greens,
		"aim": party.aim, "peace": party.made_peace,
		"traded": Expedition.is_town(party.goal) and not party.is_first and party.aim == Expedition.Aim.TRADE, "seed": party.seed, "food": party.bought + party.given,
	})
	if party.lost.is_empty() and not people.is_empty():
		sim.last_safe_return = sim.day()
	sim.revision += 1


## For testing: does the rest of a party's journey at once, while the colony waits.
static func hurry_home(sim: Colony, party: Expedition) -> void:
	for settler in _people(sim, party):
		if settler.carrying != B.Good.NONE:
			Tasks.give_up(sim, settler)
	for i in FAR_ENOUGH:
		if not sim.parties.has(party):
			return
		_update(sim, party)
		for settler in _people(sim, party):
			if settler.task != Settler.Task.MARCH and not party.is_out():
				muster(sim, settler)
			settler.pos = sim.map.walk(settler.pos, settler.path)
			if not sim.needs_off and not party.is_out():
				settler.live()
		Sight.update(sim)
