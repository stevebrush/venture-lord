extends "res://tests/test_colony.gd"
## The kitchen: what it waits for, where it can go, and what it does with a barrel.

const Advice := preload("res://scripts/view/advice.gd")
const Newcomers := preload("res://scripts/sim/newcomers.gd")
const Widgets := preload("res://scripts/view/widgets.gd")


## Only its own tests: the rest are run with the script this extends.
func _runs(method_name: String) -> bool:
	return get_script().get_script_method_list().any(func(each: Dictionary) -> bool: return each["name"] == method_name) and not get_script().get_base_script().get_script_method_list().any(func(each: Dictionary) -> bool: return each["name"] == method_name)


## A colony with a well, and a kitchen beside it that is ready to use.
func _ovens(sim: Colony) -> Building:
	var well := _place(sim, sim.map.landing + sim.map.inland() * 8, Defs.WELL)
	sim.apply_command({"type": "dev_finish", "id": well.id})
	var kitchen := _place(sim, well.cell, Defs.KITCHEN)
	sim.apply_command({"type": "dev_finish", "id": kitchen.id})
	return kitchen


func test_it_waits_for_a_well() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_unlock", "on": false})
	sim.studied[Defs.WELL] = int(Defs.DEFS[Defs.WELL]["study"])
	check_eq(Construction.waits_for(sim, Defs.KITCHEN), Defs.Unlock.WELL, "what it waits for")
	var well := _place(sim, sim.map.landing + sim.map.inland() * 8, Defs.WELL)
	check_eq(Construction.waits_for(sim, Defs.KITCHEN), Defs.Unlock.WELL, "what it waits for while the well is dug")
	sim.apply_command({"type": "dev_finish", "id": well.id})
	check_eq(Construction.waits_for(sim, Defs.KITCHEN), Defs.Unlock.PLANS, "what it waits for once there is a well")


func test_it_has_to_be_near_the_well() -> void:
	var sim := _colony()
	var kitchen := _ovens(sim)
	var well: Building = sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.WELL)[0]
	check(Kitchens.is_by_a_well(sim, kitchen.rect()), "it isn't by the well")
	var near := 0
	var far := 0
	for cell in WorldMap.cells_in(Rect2i(well.cell, Vector2i.ONE).grow(16)):
		if Construction.placement_problem(sim, Defs.BUNKHOUSE, cell) != "":
			continue
		var gap := Kitchens.middle(Rect2i(cell, Vector2i(3, 2))).distance_to(Kitchens.middle(well.rect()))
		var problem := Construction.placement_problem(sim, Defs.KITCHEN, cell)
		if gap > B.KITCHEN_REACH:
			far += 1
			check(problem.contains("well"), "%.1f tiles from the well, they say '%s'" % [gap, problem])
		else:
			near += 1
			check(not problem.contains("within"), "it is too far at %.1f tiles" % gap)
	check(near > 5 and far > 5, "only %d spots near and %d far were tried" % [near, far])


func test_it_makes_more_of_a_barrel() -> void:
	var sim := _colony()
	var kitchen := _ovens(sim)
	_staff(sim, kitchen, 6)
	check_eq(Kitchens.barrel_meals(sim, kitchen), B.OVEN_MEALS, "meals from a barrel")
	sim.buildings[0].add(B.Good.TIMBER, 60)
	_run(sim, 6)
	check(sim.barrels_cooked > 9, "only %d barrels cooked in 6 days" % sim.barrels_cooked)
	check_eq(kitchen.cooked, sim.barrels_cooked * B.OVEN_MEALS * B.MEAL, "meals ready")
	check_eq(sim.loads_burned, sim.barrels_cooked / B.OVEN_BARRELS_PER_LOAD, "loads of wood burned")


func test_a_baker_makes_more() -> void:
	var sim := _colony()
	var kitchen := _ovens(sim)
	_staff(sim, kitchen, 6)
	var who := sim.settler_by_id(sim.workers_at(kitchen.id)[0])
	who.skill = B.Skill.BAKER
	check_eq(Kitchens.barrel_meals(sim, kitchen), B.OVEN_MEALS + B.BAKER_MEALS, "meals from a barrel with a baker")
	check_eq(Kitchens.barrel_lasts(sim), (B.OVEN_MEALS + B.BAKER_MEALS) * B.MEAL, "how far food goes")
	who.sick = 1
	check_eq(Kitchens.barrel_meals(sim, kitchen), B.OVEN_MEALS, "meals while the baker is sick")
	var fire := _place(sim, kitchen.cell, Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	who.sick = 0
	_send(sim, kitchen, [])
	_send(sim, fire, [who.id])
	check_eq(Kitchens.barrel_meals(sim, fire), B.MEALS_PER_BARREL, "meals a baker gets from a cook fire")


func test_bakers_come_by_ship() -> void:
	var sim := _colony()
	var bakers := func() -> int: return sim.settlers.filter(func(each: Settler) -> bool: return each.skill == B.Skill.BAKER).size()
	check_eq(bakers.call(), 0, "bakers among the first settlers")
	Newcomers.bring_settlers(sim, 5)
	check_eq(bakers.call(), 1, "bakers after a small ship")
	Newcomers.bring_settlers(sim, 20)
	check_eq(bakers.call(), 2, "bakers after a big one")
	check(Crews.suggest_workers(sim, _ovens(sim)).any(func(id: int) -> bool: return sim.settler_by_id(id).skill == B.Skill.BAKER), "no baker is suggested for the kitchen")


func test_people_like_the_bread() -> void:
	var sim := _hungry_colony()
	var kitchen := _ovens(sim)
	_staff(sim, kitchen, 6)
	sim.buildings[0].add(B.Good.TIMBER, 100)
	_run(sim, 20)
	var ate := sim.settlers.filter(func(each: Settler) -> bool: return each.last_meal == Settler.Meal.BAKED)
	check(ate.size() > 60, "only %d of 100 ate from the kitchen" % ate.size())
	var glad := sim.settlers.filter(func(each: Settler) -> bool: return B.Pleasure.BREAD in Morale.pleasures(sim, each))
	check(glad.size() > 20, "only %d are glad of the bread" % glad.size())


func test_a_kitchen_is_saved() -> void:
	var sim := _colony()
	var kitchen := _ovens(sim)
	_staff(sim, kitchen, 6)
	sim.buildings[0].add(B.Good.TIMBER, 60)
	_run(sim, 4)
	var other := Colony.new()
	other.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(other.to_json(), sim.to_json(), "the colony once loaded")


func test_the_adviser_sees_a_fire_that_wastes_food() -> void:
	var sim := _colony()
	var kitchen := _ovens(sim)
	var fire := _place(sim, kitchen.cell, Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	_staff(sim, kitchen, 6)
	_staff(sim, fire, 4)
	check(not Advice._wastes_at_a_fire(sim), "they say it before the kitchen has cooked anything")
	kitchen.cooked = B.MOST_OVEN_MEALS * B.MEAL
	check(Advice._wastes_at_a_fire(sim) and Kitchens.is_redundant(sim, fire), "nobody says that the fire wastes food")
	check(not Kitchens.is_redundant(sim, kitchen), "the kitchen is said to be unnecessary")
	check(Widgets.doing(sim, fire).contains("not needed"), "its window says '%s'" % Widgets.doing(sim, fire))
	# One cook can't feed everyone, so the fire is still wanted.
	_send(sim, kitchen, [sim.workers_at(kitchen.id)[0]])
	check(not Kitchens.is_redundant(sim, fire), "the fire is said to be unnecessary with one cook in the kitchen")
	_staff(sim, kitchen, 6)
	# So it is by people who work where only the fire is close.
	var away := (Kitchens.middle(fire.rect()) - Kitchens.middle(kitchen.rect())).normalized() * (B.EATS_WITHIN - 2.0)
	var camp := _place(sim, Vector2i(Kitchens.middle(fire.rect()) + away), Defs.LUMBER_CAMP)
	if Kitchens.are_close(camp, fire) and not Kitchens.are_close(camp, kitchen):
		_staff(sim, camp, 5)
		check_eq(Kitchens.only_near(sim, fire), 5, "people only the fire is near")
		check(not Kitchens.is_redundant(sim, fire), "the fire is said to be unnecessary to a camp only it is near")
		# It is no less so once its own cooks have gone.
		var cooks := sim.workers_at(fire.id)
		_send(sim, fire, [])
		check(not Kitchens.is_redundant(sim, fire) and Crews.needs_people(sim, fire), "a fire that a camp needs is to be taken down")
		check(Widgets.doing(sim, fire).contains("needs people"), "its window says '%s'" % Widgets.doing(sim, fire))
		_send(sim, fire, cooks)
	else:
		check(false, "the camp is in the wrong place for this test")
	_send(sim, camp, [])
	_send(sim, fire, [])
	check(Kitchens.is_redundant(sim, fire) and not Crews.needs_people(sim, fire), "a fire without cooks isn't said to be unnecessary")
	check(not Advice._wastes_at_a_fire(sim), "they still say it with nobody at the fire")


## A kitchen with its cooks, and a full cook fire close by with nobody there.
func _with_an_old_fire(sim: Colony) -> Array[Building]:
	var kitchen := _ovens(sim)
	var fire := _place(sim, kitchen.cell, Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	sim.buildings[0].add(B.Good.TIMBER, 200)
	_staff(sim, kitchen, 6)
	kitchen.cooked = B.MOST_OVEN_MEALS * B.MEAL
	fire.cooked = B.MOST_MEALS * B.MEAL
	fire.add(B.Good.FOOD, 10)
	return [kitchen, fire]


func test_meals_go_back_into_barrels() -> void:
	var sim := _colony()
	var fire := _with_an_old_fire(sim)[1]
	var each := int(fire.def()["barrel_meals"])
	check_eq(Kitchens.barrels_back(sim, fire), B.MOST_MEALS / each, "barrels for a full fire")
	check_eq(sim.apply_command({"type": "dismantle", "id": fire.id}), "", "why it can't be dismantled")
	check_eq(fire.amount(B.Good.FOOD), 10 + B.MOST_MEALS / each, "barrels to carry off")
	_run_until(sim, func() -> bool: return sim.building_by_id(fire.id) == null, 10)
	check(sim.building_by_id(fire.id) == null and sim.total_on_ground(B.Good.FOOD) == 0, "it isn't cleared away")


func test_meals_of_bad_food_go_back_as_that() -> void:
	var sim := _colony()
	var kitchen := _ovens(sim)
	kitchen.cooked = 80 * B.MEAL
	kitchen.rancid = B.BAD_COOKED
	sim.apply_command({"type": "dismantle", "id": kitchen.id})
	check_eq([kitchen.amount(B.Good.BAD), kitchen.amount(B.Good.FOOD)], [80 / int(Defs.DEFS[Defs.KITCHEN]["barrel_meals"]), 0], "bad barrels, and good ones")


func test_a_fire_far_off_is_needed() -> void:
	var sim := _colony()
	var fire := _place(sim, sim.map.landing, Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	check(not Kitchens.is_redundant(sim, fire) and Crews.needs_people(sim, fire), "the only fire is said to be unnecessary")
	var well := _place(sim, sim.map.landing + sim.map.inland() * 30, Defs.WELL)
	sim.apply_command({"type": "dev_finish", "id": well.id})
	var kitchen := _place(sim, well.cell, Defs.KITCHEN)
	sim.apply_command({"type": "dev_finish", "id": kitchen.id})
	_staff(sim, kitchen, 6)
	check(not Kitchens.are_close(fire, kitchen), "they are too close for this test")
	check(not Kitchens.is_redundant(sim, fire), "a fire far from the kitchen is said to be unnecessary")


func test_nobody_starves_beside_an_unmanned_fire() -> void:
	var sim := _hungry_colony()
	var fire := _place(sim, sim.map.landing + sim.map.inland() * 6, Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	sim.buildings[0].stock[B.Good.FOOD] = 0
	fire.add(B.Good.FOOD, 12)
	_run(sim, 12)
	check(fire.food() < 6, "%d barrels lie there and nobody eats them" % fire.food())


func test_how_many_it_feeds() -> void:
	var sim := _hungry_colony()
	var kitchen := _ovens(sim)
	check_eq(Kitchens.feeds(sim, kitchen), 0, "people fed without cooks")
	_staff(sim, kitchen, 3)
	var three := Kitchens.feeds(sim, kitchen)
	_staff(sim, kitchen, 6)
	var six := Kitchens.feeds(sim, kitchen)
	check(three > 40 and absi(six - three * 2) <= 2, "3 cooks feed %d, and 6 feed %d" % [three, six])


func test_why_people_eat_cold() -> void:
	var sim := _colony()
	var kitchen := _ovens(sim)
	_staff(sim, kitchen, 6)
	var site := _place(sim, sim.map.landing + sim.map.inland() * 34)
	_staff(sim, site, 10)
	check_eq(Kitchens.ate_cold(sim, kitchen), {"far": 0, "near": 0}, "who ate cold before anyone ate")
	for settler in sim.settlers:
		if settler.site == site.id or settler.site == kitchen.id:
			settler.last_meal = Settler.Meal.COLD
	check_eq(Kitchens.ate_cold(sim, kitchen), {"far": 10, "near": 6}, "who ate cold")
	kitchen.cooked = B.MOST_OVEN_MEALS * B.MEAL
	check_eq(Kitchens.ate_cold(sim, kitchen), {"far": 10, "near": 0}, "who ate cold, with meals to spare")


func test_loggers_far_from_the_kitchen_need_the_fire() -> void:
	var sim := _colony()
	var both := _with_an_old_fire(sim)
	var kitchen := Kitchens.middle(both[0].rect())
	var fire := both[1]
	var camp := _place(sim, fire.cell, Defs.LUMBER_CAMP)
	_staff(sim, camp, 5)
	check(Kitchens.are_close(camp, both[0]), "the camp is too far for this test")
	check_eq(Kitchens.only_near(sim, fire), 0, "people only the fire is near, with the camp by the kitchen")
	var here := Kitchens.middle(fire.rect())
	var tree := Vector2i(here + (here - kitchen).normalized() * (B.EATS_WITHIN - 1.0))
	check(Vector2(tree).distance_to(kitchen) > B.EATS_WITHIN, "the tree is too close for this test")
	sim.map.marked[tree] = camp.id
	check_eq(Kitchens.only_near(sim, fire), 5, "people only the fire is near, with trees farther out")


func test_idle_people_walk_farther_for_a_hot_meal() -> void:
	var sim := _hungry_colony()
	var kitchen := _ovens(sim)
	_staff(sim, kitchen, 6)
	kitchen.cooked = B.MOST_OVEN_MEALS * B.MEAL
	var idle := sim.settlers.filter(func(each: Settler) -> bool: return each.site == 0)
	var settler: Settler = idle[0]
	var worker: Settler = idle[1]
	worker.site = kitchen.id
	var here := Kitchens.middle(kitchen.rect())
	var found := false
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		var gap := Vector2(cell).distance_to(here)
		if gap > B.EATS_WITHIN + 1.0 and gap < B.EATS_WITHIN + 6.0 and WorldMap.distance(cell, sim.map.landing) < B.EATS_WITHIN - 1.0 and sim.map.reachable(kitchen.cell + Vector2i(-1, 0), cell):
			settler.pos = Vector2(cell)
			worker.pos = Vector2(cell)
			found = true
			break
	check(found, "no place to stand for this test")
	for each: Settler in [settler, worker]:
		each.clear_task()
		check(Food.go_to_eat(sim, each), "there is nothing to eat")
	check_eq(settler.to_id, kitchen.id, "where the idle one goes")
	check_eq(worker.to_id, sim.buildings[0].id, "where the one with work goes")
