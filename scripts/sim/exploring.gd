extends RefCounted
## Sending parties out to explore, and what they come back with. While they are gone
## they aren't in the colony's `settlers`.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Health := preload("res://scripts/sim/health.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Sight := preload("res://scripts/sim/sight.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


static func party_to(sim: Colony, goal: Expedition.Goal) -> Expedition:
	for party in sim.parties:
		if party.goal == goal:
			return party
	return null


## Whether there is nothing more to find that way. A small party may not see all
## of the shore.
static func has_explored(sim: Colony, goal: Expedition.Goal) -> bool:
	if Expedition.is_shore(goal):
		return _unseen_fish(sim, goal).is_empty()
	return has_been(sim, goal)


static func has_been(sim: Colony, goal: Expedition.Goal) -> bool:
	return sim.reports.any(func(report: Dictionary) -> bool: return report["goal"] == goal)


## Fishing spots that way that nobody has seen yet, the nearest first.
static func _unseen_fish(sim: Colony, goal: Expedition.Goal) -> Array[Vector2i]:
	var unseen: Array[Vector2i] = []
	for spot in sim.map.fish:
		if sim.map.is_left(spot) == (goal == Expedition.Goal.LEFT):
			if not sim.map.known_fish.has(spot):
				unseen.append(spot)
	unseen.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return WorldMap.distance(a, sim.map.landing) < WorldMap.distance(b, sim.map.landing)
	)
	return unseen


## Why these parties can't all set out together, or "" if they can. Each has a
## "goal" and its "people".
static func embark_problem(sim: Colony, groups: Array[Dictionary]) -> String:
	if groups.is_empty():
		return "Nobody has been chosen to go."
	var food := 0
	var going: Dictionary[int, bool] = {}
	var goals: Dictionary[int, bool] = {}
	for group in groups:
		var people: Array[int] = group["people"]
		var problem := explore_problem(sim, group["goal"], people)
		if problem != "":
			return problem
		for id in people:
			if going.has(id):
				return "Nobody can go two ways at once."
			going[id] = true
		if goals.has(group["goal"]):
			return "Only one party can go each way."
		goals[group["goal"]] = true
		food += Expedition.food_for(group["goal"], people.size())
	return "" if food <= _food_to_pack(sim) else "There isn't enough food for them all to take."


## Why these people can't be sent to explore, or "" if they can.
static func explore_problem(sim: Colony, goal: Expedition.Goal, people: Array[int]) -> String:
	if has_explored(sim, goal):
		return "That way has been explored already."
	if party_to(sim, goal) != null:
		return "A party has already gone that way."
	var stand_in := Building.new()
	stand_in.kind = Defs.PARTY
	var problem := Crews.workers_problem(sim, stand_in, people)
	if problem == "" and _food_to_pack(sim) < Expedition.food_for(goal, people.size()):
		problem = "There isn't enough food for them to take."
	return problem


## Provisions in store that nobody is on their way to fetch.
static func _food_to_pack(sim: Colony) -> int:
	var claims := Claims.of(sim)
	var total := 0
	for store in sim.buildings:
		if store.is_food_store():
			total += store.amount(B.Good.FOOD)
			total -= claims.stock.get(Vector2i(store.id, B.Good.FOOD), 0)
	return total


static func explore(sim: Colony, groups: Array[Dictionary]) -> String:
	var problem := embark_problem(sim, groups)
	if problem != "":
		return problem
	for group in groups:
		_send_party_out(sim, group["goal"], group["people"])
	sim.revision += 1
	return ""


## Food is packed at once, and the party sets out on foot.
static func _send_party_out(sim: Colony, goal: Expedition.Goal, people: Array[int]) -> void:
	var party := Expedition.new()
	party.goal = goal
	party.began = sim.tick_count
	party.exit = _way_out(sim, goal)
	party.food = Expedition.food_for(goal, people.size())
	var claims := Claims.of(sim)
	var wanted := party.food
	for store in sim.buildings:
		if not store.is_food_store():
			continue
		var claimed: int = claims.stock.get(Vector2i(store.id, B.Good.FOOD), 0)
		var taken := clampi(store.amount(B.Good.FOOD) - claimed, 0, wanted)
		if taken > 0:
			store.add(B.Good.FOOD, -taken)
			wanted -= taken
	sim.parties.append(party)
	for settler in sim.settlers:
		if people.has(settler.id):
			Crews.send_home(settler)
			settler.site = party.site()


## Where a party goes out of sight: into the woods, or far along the shore.
static func _way_out(sim: Colony, goal: Expedition.Goal) -> Vector2i:
	var from := Tasks.gathering_cell(sim)
	for attempt in 80:
		var to := from + sim.map.inland() * sim.rng.randi_range(B.COMES_FROM.x, B.COMES_FROM.y)
		to -= sim.map.leftward() * sim.rng.randi_range(-10, 10)
		if Expedition.is_shore(goal):
			var far := B.SHORE_WALK + sim.rng.randi_range(-4, 4) - attempt / 10
			to = sim.map.landing + sim.map.leftward() * (far if goal == Expedition.Goal.LEFT else -far)
			to = sim.map.water_out_from(to) + sim.map.inland() * sim.rng.randi_range(2, 5)
		if sim.map.is_walkable(to) and sim.map.reachable(from, to):
			return to
	return from


## A party leaves once everyone in it has got there, and then it is only time.
static func update_parties(sim: Colony) -> void:
	for party: Expedition in sim.parties.duplicate():
		if party.is_gone():
			party.ticks_left -= 1
			if party.ticks_left <= 0:
				bring_back(sim, party)
			continue
		var group := sim.settlers.filter(func(each: Settler) -> bool: return each.site == party.site())
		if group.is_empty():  # They all died on the way out.
			sim.buildings[0].add(B.Good.FOOD, party.food)
			sim.parties.erase(party)
		elif group.all(func(each: Settler) -> bool:
			return each.task == Settler.Task.LEAVE and each.path.is_empty()
		):
			set_out(sim, party, group)


static func set_out(sim: Colony, party: Expedition, group: Array[Settler]) -> void:
	party.went = group.size()
	var due := party.began + Expedition.days(party.goal) * B.TICKS_PER_DAY
	party.ticks_left = maxi(B.LEAST_AWAY, due - sim.tick_count)
	for settler in group:
		settler.clear_task()
		if settler.tool != B.Good.NONE:  # They left it behind.
			sim.buildings[0].add(settler.tool, 1)
			settler.tool = B.Good.NONE
		party.members.append(settler)
		sim.settlers.erase(settler)
	sim.revision += 1


static func bring_back(sim: Colony, party: Expedition) -> void:
	sim.parties.erase(party)
	var spirits := party.morale()
	var lost: Array[String] = []
	var taken: Array[Settler] = []
	if sim.rng.randi_range(1, 100) <= Expedition.danger(party.goal, party.went, sim.neighbors.regard, spirits):
		for i in sim.rng.randi_range(1, maxi(1, party.went / B.MOST_LOST)):
			var unlucky: Settler = party.members.pop_at(sim.rng.randi_range(0, party.members.size() - 1))
			lost.append(unlucky.name)
			taken.append(unlucky)
			sim.dead.append({"name": unlucky.name, "day": sim.day(), "of": "exploring"})
	var at := party.exit
	if not sim.map.is_walkable(at):
		at = Tasks.cells_around(sim, Rect2i(at, Vector2i.ONE), 1)[0]
	for settler in party.members:
		settler.pos = Vector2(at)
		settler.site = 0
		sim.settlers.append(settler)
	sim.settlers.sort_custom(func(a: Settler, b: Settler) -> bool: return a.id < b.id)
	for settler in taken:
		Health.mourn(sim, settler)

	var report := {"goal": party.goal, "went": party.went, "lost": lost, "fish": 0, "more": false, "regard": 0, "day": sim.day()}
	if party.goal == Expedition.Goal.TOWN:
		var before := sim.neighbors.regard
		sim.neighbors.regard = clampi(before + Expedition.regard_change(party.went), 0, 100)
		report["regard"] = sim.neighbors.regard - before
		Sight.report(sim, party.goal, B.SEEN_INLAND)
	else:
		# Some days' walking goes better than others.
		# People in low spirits don't go as far.
		var eager := party.went * mini(100, 60 + spirits / 2) / 100
		var reach := maxi(1, (eager + sim.rng.randi_range(0, B.PEOPLE_PER_SPOT / 2)) / B.PEOPLE_PER_SPOT)
		var furthest := B.SHORE_WALK + B.SIGHT
		for spot in _unseen_fish(sim, party.goal).slice(0, reach):
			sim.map.known_fish[spot] = true
			report["fish"] += 1
			var aside: Vector2i = (spot - sim.map.landing) * sim.map.leftward()
			furthest = maxi(furthest, absi(aside.x + aside.y))
		report["more"] = not has_explored(sim, party.goal)
		Sight.report(sim, party.goal, furthest)
	sim.reports.append(report)
	if lost.is_empty():
		sim.last_safe_return = sim.day()
	sim.revision += 1


## Joins the rest of an exploring party where it is to leave from.
static func set_out_walking(sim: Colony, settler: Settler) -> void:
	for party in sim.parties:
		if party.site() == settler.site:
			settler.clear_task()
			settler.task = Settler.Task.LEAVE
			var group := sim.workers_at(settler.site)
			var spots := Tasks.cells_around(sim, Rect2i(party.exit, Vector2i.ONE), group.size())
			settler.target = spots[group.find(settler.id) % spots.size()]
			Tasks.set_off(sim, settler)
