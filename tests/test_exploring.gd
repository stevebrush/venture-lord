extends "res://tests/test_colony.gd"
## Sending people to explore. Shares the helpers of the other colony tests, but
## only runs its own.

const Expedition := preload("res://scripts/sim/expedition.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_explore_")


func _fresh(seed_value := 1) -> Colony:
	var sim := _colony(seed_value)
	sim.apply_command({"type": "dev_unlock", "on": false})
	return sim


func _idle(sim: Colony, count: int) -> Array[int]:
	return sim.workers_at(0).slice(0, count)


func _explore(sim: Colony, goal: Expedition.Goal, count := 20) -> String:
	return sim.apply_command({"type": "explore", "goal": goal, "people": _idle(sim, count)})


func test_explore_there_and_back() -> void:
	for seed_value in 8:
		var sim := _fresh(seed_value)
		for goal: Expedition.Goal in [Expedition.Goal.TOWN, Expedition.Goal.NORTH]:
			var began := sim.tick_count
			var food := sim.total_stored(B.Good.FOOD)
			var people := _idle(sim, 40)
			check_eq(_explore(sim, goal, 40), "", "map %d: setting out" % seed_value)
			check_eq(food - sim.total_stored(B.Good.FOOD), Expedition.food_for(goal, 40), "food taken")
			check_eq(sim.idle_count(), 60, "people left idle")
			_run_until(sim, func() -> bool: return sim.away_count() > 0, 6)
			check_eq(sim.away_count(), 40, "map %d: people away" % seed_value)
			check_eq(sim.settlers.size(), 60, "people at home")
			_run_until(sim, func() -> bool: return sim.parties.is_empty(), 12)
			var days := (sim.tick_count - began) / float(B.TICKS_PER_DAY)
			check(absf(days - Expedition.days(goal)) <= 0.1, "map %d: away %.1f days, not %d" % [seed_value, days, Expedition.days(goal)])
			check_eq(sim.settlers.size(), 100, "everyone back from a safe trip")
			check_eq(_sorted(sim.workers_at(0)), range(100), "back, idle and in order")
			for id in people:
				check(sim.map.is_walkable(sim.settler_by_id(id).cell()), "someone came back inside something")
		check_eq(sim.reports.size(), 2, "reports")


func test_explore_finds_fish() -> void:
	for seed_value in 12:
		var sim := _fresh(seed_value)
		check(not sim.map.fish.keys().any(sim.knows_fish), "fish known from the start")
		check_eq(sim.waits_for(Defs.FISHING_STAGE), Defs.Unlock.FISH, "what a fishing stage waits for")
		_explore(sim, Expedition.Goal.NORTH)
		sim.apply_command({"type": "dev_return"})
		var found := sim.map.known_fish.size()
		check(found >= 1 and found < sim.map.fish.size(), "map %d: %d found to the north" % [seed_value, found])
		check_eq(sim.reports[0]["fish"], found, "the report")
		check_eq(sim.waits_for(Defs.FISHING_STAGE), Defs.Unlock.NONE, "fishing stages once fish are found")
		for spot in sim.map.known_fish:
			check(spot.y < sim.map.landing.y, "found fish to the south")
		_explore(sim, Expedition.Goal.SOUTH)
		sim.apply_command({"type": "dev_return"})
		check_eq(sim.map.known_fish.size(), sim.map.fish.size(), "map %d: found both ways" % seed_value)


func test_explore_hidden_fish_cannot_be_used() -> void:
	var sim := _fresh()
	_explore(sim, Expedition.Goal.SOUTH)
	sim.apply_command({"type": "dev_return"})
	var refused := 0
	for y in WorldMap.SIZE:
		for x in WorldMap.SIZE:
			if sim.placement_problem(Defs.FISHING_STAGE, Vector2i(x, y)) == "":
				check(sim.map.known_fish.has(sim.plan_building(Defs.FISHING_STAGE, Vector2i(x, y)).spot), "a stage at fish nobody has found")
			elif sim.placement_problem(Defs.FISHING_STAGE, Vector2i(x, y), true) == "":
				refused += 1
	check(refused > 0, "nowhere was held back")


func test_explore_what_stops_it() -> void:
	var sim := _fresh()
	check(_explore(sim, Expedition.Goal.TOWN, 9) != "", "nine went")
	check(_explore(sim, Expedition.Goal.TOWN, 41) != "", "forty-one went")
	var before := sim.to_json()
	var worker := _idle(sim, 1)
	_explore(sim, Expedition.Goal.TOWN)
	check(sim.to_json() != before, "nobody went")
	check(_explore(sim, Expedition.Goal.TOWN) != "", "two parties went the same way")
	var fire := _place(sim, sim.map.landing - Vector2i(6, 0), Defs.COOK_FIRE)
	check(_send(sim, fire, worker).contains("exploring"), "someone was sent to work while leaving")
	sim.apply_command({"type": "dev_return"})
	check(_explore(sim, Expedition.Goal.TOWN) != "", "they went there again")
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": -1000})
	check(_explore(sim, Expedition.Goal.NORTH).contains("food"), "they went with nothing to eat")

	# Calling them all off before they leave brings the food back.
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 50})
	_explore(sim, Expedition.Goal.NORTH)
	var group := sim.workers_at(Expedition.site_for(Expedition.Goal.NORTH))
	check_eq(group.size(), 20, "people setting out")
	_free(sim, group)
	_run(sim, 0.1)
	check(sim.parties.is_empty(), "a party with nobody in it")
	check_eq(sim.total_stored(B.Good.FOOD), 50, "food after calling it off")


func test_explore_small_parties_are_risky() -> void:
	var losses := {10: 0, 25: 0, 40: 0}
	for count: int in losses:
		for seed_value in 60:
			var sim := _fresh(seed_value)
			_explore(sim, Expedition.Goal.TOWN, count)
			sim.apply_command({"type": "dev_return"})
			var lost: int = sim.reports[0]["lost"].size()
			check(lost <= B.MOST_LOST, "%d lost at once" % lost)
			check_eq(sim.settlers.size() + lost, 100, "people accounted for")
			check_eq(sim.dead.size(), lost, "deaths recorded")
			losses[count] += int(lost > 0)
	check_eq(losses[40], 0, "trips of forty that lost someone")
	check(losses[10] > losses[25] and losses[25] > 2, "trips that lost someone: %s" % losses)
	check(losses[10] > 10 and losses[10] < 28, "trips of ten that lost someone: %d of 60" % losses[10])


func test_explore_a_crowd_alarms_the_town() -> void:
	var regard: Array[int] = []
	for count: int in [10, 20, 30, 40]:
		var sim := _fresh()
		_explore(sim, Expedition.Goal.TOWN, count)
		sim.apply_command({"type": "dev_return"})
		regard.append(sim.neighbors.regard)
		check_eq(sim.reports[0]["regard"], sim.neighbors.regard - B.REGARD, "the report")
		check_eq(sim.waits_for(Defs.TRADING_POST), Defs.Unlock.NONE, "the trading post")
	check_eq(regard, [B.REGARD + 5, B.REGARD, B.REGARD - 10, B.REGARD - 15], "what they think of it")


func test_explore_past_a_dinner_bell() -> void:
	var sim := _hungry_colony()
	sim.apply_command({"type": "dev_unlock", "on": false})
	_kitchen(sim, sim.map.landing - Vector2i(6, 0), 400)
	_run(sim, 4)
	_explore(sim, Expedition.Goal.TOWN)
	_run(sim, 0.4)
	_ring(sim)
	_run_until(sim, func() -> bool: return sim.away_count() == 20, 8)
	check_eq(sim.away_count(), 20, "they never left")
	_ring(sim)
	_run_until(sim, func() -> bool: return sim.diners_left() == 0, 5)
	check_eq(sim.dinner_fed + sim.dinner_missed, 80, "people at a dinner without them")
	_run_until(sim, func() -> bool: return sim.parties.is_empty(), 12)
	check(sim.settlers.all(func(each: Settler) -> bool: return each.hunger < B.HUNGRY_AT), "they came home starving")


func test_explore_saves_and_stays_the_same() -> void:
	for days: float in [0.0, 1.0, 3.0, 5.5, 9.0]:
		var runs: Array[Colony] = []
		for i in 2:
			var sim := _colony(4, true)
			_explore(sim, Expedition.Goal.TOWN, 12)
			sim.apply_command({"type": "explore", "goal": Expedition.Goal.SOUTH, "people": _idle(sim, 15)})
			_run(sim, days)
			runs.append(sim)
		check(runs[0].to_json() == runs[1].to_json(), "two identical runs came apart after %.1f days" % days)
		var loaded := Colony.new()
		loaded.from_dict(JSON.parse_string(runs[0].to_json()))
		check(loaded.to_json() == runs[0].to_json(), "differs on loading after %.1f days" % days)
		_run(runs[0], 10)
		_run(loaded, 10)
		check(loaded.to_json() == runs[0].to_json(), "drifts after loading after %.1f days" % days)
