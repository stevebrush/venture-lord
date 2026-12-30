extends "res://tests/test_colony.gd"
## Wells, the water cooks use, and the sickness that comes of bad water. Shares the
## helpers of the other colony tests, but only runs its own.

const Widgets := preload("res://scripts/view/widgets.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Health := preload("res://scripts/sim/health.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Water := preload("res://scripts/sim/water.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_water_")


## Jumps to the middle of a month in the first year, without what happens between.
func _skip_to(sim: Colony, month: int) -> void:
	while Calendar.date(sim.day())["month"] != month or Calendar.date(sim.day())["day"] < 10:
		sim.tick_count += B.TICKS_PER_DAY


## A finished well as near as it can be to a cell.
func _well(sim: Colony, near: Vector2i) -> Building:
	var well := _place(sim, near, Defs.WELL)
	sim.apply_command({"type": "dev_finish", "id": well.id})
	return well


func _first_hollow(sim: Colony) -> Vector2i:
	var best := Vector2i.ZERO
	for cell in sim.map.greens:
		if WorldMap.distance(cell, sim.map.landing) < WorldMap.distance(best, sim.map.landing):
			best = cell
	return best


## A kitchen with everything but water, and four cooks.
func _cooks(sim: Colony) -> Building:
	var fire := _place(sim, sim.map.landing - Vector2i(5, 0), Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	fire.add(B.Good.TIMBER, 200)
	_staff(sim, fire, 4)
	return fire


func test_water_hollows() -> void:
	for seed_value in 25:
		var sim := _colony(seed_value)
		var map := sim.map
		check(map.hollows.size() > 50, "map %d: only %d tiles of hollow" % [seed_value, map.hollows.size()])
		var gap := WorldMap.distance(_first_hollow(sim), map.landing)
		check(gap > 12.0 and gap < 25.0, "map %d: the closest hollow is %.0f away" % [seed_value, gap])
		for cell in map.hollows:
			if map.terrain_at(cell) != WorldMap.Terrain.GRASS or map.trees.has(cell):
				check(false, "map %d: something is wrong with the hollow at %s" % [seed_value, cell])
		check(map.reachable(map.landing - Vector2i(1, 0), _first_hollow(sim)), "map %d: no way there" % seed_value)


func test_water_where_wells_can_go() -> void:
	var sim := _colony()
	var told := {}
	for cell in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE - 2, WorldMap.SIZE - 2)):
		var kind := sim.map.terrain_at(cell)
		var problem := Construction.placement_problem(sim, Defs.WELL, cell) if kind in [WorldMap.Terrain.SAND, WorldMap.Terrain.MARSH] else ""
		if kind in [WorldMap.Terrain.SAND, WorldMap.Terrain.MARSH]:
			told[kind] = told.get(kind, 0) + 1
			if problem == "":
				check(false, "a well can be dug at %s" % cell)
	check(told.size() == 2, "there was no beach or marsh to try")
	var near := Vector2i.ZERO  # The closest place that isn't in a hollow.
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing - Vector2i(20, 20), Vector2i(20, 40))):
		if WorldMap.distance(cell, sim.map.landing) < WorldMap.distance(near, sim.map.landing):
			if Construction.placement_problem(sim, Defs.WELL, cell) == "" and not Construction.plan_building(sim, Defs.WELL, cell).sweet:
				near = cell
	var ordinary := _place_at(sim, Defs.WELL, near)
	var sweet := _place(sim, _first_hollow(sim), Defs.WELL)
	check(sweet.sweet, "a well in a hollow is ordinary")
	check_eq(ordinary.def()["timber"], 10, "lumber for a well")
	ordinary.delivered = 10
	check_eq(ordinary.workers_full(), 10, "people for a well")

	# Ten people take about four days, and are free again afterwards.
	_staff(sim, ordinary, 10)
	_run(sim, 6)
	check(ordinary.done, "it isn't dug after six days")
	check_eq(sim.idle_count(), 100, "idle once it is dug")

	# An ordinary one goes foul in the heat. The shore is always worse.
	for month in range(5, 13):
		_skip_to(sim, month)
		check_eq(Water.well_water(sim, sweet), B.Water.SWEET, "a hollow's water in month %d" % month)
		var expected := B.Water.FOUL if month in [7, 8] else B.Water.SWEET
		check_eq(Water.well_water(sim, ordinary), expected, "ordinary water in month %d" % month)
		check(Water.shore_water(sim) > Water.well_water(sim, ordinary), "the shore is as good in month %d" % month)


func test_water_cooks_go_further_for_it_as_the_shore_gets_worse() -> void:
	var sim := _colony()
	var fire := _cooks(sim)
	check(Water.water_for(sim, fire)["well"] == null, "water comes from a well that isn't there")
	var other := Vector2i.ZERO  # The closest hollow that is a long way off.
	for cell in sim.map.hollows:
		if WorldMap.distance(cell, fire.cell) > 25.0 and WorldMap.distance(cell, fire.cell) < WorldMap.distance(other, fire.cell):
			other = cell
	var far := _well(sim, other)
	check(Water.water_for(sim, fire)["well"] == null, "cooks go %.0f tiles for water in May" % WorldMap.distance(fire.cell, far.cell))
	_skip_to(sim, 7)
	check_eq(Water.water_for(sim, fire)["well"], far, "where they go in July")

	# One close by is always worth it, but a sweet one further off beats a foul one.
	sim = _colony()
	fire = _cooks(sim)
	var near := _well(sim, fire.cell - Vector2i(4, 0))
	check_eq(Water.water_for(sim, fire)["well"], near, "where they go in May with a well close by")
	_run(sim, 6)
	check(sim.barrels_cooked > 0, "nothing was cooked")
	check_eq(fire.taint, 0, "taint in meals made with sweet water")
	far = _well(sim, _first_hollow(sim))
	_skip_to(sim, 7)
	check_eq(Water.water_for(sim, fire)["well"], far, "where they go when the near one is foul")


func test_water_never_stops_a_kitchen() -> void:
	var sim := _colony()
	var fire := _cooks(sim)
	_skip_to(sim, 7)
	_run(sim, 4)
	check(sim.barrels_cooked >= 8, "only %d barrels cooked with water from the shore" % sim.barrels_cooked)
	check(fire.taint >= 290, "the meals have a taint of %d in July" % fire.taint)
	check(fire.amount(B.Good.WATER) <= B.MOST_WATER + 4 * B.LOAD[B.Good.WATER], "too much water")
	check_eq(sim.total_on_ground(B.Good.WATER), 0, "water lying about")


func test_water_bad_enough_makes_people_sick() -> void:
	var sick := {}
	for dug: bool in [false, true]:
		var sim := _hungry_colony()
		sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 1000})
		_cooks(sim)
		if dug:
			_well(sim, _first_hollow(sim))
			_well(sim, sim.map.landing - Vector2i(9, 0)).sweet = true
		_run(sim, 31)
		check_eq(Health.count_sick(sim), 0, "sick in May, %s" % ("with a well" if dug else "without"))
		var ever := {}
		for day in 100:
			_run(sim, 1)
			for settler in sim.settlers:
				if settler.sick > 0:
					ever[settler.id] = true
					check(not sim.workers_at(0).has(settler.id), "someone sick counts as idle")
		sick[dug] = ever.size()
		var of_sickness := sim.dead.filter(func(who: Dictionary) -> bool: return who["of"] == "sickness").size()
		check((of_sickness > 0) != dug, "%d died of sickness, %s" % [of_sickness, "with a well" if dug else "without"])
	check(sick[false] > 40, "only %d fell sick without a well" % sick[false])
	check_eq(sick[true], 0, "fell sick with sweet water")


func test_water_they_complain_before_they_fall_sick() -> void:
	var sim := _hungry_colony()
	_cooks(sim)
	_run(sim, 45)
	var complaining := sim.settlers.filter(func(each: Settler) -> bool:
		return Morale.complaints(sim, each).has(B.Complaint.FOUL_WATER)
	).size()
	check(complaining > 50, "only %d complain of the water in mid-June" % complaining)
	check(Health.count_sick(sim) < 5, "%d are sick already" % Health.count_sick(sim))


## Whatever harms people is remembered apart, so that the game can say what made them sick.
func test_water_sickness_has_a_cause() -> void:
	var sim := _hungry_colony()
	_cooks(sim)
	_run(sim, 45)
	var someone := sim.settlers[0]
	check(someone.taints[Settler.Cause.WATER] > 0, "the shore did nothing to them")
	check_eq(someone.taints[Settler.Cause.COLD], 0, "harm from the cold, in June")
	check_eq(Health._worst_taint(someone), Settler.Cause.WATER, "what would make them sick")
	var total := 0
	for amount in someone.taints:
		total += amount
	check(absi(total - someone.tainted) <= 30, "the causes come to %d, and it is %d in all" % [total, someone.tainted])

	# In January, with sweet water, it is having no roof.
	for settler in sim.settlers:
		settler.tainted = 0
		settler.taints.fill(0)
	_skip_to(sim, 1)
	for settler in sim.settlers:
		Health.update_health(sim, settler)
	var cold := sim.settlers.filter(func(each: Settler) -> bool: return Health._worst_taint(each) == Settler.Cause.COLD).size()
	check(cold > 90, "only %d would be sick from the cold" % cold)
	sim.news.clear()
	for settler in sim.settlers:
		settler.sick = 0
	Health.fall_sick(sim, someone, Settler.Cause.COLD)
	Health.fall_sick(sim, sim.settlers[1], Settler.Cause.COLD)
	check_eq(sim.news.filter(func(each: Dictionary) -> bool: return each["kind"] == "sick").size(), 1, "news of two sick from one cause")
	Health.fall_sick(sim, sim.settlers[2], Settler.Cause.WATER)
	check_eq(sim.news.filter(func(each: Dictionary) -> bool: return each["kind"] == "sick").size(), 2, "news once there is another cause")
	check_eq(Widgets.sick_counts(sim), "2 sick from the cold, 1 from foul water", "what it says of them")


func test_water_being_sick() -> void:
	var sim := _colony()
	var fire := _cooks(sim)
	_run(sim, 1)
	var cook := sim.settler_by_id(sim.workers_at(fire.id)[0])
	Health.fall_sick(sim, cook, Settler.Cause.WATER)
	cook.sick = 9
	check(sim.workers_at(fire.id).has(cook.id), "a sick cook was taken off the fire")
	check_eq(Crews.sick_at(sim, fire), 1, "cooks who are sick")
	check_eq(sim.idle_count(), 96, "idle with a cook sick")
	check(not Crews.needs_people(sim, fire), "the fire asks for a cook, with one only sick")
	check(Widgets.doing(sim, fire).contains("1 sick and slow"), "it says '%s'" % Widgets.doing(sim, fire))
	check_eq(sim.news.back()["kind"], "sick", "the news")

	# They get little done, and walk slowly.
	var well := sim.settler_by_id(sim.workers_at(fire.id)[1])
	well.morale = cook.morale
	well.spirits = cook.spirits
	check_eq(cook.pace(), well.pace() * B.SICK_WORKS / 100, "how fast a sick cook works")
	var from := Vector2(sim.map.landing) - Vector2(1, 0)
	var way: Array[Vector2i] = [sim.map.landing - Vector2i(4, 0)]
	var gone := sim.map.walk(from, way.duplicate()).distance_to(from)
	check(is_equal_approx(sim.map.walk(from, way.duplicate(), B.SICK_WALKS).distance_to(from), gone * B.SICK_WALKS / 100.0), "the sick walk as fast as anyone")

	# They stay when they are well, and the player can take them off it. Nobody sick can be
	# given new work, and those with none lie down.
	Health.get_well(sim, cook)
	check_eq(cook.site, fire.id, "where they are once they are well")
	Health.fall_sick(sim, cook, Settler.Cause.WATER)
	cook.sick = 9
	Crews.free_people(sim, [cook.id] as Array[int])
	check(Crews.needs_people(sim, fire), "the fire doesn't ask for another cook")
	check(not Crews.suggest_workers(sim, fire).has(cook.id), "someone sick was suggested")
	var team := sim.workers_at(fire.id)
	team.append(cook.id)
	check(_send(sim, fire, team).contains("is sick"), "someone sick was sent to work")
	_run(sim, 1)
	check(not cook.is_busy(), "they are working, sick, with no work")

	# Only the dead leave a place.
	var lost_cook := sim.settler_by_id(sim.workers_at(fire.id)[0])
	Health.die(sim, lost_cook, "sickness")
	check_eq(sim.workers_at(fire.id).size(), 3, "cooks once one was sent home, another came in his place, and one has died")

	# Being without a home or hungry makes it likelier to kill.
	var lost := {}
	for housed: bool in [false, true]:
		sim = _colony()
		var hut := _place_at(sim, Defs.BUNKHOUSE, _ground(sim, Defs.BUNKHOUSE, false))
		sim.apply_command({"type": "dev_finish", "id": hut.id})
		sim.needs_off = false
		lost[housed] = 0
		for settler: Settler in sim.settlers.duplicate():
			settler.home = hut.id if housed else 0
			settler.sick = 1
			Health.update_health(sim, settler)
		lost[housed] = sim.dead.size()
	check(lost[false] > lost[true] and lost[true] > 0, "died without homes, and with: %s" % lost)


## The spot people set out from can be built on like any other.
func test_water_with_the_landing_place_built_up() -> void:
	var sim := _colony()
	var fire := _place(sim, sim.map.landing - Vector2i(9, 0), Defs.COOK_FIRE)
	var usual := Tasks.gathering_cell(sim)
	var camp := _place_at(sim, Defs.LUMBER_CAMP, usual - Vector2i(1, 0))
	sim.apply_command({"type": "dev_finish", "id": camp.id})
	check(not sim.map.is_walkable(usual), "the usual spot is still open")
	check(sim.map.is_walkable(Tasks.gathering_cell(sim)), "nowhere left to set out from")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(not Water.water_for(sim, fire).is_empty(), "no water to be had")
	check_eq(Water.water_for(loaded, fire), Water.water_for(sim, fire), "water after loading")
	_place(sim, sim.map.landing - Vector2i(14, 0), Defs.STOREHOUSE)  # Fails if there is no room.


func test_water_saves() -> void:
	var sim := _hungry_colony(3)
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 500})
	_cooks(sim)
	_place(sim, sim.map.landing - Vector2i(8, 3), Defs.WELL)
	for days: float in [0.4, 20.3, 50.0]:
		_run(sim, days)
		var loaded := Colony.new()
		loaded.from_dict(JSON.parse_string(sim.to_json()))
		check(loaded.to_json() == sim.to_json(), "differs on loading after %.1f days" % days)
		_run(sim, 4)
		_run(loaded, 4)
		check(loaded.to_json() == sim.to_json(), "drifts after loading after %.1f days" % days)


## The closest place to the landing for a building, on marsh or well clear of it.
func _ground(sim: Colony, kind: String, boggy: bool) -> Vector2i:
	for reach in WorldMap.SIZE:
		for cell in WorldMap.cells_in(Rect2i(sim.map.landing - Vector2i(6, 0), Vector2i.ONE).grow(reach)):
			if sim.map.in_bounds(cell) and Construction.placement_problem(sim, kind, cell) == "":
				var plan := Construction.plan_building(sim, kind, cell)
				if plan.boggy == boggy and (boggy or plan.damp == 0):
					return cell
	return Colony.NOWHERE


func test_water_marsh_can_be_built_on() -> void:
	var sim := _colony()
	for kind: String in [Defs.BUNKHOUSE, Defs.STOREHOUSE, Defs.COOK_FIRE, Defs.FIELD, Defs.LUMBER_CAMP]:
		check(_ground(sim, kind, true) != Colony.NOWHERE, "a %s can't be built on marsh" % kind)
	check_eq(_ground(sim, Defs.WELL, true), Colony.NOWHERE, "a well on marsh")
	check(Construction.plan_building(sim, Defs.STOREHOUSE, _ground(sim, Defs.STOREHOUSE, true)).is_damp_store(), "food keeps well on marsh")
	check(Construction.plan_building(sim, Defs.BUNKHOUSE, _ground(sim, Defs.BUNKHOUSE, true)).is_boggy_home(), "a bunkhouse on marsh is healthy")
	check(not Construction.plan_building(sim, Defs.COOK_FIRE, _ground(sim, Defs.COOK_FIRE, true)).is_boggy_home(), "a cook fire is a home")


## Those who sleep beside someone sick may catch it, and those who sleep outside don't.
func test_water_sickness_goes_round() -> void:
	var caught := {}
	for housed: bool in [false, true]:
		var sim := _colony()
		var bunkhouse := _place_at(sim, Defs.BUNKHOUSE, _ground(sim, Defs.BUNKHOUSE, false))
		sim.apply_command({"type": "dev_finish", "id": bunkhouse.id})
		var sleepers := sim.settlers.slice(0, int(bunkhouse.def()["homes"]))
		for settler in sleepers:
			settler.home = bunkhouse.id if housed else 0
			settler.tainted = 0
		caught[housed] = 0
		for night in 40:
			for i in sleepers.size():
				sleepers[i].sick = 15 if i < 5 else 0
			for settler in sleepers.slice(5):
				Health.update_health(sim, settler)
				caught[housed] += int(settler.sick > 0)
		if housed:  # Word of it, once someone catches it from one other.
			for settler in sleepers:
				settler.sick = 0
			sleepers[0].sick = 15
			for night in 3000:
				Health.update_health(sim, sleepers[1])
				if sleepers[1].sick > 0:
					break
			check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "going_round"), "nobody heard it was going round")
	check(caught[false] == 0 and caught[true] >= 3 and caught[true] <= 30, "caught it outside, and in the bunkhouse: %s" % caught)


func test_water_living_on_marsh() -> void:
	var fell := {}
	for boggy: bool in [false, true]:
		var sim := _hungry_colony()
		sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 2000})
		var bunkhouse := _place_at(sim, Defs.BUNKHOUSE, _ground(sim, Defs.BUNKHOUSE, boggy))
		sim.apply_command({"type": "dev_finish", "id": bunkhouse.id})
		for settler in sim.settlers:  # A tight squeeze, but it makes it plain.
			settler.home = bunkhouse.id
		_cooks(sim)
		_well(sim, sim.map.landing - Vector2i(9, 0)).sweet = true
		fell[boggy] = 0
		var was := {}
		for day in 150:
			_run(sim, 1)
			for settler in sim.settlers:
				fell[boggy] += int(settler.sick > 0 and not was.get(settler.id, false))
				was[settler.id] = settler.sick > 0
			if day == 5:
				check_eq(Housing.housed(sim), 100, "housed")
				var grumbling := Morale.complaints(sim, sim.settlers[0]).has(B.Complaint.MARSH_AIR)
				check_eq(grumbling, boggy, "whether they complain of the air")
	check(fell[true] > fell[false] + 20, "fell sick off the marsh and on it: %s" % fell)


## People leave the marsh by themselves when there is somewhere better.
func test_water_moving_off_the_marsh() -> void:
	var sim := _colony()
	var low := _place_at(sim, Defs.BUNKHOUSE, _ground(sim, Defs.BUNKHOUSE, true))
	var high := _place_at(sim, Defs.BUNKHOUSE, _ground(sim, Defs.BUNKHOUSE, false))
	sim.apply_command({"type": "dev_finish", "id": low.id})
	_run(sim, 1)
	check_eq(Housing.housed(sim), int(Defs.DEFS[Defs.BUNKHOUSE]["homes"]), "housed in the first")
	# Nobody else wants the next one.
	sim.settlers = sim.settlers.filter(func(each: Settler) -> bool: return each.home == low.id)
	sim.apply_command({"type": "dev_finish", "id": high.id})
	_run(sim, 1)
	check(sim.settlers.all(func(each: Settler) -> bool: return each.home == high.id), "some stayed on the marsh")


## Crews out at an outpost carry water from the best well there is.
func test_water_is_carried_to_far_crews() -> void:
	var sim := _colony()
	_skip_to(sim, 7)
	var far := sim.map.landing + sim.map.leftward() * 30
	var outpost := Construction.add_building(sim, Defs.OUTPOST, far)
	var house := Construction.add_building(sim, Defs.HOUSE, far + sim.map.inland() * 5)
	outpost.done = true
	house.done = true
	check_eq(Water.drunk_at(sim, outpost)["well"], null, "where they drink with no well")
	var well := _well(sim, _first_hollow(sim))
	check(well.sweet, "the well isn't in a hollow")
	check(WorldMap.distance(outpost.cell, well.cell) > B.WELL_REACH, "the well is too close for this test")
	check_eq(Water.drunk_at(sim, outpost)["well"], well, "where the crew drink")
	check_eq(Water.water_near(sim, outpost), B.Water.SWEET, "how good that is")
	check_eq(Water.drunk_at(sim, house)["well"], null, "where a house as far off drinks")


## A well shows who gets water from it, and who would while it is being placed.
func test_water_a_well_shows_who_it_serves() -> void:
	var sim := _colony()
	_skip_to(sim, 7)
	var fire := _cooks(sim)
	var spot := _ground(sim, Defs.WELL, false)
	var planned := Construction.plan_building(sim, Defs.WELL, spot)
	planned.sweet = true
	check(Water.served_by(sim, planned).has(fire), "a well being placed wouldn't serve the cook fire")
	check(Water.water_for(sim, fire)["well"] == null, "it is used before it is dug")
	var well := _well(sim, spot)
	check_eq(Water.served_by(sim, well), [fire] as Array[Building], "who it serves")
