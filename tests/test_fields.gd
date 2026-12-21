extends "res://tests/test_colony.gd"
## A year in the corn fields. Shares the helpers of the other colony tests, but
## only runs its own.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Farming := preload("res://scripts/sim/farming.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_field_")


func _give_seed(sim: Colony, barrels: int) -> void:
	sim.apply_command({"type": "dev_stock", "good": B.Good.SEED, "count": barrels})


## A field that is already dug, with this many people in it.
func _field(sim: Colony, people := 0) -> Building:
	if Farming.seed_to_spare(sim) < B.SEED_PER_FIELD:
		_give_seed(sim, B.SEED_PER_FIELD - Farming.seed_to_spare(sim))
	var field := _place(sim, sim.map.landing - Vector2i(10, 0), Defs.FIELD)
	field.crop.soil = 100
	sim.apply_command({"type": "dev_finish", "id": field.id})
	if people > 0:
		check_eq(_staff(sim, field, people), "", "sending %d people to a field" % people)
	return field


func _run_to(sim: Colony, field: Building, state: Crop.State, days := 130) -> void:
	_run_until(sim, func() -> bool: return field.crop.state == state, days)
	check_eq(field.crop.state, state, "the field on %s" % Calendar.text(sim.day()))


func _news(sim: Colony, kind: String) -> Array:
	return sim.news.filter(func(item: Dictionary) -> bool: return item["kind"] == kind)


## The last day of the first spring that corn can be planted.
func _last_day() -> int:
	return Calendar.days_until(0, B.PLANT_BY)


func test_field_dates() -> void:
	check_eq(Calendar.days_until(0, Vector2i(6, 15)), 45, "from 1 May to 15 June")
	check_eq(Calendar.days_until(0, Vector2i(5, 1)), 0, "from 1 May to 1 May")
	check_eq(Calendar.days_until(1, Vector2i(5, 1)), 365, "from 2 May to 1 May, over a leap day")
	check_eq(Calendar.days_until(0, Vector2i(4, 1)), 336, "from 1 May to 1 April")
	for day in range(0, 800, 7):
		var left := Calendar.days_until(day, B.PLANT_FROM)
		check(Calendar.is_on(day + left, B.PLANT_FROM), "%d days after %s" % [left, Calendar.text(day)])
	check(Calendar.is_between(_last_day(), B.PLANT_FROM, B.PLANT_BY), "the last day is too late")
	check(not Calendar.is_between(_last_day() + 1, B.PLANT_FROM, B.PLANT_BY), "the day after is in time")
	# Corn sown on the last day still has a couple of weeks before the frost.
	var spare := Calendar.days_until(_last_day(), B.FROST) - B.GROW_DAYS
	check(spare >= 14 and spare <= 30, "%d days to pick the latest corn" % spare)


func test_field_takes_seed_to_start() -> void:
	var sim := _colony()
	_give_seed(sim, B.SEED_PER_FIELD - 1)
	var spot := _place(_seeded_colony(), sim.map.landing - Vector2i(10, 0), Defs.FIELD).cell
	var order := _order(sim, Defs.FIELD, spot)
	check(sim.apply_command(order).contains("seed corn"), "a field was started without enough seed")
	_give_seed(sim, 1)
	check_eq(Farming.seed_to_spare(sim), B.SEED_PER_FIELD, "corn to spare")
	check_eq(sim.apply_command(order), "", "starting a field with enough")
	check_eq(Farming.seed_to_spare(sim), 0, "corn to spare once it is spoken for")

	# The same barrels can't start a second one.
	for cell in WorldMap.cells_in(Rect2i(spot - Vector2i(20, 20), Vector2i(40, 40))):
		if sim.map.in_bounds(cell) and Construction.placement_problem(sim, Defs.FIELD, cell) == "":
			check(sim.apply_command(_order(sim, Defs.FIELD, cell)) != "", "the seed was used twice")
			break


func _seeded_colony() -> Colony:
	var sim := _colony()
	_give_seed(sim, 10)
	return sim


func test_field_needs_good_ground() -> void:
	var sim := _colony()
	var told := {}
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing - Vector2i(30, 30), Vector2i(50, 60))):
		var problem := Construction.placement_problem(sim, Defs.FIELD, cell)
		told[problem] = true
		if problem != "":
			continue
		for spot in WorldMap.cells_in(Rect2i(cell, Vector2i(4, 4))):
			if sim.map.terrain_at(spot) not in [WorldMap.Terrain.GRASS, WorldMap.Terrain.MARSH]:
				check(false, "a field can go at %s" % spot)
			check(not sim.map.trees.has(spot), "a tree in a field at %s" % spot)
	check(told.has("Corn won't grow in sand."), "nothing said about sand")


func test_field_year() -> void:
	var sim := _colony()
	_give_seed(sim, 5)
	var store := _finished_storehouse(sim, sim.map.landing - Vector2i(8, 8))
	var field := _place(sim, sim.map.landing - Vector2i(10, 0), Defs.FIELD)
	field.crop.soil = 100
	_staff(sim, field, 4)
	_run(sim, 2)
	check(Crews.work_under_way(sim, field)["digging"] == 4, "people digging: %s" % Crews.work_under_way(sim, field))
	for settler in sim.settlers:
		if settler.is_working():
			check(field.rect().has_point(settler.cell()), "digging from outside the field")
	_run_until(sim, func() -> bool: return field.done, 10)
	check(field.done and sim.day() >= 4 and sim.day() <= 7, "dug by day %d" % sim.day())
	check(sim.map.is_walkable(field.cell), "nobody can walk in the field")

	_run_to(sim, field, Crop.State.SOWING, 5)
	check_eq(sim.total_stored(B.Good.SEED), 5 - B.SEED_PER_FIELD, "seed left after sowing")
	_run_to(sim, field, Crop.State.GROWING, 5)
	var sown := sim.day()
	check(sown <= 12, "sown on day %d" % sown)
	_run(sim, 30)
	check(Crews.work_under_way(sim, field)["hoeing"] > 0, "nobody is hoeing: %s" % Crews.work_under_way(sim, field))
	check(field.crop.care() >= 95, "four people keep it %d%% clear" % field.crop.care())
	var cells := {}
	for i in B.TICKS_PER_DAY * 15:
		sim.tick()
		for settler in sim.settlers:
			if settler.task == Settler.Task.FARM and settler.is_working():
				cells[settler.cell()] = true
	check_eq(cells.size(), 16, "parts of the field that were hoed")

	_run_to(sim, field, Crop.State.RIPE)
	check_eq(sim.day() - sown, B.GROW_DAYS, "days to ripen")
	check_eq(_news(sim, "ripe").size(), 1, "news that it is ripe")
	var size := field.crop.size
	# It never rained in this one.
	var expected := B.FIELD_HARVEST * B.DRY_HARVEST / 100
	check(size >= expected - 2 and size <= expected, "a well hoed field in a drought gave %d" % size)
	_run_to(sim, field, Crop.State.NONE, 20)
	_run(sim, 2)
	check_eq(field.crop.last, size, "barrels picked")
	check_eq(sim.corn_grown, size, "barrels grown")
	check_eq(store.amount(B.Good.CORN), size - B.SEED_PER_FIELD, "corn in the storehouse")
	check_eq(field.amount(B.Good.CORN), 0, "corn left in the field")
	check_eq(field.amount(B.Good.SEED), B.SEED_PER_FIELD, "seed kept for next year")
	check_eq(sim.workers_at(field.id).size(), 0, "people still at the field")
	check(not Crews.needs_people(sim, field), "it asks for people with nothing to do")
	check(_staff(sim, field, 2).contains("1 April"), "people were sent to an empty field")

	# In spring it can be sown again, with seed that was kept.
	_run_until(sim, func() -> bool: return Farming.can_plant(sim), 250)
	check_eq(Calendar.text(sim.day()), "1 April 1608", "planting time")
	check(Crews.needs_people(sim, field), "it doesn't ask for people in spring")
	check_eq(_news(sim, "plant").size(), 1, "news that it is time to plant")
	check_eq(_staff(sim, field, 5), "", "sending people back")
	_run_to(sim, field, Crop.State.GROWING, 8)


func test_field_harvest_depends_on_hoeing_and_rain() -> void:
	var full := B.GROW_DAYS * B.FIELD_HANDS * B.TICKS_PER_DAY
	check_eq(Crop.harvest_for(full, B.WET_DAYS_WANTED), B.FIELD_HARVEST, "an ordinary year")
	check_eq(Crop.harvest_for(full * 2, B.WET_DAYS_WANTED), B.FIELD_HARVEST, "more hoeing than it needs")
	check_eq(Crop.harvest_for(full, 100), B.FIELD_HARVEST * B.WET_HARVEST / 100, "the wettest year")
	check_eq(Crop.harvest_for(full, 0), B.FIELD_HARVEST * B.DRY_HARVEST / 100, "the driest year")
	check_eq(Crop.harvest_for(0, B.WET_DAYS_WANTED), B.FIELD_HARVEST * B.WEEDY_HARVEST / 100, "never hoed")

	# More people do better, but each one adds less. The forecast is close.
	var came_to: Array[int] = []
	for people in [1, 2, 3, 5]:
		var sim := _colony(5)
		var field := _field(sim, 5)
		_run_to(sim, field, Crop.State.GROWING, 10)
		var there := sim.workers_at(field.id)
		_send(sim, field, there.slice(0, people))
		_run(sim, 1)
		field.crop.wet_days = 0
		var forecast := Farming.harvest_forecast(sim, field)
		_run(sim, B.GROW_DAYS - 2)
		field.crop.wet_days = B.WET_DAYS_WANTED
		_run_to(sim, field, Crop.State.RIPE, 4)
		came_to.append(field.crop.size)
		check(absi(forecast - field.crop.size) <= 10, "%d people: %d forecast, %d came" % [people, forecast, field.crop.size])
	check(came_to[0] < came_to[1] and came_to[1] < came_to[2] and came_to[2] < came_to[3], "harvests %s" % [came_to])
	check(came_to[3] >= B.FIELD_HARVEST - 2, "five people get %d" % came_to[3])
	# Four can keep up, so the fifth is only there to make up for lost time.
	check((came_to[1] - came_to[0]) * 2 > came_to[3] - came_to[2] + 6, "harvests %s" % [came_to])


func test_field_choosing_seed() -> void:
	for extra: bool in [false, true]:
		for early: bool in [true, false]:  # While they are still carrying it in, or long after.
			var told := "%s, %s" % ["keeping some" if extra else "replanting", "early" if early else "late"]
			var sim := _colony(5)
			var store := _finished_storehouse(sim, sim.map.landing - Vector2i(8, 8))
			var field := _field(sim, 5)
			_run_to(sim, field, Crop.State.GROWING, 12)
			sim.apply_command({"type": "dev_stock", "good": B.Good.SEED, "count": -100})
			var order := {"type": "choose_seed", "id": field.id, "extra": extra}
			check(sim.apply_command(order) != "", "a choice before there is a harvest")
			_run_to(sim, field, Crop.State.RIPE)
			check(not field.choosing_seed, "the choice came before the corn was in")
			_run_until(sim, func() -> bool: return field.choosing_seed, 60)
			check(field.crop.state == Crop.State.NONE and field.choosing_seed, "no choice once it is picked")
			if not early:  # Nothing waits for it: the corn is carried in all the same.
				_run_until(sim, func() -> bool: return sim.workers_at(field.id).is_empty(), 30)
				check_eq(field.amount(B.Good.CORN), 0, "corn left in the field while the player decides")
			var all := sim.total_stored(B.Good.CORN) + sim.total_stored(B.Good.SEED) + sim.total_carried(B.Good.CORN)
			check_eq(sim.apply_command(order), "", told)
			check(sim.apply_command(order) != "", "the same harvest was chosen from twice")
			check_eq(
				sim.total_stored(B.Good.CORN) + sim.total_stored(B.Good.SEED) + sim.total_carried(B.Good.CORN),
				all, "corn lost or made, %s" % told
			)
			_run_until(sim, func() -> bool: return sim.workers_at(field.id).is_empty(), 30)
			check_eq(field.amount(B.Good.SEED), B.SEED_PER_FIELD, "seed in the field, %s" % told)
			check_eq(Farming.seed_to_spare(sim), int(extra), "seed for another, %s" % told)
			check_eq(store.amount(B.Good.SEED), int(extra), "seed in the storehouse, %s" % told)
			check(not Crews.needs_people(sim, field), "it asks for people when it is done")
			if extra and early:
				_plant_both(sim, field)


## Digs a second field and sees both of them growing the next spring.
func _plant_both(sim: Colony, field: Building) -> void:
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.apply_command({"type": "dev_reveal"})
	var next := _place(sim, field.cell - Vector2i(6, 0), Defs.FIELD)
	sim.apply_command({"type": "dev_finish", "id": next.id})
	_run_until(sim, func() -> bool: return Farming.can_plant(sim), 250)
	for each: Building in [field, next]:
		_staff(sim, each, 5)
	_run(sim, 12)
	for each: Building in [field, next]:
		check_eq(each.crop.state, Crop.State.GROWING, "%s in spring" % each.title())


## Corn ripened early for testing leaves time to plant again, but not at once.
func test_field_waits_to_be_told() -> void:
	var sim := _colony(5)
	var field := _field(sim, 5)
	_run_to(sim, field, Crop.State.GROWING, 12)
	sim.apply_command({"type": "dev_ripen"})
	_run_until(sim, func() -> bool: return field.choosing_seed, 30)
	check(Farming.can_plant(sim), "it is too late in the year to test this")
	_run(sim, 6)
	check(field.choosing_seed and field.crop.state == Crop.State.NONE, "it was sown before anyone chose")
	sim.apply_command({"type": "choose_seed", "id": field.id, "extra": true})
	_run_to(sim, field, Crop.State.SOWING, 5)


func test_field_seed_left_undecided() -> void:
	var sim := _colony(5)
	var field := _field(sim, 5)
	_run_to(sim, field, Crop.State.GROWING, 12)
	_run_to(sim, field, Crop.State.RIPE)
	_run_until(sim, func() -> bool: return field.choosing_seed and sim.workers_at(field.id).is_empty(), 60)
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json() and loaded.building_by_id(field.id).choosing_seed, "the choice isn't saved")

	# Once the corn is eaten there is nothing to keep.
	check(Farming.can_save_seed(sim, field), "there should be some to keep")
	for building in sim.buildings:
		building.add(B.Good.CORN, -building.amount(B.Good.CORN))
	check(not Farming.can_save_seed(sim, field), "seed can be kept from nothing")
	check(sim.apply_command({"type": "choose_seed", "id": field.id, "extra": true}).contains("no corn left"), "what it says")
	check(field.choosing_seed, "an order that failed used up the choice")

	# By spring it is too late, and the field is planted as usual.
	_run_until(sim, func() -> bool: return Farming.can_plant(sim), 250)
	_staff(sim, field, 5)
	_run_to(sim, field, Crop.State.SOWING, 8)
	check(not field.choosing_seed, "it still asks once the field is sown")


func test_field_soil() -> void:
	var sim := _colony()
	var dry := _field(sim, 5)
	var wet := _field(sim, 5)
	dry.crop.soil = 100
	for field: Building in [dry, wet]:
		_run_to(sim, field, Crop.State.GROWING, 12)
	wet.crop.soil = 60
	check(Farming.harvest_forecast(sim, wet) < Farming.harvest_forecast(sim, dry) * 0.7, "the forecast ignores the soil")
	_run_to(sim, dry, Crop.State.RIPE)
	_run_to(sim, wet, Crop.State.RIPE, 5)
	check(absf(wet.crop.size / float(dry.crop.size) - 0.6) < 0.06, "%d on poor soil, %d on good" % [wet.crop.size, dry.crop.size])

	# A field is as good as its ground, all taken together.
	var best := {}
	for cell in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE - 4, WorldMap.SIZE - 4)):
		if Construction.placement_problem(sim, Defs.FIELD, cell) != "":
			continue
		var plan := Construction.plan_building(sim, Defs.FIELD, cell)
		var kinds := {}
		for spot in WorldMap.cells_in(plan.rect()):
			kinds[sim.map.soil_at(spot)] = true
		if kinds.size() == 1:
			check_eq(plan.crop.soil, kinds.keys()[0], "soil at %s" % cell)
			best[plan.crop.soil] = true
		else:
			check(plan.crop.soil > kinds.keys().min() and plan.crop.soil < kinds.keys().max(), "soil at %s" % cell)
	check(best.has(B.SOIL_DARK) and best.has(B.SOIL_ORDINARY), "kinds of ground to farm: %s" % best)
	check(B.SOIL_DARK > B.SOIL_ORDINARY and B.SOIL_ORDINARY > B.SOIL_MARSH, "which is best")


func test_field_counts_the_rain() -> void:
	var sizes: Array[int] = []
	for hold: Weather.Hold in [Weather.Hold.DRY, Weather.Hold.RAIN]:
		var sim := _colony()
		var field := _field(sim, 4)
		_run_to(sim, field, Crop.State.GROWING, 10)
		sim.apply_command({"type": "dev_weather", "hold": hold})
		_run(sim, 20)
		check_eq(field.crop.wet_days, 20 if hold == Weather.Hold.RAIN else 0, "wet days in 20")
		_run_to(sim, field, Crop.State.RIPE)
		sizes.append(field.crop.size)
	check(sizes[1] > sizes[0] * 2, "dry and wet summers gave %s" % [sizes])


func test_field_planted_too_late() -> void:
	var sim := _colony()
	_run(sim, Calendar.days_until(0, B.PLANT_REMINDER) - 1)
	var field := _field(sim)
	check_eq(_news(sim, "plant_soon").size(), 0, "reminders too early")
	_run(sim, 1)
	check_eq(_news(sim, "plant_soon").size(), 1, "the reminder")
	_run(sim, _last_day() - sim.day())
	check(Farming.can_plant(sim) and Crews.needs_people(sim, field), "the last day should be in time")
	_run(sim, 1.1)
	check(not Farming.can_plant(sim), "the day after should be too late")
	check_eq(_news(sim, "plant_late")[0]["fields"], 1, "news that it is too late")
	# The seed can still be brought, to wait for spring.
	check(Crews.needs_people(sim, field), "nobody is asked to bring the seed")
	check_eq(_staff(sim, field, 3), "", "sending people with the seed")
	_run(sim, 4)
	check_eq(field.amount(B.Good.SEED), B.SEED_PER_FIELD, "seed in the ground")
	check_eq(field.crop.state, Crop.State.NONE, "what is growing")
	check(_staff(sim, field, 3) != "", "people were sent with nothing to do")


func test_field_sown_late_is_finished_anyway() -> void:
	var sim := _colony(5)  # Where there is room for one close by.
	_run(sim, _last_day() - 0.5)
	var field := _field(sim, 5)
	_run_to(sim, field, Crop.State.SOWING, 2)
	_run_to(sim, field, Crop.State.GROWING, 4)
	check(not Farming.can_plant(sim), "it was sown in time after all")


func test_field_frost() -> void:
	var sim := _colony()
	var ripe := _field(sim, 5)
	var green := _field(sim, 5)
	_run_to(sim, ripe, Crop.State.GROWING, 12)
	_run_to(sim, green, Crop.State.GROWING, 12)
	sim.apply_command({"type": "dev_ripen"})
	_run(sim, 0.4)
	for field: Building in [ripe, green]:
		_send(sim, field, [])
	green.crop.state = Crop.State.GROWING
	green.crop.days = -300
	var standing := ripe.crop.left
	check(standing > 0 and standing < ripe.crop.size, "%d still to pick" % standing)
	_run(sim, Calendar.days_until(sim.day(), B.FROST) - 1)
	check_eq(ripe.crop.left, standing, "corn still standing in October")
	check_eq(_news(sim, "frost_soon").size(), 1, "warnings before the frost")
	_run(sim, 2)
	for field: Building in [ripe, green]:
		check_eq(field.crop.state, Crop.State.NONE, "what the frost left")
	var lost := _news(sim, "frost").map(func(item: Dictionary) -> int: return item["corn"])
	check_eq(lost, [standing, 0], "what the frost took")


func test_field_cooks_leave_the_seed() -> void:
	var sim := _colony()
	var fire := _kitchen(sim, sim.map.landing - Vector2i(5, 8))
	_staff(sim, fire, 4)
	for building in sim.buildings:
		building.add(B.Good.FOOD, -building.amount(B.Good.FOOD))
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 5})
	_give_seed(sim, 3)  # With no field to plant it in yet.
	check(Farming.eat_seed_problem(sim) != "", "the seed can be eaten while there is food")
	_run(sim, 8)
	check_eq(sim.barrels_cooked, 5, "barrels cooked")
	check_eq(sim.total_stored(B.Good.SEED), 3, "seed left")
	check_eq(sim.total_food(), 0, "seed counted as food")
	check(Kitchens.lacks_food(sim, fire), "nothing said about having no food")

	# Once there is nothing else, the player can have it eaten.
	check_eq(sim.apply_command({"type": "eat_seed"}), "", "eating the seed")
	check_eq(sim.total_stored(B.Good.SEED), 0, "seed left after that")
	_run(sim, 6)
	check_eq(sim.barrels_cooked, 5 + 3, "barrels cooked in the end")


func test_field_dug_too_late_waits_for_spring() -> void:
	var sim := _colony()
	_run(sim, _last_day() + 5)
	_give_seed(sim, 4)
	var field := _place(sim, sim.map.landing - Vector2i(10, 0), Defs.FIELD)
	check(not Farming.grows_this_year(sim, field), "corn could still grow in July")
	_staff(sim, field, 4)
	_run(sim, 12)
	check(field.done, "it was never dug")
	check_eq(field.amount(B.Good.SEED), B.SEED_PER_FIELD, "seed in the ground")
	check_eq(field.crop.state, Crop.State.NONE, "the field in summer")
	check_eq(sim.workers_at(field.id).size(), 0, "people with nothing to do there")
	check(not Crews.needs_people(sim, field), "it asks for people in summer")
	_run_until(sim, func() -> bool: return Farming.can_plant(sim), 330)
	check_eq(field.amount(B.Good.SEED), B.SEED_PER_FIELD, "seed after the winter")
	check(Crews.needs_people(sim, field), "it doesn't ask for people in spring")
	_staff(sim, field, 4)
	_run_to(sim, field, Crop.State.GROWING, 5)


func test_field_will_it_grow_this_year() -> void:
	var sim := _colony()
	var plan := Construction.plan_building(sim, Defs.FIELD, sim.map.landing)
	check(Farming.grows_this_year(sim, plan), "not in May")
	_run(sim, _last_day() - 5)
	check(Farming.grows_this_year(sim, plan), "not with five days to go")
	_run(sim, 3)
	check(Farming.can_plant(sim) and not Farming.grows_this_year(sim, plan), "in time with two days to go")


func test_field_seed_from_the_trading_post() -> void:
	var sim := _colony()
	var post := _place(sim, sim.map.landing - Vector2i(7, 0), Defs.TRADING_POST)
	sim.apply_command({"type": "dev_finish", "id": post.id})
	post.add(B.Good.SEED, B.SEED_PER_FIELD)
	check_eq(Farming.seed_to_spare(sim), B.SEED_PER_FIELD, "seed at the trading post")
	var field := _field(sim, 3)
	_run_to(sim, field, Crop.State.SOWING, 4)
	check_eq(post.amount(B.Good.SEED), 0, "seed left at the post")


func test_field_waits_for_seed() -> void:
	var sim := _colony()
	var field := _field(sim, 3)
	_give_seed(sim, -100)
	_run(sim, 2)
	check(Farming.lacks_seed(sim, field), "nothing said about having no seed")
	check_eq(sim.workers_at(field.id).size(), 3, "people waiting for seed")
	_give_seed(sim, 1)
	_run_to(sim, field, Crop.State.SOWING, 3)


func test_field_people_can_be_called_away() -> void:
	var sim := _colony()
	_kitchen(sim, sim.map.landing - Vector2i(5, 8), 100)
	var field := _field(sim, 5)
	_run_to(sim, field, Crop.State.GROWING, 10)
	_run(sim, 3)
	check(Crews.work_under_way(sim, field)["hoeing"] > 0, "nobody is in the field")
	_free(sim, sim.workers_at(field.id))
	_run(sim, 5)
	check(Crews.needs_people(sim, field), "an empty field in June should ask for people")
	check(field.crop.care() < 80, "weeds don't grow with nobody there")


func test_field_saves_and_stays_the_same() -> void:
	for days: float in [0.0, 1.3, 6.5, 20.2]:
		var first := _farming_colony()
		var second := _farming_colony()
		_run(first, days)
		_run(second, days)
		check(first.to_json() == second.to_json(), "two identical runs came apart after %.1f days" % days)
		var loaded := Colony.new()
		loaded.from_dict(JSON.parse_string(first.to_json()))
		check(loaded.to_json() == first.to_json(), "differs on loading after %.1f days" % days)
		_run(first, 12)
		_run(loaded, 12)
		check(loaded.to_json() == first.to_json(), "drifts after loading after %.1f days" % days)


func _farming_colony() -> Colony:
	var sim := _colony(3, true)
	_field(sim, 4)
	_field(sim, 2)
	return sim
