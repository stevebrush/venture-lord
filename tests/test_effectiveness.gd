extends "res://tests/test_colony.gd"
## How well each building works, and what it says holds it back.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Verdicts := preload("res://scripts/view/verdicts.gd")

const Why := Effectiveness.Why
const Verdict := Effectiveness.Verdict


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_verdict")


func _built(sim: Colony, kind: String, inland: int) -> Building:
	var building := _place(sim, sim.map.landing + sim.map.inland() * inland, kind)
	sim.apply_command({"type": "dev_finish", "id": building.id})
	return building


## Each reason by what it is. Also checks that there are words for it, and their order.
func _why(sim: Colony, building: Building) -> Dictionary:
	var found := Effectiveness.of(sim, building)
	var by_why := {}
	var last := 1000
	for reason: Dictionary in found["reasons"]:
		by_why[reason["why"]] = reason
		check(reason["cost"] <= last or reason["why"] == Why.NOT_ENOUGH, "the reasons are out of order")
		last = reason["cost"]
		var words := Verdicts.text(building, reason)
		check(words.length() > 10 and not words.contains("%"), "it says '%s'" % words)
	check(found["reasons"].size() <= Effectiveness.MOST, "it gives too many reasons")
	return by_why


func _verdict(sim: Colony, building: Building) -> Verdict:
	return Effectiveness.of(sim, building)["verdict"]


func test_verdict_on_a_cook_fire() -> void:
	var sim := _colony()
	var fire := _built(sim, Defs.COOK_FIRE, 24)
	check_eq(_verdict(sim, fire), Verdict.NONE, "the verdict with nobody there")
	_staff(sim, fire, 2)
	fire.add(B.Good.TIMBER, 4)
	fire.add(B.Good.FOOD, 4)
	var why := _why(sim, fire)
	check(why.has(Why.SHORT) and why[Why.SHORT]["count"] == 2, "it doesn't say that it is 2 cooks short: %s" % why)
	check(why.has(Why.FAR_FOOD), "it doesn't say that the food is far: %s" % why)
	check(_verdict(sim, fire) in [Verdict.BETTER, Verdict.STRUGGLING], "half a crew feeds everyone")
	# What it promises for more cooks is what they bring.
	var before := Kitchens.feeds(sim, fire)
	_staff(sim, fire, 4)
	check(absi(Kitchens.feeds(sim, fire) - before - why[Why.SHORT]["gain"]) <= 3, "two more cooks feed %d more, and it said %d" % [Kitchens.feeds(sim, fire) - before, why[Why.SHORT]["gain"]])
	check(not _why(sim, fire).has(Why.SHORT), "it says it is short with every cook there")
	sim.needs_off = false
	for id in sim.workers_at(fire.id):
		sim.settler_by_id(id).sick = 10
	why = _why(sim, fire)
	check(why.has(Why.SICK) and why[Why.SICK]["count"] == 4, "it doesn't say its cooks are sick: %s" % why)


func test_verdict_with_enough_for_everyone() -> void:
	var sim := _colony()
	var well := _built(sim, Defs.WELL, 10)
	var kitchen := _place(sim, well.cell, Defs.KITCHEN)
	sim.apply_command({"type": "dev_finish", "id": kitchen.id})
	_staff(sim, kitchen, 6)
	kitchen.add(B.Good.TIMBER, 4)
	kitchen.add(B.Good.FOOD, 10)
	kitchen.cooked = 50 * B.MEAL
	check_eq(Effectiveness.of(sim, kitchen), {"verdict": Verdict.WELL, "reasons": [] as Array[Dictionary]}, "a kitchen that feeds everyone")
	var others := sim.settlers.filter(func(each: Settler) -> bool: return each.site == 0)
	var site := _place(sim, sim.map.landing + sim.map.inland() * 34)
	_staff(sim, site, 20)
	for settler: Settler in others:
		if settler.site == site.id:
			settler.last_meal = Settler.Meal.COLD
	var why := _why(sim, kitchen)
	check(why.has(Why.ATE_FAR) and why[Why.ATE_FAR]["count"] == 20, "it doesn't say who is too far away: %s" % why)
	# Without wood it does nothing, whatever else is right.
	kitchen.stock[B.Good.TIMBER] = 0
	check_eq(_verdict(sim, kitchen), Verdict.STRUGGLING, "the verdict without firewood")


func test_verdict_on_a_lumber_camp() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_reveal"})
	var camp := _built(sim, Defs.LUMBER_CAMP, 14)
	sim.buildings[0].add(B.Good.AXE, 20)
	var trees := sim.map.trees.keys()
	trees.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return WorldMap.distance(a, camp.cell) < WorldMap.distance(b, camp.cell))
	for cell: Vector2i in trees.slice(0, 40):
		sim.map.marked[cell] = camp.id
	_staff(sim, camp, 5)
	check(not _why(sim, camp).has(Why.FAR_TREES) and not _why(sim, camp).has(Why.FEW_TREES), "trees beside it are said to be far, or few")
	var near := Woodcutting.loads_a_week(sim, camp, Woodcutting.trees_off(sim, camp))
	sim.map.marked.clear()
	for cell: Vector2i in trees.filter(func(each: Vector2i) -> bool: return WorldMap.distance(each, camp.cell) > 20.0).slice(0, 40):
		sim.map.marked[cell] = camp.id
	var why := _why(sim, camp)
	check(why.has(Why.FAR_TREES) and why[Why.FAR_TREES]["far"] >= 20, "it doesn't say the trees are far: %s" % why)
	check(Woodcutting.loads_a_week(sim, camp, Woodcutting.trees_off(sim, camp)) < near / 2, "the walk costs little")
	_send(sim, camp, sim.workers_at(camp.id).slice(0, 3))
	check(_why(sim, camp).has(Why.SHORT), "it doesn't say it is short")
	sim.map.marked.clear()
	check_eq(_verdict(sim, camp), Verdict.STRUGGLING, "the verdict with nothing to cut")


func test_verdict_on_a_field() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_stock", "good": B.Good.SEED, "count": 6})
	var field := _built(sim, Defs.FIELD, 20)
	var crop := field.crop
	crop.soil = B.SOIL_DARK
	check_eq(_verdict(sim, field), Verdict.WELL, "the verdict on dark earth")
	crop.soil = B.SOIL_ORDINARY
	check_eq(_verdict(sim, field), Verdict.BETTER, "the verdict on thin soil")
	crop.soil = B.SOIL_MARSH
	check_eq(_verdict(sim, field), Verdict.STRUGGLING, "the verdict on marsh")
	crop.soil = B.SOIL_DARK
	crop.sow()
	crop.start_growing()
	_staff(sim, field, 1)
	crop.days = 50
	crop.wet_days = B.WET_DAYS_WANTED / 2
	crop.hoed = 50 * crop._hoeing_a_day()
	var why := _why(sim, field)
	check_eq(why.keys(), [Why.SHORT], "what is wrong with 1 person hoeing")
	_staff(sim, field, 5)
	check(_why(sim, field).is_empty(), "something is wrong with a field that has all it needs: %s" % _why(sim, field))
	crop.hoed = 0
	check_eq(_why(sim, field).keys(), [Why.WEEDS], "what is wrong with one nobody hoed")
	crop.hoed = 50 * crop._hoeing_a_day()
	crop.wet_days = 0
	check_eq(_why(sim, field).keys(), [Why.DROUGHT], "what is wrong with one that had no rain")
	crop.wet_days = B.WET_DAYS_WANTED / 2
	crop.ripen()
	check(not _why(sim, field).has(Why.FROST), "it fears the frost in summer")
	sim.tick_count = 0
	while Calendar.days_until(sim.day(), B.FROST) != 4:
		sim.tick_count += B.TICKS_PER_DAY
	check(_why(sim, field).has(Why.FROST), "it doesn't fear the frost 4 days before")


func test_verdict_on_a_bunkhouse() -> void:
	var sim := _colony()
	var house := _built(sim, Defs.BUNKHOUSE, 14)
	house.boggy = false
	check_eq(_verdict(sim, house), Verdict.WELL, "the verdict on dry ground")
	for settler in sim.settlers.slice(0, 20):
		settler.home = house.id
	for settler in sim.settlers.slice(0, 5):
		settler.sick = 10
	var why := _why(sim, house)
	check(why.has(Why.SICK_BEDS) and why[Why.SICK_BEDS]["count"] == 5, "it doesn't say who is sick: %s" % why)
	house.boggy = true
	check(_why(sim, house).has(Why.MARSH), "it says nothing of the marsh")


func test_verdict_on_a_spot() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_reveal"})
	var near := Construction.plan_building(sim, Defs.COOK_FIRE, sim.map.landing + sim.map.inland() * 3)
	var far := Construction.plan_building(sim, Defs.COOK_FIRE, sim.map.landing + sim.map.inland() * 24)
	var whys := func(plan: Building) -> Array: return Effectiveness.of_spot(sim, plan).map(func(each: Dictionary) -> int: return each["why"])
	check(Why.FAR_FOOD not in whys.call(near), "food is far from a fire by the landing place")
	check(Why.FAR_FOOD in whys.call(far), "food is close to a fire 24 cells off")
	check(Kitchens.could_feed(near, Effectiveness.spot_workings(sim, near)) > Kitchens.could_feed(far, Effectiveness.spot_workings(sim, far)) * 3 / 2, "the walk makes little difference")
	check_eq(Effectiveness.of(sim, far)["verdict"], Verdict.NONE, "the verdict on something that isn't built")
