extends "res://tests/test_colony.gd"
## Sending people to explore. Shares the helpers of the other colony tests, but
## only runs its own.

const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const Place := preload("res://scripts/sim/place.gd")
const Goal := Expedition.Goal
const Phase := Expedition.Phase
const Gain := Exploring.Gain


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_explore_")


## As the game begins, but with plenty of food, and the shallop ready.
func _fresh(seed_value := 1) -> Colony:
	var sim := Colony.new()
	sim.setup(seed_value)
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 200})
	sim.apply_command({"type": "dev_boat"})
	return sim


func _explore(sim: Colony, goal: Goal) -> String:
	return sim.apply_command({"type": "explore", "goal": goal})


## Sends a party that nothing will happen to, and has it back at once.
func _explore_safely(sim: Colony, goal: Goal) -> void:
	check_eq(_explore(sim, goal), "", "sending them to %d" % goal)
	sim.parties.back().risk = 0
	sim.apply_command({"type": "dev_return"})


func _party(sim: Colony, goal: Goal) -> Array:
	return sim.settlers.filter(func(each: Settler) -> bool: return each.site == Expedition.site_for(goal))


## The price is what they were told, and is paid when they leave. They neither eat nor stop,
## and nobody has to do without for it.
func test_explore_there_and_back() -> void:
	for seed_value in 3:
		for goal: Goal in [Goal.TOWN, Goal.INLAND, Goal.LEFT]:
			var sim := _fresh(seed_value)
			var where := "map %d, goal %d" % [seed_value, goal]
			var stored := sim.total_stored(B.Good.FOOD)
			var trip := Exploring.offer(sim, goal)
			check_eq(_explore(sim, goal), "", "%s: setting out" % where)
			check_eq(stored - sim.total_stored(B.Good.FOOD), trip["food"], "%s: barrels taken" % where)
			check_eq(sim.idle_count(), 100 - int(trip["people"]), "%s: people left idle" % where)
			var party := sim.parties[0]
			party.risk = 0
			var phases: Array[int] = []
			var still := 0
			var was := Vector2.ZERO
			for i in 60 * B.TICKS_PER_DAY:
				sim.tick()
				if sim.parties.is_empty():
					break
				if phases.is_empty() or phases.back() != party.phase:
					phases.append(party.phase)
				if not party.is_out():
					continue
				var first := sim.settler_by_id(party.members[0])
				still += int(first.pos == was)
				was = first.pos
				for settler: Settler in _party(sim, goal):
					if not party.by_boat and not sim.map.is_walkable(settler.cell()):
						check(false, "%s walked through something at %s" % [settler.name, settler.cell()])
					if settler.hunger > 0:
						check(false, "%s is hungry" % settler.name)
			check(sim.parties.is_empty(), "%s: they never came back" % where)
			check_eq(phases, [Phase.MUSTER, Phase.OUT, Phase.THERE, Phase.BACK], "%s: what they did" % where)
			check(still <= B.TURN_TICKS + 10, "%s: they stood still for %d ticks" % [where, still])
			var report: Dictionary = sim.reports[0]
			check(report["end"] and absi(int(report["days"]) - int(trip["days"])) <= 2, "%s: %d days, and they said %d" % [where, report["days"], trip["days"]])
			check_eq([sim.settlers.size(), sim.idle_count()], [100, 100], "%s: people afterwards" % where)


## Whatever a card promises is there, on every sort of land, until there is nothing left.
func test_explore_keeps_its_promises() -> void:
	for number: int in range(5):
		var sim := Colony.new()
		sim.setup(number, Place.jamestown() if number == 0 else Place.survival(number))
		sim.apply_command({"type": "dev_boat"})
		sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 2000})
		sim.apply_command({"type": "dev_needs", "on": false})
		var trips := 0
		var far := 0
		while trips < 30:
			var goals := Goal.values().filter(func(each: Goal) -> bool:
				return not Exploring.offer(sim, each).is_empty() and not (each == Goal.TOWN and sim.neighbors.is_met)
			)
			if goals.is_empty():
				break
			trips += 1
			var goal: Goal = goals[0]
			var trip := Exploring.offer(sim, goal)
			var where := "map %d, goal %d, stage %d" % [number, goal, trip["stage"]]
			check(not trip["gains"].is_empty(), "%s: there is nothing in it" % where)
			check(trip["people"] <= B.BOAT_HOLDS and trip["risk"] <= B.MOST_RISK, "%s: %s" % [where, trip["people"]])
			if goal == Goal.INLAND:
				check(trip["days"] >= far - 6, "%s: it is much closer than the last" % where)
				far = trip["days"]
			_explore_safely(sim, goal)
			if sim.parties.size() > 0 or sim.reports.is_empty():
				return
			var report: Dictionary = sim.reports.back()
			for gain: Gain in trip["gains"]:
				match gain:
					Gain.MEETING:
						check(sim.neighbors.is_met, "%s: they met nobody" % where)
					Gain.FISH:
						check(report["fish"] > 0, "%s: they found no fish" % where)
					Gain.SOIL:
						check(report["fields"] > 0, "%s: they found no soil" % where)
					Gain.FRESH_WATER:
						check(Exploring.knows_fresh_water(sim), "%s: they found no fresh water" % where)
					Gain.RIVER:
						check(Exploring.has_explored(sim, Exploring.river_goal(sim)), "%s: the river isn't discovered" % where)
		check(trips >= 10 and trips < 30, "map %d: %d trips to be had" % [number, trips])
		for goal: Goal in Goal.values():
			check(Exploring.has_explored(sim, goal), "map %d: %d is never done" % [number, goal])


## Farther along the same shore takes more of everything.
func test_explore_farther_costs_more() -> void:
	var sim := _fresh()
	var near := Exploring.offer(sim, Goal.LEFT)
	_explore_safely(sim, Goal.LEFT)
	check(not Exploring.has_explored(sim, Goal.LEFT), "the whole shore was seen at once")
	var far := Exploring.offer(sim, Goal.LEFT)
	for what: String in ["stage", "people", "days", "food", "risk"]:
		check(far[what] > near[what], "%s: %s and then %s" % [what, near[what], far[what]])
	_explore_safely(sim, Goal.LEFT)
	check(Exploring.has_explored(sim, Goal.LEFT) and Exploring.offer(sim, Goal.LEFT).is_empty(), "there is more shore than there is")
	# People with a trade stay at home while others can go.
	for id in Exploring.pick(sim, B.MANY_GO):
		check_eq(sim.settler_by_id(id).skill, B.Skill.NONE, "their trade")


func test_explore_finds_fish() -> void:
	var found := 0
	for seed_value in 5:
		var sim := _fresh(seed_value)
		for spot: Vector2i in sim.map.fish:  # Only those near the landing place are known from the start.
			check_eq(Fishing.knows_fish(sim, spot), WorldMap.distance(spot, sim.map.landing) <= B.NEAR_SHORE, "map %d: whether %s is known" % [seed_value, spot])
		check_eq(Construction.waits_for(sim, Defs.FISHING_STAGE), Defs.Unlock.NONE, "what a fishing stage waits for")
		var known := sim.map.known_fish.size()
		_explore_safely(sim, Goal.LEFT)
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
	_explore_safely(sim, Goal.RIGHT)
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
	var worker := Exploring.pick(sim, 1)
	check_eq(_explore(sim, Goal.LEFT), "", "setting out")
	check(_explore(sim, Goal.LEFT).contains("already gone"), "two parties went the same way")
	check(_explore(sim, Goal.RIGHT).contains("Another party"), "two parties have the shallop")
	check_eq(_explore(sim, Goal.TOWN), "", "another party, another way")
	check_eq(sim.away_count(), B.FEW_GO + B.MANY_GO, "people in two parties")
	var busy := sim.workers_at(0).slice(0, 65)
	for id in busy:
		sim.settler_by_id(id).site = sim.buildings[0].id
	check(_explore(sim, Goal.INLAND).contains("Only 5 people"), "they went with only %d people idle" % sim.idle_count())
	for id in busy:
		sim.settler_by_id(id).site = 0
	var stock: Dictionary = {}
	for good in B.FRESH:
		stock[good] = sim.buildings[0].amount(good)
		sim.buildings[0].add(good, -stock[good])
	check(_explore(sim, Goal.INLAND).contains("in store"), "they went with nothing to eat")
	for good: B.Good in stock:
		sim.buildings[0].add(good, stock[good])
	sim.apply_command({"type": "dev_reveal"})
	check(_explore(sim, Goal.INLAND).contains("already"), "they went where there is nothing left to see")
	var fire := _place(sim, sim.map.landing - Vector2i(6, 0), Defs.COOK_FIRE)
	check(_send(sim, fire, worker).contains("exploring"), "someone was sent to work while leaving")
	check(_free(sim, sim.workers_at(Expedition.site_for(Goal.TOWN))) != "", "made idle on the way out")


## The risk is what the card says, and comes of nothing else.
func test_explore_the_risk_is_as_told() -> void:
	var sim := _fresh()
	check_eq(Exploring.offer(sim, Goal.TOWN)["risk"], 0, "the risk of meeting the neighbors")
	var armed := Exploring.offer(sim, Goal.INLAND)
	check_eq(armed["muskets"], B.MUSKETS_TAKEN, "muskets they would take")
	_explore(sim, Goal.INLAND)
	check_eq(Tools.total(sim, B.Good.MUSKET), B.START_MUSKETS - B.MUSKETS_TAKEN, "muskets left at home")
	sim.parties[0].risk = 0
	sim.apply_command({"type": "dev_return"})
	check_eq(Tools.total(sim, B.Good.MUSKET), B.START_MUSKETS, "muskets once they are back")
	sim = _fresh()
	sim.learned.append(Gifts.Gift.GUIDE)
	check(Exploring.offer(sim, Goal.INLAND)["risk"] < armed["risk"] / 2, "a guide doesn't help")
	sim.learned.clear()
	Tools.hand_over(sim, B.Good.MUSKET, B.START_MUSKETS)
	var bare := Exploring.offer(sim, Goal.INLAND)
	check(bare["muskets"] == 0 and bare["risk"] > armed["risk"], "it is as safe without muskets")
	Trading.meet(sim)
	check_eq(Exploring.offer(sim, Goal.TOWN)["risk"], 0, "the risk of trading with people who think fairly well of them")
	sim.neighbors.regard = B.HOSTILE_BELOW - 1
	check(Exploring.offer(sim, Goal.TOWN)["risk"] > 0, "it is safe to visit people who hate you")

	var hurt := 0
	var most := 0
	const TRIPS := 40
	for i in TRIPS:
		var game := _fresh(i % 4)
		game.rng.seed = i
		_explore(game, Goal.LEFT)
		game.parties[0].risk = 50
		game.apply_command({"type": "dev_return"})
		var report: Dictionary = game.reports[0]
		var lost: int = report["lost"].size()
		hurt += int(lost > 0)
		most = maxi(most, lost)
		check_eq([game.settlers.size(), game.dead.size(), report["back"]], [100 - lost, lost, B.FEW_GO - lost], "people accounted for")
		check(report["end"] and report["fish"] > 0, "they came home without what they went for")
	check(hurt >= 11 and hurt <= 29, "%d trips of %d came to grief, at 50 in 100" % [hurt, TRIPS])
	check(most > 1 and most <= B.MOST_LOST, "as many as %d died" % most)


## Whoever goes, they think neither well nor badly of the colony to begin with.
func test_explore_meeting_the_neighbors() -> void:
	for seed_value in 3:
		var sim := _fresh(seed_value)
		check(not sim.neighbors.is_met, "they know the neighbors already")
		check_eq(_explore(sim, Goal.TOWN), "", "going to the smoke")
		sim.apply_command({"type": "dev_return"})
		check(sim.neighbors.is_met and sim.neighbors.regard == B.REGARD, "map %d: they think %d of the colony" % [seed_value, sim.neighbors.regard])
		check_eq([sim.meetings.size(), sim.meetings[0]["went"]], [1, B.MANY_GO], "who was met")
		check(sim.reports[0]["lost"].is_empty() and not sim.reports[0]["traded"], "the report of it")
		check_eq(Exploring.offer(sim, Goal.TOWN)["gains"], [Gain.TRADE], "what there is to go back for")
		_explore(sim, Goal.TOWN)
		sim.apply_command({"type": "dev_return"})
		check_eq(sim.meetings.size(), 1, "meetings after going back")
		check(sim.reports[1]["traded"], "which trip was to trade")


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
	check(sim.reports[0]["end"] and sim.neighbors.is_met, "they never got there")


func test_explore_nobody_may_come_back() -> void:
	var sim := _fresh()
	_explore(sim, Goal.LEFT)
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
	for days: float in [0.0, 2.5, 6.0]:
		var runs: Array[Colony] = []
		for i in 2:
			var sim := _fresh(4)
			_explore(sim, Goal.TOWN)
			_explore(sim, Goal.RIGHT)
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
			for goal: Goal in Goal.values():
				check(not Exploring.way_to(sim, goal).is_empty() or goal == Goal.INLAND or Exploring.has_explored(sim, goal), "%s: no way to %d" % [where, goal])
			sim.apply_command({"type": "dev_reveal"})
			check(Construction.placement_problem(sim, Defs.BUNKHOUSE, sim.map.town).contains("neighbors"), "%s: a bunkhouse in the town" % where)
