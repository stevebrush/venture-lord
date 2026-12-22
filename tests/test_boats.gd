extends "res://tests/test_case.gd"
## The shallop: where it can go, how much faster it is, and that there is only one.

const B := preload("res://scripts/sim/balance.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Place := preload("res://scripts/sim/place.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Goal := Expedition.Goal


func _landed(number: int) -> Colony:
	var sim := Colony.new()
	sim.setup(number, Place.jamestown() if number == 0 else Place.survival(number))
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 100})
	sim.apply_command({"type": "dev_boat"})
	return sim


func _go(sim: Colony, goal: Goal) -> String:
	return sim.apply_command({"type": "explore", "goal": goal})


## On every sort of land it can lie at the landing place and go both ways along the shore,
## and up the river if there is one, always on the water.
func test_boats_have_a_way_on_every_map() -> void:
	var rivers := 0
	for number in 14:
		var sim := _landed(number)
		var map := sim.map
		var lies := Boats.mooring(sim)
		check(map.is_water(lies) and WorldMap.distance(lies, map.landing) <= Boats.MOORED_WITHIN, "map %d: it lies at %s" % [number, lies])
		check(map.is_walkable(Boats.bank(sim)) and WorldMap.distance(lies, Boats.bank(sim)) < 7.0, "map %d: the bank is far off" % number)
		for goal: Goal in Boats.GOALS:
			if goal == Goal.RIVER and map.course.is_empty():
				check(Boats.way_to(sim, goal).is_empty(), "map %d: a way up no river" % number)
				continue
			var way := Boats.way_to(sim, goal)
			check(way.size() > 15, "map %d, goal %d: the way is %d cells" % [number, goal, way.size()])
			check(way.all(map.is_water), "map %d, goal %d: it goes over land" % [number, goal])
			var last := lies
			for cell in way:
				if maxi(absi(cell.x - last.x), absi(cell.y - last.y)) != 1:
					check(false, "map %d, goal %d: a jump from %s to %s" % [number, goal, last, cell])
				last = cell
			if goal == Goal.RIVER:
				rivers += 1
				check(way.back() == map.course.back(), "map %d: it stops short of the head of the river" % number)
	check(rivers >= 6, "only %d rivers were tried" % rivers)


func test_boats_go_there_and_back() -> void:
	for each: Array in [[0, Goal.LEFT], [1, Goal.RIGHT], [3, Goal.RIVER]]:
		var sim := _landed(each[0])
		var goal: Goal = each[1]
		if goal == Goal.RIVER:
			sim.map.explore(sim.map.course[0], 5)
		var way := Boats.days_along(sim, Exploring.way_to(sim, goal))
		check_eq(_go(sim, goal), "", "map %d: setting out" % each[0])
		sim.parties[0].risk = 0
		check(not Boats.is_free(sim), "the boat is still free")
		var party := sim.parties[0]
		var people := sim.workers_at(party.site())
		var furthest := 0.0
		var wet := 0
		for i in 40 * B.TICKS_PER_DAY:
			sim.tick()
			if sim.parties.is_empty():
				break
			if not party.is_out():
				continue
			wet += 1
			var first := sim.settler_by_id(party.members[0])
			furthest = maxf(furthest, first.pos.distance_to(sim.map.landing))
			for id in party.members:
				var one := sim.settler_by_id(id)
				if one.pos != first.pos or not sim.map.is_water(one.cell()):
					check(false, "map %d: %s is at %s, out of the boat" % [each[0], one.name, one.pos])
					return
		check(sim.parties.is_empty() and Boats.is_free(sim), "map %d: they never came back" % each[0])
		var report: Dictionary = sim.reports[0]
		check(report["boat"], "map %d: nothing says that they had the boat" % each[0])
		for id in people:
			var one := sim.settler_by_id(id)
			check(one == null or sim.map.is_walkable(one.cell()), "map %d: someone was left in the water" % each[0])
		check(report["end"], "map %d: they didn't get to the end" % each[0])
		check(wet < (way * 2.0 + 1.0) * B.TICKS_PER_DAY, "map %d: %d ticks for %.1f days each way" % [each[0], wet, way])
		check(sim.settlers.all(func(one: Settler) -> bool: return one.hunger < B.HUNGRY_AT), "map %d: they came home hungry" % each[0])


## At Jamestown it settles London's order in days.
func test_boats_up_the_james() -> void:
	var sim := _landed(0)
	var goal := Exploring.river_goal(sim)
	var days := Boats.days_along(sim, Boats.way_to(sim, goal))
	check(days < 4.0, "days up the James: %.1f" % days)
	_go(sim, goal)
	sim.apply_command({"type": "dev_return"})
	check(Exploring.has_explored(sim, goal) and Exploring.knows_river(sim), "the river isn't discovered")


func test_boats_what_stops_it() -> void:
	var sim := Colony.new()
	sim.setup(1, Place.survival(1))
	check(_go(sim, Goal.LEFT).contains("put together"), "it was ready at once")
	while sim.day() < B.BOAT_BUILT:
		sim.tick()
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "boat"), "nobody said that it was ready")
	check(not Exploring.offer(sim, Goal.TOWN)["boat"] and not Exploring.offer(sim, Goal.INLAND)["boat"], "they go overland in a boat")
	check_eq(_go(sim, Goal.LEFT), "", "setting out")
	check(_go(sim, Goal.RIGHT).contains("Another party"), "two parties have it")


## With nobody left to bring it back it is lost, until a ship brings another.
func test_boats_can_be_lost() -> void:
	var sim := _landed(1)
	_go(sim, Goal.LEFT)
	while not sim.parties[0].is_out():
		sim.tick()
	for i in 200:
		sim.tick()
	for id: int in sim.parties[0].members.duplicate():
		sim.settlers.erase(sim.settler_by_id(id))
	sim.tick()
	check(sim.parties.is_empty() and sim.boat_from < 0, "it came home by itself")
	check(_go(sim, Goal.LEFT).contains("lost"), "they went in a boat that is lost")
	Boats.replace(sim)
	check(not Boats.is_ready(sim) and sim.boat_from == sim.day() + B.BOAT_BUILT, "the new one didn't need putting together")


## Whatever is built meanwhile, they stay in it, and a saved game goes on the same.
func test_boats_stay_afloat_and_are_saved() -> void:
	var sim := _landed(3)
	_go(sim, Goal.RIGHT)
	while not sim.parties[0].is_out():
		sim.tick()
	for i in 150:
		sim.tick()
	var leader := sim.settler_by_id(sim.parties[0].members[0])
	check(Boats.is_afloat(sim, leader), "they aren't in it")
	var was := leader.pos
	var store := sim.buildings[0]
	Construction.finish(sim, store)
	check_eq(leader.pos, was, "where they are once something has been built")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.parties[0].by_boat, "they lost their boat on loading")
	for i in 5 * B.TICKS_PER_DAY:
		sim.tick()
		loaded.tick()
	check(loaded.to_json() == sim.to_json(), "drifts after loading")
