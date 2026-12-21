extends "res://tests/test_colony.gd"
## Sending people to explore. Shares the helpers of the other colony tests, but
## only runs its own.

const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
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
	return _embark(sim, [{"goal": goal, "people": _idle(sim, count)}])


func _embark(sim: Colony, parties: Array[Dictionary]) -> String:
	return sim.apply_command({"type": "explore", "parties": parties})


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
			_run(sim, 4)  # They walk home before they go out again.
		check_eq(sim.reports.size(), 2, "reports")


func test_explore_finds_fish() -> void:
	for seed_value in 12:
		var sim := _fresh(seed_value)
		check(not sim.map.fish.keys().any(func(spot: Vector2i) -> bool: return Fishing.knows_fish(sim, spot)), "fish known from the start")
		check_eq(Construction.waits_for(sim, Defs.FISHING_STAGE), Defs.Unlock.FISH, "what a fishing stage waits for")
		_explore(sim, Expedition.Goal.NORTH)
		sim.apply_command({"type": "dev_return"})
		var found := sim.map.known_fish.size()
		check_eq(found, 3, "map %d: spots found by twenty" % seed_value)
		check_eq(sim.reports[0]["fish"], found, "the report")
		check_eq(Construction.waits_for(sim, Defs.FISHING_STAGE), Defs.Unlock.NONE, "fishing stages once fish are found")
		for spot in sim.map.known_fish:
			check(spot.y < sim.map.landing.y, "found fish to the south")
		# The nearest are found first, and others can go back for the rest.
		for spot in sim.map.fish:
			if spot.y < sim.map.landing.y and not sim.map.known_fish.has(spot):
				check(sim.map.known_fish.keys().all(func(each: Vector2i) -> bool: return each.y > spot.y), "a nearer spot was missed")
		check_eq(sim.reports[0]["more"], not Exploring.has_explored(sim, Expedition.Goal.NORTH), "whether there is more")
		if sim.reports[0]["more"]:
			check_eq(_explore(sim, Expedition.Goal.NORTH, 10), "", "going back")
			sim.apply_command({"type": "dev_return"})
		check_eq(_explore(sim, Expedition.Goal.SOUTH, 40), "", "going south")
		sim.apply_command({"type": "dev_return"})
		check(Exploring.has_explored(sim, Expedition.Goal.SOUTH), "map %d: forty missed some" % seed_value)
		check(_explore(sim, Expedition.Goal.SOUTH) != "", "sent to look at nothing")


func test_explore_more_people_see_more_shore() -> void:
	var seen := {10: 0, 20: 0, 30: 0}
	for count: int in seen:
		for seed_value in 20:
			var sim := _fresh(seed_value)
			_explore(sim, Expedition.Goal.NORTH, count)
			sim.apply_command({"type": "dev_return"})
			seen[count] += sim.map.known_fish.size()
			check(sim.map.known_fish.size() >= 1, "%d people found nothing" % count)
			check(count < 30 or not sim.reports[0]["more"], "thirty missed some")
	check(seen[10] > 20 and seen[10] < 40, "spots ten people found on 20 maps: %d" % seen[10])
	check(seen[20] >= 58 and seen[30] > seen[20], "spots found on 20 maps: %s" % seen)


func test_explore_hidden_fish_cannot_be_used() -> void:
	var sim := _fresh()
	_explore(sim, Expedition.Goal.SOUTH)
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


func test_explore_several_parties_at_once() -> void:
	var sim := _fresh()
	var before := sim.to_json()
	var all := _idle(sim, 60)
	var north := {"goal": Expedition.Goal.NORTH, "people": all.slice(0, 20)}
	var south := {"goal": Expedition.Goal.SOUTH, "people": all.slice(20, 40)}
	var town := {"goal": Expedition.Goal.TOWN, "people": all.slice(40, 60)}
	var small := {"goal": Expedition.Goal.SOUTH, "people": all.slice(20, 25)}
	var same := {"goal": Expedition.Goal.SOUTH, "people": all.slice(10, 30)}
	var again := {"goal": Expedition.Goal.NORTH, "people": all.slice(20, 40)}
	check(_embark(sim, []) != "", "nobody at all set out")
	for other: Dictionary in [small, same, again]:
		check(_embark(sim, [north, other]) != "", "set out with %s" % [other])
	check(sim.to_json() == before, "some of them left after an order that failed")
	check_eq(_embark(sim, [north, south, town]), "", "three parties at once")
	check_eq(sim.idle_count(), 40, "people left idle")
	_run(sim, 10)
	check_eq(sim.reports.size(), 3, "reports")

	# There may be food enough for each, but not for all.
	sim = _fresh()
	var least := Expedition.food_for(Expedition.Goal.NORTH, 20)
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": least + 1 - B.START_FOOD})
	check(_embark(sim, [north, south]).contains("food"), "both set out on the same food")
	check_eq(sim.parties.size(), 0, "parties after that")


func test_explore_there_is_no_turning_back() -> void:
	var sim := _fresh()
	_explore(sim, Expedition.Goal.TOWN)
	var group := sim.workers_at(Expedition.site_for(Expedition.Goal.TOWN))
	check(_free(sim, group) != "", "made idle on the way out")
	check_eq(sim.workers_at(Expedition.site_for(Expedition.Goal.TOWN)), group, "people still going")


func test_explore_small_parties_are_risky() -> void:
	for goal: Expedition.Goal in [Expedition.Goal.TOWN, Expedition.Goal.NORTH]:
		var losses := {10: 0, 18: 0, 30: 0}
		var worst := 0
		for count: int in losses:
			for seed_value in 80:
				var sim := _fresh(seed_value)
				_explore(sim, goal, count)
				sim.apply_command({"type": "dev_return"})
				var lost: int = sim.reports[0]["lost"].size()
				worst = maxi(worst, lost) if count == 10 else worst
				check(lost <= count / 3, "%d lost of %d" % [lost, count])
				check_eq(sim.settlers.size() + lost, 100, "people accounted for")
				check_eq(sim.dead.size(), lost, "deaths recorded")
				losses[count] += int(lost > 0)
		check_eq(losses[30], 0, "trips of thirty that lost someone")
		check(losses[10] > losses[18], "trips of 80 that lost someone: %s" % losses)
		check_eq(worst, 3, "the most lost by ten")


func test_explore_the_town_wants_the_right_number() -> void:
	var regard: Array[int] = []
	for count: int in [10, 15, 16, 20, 25, 30, 40]:
		var sim := _fresh()
		_explore(sim, Expedition.Goal.TOWN, count)
		sim.apply_command({"type": "dev_return"})
		regard.append(sim.reports[0]["regard"])
		check_eq(sim.neighbors.regard, B.REGARD + regard.back(), "what they think afterwards")
		check_eq(Construction.waits_for(sim, Defs.TRADING_POST), Defs.Unlock.NONE, "the trading post")
	check_eq(regard, [0, 0, 5, 5, 5, -5, -15], "what they make of it")
	check(
		Expedition.danger(Expedition.Goal.TOWN, 30, 10) > Expedition.danger(Expedition.Goal.TOWN, 30, B.REGARD),
		"it is no more dangerous to visit people who hate you"
	)
	check(
		Expedition.danger(Expedition.Goal.TOWN, 12, B.REGARD, 80) < Expedition.danger(Expedition.Goal.TOWN, 12, B.REGARD, 20),
		"a miserable party is as safe as a cheerful one"
	)


func test_explore_hungry_people_still_go() -> void:
	var sim := _hungry_colony()
	sim.apply_command({"type": "dev_unlock", "on": false})
	_kitchen(sim, sim.map.landing - Vector2i(6, 0), 400)
	_run(sim, 4)
	_explore(sim, Expedition.Goal.TOWN)
	_run_until(sim, func() -> bool: return sim.away_count() == 20, 8)
	check_eq(sim.away_count(), 20, "they never left")
	_run_until(sim, func() -> bool: return sim.parties.is_empty(), 12)
	check(sim.settlers.all(func(each: Settler) -> bool: return each.hunger < B.HUNGRY_AT), "they came home starving")


func test_explore_saves_and_stays_the_same() -> void:
	for days: float in [0.0, 1.0, 3.0, 5.5, 9.0]:
		var runs: Array[Colony] = []
		for i in 2:
			var sim := _colony(4, true)
			_explore(sim, Expedition.Goal.TOWN, 12)
			_explore(sim, Expedition.Goal.SOUTH, 15)
			_run(sim, days)
			runs.append(sim)
		check(runs[0].to_json() == runs[1].to_json(), "two identical runs came apart after %.1f days" % days)
		var loaded := Colony.new()
		loaded.from_dict(JSON.parse_string(runs[0].to_json()))
		check(loaded.to_json() == runs[0].to_json(), "differs on loading after %.1f days" % days)
		_run(runs[0], 10)
		_run(loaded, 10)
		check(loaded.to_json() == runs[0].to_json(), "drifts after loading after %.1f days" % days)
