extends RefCounted
## Parties sent out to explore. They gather at the landing place, walk to where they are
## going and back by the same way, and see the country as they go. They stop together to
## eat what they took with them, and turn back while there is still enough to get home.
##
## They stay in the colony's `settlers` all the while, with a `site` of less than 0. On
## the march, a settler's `to_id` is the next cell of the party's leg they are to walk to.

const B := preload("res://scripts/sim/balance.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Health := preload("res://scripts/sim/health.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Sight := preload("res://scripts/sim/sight.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const ALONG_SHORE := 6  ## Cells between the places a party makes for on its way along one.
const MOUTH_BARS := 40  ## Cells of going round to get past the mouth of a river.
const UP_FROM_MOUTH := 4  ## The same up a river, from here.
const BANK_REACH := 8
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


## Whether any party has been that way and come back, however far it got.
static func has_been(sim: Colony, goal: Expedition.Goal) -> bool:
	return sim.reports.any(func(report: Dictionary) -> bool: return report["goal"] == goal)


## Whether there is nothing more to find that way: the end of the shore, the town, or
## most of the country has been seen.
static func has_explored(sim: Colony, goal: Expedition.Goal) -> bool:
	if goal == Expedition.Goal.TOWN:
		return sim.neighbors.is_met
	if goal == Expedition.Goal.RIVER and sim.map.course.is_empty():
		return true  # There is none.
	if goal == Expedition.Goal.INLAND:
		return sim.map.explored_count * 100 >= B.MOSTLY_EXPLORED * WorldMap.SIZE * WorldMap.SIZE
	return sim.reports.any(func(report: Dictionary) -> bool: return report["goal"] == goal and report["end"])


## Which way London means by the river above the colony: up the great river it lies on, as
## the James is, or else up the one that comes out along the shore.
static func river_goal(sim: Colony) -> Expedition.Goal:
	if sim.map.upstream == Vector2i.ZERO:
		return Expedition.Goal.RIVER
	return Expedition.Goal.LEFT if sim.map.upstream == sim.map.leftward() else Expedition.Goal.RIGHT


## Whether that way is up a great river, and not along the sea.
static func is_upstream(sim: Colony, goal: Expedition.Goal) -> bool:
	return sim.map.upstream != Vector2i.ZERO and goal == river_goal(sim)


## Whether anyone has seen any of the river yet, or been up the great one to its mouth.
static func knows_river(sim: Colony) -> bool:
	if sim.map.upstream != Vector2i.ZERO and has_explored(sim, river_goal(sim)):
		return true
	return sim.map.course.any(sim.map.is_explored)


## Whether anyone has been far enough up the river to find it fresh.
static func knows_fresh_water(sim: Colony) -> bool:
	return sim.map.course.any(func(cell: Vector2i) -> bool: return sim.map.river.get(cell, false) and sim.map.is_explored(cell))


## The whole way out to where a party would go, if it had the food. Empty if there is
## nowhere to go.
static func way_to(sim: Colony, goal: Expedition.Goal) -> Array[Vector2i]:
	var from := Tasks.gathering_cell(sim)
	match goal:
		Expedition.Goal.TOWN:
			return sim.map.find_path(from, sim.map.town)
		Expedition.Goal.INLAND:
			var to := _least_known(sim, from)
			var way: Array[Vector2i] = []
			return way if to == Colony.NOWHERE else sim.map.find_path(from, to)
		Expedition.Goal.RIVER:
			return _way_up_river(sim, from)
	return _way_along_shore(sim, from, goal)


## Along whichever bank is closer, from the mouth.
static func _way_up_river(sim: Colony, from: Vector2i) -> Array[Vector2i]:
	var route: Array[Vector2i] = []
	var at := from
	for i in range(UP_FROM_MOUTH, sim.map.course.size(), ALONG_SHORE):
		var bank := _bank_beside(sim, sim.map.course[i], at)
		if bank != Colony.NOWHERE and bank != at:
			route.append_array(sim.map.find_path(at, bank))
			at = bank
	return route


## The best dry ground near a cell of the river for someone who is at `from`.
static func _bank_beside(sim: Colony, middle: Vector2i, from: Vector2i) -> Vector2i:
	var best := Colony.NOWHERE
	var best_score := INF
	for cell in WorldMap.cells_in(Rect2i(middle, Vector2i.ONE).grow(BANK_REACH)):
		if not sim.map.is_walkable(cell) or sim.map.is_water(cell) or not sim.map.reachable(from, cell):
			continue
		var score := WorldMap.distance(cell, middle) * 2.0 + WorldMap.distance(cell, from) + sim.map.move_cost(cell)
		if score < best_score:
			best = cell
			best_score = score
	return best


static func _way_along_shore(sim: Colony, from: Vector2i, goal: Expedition.Goal) -> Array[Vector2i]:
	var map := sim.map
	var way := map.leftward() * (1 if goal == Expedition.Goal.LEFT else -1)
	var route: Array[Vector2i] = []
	var at := from
	for far in range(ALONG_SHORE, WorldMap.SIZE, ALONG_SHORE):
		var spot := map.landing + way * far
		if not map.in_bounds(spot):
			break
		spot = map.water_out_from(spot) + map.inland()
		if not map.in_bounds(spot):  # The land has ended.
			break
		for i in ALONG_SHORE:
			if map.is_walkable(spot) and map.reachable(from, spot):
				break
			spot += map.inland()
		if not map.is_walkable(spot) or not map.reachable(from, spot) or spot == at:
			continue
		var next := map.find_path(at, spot)
		# Up a great river, they go as far as where another comes in and bars the way.
		if is_upstream(sim, goal) and next.size() > MOUTH_BARS:
			break
		route.append_array(next)
		at = spot
	return route


## Somewhere to walk to with as much as possible round it that nobody has seen. Nearer
## places come first where there is little in it.
static func _least_known(sim: Colony, from: Vector2i) -> Vector2i:
	var best := Colony.NOWHERE
	var best_score := 0
	for y in range(6, WorldMap.SIZE, 8):
		for x in range(6, WorldMap.SIZE, 8):
			var cell := Vector2i(x, y)
			var gap := int(WorldMap.distance(from, cell))
			if gap < B.INLAND_TRIP.x or gap > B.INLAND_TRIP.y or not sim.map.reachable(from, cell):
				continue
			var score := 0
			for part in range(1, 5):  # All of the way there counts, not only the end.
				var middle := from + (cell - from) * part / 4
				for beside in WorldMap.cells_in(Rect2i(-1, -1, 3, 3)):
					var spot := middle + beside * 6
					if sim.map.in_bounds(spot) and not sim.map.is_water(spot):
						score += 6 * int(not sim.map.is_explored(spot))
			score -= gap / 4
			if score > best_score:
				best = cell
				best_score = score
	return best


# --- Getting ready -----------------------------------------------------------


## The people who would go: idle, with no trade that is wanted at home, and the most
## cheerful and best fed of those.
static func pick(sim: Colony, kind: int) -> Array[int]:
	var order := []
	for settler in sim.settlers:
		if settler.is_idle() and not settler.is_starving():
			order.append([int(settler.skill != B.Skill.NONE), -settler.morale, settler.burned, settler.id])
	order.sort()
	var ids: Array[int] = []
	for entry: Array in order.slice(0, Expedition.PARTIES[kind]["people"]):
		ids.append(entry[3])
	return ids


## Days of walking along a route, one way.
static func days_along(sim: Colony, route: Array[Vector2i]) -> float:
	var effort := 0.0
	var at := route[0] if not route.is_empty() else Vector2i.ZERO
	for cell in route:
		effort += sim.map.move_cost(cell) * Vector2(cell - at).length()
		at = cell
	return effort / B.WALK_SPEED / B.TICKS_PER_DAY


## How many days these people could walk before turning back, if they took this many
## barrels.
static func days_out(sim: Colony, people: Array[int], barrels: int) -> float:
	var food := barrels * B.BARREL - _hunger_of(sim, people)
	var daily := maxi(1, people.size()) * B.TOIL * B.TICKS_PER_DAY
	return maxf(0.0, float(food) / daily - _days_kept_back()) / 2.0


## Barrels for these people to walk this many days out, and back.
static func food_for(sim: Colony, people: Array[int], days: float) -> int:
	var walking := (days * 2.0 + _days_kept_back()) * people.size() * B.TOIL * B.TICKS_PER_DAY
	return ceili((walking + _hunger_of(sim, people)) / B.BARREL)


static func _days_kept_back() -> float:
	return B.KEEP_BACK / float(B.TICKS_PER_DAY)


## What it would take to feed these people now.
static func _hunger_of(sim: Colony, people: Array[int]) -> int:
	var total := 0
	for settler in sim.settlers:
		if people.has(settler.id):
			total += mini(settler.hunger, settler.burned)
	return total


## Provisions in store that nobody is on their way to fetch.
static func food_to_pack(sim: Colony) -> int:
	var claims := Claims.of(sim)
	var total := 0
	for store in sim.buildings:
		if store.is_food_store():
			for good in B.FRESH:
				total += store.amount(good) - int(claims.stock.get(Vector2i(store.id, good), 0))
	return total


## Why this party can't be sent, or "" if it can.
static func explore_problem(
	sim: Colony, goal: Expedition.Goal, kind: int, food: int, copper := 0, axes := 0, by_boat := false
) -> String:
	if has_explored(sim, goal) and goal != Expedition.Goal.TOWN:  # They can always go there to trade.
		return "That way has been explored already."
	if goal == Expedition.Goal.RIVER and not knows_river(sim):
		return "Nobody knows of a river yet."
	if copper > 0 or axes > 0:
		if goal != Expedition.Goal.TOWN or not sim.neighbors.is_met:
			return "There is nobody to trade with there."
		if copper > sim.copper:
			return "You don't have that much copper."
		if axes > Tools.to_give(sim, B.Good.AXE):
			return "Every other axe is in use."
	if party_to(sim, goal) != null:
		return "A party has already gone that way."
	var people := pick(sim, kind)
	var wanted: int = Expedition.PARTIES[kind]["people"]
	var no_boat := Boats.problem(sim, goal, wanted) if by_boat else ""
	if no_boat != "":
		return no_boat
	if people.size() < wanted:
		return "Only %d %s fit to go and idle, and this takes %d." % [
			people.size(), "person is" if people.size() == 1 else "people are", wanted
		]
	if food > food_to_pack(sim):
		return "There isn't that much food in store."
	if days_out(sim, people, food) < 1.0:
		return "That isn't enough food to get anywhere."
	return ""


static func explore(sim: Colony, goal: Expedition.Goal, kind: int, food: int, copper := 0, axes := 0, by_boat := false) -> String:
	var problem := explore_problem(sim, goal, kind, food, copper, axes, by_boat)
	if problem != "":
		return problem
	var party := Expedition.new()
	party.goal = goal
	party.kind = kind
	party.by_boat = by_boat
	party.members = pick(sim, kind)
	party.went = party.members.size()
	party.packed = food * B.BARREL
	party.knew = sim.map.explored_count
	_pack(sim, food)
	party.copper = copper
	party.axes = axes
	sim.copper -= copper
	Tools.hand_over(sim, B.Good.AXE, axes)
	sim.parties.append(party)
	for settler in _people(sim, party):
		Crews.send_home(settler)
		settler.site = party.site()
	sim.revision += 1
	return ""


static func _pack(sim: Colony, food: int) -> void:
	var claims := Claims.of(sim)
	for good in B.FRESH:
		for store in sim.buildings:
			if store.is_food_store():
				var there := store.amount(good) - int(claims.stock.get(Vector2i(store.id, good), 0))
				var taken := clampi(there, 0, food)
				store.add(good, -taken)
				food -= taken


# --- On the way --------------------------------------------------------------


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
	if party.ticks % B.TICKS_PER_DAY == 0 and party.lost.is_empty():
		var spirits := 0
		for settler in people:
			spirits += settler.morale
		var risk := Expedition.danger(party.goal, people.size(), sim.neighbors.regard, spirits / people.size())
		if Gifts.knows(sim, Gifts.Gift.GUIDE) and not Expedition.is_shore(party.goal):
			risk = risk * B.GUIDED_DANGER / 100
		if party.by_boat:
			risk = risk * B.BOAT_DANGER / 100
		if sim.rng.randi_range(1, 1000) <= risk:
			_come_to_grief(sim, party, people)
			return
	if party.is_stopped:
		_rest(sim, party, people)
	elif _is_mealtime(party, people):
		party.is_stopped = true  # They sit down where they are.
		party.stop = B.CAMP_TICKS
		_light_fire(people, people[people.size() / 2].cell())
	elif party.phase == Expedition.Phase.OUT and _must_turn(sim, party):
		_turn(sim, party, people, Expedition.Turned.FOR_FOOD, B.TURN_TICKS)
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
	party.route = Boats.way_to(sim, party.goal) if party.by_boat else way_to(sim, party.goal)
	party.leg = party.route.duplicate()
	party.owed = _hunger_of(sim, party.members)
	for settler in people:
		settler.to_id = 0
	if party.by_boat:
		Boats.board(sim, people)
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


## What they have eaten and what they are hungry for, together.
static func _food_used(sim: Colony, party: Expedition) -> int:
	return party.eaten + _hunger_of(sim, party.members)


## Whether what is left would only just get them home.
static func _must_turn(sim: Colony, party: Expedition) -> bool:
	if party.ticks % LOOKS_EVERY != 0 or sim.needs_off or party.leg.size() - party.front <= B.NEARLY_THERE:
		return false
	var used := _food_used(sim, party)
	return party.packed - used <= used - party.owed + party.members.size() * B.TOIL * B.KEEP_BACK


static func _is_mealtime(party: Expedition, people: Array[Settler]) -> bool:
	if party.eaten >= party.packed:
		return false
	return people.any(func(each: Settler) -> bool: return each.wants_meal())


## They share out a meal once everyone has stopped, and then sit for a while.
static func _rest(sim: Colony, party: Expedition, people: Array[Settler]) -> void:
	var is_there := party.phase == Expedition.Phase.THERE
	if people.any(func(each: Settler) -> bool: return not each.path.is_empty()):
		if not is_there:
			return
	elif _is_mealtime(party, people):
		_share_a_meal(party, people)
	party.stop -= 1
	for settler in people:
		settler.task = Settler.Task.CAMP
		settler.meal = maxi(0, settler.meal - 1)
	if party.stop > 0:
		return
	party.is_stopped = false
	party.is_bargaining = false
	if is_there:
		_start_back(sim, party)
	for settler in people:
		settler.meal = 0
		settler.task = Settler.Task.MARCH


## A settler's `target` is the fire, while they are camping.
static func _light_fire(people: Array[Settler], at: Vector2i) -> void:
	for settler in people:
		settler.target = at


static func _share_a_meal(party: Expedition, people: Array[Settler]) -> void:
	for settler in people:
		var wanted := mini(settler.hunger, settler.burned)
		var served := mini(wanted, party.packed - party.eaten)
		party.eaten += served
		settler.last_meal = Settler.Meal.HOT
		settler.drank = 0
		settler.ate = 0
		settler.eat(served, wanted)
		settler.meal = mini(party.stop, B.CAMP_TICKS)


static func _arrive(sim: Colony, party: Expedition, people: Array[Settler]) -> void:
	if party.phase == Expedition.Phase.BACK:
		_finish(sim, party, people)
		return
	if party.goal == Expedition.Goal.TOWN:
		var before := sim.neighbors.regard
		var change := Expedition.regard_change(people.size())
		if sim.neighbors.is_met:  # They only make a first impression once.
			change = mini(0, change)
			party.offered.x = sim.rng.randi_range(B.TOWN_SEED.x, B.TOWN_SEED.y)
			party.offered.y = sim.neighbors.food_to_spare(sim.day(), sim.rng) * B.TOWN_FOOD / 100
			party.is_bargaining = party.copper + party.axes > 0
		sim.neighbors.regard = clampi(before + change, 0, 100)
		party.regard = sim.neighbors.regard - before
		if not sim.neighbors.is_met:
			party.is_first = true
			sim.meetings.append({
				"who": sim.neighbors.who, "went": people.size(), "regard": party.regard, "day": sim.day(),
			})
			Trading.meet(sim)
	_turn(sim, party, people, Expedition.Turned.AT_THE_END, B.STAY_TICKS)


## Stops where they are, for a while, before going home.
static func _turn(sim: Colony, party: Expedition, people: Array[Settler], why: Expedition.Turned, ticks: int) -> void:
	party.turned = why
	party.is_stopped = true
	party.stop = ticks
	party.gone += party.front
	party.phase = Expedition.Phase.THERE
	var spots: Array[Vector2i] = []
	if not party.by_boat:
		spots = Tasks.cells_around(sim, Rect2i(people[0].cell(), Vector2i.ONE), people.size())
	for i in people.size():
		people[i].clear_task()
		people[i].task = Settler.Task.CAMP
		if not party.by_boat:  # They stay in it, lying in close to the bank.
			people[i].path = sim.map.find_path(people[i].cell(), spots[i % spots.size()])
	_light_fire(people, people[0].cell())


## Back the way they came, or round whatever has been built there since.
static func _start_back(sim: Colony, party: Expedition) -> void:
	party.phase = Expedition.Phase.BACK
	party.leg = party.route.slice(0, party.gone + 1)
	party.leg.reverse()
	party.leg.append(Boats.mooring(sim) if party.by_boat else Tasks.gathering_cell(sim))
	party.front = 0
	for settler in _people(sim, party):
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
	if party == null or not party.is_out():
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


## Set upon in the night. Those who are left make for home.
static func _come_to_grief(sim: Colony, party: Expedition, people: Array[Settler]) -> void:
	var count := sim.rng.randi_range(1, maxi(1, people.size() / B.MOST_LOST))
	for i in count:
		var unlucky := people[sim.rng.randi_range(0, people.size() - 1)]
		people.erase(unlucky)
		party.members.erase(unlucky.id)
		party.lost.append(unlucky.name)
		sim.settlers.erase(unlucky)
		sim.dead.append({"name": unlucky.name, "day": sim.day(), "of": "exploring"})
		Health.mourn(sim, unlucky)
	sim.tell({"kind": "set_upon", "goal": party.goal, "lost": count})
	sim.revision += 1
	if party.phase == Expedition.Phase.OUT:
		_turn(sim, party, people, Expedition.Turned.HURT, B.TURN_TICKS)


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
		Hauling.take_in(sim, B.Good.FOOD, maxi(0, party.packed - party.eaten) / B.BARREL, sim.map.landing)
		Trading.bring_in(sim, B.Good.FOOD, party.bought)
		Trading.bring_in(sim, B.Good.SEED, party.seed)
		sim.copper += party.copper
		Hauling.take_in(sim, B.Good.AXE, party.axes, sim.map.landing)
	if not party.is_out():  # They died before they could leave.
		return
	sim.reports.append({
		"goal": party.goal, "boat": party.by_boat, "went": party.went, "back": people.size(), "lost": party.lost.duplicate(),
		"fish": party.fish, "end": party.turned == Expedition.Turned.AT_THE_END and not people.is_empty(),
		"turned": party.turned, "regard": party.regard, "day": sim.day(),
		"days": party.ticks / B.TICKS_PER_DAY, "seen": sim.map.explored_count - party.knew,
		"fresh": knows_fresh_water(sim),
		"traded": sim.neighbors.is_met and party.goal == Expedition.Goal.TOWN and not party.is_first, "seed": party.seed, "food": party.bought,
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
			if settler.task not in [Settler.Task.MARCH, Settler.Task.CAMP] and not party.is_out():
				muster(sim, settler)
			settler.pos = sim.map.walk(settler.pos, settler.path)
			if not sim.needs_off:
				settler.live()
		Sight.update(sim)
