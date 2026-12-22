extends "res://tests/test_colony.gd"
## Sending people to explore. Shares the helpers of the other colony tests, but
## only runs its own.

const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Place := preload("res://scripts/sim/place.gd")
const Goal := Expedition.Goal
const Phase := Expedition.Phase
const SCOUTS := 0
const PARTY := 1
const COMPANY := 2


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_explore_")


## As the game begins, but with plenty of food.
func _fresh(seed_value := 1) -> Colony:
	var sim := Colony.new()
	sim.setup(seed_value)
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 200})
	return sim


func _explore(sim: Colony, goal: Goal, party := PARTY, food := 12) -> String:
	return sim.apply_command({"type": "explore", "goal": goal, "party": party, "food": food})


## Enough food to get there and back.
func _enough(sim: Colony, goal: Goal, party := PARTY) -> int:
	return Exploring.food_for(sim, Exploring.pick(sim, party), Exploring.days_along(sim, Exploring.way_to(sim, goal)) * 1.1 + 0.3)


func _party(sim: Colony, goal: Goal) -> Array:
	return sim.settlers.filter(func(each: Settler) -> bool: return each.site == Expedition.site_for(goal))


func test_explore_there_and_back() -> void:
	for seed_value in 3:
		var sim := _fresh(seed_value)
		var stored := sim.total_stored(B.Good.FOOD)
		var food := _enough(sim, Goal.TOWN)
		check_eq(_explore(sim, Goal.TOWN, PARTY, food), "", "map %d: setting out" % seed_value)
		check_eq(stored - sim.total_stored(B.Good.FOOD), food, "barrels taken")
		check_eq(sim.idle_count(), 82, "people left idle")
		var party := sim.parties[0]
		var furthest := 0.0
		var phases: Array[int] = []
		var camps := 0
		for i in 40 * B.TICKS_PER_DAY:
			var was_stopped := party.is_stopped
			sim.tick()
			if sim.parties.is_empty():
				break
			camps += int(party.is_stopped and not was_stopped)
			if phases.is_empty() or phases.back() != party.phase:
				phases.append(party.phase)
			for settler: Settler in _party(sim, Goal.TOWN):
				if not sim.map.is_walkable(settler.cell()):
					check(false, "%s walked through something at %s" % [settler.name, settler.cell()])
				if not sim.map.is_explored(settler.cell()):
					check(false, "%s sees nothing" % settler.name)
				furthest = maxf(furthest, settler.pos.distance_to(sim.map.landing))
		check(sim.parties.is_empty(), "map %d: they never came back" % seed_value)
		var report: Dictionary = sim.reports[0]
		if not report["lost"].is_empty():
			continue
		check_eq(phases, [Phase.MUSTER, Phase.OUT, Phase.THERE, Phase.BACK], "map %d: what they did" % seed_value)
		check(report["end"] and furthest > B.TOWN_AWAY.x - 8, "map %d: they only got %.0f away" % [seed_value, furthest])
		check(camps >= 2, "map %d: they only stopped %d times" % [seed_value, camps])
		check_eq(sim.settlers.size(), 100, "people afterwards")
		check_eq(sim.idle_count(), 100, "idle once they are back")
		check(sim.settlers.all(func(each: Settler) -> bool: return each.hunger < B.HUNGRY_AT), "they came home hungry")


func test_explore_they_turn_back_in_time() -> void:
	for goal: Goal in [Goal.LEFT, Goal.INLAND, Goal.TOWN]:
		var got := {}
		for food: int in [4, 11]:
			var sim := _fresh(2)
			check_eq(_explore(sim, goal, PARTY, food), "", "going with %d barrels" % food)
			var party := sim.parties[0]
			sim.apply_command({"type": "dev_return"})
			var report: Dictionary = sim.reports[0]
			got[food] = report["seen"]
			if report["lost"].is_empty():
				check(report["end"] or report["turned"] == Expedition.Turned.FOR_FOOD, "why they turned back")
				check(party.eaten <= party.packed, "they ate more than they had")
				check(sim.settlers.all(func(each: Settler) -> bool: return each.hunger < B.HUNGRY_AT), "goal %d: %d barrels left them hungry" % [goal, food])
		check(got[11] > got[4], "goal %d: more food didn't take them further: %s" % [goal, got])


func test_explore_what_food_they_need() -> void:
	var sim := _fresh()
	var people := Exploring.pick(sim, PARTY)
	check_eq(people.size(), 18, "people in a party")
	for days: float in [2.0, 5.0, 9.0]:
		var food := Exploring.food_for(sim, people, days)
		var lasts := Exploring.days_out(sim, people, food)
		check(lasts >= days and lasts < days + 0.8, "%d barrels for %.0f days last for %.1f" % [food, days, lasts])
	check(_enough(sim, Goal.TOWN, COMPANY) > _enough(sim, Goal.TOWN, SCOUTS) * 3, "a company eats as little as scouts")
	# People with a trade stay at home while others can go.
	for id in people:
		check_eq(sim.settler_by_id(id).skill, B.Skill.NONE, "their trade")


func test_explore_finds_fish() -> void:
	var found := 0
	for seed_value in 5:
		var sim := _fresh(seed_value)
		for spot: Vector2i in sim.map.fish:  # Only those near the landing place are known from the start.
			check_eq(Fishing.knows_fish(sim, spot), WorldMap.distance(spot, sim.map.landing) <= B.NEAR_SHORE, "map %d: whether %s is known" % [seed_value, spot])
		check_eq(Construction.waits_for(sim, Defs.FISHING_STAGE), Defs.Unlock.NONE, "what a fishing stage waits for")
		var known := sim.map.known_fish.size()
		_explore(sim, Goal.LEFT)
		sim.apply_command({"type": "dev_return"})
		found += sim.map.known_fish.size() - known
		check_eq(sim.reports[0]["fish"], sim.map.known_fish.size() - known, "map %d: the report" % seed_value)
		for spot in sim.map.known_fish:
			check(sim.map.is_explored(spot), "map %d: fish found where nobody has looked" % seed_value)
	check(found >= 7, "fishing spots found on 5 maps: %d" % found)


## Even a short way along either shore there is something to find.
func test_explore_fish_close_by() -> void:
	var found := 0
	for seed_value in 8:
		var map := _fresh(seed_value).map
		for is_left: bool in [false, true]:
			found += map.fish.keys().filter(func(spot: Vector2i) -> bool:
				var gap := WorldMap.distance(spot, map.landing)
				return gap > B.NEAR_SHORE and gap < B.NEAR_SHORE * 2 and map.is_left(spot) == is_left and not map.river.has(spot)
			).size()
	check(found >= 24, "only %d spots just past those they know, in 16 walks" % found)


func test_explore_hidden_fish_cannot_be_used() -> void:
	var sim := _fresh()
	_explore(sim, Goal.RIGHT)
	sim.apply_command({"type": "dev_return"})
	var refused := 0
	for y in WorldMap.SIZE:
		for x in WorldMap.SIZE:
			if Construction.placement_problem(sim, Defs.FISHING_STAGE, Vector2i(x, y)) == "":
				check(sim.map.known_fish.has(Construction.plan_building(sim, Defs.FISHING_STAGE, Vector2i(x, y)).spot), "a stage at fish nobody has found")
			elif Construction.placement_problem(sim, Defs.FISHING_STAGE, Vector2i(x, y), true) == "":
				refused += 1
	check(refused > 0, "nowhere was held back")


func test_explore_what_stops_it() -> void:
	var sim := _fresh()
	check(_explore(sim, Goal.TOWN, PARTY, 1).contains("enough food"), "they went with one barrel")
	check(_explore(sim, Goal.TOWN, PARTY, 5000).contains("in store"), "they took more than there is")
	var worker := Exploring.pick(sim, PARTY).slice(0, 1)
	check_eq(_explore(sim, Goal.TOWN), "", "setting out")
	check(_explore(sim, Goal.TOWN) != "", "two parties went the same way")
	check_eq(_explore(sim, Goal.LEFT), "", "another party, another way")
	check_eq(sim.away_count(), 36, "people in two parties")
	var busy := sim.workers_at(0).slice(0, 40)
	for id in busy:
		sim.settler_by_id(id).site = sim.buildings[0].id
	check(_explore(sim, Goal.INLAND, COMPANY).contains("this takes 30"), "a company went with only %d people idle" % sim.idle_count())
	for id in busy:
		sim.settler_by_id(id).site = 0
	sim.apply_command({"type": "dev_reveal"})
	var fire := _place(sim, sim.map.landing - Vector2i(6, 0), Defs.COOK_FIRE)
	check(_send(sim, fire, worker).contains("exploring"), "someone was sent to work while leaving")
	check(_free(sim, sim.workers_at(Expedition.site_for(Goal.TOWN))) != "", "made idle on the way out")
	sim.reports.append({"goal": Goal.RIGHT, "end": true})
	check(_explore(sim, Goal.RIGHT).contains("already"), "they went where there is nothing left to see")


func test_explore_small_parties_are_risky() -> void:
	for goal: Goal in [Goal.TOWN, Goal.LEFT, Goal.INLAND]:
		var risks: Array = [6, 18, 30].map(func(count: int) -> int: return Expedition.danger(goal, count, B.REGARD))
		check(risks[0] > risks[1] and risks[1] > risks[2] and risks[2] == 0, "risk to %d: %s" % [goal, risks])
	check(Expedition.danger(Goal.TOWN, 30, 10) > Expedition.danger(Goal.TOWN, 30, B.REGARD), "it is no more dangerous to visit people who hate you")
	check(Expedition.danger(Goal.TOWN, 12, B.REGARD, 80) < Expedition.danger(Goal.TOWN, 12, B.REGARD, 20), "a miserable party is as safe as a cheerful one")
	var hurt := 0
	for seed_value in 14:
		var sim := _fresh(seed_value)
		_explore(sim, Goal.INLAND, SCOUTS, 4)
		sim.apply_command({"type": "dev_return"})
		var report: Dictionary = sim.reports[0]
		var lost: int = report["lost"].size()
		hurt += int(lost > 0)
		check(lost <= 2, "%d lost of six" % lost)
		check_eq(sim.settlers.size() + lost, 100, "people accounted for")
		check_eq(sim.dead.size(), lost, "deaths recorded")
		check_eq(report["back"], 6 - lost, "people back")
	check(hurt >= 2 and hurt <= 12, "trips of 14 that lost someone: %d" % hurt)


func test_explore_the_town_wants_the_right_number() -> void:
	check_eq([6, 15, 16, 18, 25, 30, 40].map(Expedition.regard_change), [0, 0, 5, 5, 5, -5, -15], "what they make of it")
	var regard: Array[int] = []
	for party: int in [PARTY, COMPANY]:
		for seed_value in 6:
			var sim := _fresh(seed_value)
			check(not sim.neighbors.is_met, "they know the neighbors already")
			_explore(sim, Goal.TOWN, party, _enough(sim, Goal.TOWN, party))
			sim.apply_command({"type": "dev_return"})
			check_eq(sim.neighbors.regard, B.REGARD + int(sim.reports[0]["regard"]), "what they think afterwards")
			if sim.reports[0]["lost"].is_empty():
				check_eq(sim.reports[0]["regard"], 5 if party == PARTY else -5, "what the town made of them")
				check(sim.neighbors.is_met, "they haven't met the neighbors")
				check_eq(sim.meetings.size(), 1, "meetings")
				check_eq([sim.meetings[0]["went"], sim.meetings[0]["regard"]], [sim.reports[0]["went"], sim.reports[0]["regard"]], "who was met, and what they made of it")
				_explore(sim, Goal.TOWN, party, _enough(sim, Goal.TOWN, party))
				sim.apply_command({"type": "dev_return"})
				check_eq(sim.meetings.size(), 1, "meetings after going back")
				check(sim.reports.size() == 2 and sim.reports[1]["traded"] and not sim.reports[0]["traded"], "which trip was to trade")
				regard.append(sim.reports[0]["regard"])
				break
	check_eq(regard, [5, -5], "a party and a company")

	# A party that never gets there hasn't met anyone.
	var short := _fresh()
	_explore(short, Goal.TOWN, PARTY, 5)
	short.apply_command({"type": "dev_return"})
	check(not short.reports[0]["end"] and not Exploring.has_explored(short, Goal.TOWN), "five barrels took them all the way")
	check(not short.neighbors.is_met, "they have met people they never reached")


func test_explore_they_go_round_what_is_built() -> void:
	var sim := _fresh()
	_explore(sim, Goal.TOWN)
	sim.apply_command({"type": "dev_reveal"})
	var party := sim.parties[0]
	_run_until(sim, func() -> bool: return party.phase == Phase.OUT, 5)
	_run(sim, 1.5)
	var built := 0
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 400})
	for i in range(2, party.route.size(), 3):  # Behind them, under them and ahead.
		var cell := party.route[i]
		for spot in WorldMap.cells_in(Rect2i(cell, Vector2i(2, 2))):
			sim.map.trees.erase(spot)
		if Construction.placement_problem(sim, Defs.COOK_FIRE, cell) == "":
			var fire := Construction.add_building(sim, Defs.COOK_FIRE, cell)
			sim.apply_command({"type": "dev_finish", "id": fire.id})
			built += 1
	check(built >= 3, "only %d fires were in the way" % built)
	for i in 30 * B.TICKS_PER_DAY:
		sim.tick()
		for settler: Settler in _party(sim, Goal.TOWN):
			if not sim.map.is_walkable(settler.cell()):
				check(false, "%s walked through a fire at %s" % [settler.name, settler.cell()])
		if sim.parties.is_empty():
			break
	check(sim.parties.is_empty(), "they never came back")
	check(sim.reports[0]["end"] or not sim.reports[0]["lost"].is_empty(), "they never got there")


func test_explore_nobody_may_come_back() -> void:
	var sim := _fresh()
	_explore(sim, Goal.LEFT, SCOUTS, 5)
	var party := sim.parties[0]
	_run_until(sim, func() -> bool: return party.phase == Phase.OUT, 5)
	for settler: Settler in _party(sim, Goal.LEFT):
		settler.hunger = B.DEAD_AT
		settler.burned = 0
	_run(sim, 0.1)
	check(sim.parties.is_empty(), "a party of nobody is still going")
	check_eq(sim.reports[0]["back"], 0, "people back")
	check(not Exploring.has_explored(sim, Goal.LEFT), "their way counts as explored")


func test_explore_saves_and_stays_the_same() -> void:
	for days: float in [0.0, 2.5, 7.0]:
		var runs: Array[Colony] = []
		for i in 2:
			var sim := _fresh(4)
			_explore(sim, Goal.TOWN)
			_explore(sim, Goal.RIGHT, SCOUTS, 4)
			_run(sim, days)
			runs.append(sim)
		check(runs[0].to_json() == runs[1].to_json(), "two identical runs came apart after %.1f days" % days)
		var loaded := Colony.new()
		loaded.from_dict(JSON.parse_string(runs[0].to_json()))
		check(loaded.to_json() == runs[0].to_json(), "differs on loading after %.1f days" % days)
		_run(runs[0], 9)
		_run(loaded, 9)
		check(loaded.to_json() == runs[0].to_json(), "drifts after loading after %.1f days" % days)


func test_explore_every_map_has_a_town() -> void:
	for sea: String in ["east", "west", "north,east", "south,west,north", "east,south,west,north"]:
		for seed_value in 4:
			var sim := Colony.new()
			sim.setup(seed_value, Place.by_the_sea(sea))
			var where := "%s %d" % [sea, seed_value]
			var gap := WorldMap.distance(sim.map.town, sim.map.landing)
			check(gap >= B.TOWN_AWAY.x - 12 and gap <= B.TOWN_AWAY.y + 25, "%s: the town is %.0f away" % [where, gap])
			check(sim.map.houses.size() >= 4, "%s: %d houses" % [where, sim.map.houses.size()])
			check(sim.map.reachable(sim.map.start, sim.map.town), "%s: there is no way there" % where)
			for house in sim.map.houses:
				check(sim.map.is_level(house), "%s: a house on a slope" % where)
				check(WorldMap.cells_in(house).all(func(cell: Vector2i) -> bool: return not sim.map.is_walkable(cell)), "%s: people can walk through a house" % where)
			sim.apply_command({"type": "dev_reveal"})
			check(Construction.placement_problem(sim, Defs.BUNKHOUSE, sim.map.town).contains("neighbors"), "%s: a bunkhouse in the town" % where)
			for goal: Goal in Goal.values():
				check(not Exploring.way_to(sim, goal).is_empty() or goal == Goal.INLAND or Exploring.has_explored(sim, goal), "%s: no way to %d" % [where, goal])
