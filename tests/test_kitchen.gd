extends "res://tests/test_colony.gd"
## The kitchen: what it waits for, where it can go, and what it does with a barrel.

const Advice := preload("res://scripts/view/advice.gd")
const Newcomers := preload("res://scripts/sim/newcomers.gd")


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
	check_eq(Construction.waits_for(sim, Defs.KITCHEN), Defs.Unlock.WELL, "what it waits for")
	var well := _place(sim, sim.map.landing + sim.map.inland() * 8, Defs.WELL)
	check_eq(Construction.waits_for(sim, Defs.KITCHEN), Defs.Unlock.WELL, "what it waits for while the well is dug")
	sim.apply_command({"type": "dev_finish", "id": well.id})
	check_eq(Construction.waits_for(sim, Defs.KITCHEN), Defs.Unlock.NONE, "what it waits for once there is a well")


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
	check(Advice._wastes_at_a_fire(sim), "nobody says that the fire wastes food")
	_send(sim, fire, [])
	check(not Advice._wastes_at_a_fire(sim), "they still say it with nobody at the fire")
